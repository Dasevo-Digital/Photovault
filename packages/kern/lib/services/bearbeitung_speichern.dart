import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:meta/meta.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../db/database.dart';
import '../protokoll.dart';
import 'bildnachlauf.dart' show naechsterZusatz;
import 'gain_map.dart';
import 'import_service.dart';
import 'pruefsumme.dart';
import 'storage_paths.dart';
import 'videoformate.dart';

/// Was [speichereBearbeitung] getan hat.
typedef Bearbeitungsergebnis = ({
  /// Die Aufnahme, die jetzt das bisherige Original trägt – `null`, wenn es
  /// als Dublette einer anderen Aufnahme ohnehin in der Bibliothek liegt.
  String? original,

  /// Die neuen Miniatur-Angaben der bearbeiteten Aufnahme.
  ThumbnailResult vorschau,
});

/// Speichert, was der Editor (Zuschneiden, Drehen, Retusche …) aus einer
/// Aufnahme gemacht hat, **ohne das Original zu verlieren** (#248).
///
/// **Bis 3.49.6** ersetzte die bearbeitete Fassung das Original: ein JPEG
/// am Ort, alles andere (HEIC, RAW, PSD …) als neue `.jpg`, und das alte
/// Original wurde endgültig gelöscht. Weil der Editor bei diesen Formaten
/// und bei Dateien über 32 MB nur die Vorschau mit höchstens 3000 Pixeln
/// gelesen hatte, wurde aus einem 48-MP-DNG nach einmal Drehen ein JPEG
/// mit 3 MP – ohne Weg zurück.
///
/// **Jetzt** trägt die Aufnahme danach die bearbeitete Fassung, mit allem,
/// was an ihr hängt (Alben, Schlagwörter, Personen, Sterne). Das bisherige
/// Original wird eine eigene Aufnahme und liegt als Variante im selben
/// Stapel – wie ein RAW neben seinem JPEG. Liegt die Aufnahme schon in
/// einem Stapel, kommt es dorthin dazu. Von der Gesichtssuche ist es
/// ausgenommen, sonst stünden dieselben Gesichter zweimal da.
///
/// **Reihenfolge.** Die neue Datei entsteht im Arbeitsordner, das alte
/// Original wird nur dorthin verschoben, und erst der Eintrag in der
/// Datenbank macht den Tausch gültig. Scheitert irgendein Schritt bis zum
/// Import des alten Originals, wird alles zurückgedreht: Datei und Eintrag
/// stehen wieder wie vorher. In einer mit dem Server verbundenen Kopie
/// lehnt die Datenbank den Eintrag ab (`pv_nur_ueber_server`, #250) – auch
/// dann ist nichts verloren.
///
/// **Auch nach einem harten Ende (#766).** Bevor sich eine Datei bewegt,
/// steht im Arbeitsordner ein Journal: Aufnahme, alter und neuer Pfad,
/// Prüfsummen. Bis 3.91 gab es das nicht, und endete der Prozess mitten im
/// Tausch (Stromausfall, Speichermangel, SIGKILL) – beim Video kopiert der
/// Import des alten Originals den ganzen Clip und braucht Sekunden bis
/// Minuten –, fehlte die Datei der Aufnahme, oder das Original lag nur noch
/// unsichtbar im Arbeitsordner. Beim nächsten Öffnen der Bibliothek bringt
/// [schliesseBearbeitungenAb] es zu Ende: vorwärts, wenn der Eintrag in der
/// Datenbank schon galt, sonst zurück. Der Arbeitsordner geht erst, wenn
/// alles eingeordnet ist.
///
/// **Auch am Server (#271).** Ein in der Fotos-App des Telefons
/// bearbeitetes Foto kommt als eigene Datei; der Server legt es mit dieser
/// Funktion über sein Original, wie eine Bearbeitung am Rechner. Deshalb
/// bekommt die Miniatur einen neuen Namen: Verbundene Geräte halten
/// Dateien unter ihrem Namen vor und sähen eine neue unter dem alten nie.
///
/// **Auch für Videos (#750).** Ein Zeitlupenvideo vom iPhone ist im
/// Original ein Clip mit 120 oder 240 Bildern je Sekunde; welcher Abschnitt
/// langsam läuft, legt die Fotos-App als Bearbeitung ab. Das Telefon
/// schickt die Fassung, wie Fotos sie abspielt, als [video]; sie wird
/// genauso die Hauptdatei, und der Clip liegt als Variante dahinter. Die
/// Datei wird kopiert, nicht in den Speicher gelesen – oder mit
/// [verschieben] verschoben, wo das geht: Dann ist [video] danach fort,
/// auch wenn es scheitert. Genau eins von [jpeg] und [video] ist anzugeben,
/// und [video] nur für ein Video. [pruefsumme] ist die von [jpeg] bzw.
/// [video], wenn der Aufrufer sie schon kennt (#766): Ein Video ganz zu
/// lesen kostet bei grossen Dateien Sekunden.
Future<Bearbeitungsergebnis> speichereBearbeitung({
  required AppDatabase db,
  required StoragePaths paths,
  required AssetData asset,
  Uint8List? jpeg,
  File? video,
  ImportService? importe,
  String? pruefsumme,
  bool verschieben = false,
}) async {
  if ((jpeg == null) == (video == null)) {
    throw ArgumentError('Genau eins von jpeg und video');
  }
  final endung = video == null ? '.jpg' : p.extension(video.path).toLowerCase();
  if (video != null &&
      (asset.type != 'VIDEO' || !videoEndungen.contains(endung))) {
    throw ArgumentError('pv_bearbeitung_kein_video');
  }
  if (paths.istReferenziert(asset.relativePath)) {
    throw StateError('pv_referenzen_uebernehmen');
  }
  final import = importe ?? ImportService(db, paths);
  final summe =
      pruefsumme ??
      (video == null
          ? await pruefsummeDerBytes(jpeg!)
          : await pruefsummeDerDatei(video.path));
  final groesse = video == null ? jpeg!.length : await video.length();
  final altRelativ = asset.relativePath;
  final neuRelativ = _neuerPfad(paths, asset, endung);
  final altDatei = paths.absolute(altRelativ);
  final neuDatei = paths.absolute(neuRelativ);
  final arbeit = Directory(
    p.join(paths.root.path, bearbeitungsordner, const Uuid().v4()),
  );
  // Im Arbeitsordner, nicht als `.pv-neu` neben dem Ziel (#766): Dort blieb
  // nach einem Abbruch ein Rest liegen, den niemand mehr fand, und zwei
  // Fassungen derselben Aufnahme schrieben in dieselbe Datei (#769).
  final teil = File(p.join(arbeit.path, 'neu$endung'));
  // Unter dem Namen, den die Aufnahme trägt, und mit der Endung der Datei,
  // wie sie in der Bibliothek liegt: Der Import nimmt beides aus dem Pfad.
  final stamm = p.basenameWithoutExtension(
    asset.originalFileName.replaceAll(RegExp(r'[/\\]'), '_'),
  );
  final geparkt = File(
    p.join(
      arbeit.path,
      'original',
      '${stamm.isEmpty ? asset.id : stamm}${p.extension(altRelativ)}',
    ),
  );
  final journal = _Journal(
    aufnahme: asset.id,
    video: video != null,
    geparkt: p.relative(geparkt.path, from: arbeit.path),
    alt: (
      pfad: altRelativ,
      pruefsumme: asset.checksum,
      groesse: asset.fileSizeBytes,
    ),
    neu: (pfad: neuRelativ, pruefsumme: summe, groesse: groesse),
    abgeleitet: (
      vorschau: asset.previewRelativePath,
      entwickelt: asset.developedRelativePath,
      zuschnitt: asset.trimmedRelativePath,
    ),
  );

  // Erster Teil: bis das alte Original als eigene Aufnahme in der
  // Bibliothek liegt. Scheitert hier etwas, steht danach alles wie vorher.
  var eingetragen = false;
  final ImportResult r;
  try {
    await geparkt.parent.create(recursive: true);
    await journal.schreibe(arbeit);
    _unterbrich('journal');
    if (video == null) {
      await teil.writeAsBytes(jpeg!, flush: true);
    } else {
      await _legeAb(video, teil, verschieben: verschieben);
      // Jetzt, wie beim JPEG: Das Kopieren behält unter macOS die Zeit der
      // Quelle (beim Upload die Aufnahmezeit), und der Server hielte seine
      // leichte Fassung des Clips für neuer als die Zeitlupe.
      await teil.setLastModified(DateTime.now());
    }
    await neuDatei.parent.create(recursive: true);
    await altDatei.rename(geparkt.path);
    _unterbrich('geparkt');
    await teil.rename(neuDatei.path);
    _unterbrich('getauscht');
    // Setzt auch Vorschau und entwickeltes Bild zurück: Beide zeigten das
    // alte Bild. Die Einstellungen der Entwicklung bleiben; nur ihr
    // Ergebnis wird neu gerechnet.
    await db.setEditedAssetFile(
      asset.id,
      relativePath: neuRelativ,
      checksum: summe,
      fileSizeBytes: groesse,
      hatGainMap: video == null && await jpegHatGainMap(jpeg!),
    );
    eingetragen = true;
    _unterbrich('eingetragen');
    // Kopiert, nicht verschoben: Bis der Arbeitsordner geht, liegt das
    // alte Original auch dort – für das Journal.
    r = await import.importFile(geparkt.path);
    if (r.outcome == ImportOutcome.failed) {
      throw StateError('pv_bearbeitung_original: ${r.error}');
    }
    _unterbrich('importiert');
  } on BearbeitungUnterbrochen {
    rethrow;
  } catch (_) {
    await _dreheZurueck(db, paths, journal, arbeit, eingetragen: eingetragen);
    if (await arbeit.exists()) await arbeit.delete(recursive: true);
    rethrow;
  }

  // Zweiter Teil: Der Tausch ist gültig, das alte Original gesichert. Was
  // jetzt noch scheitert, ordnet nur ein oder rechnet Miniaturen; die
  // Gegenstelle gibt es ab hier nicht mehr. Scheitert es, holt
  // [schliesseBearbeitungenAb] es beim nächsten Öffnen nach.
  // Eine Dublette: Dieselben Bytes liegen schon als andere Aufnahme da.
  final original = r.outcome == ImportOutcome.imported ? r.assetId : null;
  final vorschau = await _ordneEin(
    db: db,
    paths: paths,
    import: import,
    journal: journal,
    original: original,
    jpeg: jpeg,
  );
  _unterbrich('eingeordnet');
  await arbeit.delete(recursive: true);
  return (original: original, vorschau: vorschau);
}

/// Wo die neue Datei von [asset] liegt: wie beim Import
/// `originals/<jahr>/<monat>/<id><endung>`, aber nie unter dem Pfad der
/// alten (#771) – dann `<id>-2`, `<id>-3` … wie bei den Miniaturen.
/// Verbundene Kopien (die Rechner-App am Server, Offline-Alben am Telefon)
/// holen eine Datei nur, wenn sie unter ihrem Namen fehlt. Bis 3.91 lag
/// die Zeitlupe unter dem Namen ihres Clips (beide `.mov`), ein bearbeitetes
/// JPEG unter dem des alten, und eine Kopie, die die alte Datei schon
/// hatte, zeigte, teilte und sicherte sie weiter.
String _neuerPfad(StoragePaths paths, AssetData asset, String endung) {
  final alt = asset.relativePath;
  bool frei(String pfad) => pfad != alt && !paths.absolute(pfad).existsSync();
  final ueblich = paths.originalRelativePath(
    asset.fileCreatedAt,
    asset.id,
    endung,
  );
  final m = RegExp(
    '^${RegExp.escape(asset.id)}-(\\d+)\$',
  ).firstMatch(p.posix.basenameWithoutExtension(alt));
  if (m == null && frei(ueblich)) return ueblich;
  for (var n = m == null ? 2 : int.parse(m.group(1)!) + 1; ; n++) {
    final pfad = paths.originalRelativePath(
      asset.fileCreatedAt,
      '${asset.id}-$n',
      endung,
    );
    if (frei(pfad)) return pfad;
  }
}

/// Der Arbeitsordner von [speichereBearbeitung] unter der Wurzel der
/// Bibliothek (#766): je Bearbeitung ein Unterordner mit Journal, neuer
/// Datei und geparktem Original.
const bearbeitungsordner = '.bearbeitung';

/// Bringt zu Ende, was [speichereBearbeitung] beim letzten Mal nicht
/// abschloss (#766) – beim Öffnen der Bibliothek, bevor sonst etwas sie
/// anfasst. Galt der Tausch schon (die Datenbank nennt die neue Datei),
/// geht es vorwärts: Das geparkte Original kommt als Variante dazu. Sonst
/// zurück: Es kommt an seinen Platz. Ein Ordner ohne Journal stammt von
/// einer Fassung bis 3.91; was darin liegt und nicht in der Bibliothek
/// steht, war das Original einer Aufnahme und wird als eigene aufgenommen,
/// statt unsichtbar zu bleiben.
///
/// Räumt einmal je Bibliothek auch `.pv-neu`-Reste neben den Originalen
/// weg: Dort entstand bis 3.91 die neue Datei, und ein Abbruch liess sie
/// liegen. Gibt zurück, wie viele Bearbeitungen abgeschlossen wurden.
/// Was sich nicht abschliessen lässt, bleibt für das nächste Mal.
Future<int> schliesseBearbeitungenAb({
  required AppDatabase db,
  required StoragePaths paths,
  ImportService? importe,
}) async {
  final wurzel = Directory(p.join(paths.root.path, bearbeitungsordner));
  final import = importe ?? ImportService(db, paths);
  final ordner = await wurzel.exists()
      ? await wurzel
            .list(followLinks: false)
            .where((e) => e is Directory)
            .cast<Directory>()
            .toList()
      : const <Directory>[];
  var n = 0;
  for (final arbeit in ordner) {
    try {
      await _schliesseAb(db, paths, import, arbeit);
      n++;
    } on Object catch (e) {
      protokoll(
        'Unterbrochene Bearbeitung ${p.basename(arbeit.path)} nicht '
        'abgeschlossen: $e',
      );
    }
  }
  await _raeumePvNeuAuf(paths, wurzel);
  return n;
}

/// Für Prüfstände (#766): Nach diesem Schritt endet [speichereBearbeitung]
/// mit [BearbeitungUnterbrochen], als endete der Prozess dort hart – ohne
/// Zurückdrehen und ohne Aufräumen. Schritte: `journal`, `geparkt`,
/// `getauscht`, `eingetragen`, `importiert`, `eingeordnet`.
@visibleForTesting
String? bearbeitungUnterbrechenNach;

/// Siehe [bearbeitungUnterbrechenNach].
@visibleForTesting
class BearbeitungUnterbrochen implements Exception {
  const BearbeitungUnterbrochen(this.schritt);

  final String schritt;

  @override
  String toString() => 'BearbeitungUnterbrochen($schritt)';
}

void _unterbrich(String schritt) {
  if (bearbeitungUnterbrechenNach == schritt) {
    throw BearbeitungUnterbrochen(schritt);
  }
}

/// [quelle] als [ziel] – verschoben, wenn [verschieben] und beide auf
/// demselben Dateisystem liegen, sonst kopiert.
Future<void> _legeAb(
  File quelle,
  File ziel, {
  required bool verschieben,
}) async {
  if (verschieben) {
    try {
      await quelle.rename(ziel.path);
      return;
    } on FileSystemException {
      // Etwa ein Eingang auf einer anderen Platte: dann eben kopieren.
    }
  }
  await quelle.copy(ziel.path);
}

typedef _Datei = ({String pfad, String pruefsumme, int groesse});

/// Was [speichereBearbeitung] vorhat, bevor sich eine Datei bewegt (#766).
class _Journal {
  const _Journal({
    required this.aufnahme,
    required this.video,
    required this.geparkt,
    required this.alt,
    required this.neu,
    required this.abgeleitet,
  });

  static const name = 'journal.json';

  final String aufnahme;

  /// Ob die neue Datei ein Video ist (sonst ein JPEG).
  final bool video;

  /// Wo das alte Original im Arbeitsordner liegt, relativ zu ihm.
  final String geparkt;

  final _Datei alt;
  final _Datei neu;

  /// Was aus der alten Datei abgeleitet war und mit dem Tausch verfällt.
  final ({String? vorschau, String? entwickelt, String? zuschnitt}) abgeleitet;

  /// Atomar: erst unter anderem Namen, dann umbenannt. Ein halbes Journal
  /// gäbe es sonst nach einem Abbruch beim Schreiben.
  Future<void> schreibe(Directory arbeit) async {
    final zwischen = File(p.join(arbeit.path, '$name.teil'));
    await zwischen.writeAsString(
      jsonEncode({
        'fassung': 1,
        'aufnahme': aufnahme,
        'video': video,
        'geparkt': geparkt,
        'alt': _alsJson(alt),
        'neu': _alsJson(neu),
        'vorschau': abgeleitet.vorschau,
        'entwickelt': abgeleitet.entwickelt,
        'zuschnitt': abgeleitet.zuschnitt,
      }),
      flush: true,
    );
    await zwischen.rename(p.join(arbeit.path, name));
  }

  static Map<String, Object?> _alsJson(_Datei d) => {
    'pfad': d.pfad,
    'pruefsumme': d.pruefsumme,
    'groesse': d.groesse,
  };

  static _Datei _datei(Object? j) {
    final m = j! as Map;
    return (
      pfad: m['pfad']! as String,
      pruefsumme: m['pruefsumme']! as String,
      groesse: m['groesse']! as int,
    );
  }

  /// Das Journal in [arbeit]; `null`, wenn es keins gibt.
  static Future<_Journal?> lies(Directory arbeit) async {
    final f = File(p.join(arbeit.path, name));
    if (!await f.exists()) return null;
    final j = jsonDecode(await f.readAsString()) as Map;
    return _Journal(
      aufnahme: j['aufnahme']! as String,
      video: j['video'] == true,
      geparkt: j['geparkt']! as String,
      alt: _datei(j['alt']),
      neu: _datei(j['neu']),
      abgeleitet: (
        vorschau: j['vorschau'] as String?,
        entwickelt: j['entwickelt'] as String?,
        zuschnitt: j['zuschnitt'] as String?,
      ),
    );
  }
}

/// Stellt den Stand vor dem Tausch her: mit [eingetragen] auch in der
/// Datenbank, und das geparkte Original kommt zurück an seinen Platz. Liegt
/// es nicht mehr im Arbeitsordner, war es noch nicht fort; dann bleibt die
/// Datei der Aufnahme, wo sie ist.
Future<void> _dreheZurueck(
  AppDatabase db,
  StoragePaths paths,
  _Journal j,
  Directory arbeit, {
  required bool eingetragen,
}) async {
  if (eingetragen) {
    await (db.update(db.assets)..where((t) => t.id.equals(j.aufnahme))).write(
      AssetsCompanion(
        relativePath: Value(j.alt.pfad),
        checksum: Value(j.alt.pruefsumme),
        fileSizeBytes: Value(j.alt.groesse),
        previewRelativePath: Value(j.abgeleitet.vorschau),
        developedRelativePath: Value(j.abgeleitet.entwickelt),
        trimmedRelativePath: Value(j.abgeleitet.zuschnitt),
        // Bis das Original wieder liegt, unbekannt; siehe unten.
        hatGainMap: const Value(null),
      ),
    );
  }
  final geparkt = File(p.join(arbeit.path, j.geparkt));
  final alt = paths.absolute(j.alt.pfad);
  if (await geparkt.exists()) {
    // Ist das Original beiseite, kann am neuen Pfad nur die neue Datei
    // liegen – auch wenn er derselbe ist wie der alte.
    final neu = paths.absolute(j.neu.pfad);
    if (await neu.exists()) await neu.delete();
    await alt.parent.create(recursive: true);
    await geparkt.rename(alt.path);
  }
  // Die Gain Map des zurückgekehrten Originals (#669), wie beim Import.
  if (eingetragen && await alt.exists()) {
    await db.setzeGainMap([j.aufnahme], await hatGainMap(alt));
  }
}

/// Schliesst die Bearbeitung in [arbeit] ab (siehe
/// [schliesseBearbeitungenAb]) und räumt den Ordner weg.
Future<void> _schliesseAb(
  AppDatabase db,
  StoragePaths paths,
  ImportService import,
  Directory arbeit,
) async {
  final j = await _Journal.lies(arbeit);
  if (j == null) {
    await _rette(db, import, arbeit);
  } else {
    final zeile = await db.assetById(j.aufnahme);
    final geparkt = File(p.join(arbeit.path, j.geparkt));
    if (zeile != null &&
        zeile.checksum == j.neu.pruefsumme &&
        zeile.relativePath == j.neu.pfad) {
      // Der Tausch galt schon: vorwärts, wie [speichereBearbeitung] es
      // getan hätte.
      var original = await _andereMitPruefsumme(
        db,
        j.alt.pruefsumme,
        j.aufnahme,
      );
      if (original == null && await geparkt.exists()) {
        final r = await import.importFile(geparkt.path);
        if (r.outcome == ImportOutcome.failed) {
          await _dreheZurueck(db, paths, j, arbeit, eingetragen: true);
          protokoll(
            'Unterbrochene Bearbeitung von ${j.aufnahme} zurückgedreht: '
            '${r.error}',
          );
          await arbeit.delete(recursive: true);
          return;
        }
        original = r.outcome == ImportOutcome.imported ? r.assetId : null;
      }
      await _ordneEin(
        db: db,
        paths: paths,
        import: import,
        journal: j,
        original: original,
      );
      protokoll('Unterbrochene Bearbeitung von ${j.aufnahme} abgeschlossen');
    } else if (zeile != null) {
      await _dreheZurueck(db, paths, j, arbeit, eingetragen: false);
      protokoll('Unterbrochene Bearbeitung von ${j.aufnahme} zurückgedreht');
    } else {
      // Die Aufnahme gibt es nicht mehr; ein Original im Arbeitsordner
      // bleibt trotzdem nicht unsichtbar.
      await _rette(db, import, arbeit);
    }
  }
  await arbeit.delete(recursive: true);
}

/// Nimmt jede Datei in [arbeit], die nicht in der Bibliothek steht, als
/// eigene Aufnahme auf – ausser Journal und neuer Datei, die ohne ihr
/// Journal zu nichts gehört. Scheitert ein Import, wirft es: Der Ordner
/// bleibt dann für das nächste Mal.
Future<void> _rette(
  AppDatabase db,
  ImportService import,
  Directory arbeit,
) async {
  final hatJournal = await File(p.join(arbeit.path, _Journal.name)).exists();
  await for (final e in arbeit.list(recursive: true, followLinks: false)) {
    if (e is! File) continue;
    final name = p.basename(e.path);
    if (name.startsWith(_Journal.name)) continue;
    if (hatJournal && p.dirname(e.path) == arbeit.path) continue;
    final summe = await pruefsummeDerDatei(e.path);
    if (await _andereMitPruefsumme(db, summe, null) != null) continue;
    final r = await import.importFile(e.path);
    if (r.outcome == ImportOutcome.failed) {
      throw StateError('pv_bearbeitung_original: ${r.error}');
    }
    protokoll('Original aus einer unterbrochenen Bearbeitung gerettet: $name');
  }
}

Future<String?> _andereMitPruefsumme(
  AppDatabase db,
  String summe,
  String? ausser,
) async =>
    (await (db.select(db.assets)
              ..where(
                (t) => ausser == null
                    ? t.checksum.equals(summe)
                    : t.checksum.equals(summe) & t.id.equals(ausser).not(),
              )
              ..limit(1))
            .getSingleOrNull())
        ?.id;

/// Ordnet nach dem Tausch ein (siehe [speichereBearbeitung], zweiter Teil):
/// das alte Original [original] als Variante neben die Aufnahme, die
/// abgeleiteten Dateien der alten fort, Miniatur und Masse der neuen.
/// Liest die Aufnahme frisch, damit ein zweiter Lauf nach einem Abbruch
/// (#766) nicht noch einmal stapelt.
Future<ThumbnailResult> _ordneEin({
  required AppDatabase db,
  required StoragePaths paths,
  required ImportService import,
  required _Journal journal,
  required String? original,
  Uint8List? jpeg,
}) async {
  final asset = (await db.assetById(journal.aufnahme))!;
  final neuDatei = paths.absolute(asset.relativePath);
  if (original != null) {
    await db.fuehreAus(DateinameSetzen(original, asset.originalFileName));
    await db.fuehreAus(GesichtssucheAusnehmen(original, true));
    final stapel = asset.stackId;
    final schon = (await db.assetById(original))?.stackId;
    if (stapel == null) {
      await db.fuehreAus(
        VariantenBilden(const Uuid().v4(), [asset.id, original], asset.id),
      );
    } else if (schon != stapel) {
      final mitglieder = await db.assetsInStack(stapel);
      final titel = mitglieder
          .firstWhere((m) => m.isStackCover, orElse: () => asset)
          .id;
      final ids = [for (final m in mitglieder) m.id, original];
      await db.fuehreAus(
        // Aus einem Formatstapel wird ein gewöhnlicher (#363): Das Original
        // vor der Bearbeitung ist kein weiteres Format derselben Aufnahme,
        // und Ausschalten der Formatstapel stellte es sonst neben seine
        // Bearbeitung in die Zeitleiste. Dasselbe für einen Stapel mit
        // Messenger-Kopien (#513).
        istSchalterstapel(stapel)
            ? VariantenBilden(const Uuid().v4(), ids, titel)
            : istVariantenstapel(stapel)
            ? VariantenBilden(
                stapel.substring(variantenstapelPraefix.length),
                ids,
                titel,
              )
            : SerieBilden(stapel, ids, titel),
      );
    }
  }
  // Der Beipackzettel gehört zur Aufnahme, nicht zur Datei (#771): Mit
  // dem neuen Namen fände ihn sonst niemand mehr.
  final zettelAlt = paths.xmpSidecarPath(journal.alt.pfad);
  final zettelNeu = paths.xmpSidecarPath(journal.neu.pfad);
  if (zettelAlt != zettelNeu) {
    final alt = paths.absolute(zettelAlt), neu = paths.absolute(zettelNeu);
    try {
      if (await alt.exists() && !await neu.exists()) await alt.rename(neu.path);
    } on FileSystemException catch (e) {
      protokoll('Beipackzettel nicht mitgenommen: $e');
    }
  }
  final a = journal.abgeleitet;
  for (final abgeleitet in [a.vorschau, a.entwickelt, a.zuschnitt]) {
    if (abgeleitet != null &&
        abgeleitet != asset.previewRelativePath &&
        !await db.varianteVerwendetDatei(abgeleitet)) {
      await paths.deletePermanently(abgeleitet);
    }
  }
  final zusatz = naechsterZusatz(asset.id, asset.thumbnailRelativePath);
  final vorschau = !journal.video
      ? await import.generateThumbnailAndPreview(
          neuDatei,
          asset.id,
          '.jpg',
          alreadyReadBytes: jpeg,
          zusatz: zusatz,
        )
      // Das Standbild der neuen Fassung, und ihre Länge: Eine Zeitlupe
      // dauert länger als der Clip dahinter.
      : await import.generateVideoThumbnail(neuDatei, asset.id, zusatz: zusatz);
  await db.updateThumbnailInfo(
    asset.id,
    thumbnailRelativePath: vorschau.thumbnailRelativePath,
    // Ein grosses JPEG bekommt wie beim Import eine Vorschau; ohne sie
    // lud der Betrachter auf dem Handy das ganze Bild.
    previewRelativePath: vorschau.previewRelativePath,
    widthPx: vorschau.width,
    heightPx: vorschau.height,
    durationSeconds: vorschau.durationSeconds,
  );
  // Nur, wenn eine neue da ist: Ohne Standbild (keine native Anbindung)
  // bleibt beim Video die alte Miniatur – sie zeigt dieselbe Szene.
  final alteMiniatur = asset.thumbnailRelativePath;
  if (alteMiniatur != null &&
      vorschau.thumbnailRelativePath != null &&
      alteMiniatur != vorschau.thumbnailRelativePath) {
    await paths.deletePermanently(alteMiniatur);
  }
  return vorschau;
}

/// Die `.pv-neu`-Reste neben den Originalen (siehe
/// [schliesseBearbeitungenAb]), einmal je Bibliothek: Seit #766 entsteht
/// dort keine mehr. Vermerkt in [wurzel].
Future<void> _raeumePvNeuAuf(StoragePaths paths, Directory wurzel) async {
  final vermerk = File(p.join(wurzel.path, pvNeuGeraeumt));
  if (await vermerk.exists()) return;
  final originale = paths.originalsDir;
  if (await originale.exists()) {
    await for (final e in originale.list(recursive: true, followLinks: false)) {
      if (e is File && e.path.endsWith('.pv-neu')) {
        try {
          await e.delete();
          protokoll('Rest einer Bearbeitung entfernt: ${p.basename(e.path)}');
        } on FileSystemException {
          // Inzwischen fort.
        }
      }
    }
  }
  await wurzel.create(recursive: true);
  await vermerk.writeAsString('1');
}

/// Der Vermerk in [bearbeitungsordner], dass die `.pv-neu`-Reste fort sind.
const pvNeuGeraeumt = '.pv-neu-geraeumt';
