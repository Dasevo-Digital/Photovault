import 'dart:convert';
import 'dart:io';

import 'package:kern/abgleich/dateibeschaffung.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

/// Welche Alben dieses Telefon vollständig ohne Verbindung bereithalten soll.
///
/// Die Auswahl ist absichtlich gerätebezogen und wird nicht abgeglichen: Ein
/// Telefon mit wenig Speicher darf andere Alben anheften als ein Tablet. Die
/// Datei enthält nur Albumkennungen; die eigentlichen Medien bleiben im schon
/// vorhandenen Zwischenspeicher der verbundenen Bibliothek.
///
/// Dazu, ebenso nur für dieses Gerät: ob es im WLAN alle Miniaturen
/// vorhält ([miniaturen], #539).
class OfflineAlben {
  OfflineAlben._(this._datei, this._albumIds, {this.miniaturen = true});

  final File _datei;
  final Set<String> _albumIds;

  /// Ob das Telefon im WLAN alle Miniaturen und Gesichtsausschnitte lädt,
  /// damit Zeitleiste, Alben und Personen auch ohne Netz Bilder zeigen.
  /// Von Haus aus an: Der Store-Text verspricht die Listen offline.
  bool miniaturen;

  static Future<OfflineAlben> oeffne(File datei) async {
    if (!await datei.exists()) return OfflineAlben._(datei, <String>{});
    try {
      final roh = jsonDecode(await datei.readAsString());
      if (roh is! Map || roh['alben'] is! List) {
        return OfflineAlben._(datei, <String>{});
      }
      return OfflineAlben._(datei, {
        for (final id in roh['alben'] as List)
          if (id is String && id.isNotEmpty) id,
      }, miniaturen: roh['miniaturen'] != false);
    } on FormatException {
      // Eine beschädigte Geräte-Einstellung darf die Bibliothek nicht am
      // Start hindern. Erst die nächste bewusste Auswahl schreibt sie neu.
      return OfflineAlben._(datei, <String>{});
    } on FileSystemException {
      return OfflineAlben._(datei, <String>{});
    }
  }

  bool enthaelt(String albumId) => _albumIds.contains(albumId);

  Set<String> get albumIds => Set.unmodifiable(_albumIds);

  Future<void> setze(String albumId, bool offline) async {
    final vorher = Set<String>.of(_albumIds);
    offline ? _albumIds.add(albumId) : _albumIds.remove(albumId);
    try {
      await _schreibe();
    } catch (_) {
      _albumIds
        ..clear()
        ..addAll(vorher);
      rethrow;
    }
  }

  /// Schaltet den Vorrat der Miniaturen ein oder aus (siehe [miniaturen]).
  Future<void> setzeMiniaturen(bool an) async {
    final vorher = miniaturen;
    miniaturen = an;
    try {
      await _schreibe();
    } catch (_) {
      miniaturen = vorher;
      rethrow;
    }
  }

  Future<void> _schreibe() async {
    await _datei.parent.create(recursive: true);
    final teil = File('${_datei.path}.neu');
    final ids = _albumIds.toList()..sort();
    await teil.writeAsString(
      jsonEncode({'fassung': 1, 'alben': ids, 'miniaturen': miniaturen}),
    );
    await teil.rename(_datei.path);
  }

  /// Alle Dateien, die zu den angehefteten Alben gehören. Dieser Satz wird
  /// der Cache-Bereinigung übergeben, damit sie auch unter einer knappen
  /// Grenze nicht gelöscht werden.
  Future<Set<String>> geschuetztePfade(AppDatabase db) async {
    final aus = <String>{};
    for (final id in _albumIds) {
      aus.addAll(await _pfadeDesAlbums(db, id));
    }
    return aus;
  }

  /// Holt ein Album vollständig. Gibt die Zahl seiner Aufnahmen zurück.
  /// Bereits vorhandene Dateien werden von [StoragePaths.bereit] nur als
  /// zuletzt benutzt markiert und nicht noch einmal übertragen.
  ///
  /// **Eine Datei, die der Server nicht hergibt, hält das Album nicht auf
  /// (#264).** Seit #256 gehört die volle Auflösung dazu, und die kann der
  /// Server ablehnen (422, nicht wandelbar). Bis 3.50.1 endete der Lauf
  /// beim ersten solchen Fehler, und alle folgenden Alben blieben stehen.
  /// Abgebrochen wird nur ohne Verbindung oder nach der Abmeldung – dann
  /// scheiterte ohnehin jede weitere Datei. Was fehlt, versucht der
  /// nächste Pflegegang erneut.
  ///
  /// [weiter] fragt zwischen den Dateien, ob es weitergehen darf (#595) –
  /// etwa, ob das Telefon noch im WLAN ist. Bis 3.84 wurde nur zu Beginn
  /// gefragt, und nach dem Wechsel ins Mobilfunknetz liefen alle
  /// Originale und Videos darüber. Gefragt wird höchstens alle paar
  /// Sekunden; was fehlt, holt der nächste Pflegegang.
  Future<int> holeAlbum(
    AppDatabase db,
    StoragePaths paths,
    String albumId, {
    int gleichzeitig = 3,
    Future<bool> Function()? weiter,
  }) async {
    final aufnahmen = await _aufnahmenDesAlbums(db, albumId);
    // Eine Liste, kein Set: `elementAt` ginge bei jedem Schritt von vorn
    // durch die Menge – bei grossen Alben quadratisch (#220).
    final pfade = <String>{
      for (final a in aufnahmen) ..._medienpfade(a),
    }.toList();
    var index = 0;
    var halt = false;
    DateTime? gefragt;
    Future<bool>? frage;

    Future<bool> darfWeiter() async {
      if (weiter == null) return true;
      if (halt) return false;
      final jetzt = DateTime.now();
      if (gefragt == null ||
          jetzt.difference(gefragt!) > const Duration(seconds: 3)) {
        gefragt = jetzt;
        frage = weiter();
      }
      if (!await frage!) halt = true;
      return !halt;
    }

    Future<void> arbeiter() async {
      while (index < pfade.length) {
        if (!await darfWeiter() || index >= pfade.length) return;
        final relativ = pfade[index++];
        try {
          await paths.bereit(relativ);
        } on Serverfehler catch (e) {
          if (e.abgemeldet) rethrow;
        }
      }
    }

    await Future.wait([
      for (var i = 0; i < gleichzeitig.clamp(1, 8); i++) arbeiter(),
    ]);
    return aufnahmen.length;
  }

  /// Wie viel von [albumId] noch fehlt, ungefähr (#595): die Grösse der
  /// Originale, die noch nicht hier liegen. Für die Frage vor dem Laden
  /// über Mobilfunk.
  Future<int> fehlt(AppDatabase db, StoragePaths paths, String albumId) async {
    var summe = 0;
    for (final a in await _aufnahmenDesAlbums(db, albumId)) {
      if (!await paths.absolute(a.relativePath).exists()) {
        summe += a.fileSizeBytes;
      }
    }
    return summe;
  }

  /// Wie viel Platz [albumId] auf diesem Telefon belegt – was schon da
  /// ist, nicht was noch fehlt (#220).
  Future<int> belegt(AppDatabase db, StoragePaths paths, String albumId) async {
    var summe = 0;
    for (final relativ in await _pfadeDesAlbums(db, albumId)) {
      final f = paths.absolute(relativ);
      if (await f.exists()) summe += await f.length();
    }
    return summe;
  }

  /// Holt alle angehefteten Alben nach. Neue Aufnahmen in einem Album werden
  /// dadurch beim nächsten Pflegegang ebenfalls offline verfügbar.
  Future<void> aktualisiere(
    AppDatabase db,
    StoragePaths paths, {
    Future<bool> Function()? weiter,
  }) async {
    for (final id in _albumIds) {
      if (weiter != null && !await weiter()) return;
      await holeAlbum(db, paths, id, weiter: weiter);
    }
  }

  Future<List<AssetData>> _aufnahmenDesAlbums(
    AppDatabase db,
    String albumId,
  ) async {
    final sichtbar = await db.assetsInAlbumOnce(albumId);
    final aus = <String, AssetData>{for (final a in sichtbar) a.id: a};
    for (final a in sichtbar) {
      final partner = a.linkedAssetId;
      if (partner != null) {
        final p = await db.assetById(partner);
        if (p != null && !p.isLocked && !p.isTrashed) aus[p.id] = p;
      }
      final stapel = a.stackId;
      if (stapel != null) {
        for (final s in await db.assetsInStack(stapel)) {
          if (!s.isLocked && !s.isTrashed) aus[s.id] = s;
        }
      }
    }
    return aus.values.toList();
  }

  Future<Set<String>> _pfadeDesAlbums(AppDatabase db, String albumId) async => {
    for (final a in await _aufnahmenDesAlbums(db, albumId)) ..._medienpfade(a),
  };

  static Iterable<String> _medienpfade(AssetData a) sync* {
    yield p.normalize(a.relativePath);
    for (final relativ in [
      a.thumbnailRelativePath,
      a.previewRelativePath,
      a.developedRelativePath,
      a.restoredRelativePath,
      a.trimmedRelativePath,
    ]) {
      if (relativ != null && relativ.isNotEmpty) yield p.normalize(relativ);
    }
    // Die volle Auflösung, die der Betrachter zeigt (#256): Ohne sie
    // bliebe ein HEIC oder RAW ohne Netz bei der Vorschau.
    if (zeigtVorschau(a) && !istDirektAnzeigbar(vollbildQuelle(a))) {
      yield Dateibeschaffung.vollbildPfad(a);
    }
  }
}
