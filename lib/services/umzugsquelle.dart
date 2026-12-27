import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:kern/services/beilagenangaben.dart';
import 'package:kern/services/import_plan.dart';
import 'package:kern/services/import_service.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'begrenzter_ausgabestrom.dart';
import 'lightroom_katalog.dart';
import 'xmp_reader.dart';
import 'package:kern/services/pruefsumme.dart';

export 'lightroom_katalog.dart' show LightroomKatalog, LightroomWurzel;

class UmzugAbgebrochen implements Exception {
  const UmzugAbgebrochen();
}

/// Beendet auch laufende Archiv-Decodierung; der Aufrufer wartet auf das
/// Ende des Workers, bevor dessen temporäre Dateien entfernt werden.
class Umzugsabbruch {
  bool _abgebrochen = false;
  final Set<void Function()> _zuhoerer = {};
  void abbrechen() {
    _abgebrochen = true;
    for (final f in _zuhoerer.toList()) {
      f();
    }
  }
}

class _Umzugsauftrag {
  const _Umzugsauftrag(
    this.root,
    this.archive,
    this.budget,
    this.dateigrenze,
    this.ordnergrenze,
    this.port,
  );
  final String root;
  final List<String>? archive;
  final int budget, dateigrenze, ordnergrenze;
  final SendPort port;
}

Future<void> _umzugsworker(_Umzugsauftrag a) async {
  try {
    if (a.archive case final pfade?) {
      await _entpacke(pfade, a.root, a.dateigrenze);
    }
    final quelle = await Umzugsquelle._lies(
      a.root,
      a.archive == null ? null : Directory(a.root),
      a.budget,
      a.dateigrenze,
      a.ordnergrenze,
      (n) => a.port.send(['fortschritt', n]),
    );
    Isolate.exit(a.port, ['fertig', quelle]);
  } on Object catch (e, st) {
    Isolate.exit(a.port, ['fehler', e, st.toString()]);
  }
}

class Umzugsquelle {
  Umzugsquelle._(
    this.dateien,
    this.beilagen,
    this.fehler,
    this._temp, {
    this.lightroom,
    this.markiert = const {},
    this.abgewaehlt = const {},
  });
  final List<String> dateien;
  final Map<String, Beilagenangaben> beilagen;
  final Set<String> fehler;
  final Map<String, List<String>> konflikte = {};
  final Directory? _temp;

  /// Was der Plan über einen Lightroom-Katalog sagt (#661); `null` bei
  /// jeder anderen Quelle.
  final LightroomUebersicht? lightroom;

  /// In Lightroom mit der Flagge markiert. Ob das Favoriten werden,
  /// entscheidet der Plan.
  final Set<String> markiert;

  /// Im Plan nicht vorgewählt: in Lightroom abgelehnt. Wer sie doch will,
  /// hakt sie an.
  final Set<String> abgewaehlt;

  /// Takeout wiederholt dieselbe Datei für jedes Album. Nur die erste
  /// Kopie wird importiert; ihre Albumzuordnungen bleiben vollständig.
  void verbindeDubletten(ImportPlan plan) {
    final gruppen = <String, List<String>>{};
    for (final e in plan.eintraege) {
      // Ohne Prüfsumme (#677) hat die Datei eine Grösse, die sonst keine
      // in der Auswahl hat – also auch keine Kopie.
      if (e.angaben?.pruefsumme case final summe?) {
        gruppen.putIfAbsent(summe, () => []).add(e.pfad);
      }
    }
    for (final pfade in gruppen.values.where((p) => p.length > 1)) {
      final scalar = <String, Object?>{};
      final alben = <String>{}, tags = <String>{};
      final ordner = <String, String>{};
      var konflikt = pfade.any(fehler.contains);
      var favorit = false;
      for (final pfad in pfade) {
        final j = beilagen[pfad]?.alsMap() ?? {};
        alben.addAll((j['alben'] as List?)?.cast<String>() ?? []);
        tags.addAll((j['schlagwoerter'] as List?)?.cast<String>() ?? []);
        favorit |= j['favorit'] == true;
        // Dasselbe Album in zwei Ordnern wäre ein Widerspruch (#661).
        for (final e in ((j['albumOrdner'] as Map?) ?? const {}).entries) {
          final album = e.key as String, o = e.value as String;
          if (ordner[album] case final alt? when alt != o) konflikt = true;
          ordner[album] = o;
        }
        for (final e in j.entries) {
          if ({
            'alben',
            'albumOrdner',
            'schlagwoerter',
            'favorit',
          }.contains(e.key)) {
            continue;
          }
          // Inhalt vergleichen, nicht die Ausprägung: Zwei gleiche
          // Datierungen sind zwei Abbildungen.
          if (scalar.containsKey(e.key) &&
              jsonEncode(scalar[e.key]) != jsonEncode(e.value)) {
            konflikt = true;
          }
          scalar[e.key] = e.value;
        }
      }
      Beilagenangaben? wert;
      try {
        wert = Beilagenangaben.aus({
          ...scalar,
          'alben': alben.toList(),
          'albumOrdner': ordner,
          'schlagwoerter': tags.toList(),
          'favorit': favorit,
        });
      } on FormatException {
        konflikt = true;
      }
      if (wert != null &&
          utf8.encode(jsonEncode(wert.alsMap())).length >
              Beilagenangaben.hoechstensBytes) {
        konflikt = true;
      }
      for (final pfad in pfade) {
        if (konflikt) {
          fehler.add(pfad);
          beilagen.remove(pfad);
        } else if (wert != null) {
          beilagen[pfad] = wert;
        }
      }
    }
  }

  Future<void> schliesse() async {
    if (_temp != null && await _temp.exists()) {
      await _temp.delete(recursive: true);
    }
  }

  static const _beilagenBudget = 128 * 1024 * 1024;

  static Future<Umzugsquelle> ordner(
    String pfad, {
    int hoechstensBeilagenBytes = _beilagenBudget,
    int hoechstensDateien = 200000,
    int hoechstensOrdner = 200000,
    Umzugsabbruch? abbruch,
    void Function(int)? fortschritt,
  }) async {
    if (hoechstensBeilagenBytes < 1 ||
        hoechstensBeilagenBytes > _beilagenBudget) {
      throw ArgumentError.value(
        hoechstensBeilagenBytes,
        'hoechstensBeilagenBytes',
      );
    }
    return _worker(
      pfad,
      null,
      hoechstensBeilagenBytes,
      hoechstensDateien,
      hoechstensOrdner,
      abbruch,
      fortschritt,
    );
  }

  static Future<Umzugsquelle> archive(
    List<String> pfade, {
    Umzugsabbruch? abbruch,
    void Function(int)? fortschritt,
    int hoechstensDateien = 200000,
  }) async {
    if (pfade.isEmpty) throw const FormatException('pv_umzug_quelle');
    final temp = await Directory.systemTemp.createTemp('pv_umzug_');
    try {
      if (!Platform.isWindows) {
        final rechte = await Process.run('chmod', ['700', temp.path]);
        if (rechte.exitCode != 0) {
          throw const FileSystemException('pv_umzug_rechte');
        }
      }
      final ziel = temp.path;
      return await _worker(
        ziel,
        pfade,
        _beilagenBudget,
        hoechstensDateien,
        200000,
        abbruch,
        fortschritt,
      );
    } on Object {
      await temp.delete(recursive: true);
      rethrow;
    }
  }

  /// Liest den Lightroom-Katalog [katalog] (#661) – aus einer Kopie in
  /// einem eigenen Arbeitsordner, die danach wieder verschwindet. Das
  /// Original wird nur kopiert, nie geöffnet.
  ///
  /// Läuft Lightroom noch (`.lock` neben dem Katalog) oder liegt ein
  /// Journal daneben, das SQLite erst zurückspielen müsste, kommt
  /// `FormatException('pv_lightroom_geoeffnet')`: Eine Kopie mitten aus
  /// einem Schreibvorgang wäre kein Katalog, sondern ein Zufall.
  ///
  /// Lässt sich nicht feststellen, ob Sperre, Journal oder WAL daneben
  /// liegen, oder nicht lesen, was daliegt, kommt
  /// `FormatException('pv_lightroom_zugriff')`. Unter macOS gibt die
  /// Dateiwahl nur den Katalog selbst frei; ohne das WAL fehlten
  /// festgeschriebene Änderungen, ohne die Sperre ginge ein offener Katalog
  /// durch.
  static Future<LightroomKatalog> leseLightroom(
    String katalog, {
    Umzugsabbruch? abbruch,
    void Function(int)? fortschritt,
  }) async {
    final nachbarn = {
      for (final endung in ['.lock', '-journal', '-wal'])
        endung: lightroomNebendatei('$katalog$endung'),
    };
    if (nachbarn.values.contains(Nebendatei.unklar)) {
      throw const FormatException('pv_lightroom_zugriff');
    }
    if (nachbarn['.lock'] == Nebendatei.vorhanden ||
        nachbarn['-journal'] == Nebendatei.vorhanden) {
      throw const FormatException('pv_lightroom_geoeffnet');
    }
    if (abbruch?._abgebrochen ?? false) throw const UmzugAbgebrochen();
    final temp = await Directory.systemTemp.createTemp('pv_lightroom_');
    try {
      if (!Platform.isWindows) {
        final rechte = await Process.run('chmod', ['700', temp.path]);
        if (rechte.exitCode != 0) {
          throw const FileSystemException('pv_umzug_rechte');
        }
      }
      final kopie = p.join(temp.path, 'katalog.lrcat');
      try {
        await File(katalog).copy(kopie);
        // Was Lightroom schon festgeschrieben, aber noch nicht in den
        // Katalog übertragen hat, steht im WAL daneben.
        if (nachbarn['-wal'] == Nebendatei.vorhanden) {
          await File('$katalog-wal').copy('$kopie-wal');
        }
      } on PathAccessException {
        throw const FormatException('pv_lightroom_zugriff');
      }
      return await _imIsolat(
        (melde) =>
            LightroomKatalog.lies(kopie, original: katalog, fortschritt: melde),
        abbruch,
        fortschritt,
      );
    } finally {
      await temp.delete(recursive: true);
    }
  }

  /// Ordnet die Fotos aus [katalog] ihren Dateien zu (#661). [wurzeln]
  /// sagt je Stammordner, wo er hier liegt; fehlt einer, fehlen seine
  /// Fotos im Plan und zählen als fehlend.
  static Future<Umzugsquelle> ausLightroom(
    LightroomKatalog katalog,
    Map<int, String> wurzeln, {
    Umzugsabbruch? abbruch,
    void Function(int)? fortschritt,
  }) => _imIsolat(
    (melde) => _ordneLightroomZu(katalog, wurzeln, melde),
    abbruch,
    fortschritt,
  );

  static Umzugsquelle _ordneLightroomZu(
    LightroomKatalog k,
    Map<int, String> wurzeln,
    void Function(int) melde,
  ) {
    final sammlung = {for (final s in k.sammlungen) s.id: s};
    final dateien = <String>[];
    final beilagen = <String, Beilagenangaben>{};
    final fehler = <String>{}, markiert = <String>{}, abgewaehlt = <String>{};
    final gefundenJe = <int, int>{};
    final gesehen = <String>{};
    var fehlen = 0, nichtUnterstuetzt = 0, begleiter = 0, n = 0;
    final treffer = <(LightroomFoto, String)>[];
    // Die Begleitbilder (RAW+JPEG als ein Foto) nach allen Hauptdateien:
    // Führt der Katalog dasselbe JPEG auch als eigenes Foto, gelten dessen
    // Angaben.
    for (final begleitend in [false, true]) {
      for (final f in k.fotos) {
        if (!begleitend && ++n % 1000 == 0) melde(n);
        final wurzel = wurzeln[f.wurzel];
        for (final teile in begleitend ? f.dateien.skip(1) : [f.teile]) {
          final pfad = wurzel == null ? null : p.joinAll([wurzel, ...teile]);
          if (pfad == null ||
              FileSystemEntity.typeSync(pfad) != FileSystemEntityType.file) {
            fehlen++;
            continue;
          }
          if (!gesehen.add(pfad)) continue;
          if (!unterstuetztesFormat(pfad)) {
            nichtUnterstuetzt++;
            continue;
          }
          dateien.add(pfad);
          treffer.add((f, pfad));
          if (begleitend) begleiter++;
        }
      }
    }
    final stapel = _lightroomStapel(k, treffer);
    // Je Foto einmal, auch wenn es mit seinem JPEG zwei Dateien hat.
    final gezaehlt = <int>{};
    for (final (f, pfad) in treffer) {
      final alben = <String>[], ordner = <String, String>{};
      final zaehlen = gezaehlt.add(f.id);
      for (final id in f.sammlungen) {
        final s = sammlung[id];
        if (s == null) continue;
        if (zaehlen) gefundenJe[id] = (gefundenJe[id] ?? 0) + 1;
        alben.add(s.album);
        if (s.ordner case final o?) ordner[s.album] = o;
      }
      if (f.markiert) markiert.add(pfad);
      if (f.abgelehnt) abgewaehlt.add(pfad);
      try {
        // Durch dieselbe Prüfung wie beim Hochladen: Was der Server
        // verwürfe, soll schon der Plan als Fehler zeigen.
        final beilage = Beilagenangaben.aus(
          Beilagenangaben(
            sterne: f.sterne,
            abgelehnt: f.abgelehnt,
            farbe: f.farbe,
            beschreibung: f.beschreibung,
            schlagwoerter: f.schlagwoerter,
            breite: f.breite,
            laenge: f.laenge,
            alben: alben,
            albumOrdner: ordner,
            stapel: stapel[pfad],
          ).alsMap(),
        );
        if (beilage != null) {
          beilage.alsText();
          beilagen[pfad] = beilage;
        }
      } on FormatException {
        fehler.add(pfad);
      }
    }
    final benutzt = {for (final f in k.fotos) f.wurzel};
    return Umzugsquelle._(
      dateien,
      beilagen,
      fehler,
      null,
      markiert: markiert,
      abgewaehlt: abgewaehlt,
      lightroom: LightroomUebersicht(
        fotos: k.fotos.length,
        gefunden: dateien.length,
        fehlen: fehlen,
        nichtUnterstuetzt: nichtUnterstuetzt,
        begleiter: begleiter,
        ohneDatei: k.ohneDatei,
        kopien: k.virtuelleKopien,
        stapel: {for (final s in stapel.values) s.id}.length,
        intelligente: k.intelligenteSammlungen,
        sonstige: k.sonstigeSammlungen,
        unbekannteFarben: k.unbekannteFarben,
        uebersprungeneOrdner: [
          for (final w in k.wurzeln)
            if (benutzt.contains(w.id) && wurzeln[w.id] == null) w.name,
        ],
        sammlungen: [
          for (final s in k.sammlungen)
            (
              album: s.album,
              ordner: s.ordner,
              imKatalog: s.fotos,
              gefunden: gefundenJe[s.id] ?? 0,
            ),
        ],
      ),
    );
  }

  /// Die Stapel des Katalogs (#661), soweit mindestens zwei ihrer Fotos
  /// gefunden wurden: je Datei die Angabe für ihre Beilage. Die Prüfsummen
  /// sind, woran ein Foto die übrigen in der Bibliothek wiederfindet – der
  /// Weg auf diesem Rechner gilt dort nicht. Gerechnet nur für gestapelte
  /// Dateien.
  static Map<String, Stapelangabe> _lightroomStapel(
    LightroomKatalog k,
    List<(LightroomFoto, String)> treffer,
  ) {
    final jeStapel = <int, List<(int, int, String, int)>>{};
    for (final (f, pfad) in treffer) {
      if (f.stapel case final s?) {
        // Das JPEG eines RAW+JPEG liegt mit im Stapel, vor seiner
        // Rohdatei: Auch der Formatstapel zeigt das fertige Bild oben.
        final roh = p.basename(pfad) == f.teile.last ? 1 : 0;
        jeStapel.putIfAbsent(s, () => []).add((f.stapelRang, roh, pfad, f.id));
      }
    }
    final ergebnis = <String, Stapelangabe>{};
    for (final e in jeStapel.entries) {
      // Ein RAW mit seinem JPEG allein ist kein Stapel aus Lightroom; die
      // beiden stapelt der Import wie sonst.
      if ({for (final r in e.value) r.$4}.length < 2) continue;
      e.value.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
      final reihe = [
        for (final (rang, _, pfad, _) in e.value)
          if (_summeOderNull(pfad) case final summe?) (rang, pfad, summe),
      ];
      if ({for (final r in reihe) r.$3}.length < 2) continue;
      // Für alle Fotos des Stapels dieselbe Kennung, für jeden Katalog eine
      // eigene.
      final id = const Uuid().v5(
        Namespace.url.value,
        'photovault-lightroomstapel/${k.pfad}/${e.key}',
      );
      final titel = reihe.first.$3;
      for (final (rang, pfad, summe) in reihe) {
        // Die nächsten Nachbarn: Kommen die Fotos der Reihe nach, findet
        // jedes eines, das schon da ist.
        final nachbarn = [
          for (final r in reihe)
            if (r.$3 != summe && r.$3 != titel) r,
        ]..sort((a, b) => (a.$1 - rang).abs() - (b.$1 - rang).abs());
        ergebnis[pfad] = Stapelangabe(
          id: id,
          titel: titel,
          mitglieder: [
            if (titel != summe) titel,
            for (final r in nachbarn) r.$3,
          ].take(Stapelangabe.hoechstensMitglieder).toList(),
        );
      }
    }
    return ergebnis;
  }

  static Future<Umzugsquelle> _worker(
    String root,
    List<String>? archive,
    int budget,
    int dateigrenze,
    int ordnergrenze,
    Umzugsabbruch? abbruch,
    void Function(int)? fortschritt,
  ) async {
    if (dateigrenze < 1 ||
        dateigrenze > 200000 ||
        ordnergrenze < 1 ||
        ordnergrenze > 200000) {
      throw ArgumentError('pv_umzug_grenze');
    }
    if (abbruch?._abgebrochen ?? false) throw const UmzugAbgebrochen();
    final port = ReceivePort();
    final fertig = Completer<Umzugsquelle>();
    final beendet = Completer<void>();
    Isolate? worker;
    void stoppen() => worker?.kill(priority: Isolate.immediate);
    final abo = port.listen((dynamic msg) {
      if (msg == null) {
        if (!fertig.isCompleted) {
          fertig.completeError(
            (abbruch?._abgebrochen ?? false)
                ? const UmzugAbgebrochen()
                : StateError('pv_umzug_worker'),
          );
        }
        if (!beendet.isCompleted) beendet.complete();
      } else if (msg is List && msg.first == 'fortschritt') {
        if (!(abbruch?._abgebrochen ?? false)) fortschritt?.call(msg[1] as int);
      } else if (!fertig.isCompleted && msg is List) {
        if (abbruch?._abgebrochen ?? false) {
          fertig.completeError(const UmzugAbgebrochen());
        } else if (msg.first == 'fertig') {
          fertig.complete(msg[1] as Umzugsquelle);
        } else {
          fertig.completeError(
            msg[1] as Object,
            StackTrace.fromString(msg[2] as String),
          );
        }
      }
    });
    // An Exit-Nachrichten desselben Ports bleibt die Reihenfolge gewahrt.
    abbruch?._zuhoerer.add(stoppen);
    try {
      worker = await Isolate.spawn(
        _umzugsworker,
        _Umzugsauftrag(
          root,
          archive,
          budget,
          dateigrenze,
          ordnergrenze,
          port.sendPort,
        ),
        onExit: port.sendPort,
      );
      if (abbruch?._abgebrochen ?? false) stoppen();
      return await fertig.future;
    } finally {
      abbruch?._zuhoerer.remove(stoppen);
      if (worker != null) await beendet.future;
      await abo.cancel();
      port.close();
    }
  }

  static Future<Umzugsquelle> _lies(
    String root,
    Directory? temp, [
    int budget = _beilagenBudget,
    int dateigrenze = 200000,
    int ordnergrenze = 200000,
    void Function(int)? fortschritt,
  ]) async {
    final alle = await ImportPlanDienst.dateienImOrdner(
      root,
      hoechstensDateien: dateigrenze,
      hoechstensOrdner: ordnergrenze,
      fortschritt: fortschritt,
    );
    final groessen = <String, int>{};
    var belegt = 0;
    // Vor dem Parsen: Viele einzeln gültige Beilagen dürfen gemeinsam
    // nicht beliebig viele dekodierte Objekte im Speicher halten.
    for (final pfad in alle.where(
      (s) => {'.json', '.xmp'}.contains(p.extension(s).toLowerCase()),
    )) {
      try {
        final n = await File(pfad).length();
        belegt += n;
        if (belegt > budget) {
          throw const FormatException('pv_umzug_metadaten_budget');
        }
        groessen[pfad] = n;
      } on FileSystemException {
        // Eine inzwischen verschwundene Beilage wird unten als defekt markiert.
      }
    }
    final medien = alle.where(unterstuetztesFormat).toList();
    final medienNamen = medien.map((s) => s.toLowerCase()).toSet();
    final json = <String, List<Map>>{};
    final alben = <String, String>{};
    final fehler = <String>{};
    final defekt = <String>{};
    for (final pfad in alle.where(
      (s) => p.extension(s).toLowerCase() == '.json',
    )) {
      final file = File(pfad);
      try {
        if ((groessen[pfad] ?? await file.length()) > 1024 * 1024) {
          throw const FormatException();
        }
        final wert = jsonDecode(await file.readAsString());
        if (wert is! Map) continue;
        final titel = wert['title'];
        final ordner = p.dirname(pfad);
        if (p.basename(pfad).toLowerCase() == 'metadata.json' &&
            titel is String &&
            titel.trim().isNotEmpty &&
            titel.length <= 200) {
          alben[ordner] = titel.trim();
        }
        final beilageName = pfad.replaceFirst(
          RegExp(r'(\.supplemental-metadata)?\.json$', caseSensitive: false),
          '',
        );
        if (medienNamen.contains(beilageName.toLowerCase())) {
          json.putIfAbsent(beilageName.toLowerCase(), () => []).add(wert);
        } else if (titel is String &&
            p.basename(titel) == titel &&
            unterstuetztesFormat(titel)) {
          json
              .putIfAbsent(p.join(ordner, titel).toLowerCase(), () => [])
              .add(wert);
        }
      } on Object {
        defekt.add(pfad.toLowerCase());
      }
    }
    final beilagen = <String, Beilagenangaben>{};
    final konflikte = <String, List<String>>{};
    for (final pfad in medien) {
      try {
        final kandidaten = json[pfad.toLowerCase()] ?? [];
        if (kandidaten.length > 1 &&
            kandidaten.map(jsonEncode).toSet().length > 1) {
          throw const FormatException('pv_umzug_mehrdeutig');
        }
        if (defekt.contains('$pfad.json'.toLowerCase()) ||
            defekt.contains('$pfad.supplemental-metadata.json'.toLowerCase())) {
          throw const FormatException('pv_umzug_json');
        }
        for (final name in [p.setExtension(pfad, '.xmp'), '$pfad.xmp']) {
          final typ = FileSystemEntity.typeSync(name, followLinks: false);
          if (typ != FileSystemEntityType.notFound &&
              (typ != FileSystemEntityType.file ||
                  File(name).lengthSync() > 1024 * 1024 ||
                  parseXmpFile(File(name)) == null)) {
            throw const FormatException('pv_umzug_xmp');
          }
        }
        final xmp = beilageNeben(pfad);
        final takeout = kandidaten.firstOrNull;
        final datum = (takeout?['photoTakenTime'] as Map?)?['timestamp'];
        final sekunden = datum is String ? int.tryParse(datum) : null;
        if (datum != null &&
            (sekunden == null || sekunden.abs() > 253402300799)) {
          throw const FormatException('pv_umzug_datum');
        }
        final geo = takeout?['geoData'] as Map?;
        final breite = geo?['latitude'], laenge = geo?['longitude'];
        final ort =
            breite is num &&
            laenge is num &&
            breite.isFinite &&
            laenge.isFinite &&
            breite.abs() <= 90 &&
            laenge.abs() <= 180 &&
            (breite != 0 || laenge != 0);
        final beschreibung = takeout?['description'];
        if (beschreibung is String &&
            beschreibung.isNotEmpty &&
            xmp?.beschreibung != null &&
            beschreibung != xmp!.beschreibung) {
          konflikte[pfad] = [
            'Takeout: $beschreibung',
            'XMP: ${xmp.beschreibung}',
          ];
        }
        final beilage = Beilagenangaben(
          sterne: xmp?.sterne,
          abgelehnt: xmp?.abgelehnt ?? false,
          farbe: xmp?.farbe,
          beschreibung: beschreibung is String && beschreibung.isNotEmpty
              ? beschreibung
              : xmp?.beschreibung,
          schlagwoerter: xmp?.schlagwoerter ?? const [],
          breite: ort ? breite.toDouble() : xmp?.breite,
          laenge: ort ? laenge.toDouble() : xmp?.laenge,
          aufgenommenAm: sekunden == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(
                  sekunden * 1000,
                  isUtc: true,
                ),
          alben: [?alben[p.dirname(pfad)]],
          favorit: takeout?['favorited'] == true,
        );
        if (utf8.encode(jsonEncode(beilage.alsMap())).length >
            Beilagenangaben.hoechstensBytes) {
          throw const FormatException('pv_umzug_angaben_zu_gross');
        }
        if (beilage.alsMap().isNotEmpty) beilagen[pfad] = beilage;
      } on Object {
        fehler.add(pfad);
      }
    }
    return Umzugsquelle._(medien, beilagen, fehler, temp)
      ..konflikte.addAll(konflikte);
  }
}

/// Was der Plan über einen Lightroom-Katalog zeigt (#661).
class LightroomUebersicht {
  const LightroomUebersicht({
    required this.fotos,
    required this.gefunden,
    required this.fehlen,
    required this.sammlungen,
    this.nichtUnterstuetzt = 0,
    this.begleiter = 0,
    this.ohneDatei = 0,
    this.kopien = 0,
    this.intelligente = 0,
    this.sonstige = 0,
    this.unbekannteFarben = const {},
    this.uebersprungeneOrdner = const [],
    this.stapel = 0,
  });

  /// Fotos mit Datei im Katalog, gefundene und fehlende Dateien.
  final int fotos, gefunden, fehlen;

  /// Dateien in einem Format, das die Bibliothek nicht aufnimmt.
  final int nichtUnterstuetzt;

  /// Gefundene Begleitbilder: JPEGs, die Lightroom mit ihrer Rohdatei als
  /// ein Foto führt. Sie zählen unter [gefunden] mit, fehlende unter
  /// [fehlen].
  final int begleiter;

  /// Katalogeinträge ohne brauchbaren Datei-Eintrag.
  final int ohneDatei;
  final int kopien, intelligente, sonstige;
  final Map<String, int> unbekannteFarben;

  /// Stapel, von denen mindestens zwei Fotos gefunden wurden.
  final int stapel;

  /// Stammordner, die nicht zu finden waren und übersprungen wurden.
  final List<String> uebersprungeneOrdner;

  /// Je Sammlung: das Album, sein Ordner, die Fotos im Katalog und davon
  /// die mit gefundener Datei.
  final List<({String album, String? ordner, int imKatalog, int gefunden})>
  sammlungen;
}

/// SHA-256 der Datei wie beim Import, stückweise und synchron (im Isolat
/// des Umzugs); `null`, wenn sie sich nicht lesen lässt.
String? _summeOderNull(String pfad) {
  final ergebnis = _Ergebnis();
  final eingabe = sha256.startChunkedConversion(ergebnis);
  try {
    final datei = File(pfad).openSync();
    try {
      for (var b = datei.readSync(1 << 20); b.isNotEmpty;) {
        eingabe.add(b);
        b = datei.readSync(1 << 20);
      }
    } finally {
      datei.closeSync();
    }
  } on FileSystemException {
    return null;
  }
  eingabe.close();
  return ergebnis.wert?.toString();
}

class _Ergebnis implements Sink<Digest> {
  Digest? wert;
  @override
  void add(Digest d) => wert = d;
  @override
  void close() {}
}

class _Arbeitsauftrag {
  const _Arbeitsauftrag(this.arbeit, this.port);
  final Object? Function(void Function(int) melde) arbeit;
  final SendPort port;
}

void _arbeitsworker(_Arbeitsauftrag a) {
  try {
    final ergebnis = a.arbeit((n) => a.port.send(['fortschritt', n]));
    Isolate.exit(a.port, ['fertig', ergebnis]);
  } on Object catch (e, st) {
    Isolate.exit(a.port, ['fehler', e, st.toString()]);
  }
}

/// [arbeit] in einem eigenen Isolat, das [abbruch] beendet – wie das Lesen
/// eines Exports: Ein Katalog mit 100.000 Fotos hielte sonst die
/// Oberfläche an.
Future<T> _imIsolat<T>(
  T Function(void Function(int) melde) arbeit,
  Umzugsabbruch? abbruch,
  void Function(int)? fortschritt,
) async {
  if (abbruch?._abgebrochen ?? false) throw const UmzugAbgebrochen();
  final port = ReceivePort();
  final fertig = Completer<T>();
  final beendet = Completer<void>();
  Isolate? worker;
  void stoppen() => worker?.kill(priority: Isolate.immediate);
  final abo = port.listen((dynamic msg) {
    if (msg == null) {
      if (!fertig.isCompleted) {
        fertig.completeError(
          (abbruch?._abgebrochen ?? false)
              ? const UmzugAbgebrochen()
              : StateError('pv_umzug_worker'),
        );
      }
      if (!beendet.isCompleted) beendet.complete();
    } else if (msg is List && msg.first == 'fortschritt') {
      if (!(abbruch?._abgebrochen ?? false)) fortschritt?.call(msg[1] as int);
    } else if (!fertig.isCompleted && msg is List) {
      if (abbruch?._abgebrochen ?? false) {
        fertig.completeError(const UmzugAbgebrochen());
      } else if (msg.first == 'fertig') {
        fertig.complete(msg[1] as T);
      } else {
        fertig.completeError(
          msg[1] as Object,
          StackTrace.fromString(msg[2] as String),
        );
      }
    }
  });
  abbruch?._zuhoerer.add(stoppen);
  try {
    worker = await Isolate.spawn(
      _arbeitsworker,
      _Arbeitsauftrag(arbeit, port.sendPort),
      onExit: port.sendPort,
    );
    if (abbruch?._abgebrochen ?? false) stoppen();
    return await fertig.future;
  } finally {
    abbruch?._zuhoerer.remove(stoppen);
    if (worker != null) await beendet.future;
    await abo.cancel();
    port.close();
  }
}

Future<void> _entpacke(List<String> pfade, String ziel, int dateigrenze) async {
  var total = 0, anzahl = 0, kopfBytes = 0;
  final globaleNamen = <String, String>{};
  for (final pfad in pfade) {
    final input = InputFileStream(pfad);
    final namen = <String>{};
    try {
      // Nur Zentralverzeichnis lesen. Der Decoder materialisiert Linkziele
      // bereits vor seinem Callback; dort wäre die Ablehnung zu spät.
      final zipBytes = File(pfad).lengthSync();
      final kopfnamen = <String>{};
      for (final h in ZipDirectory().headers(
        input,
        verify: true,
        files: false,
      )) {
        kopfBytes +=
            46 +
            utf8.encode(h.filename).length +
            utf8.encode(h.fileComment).length +
            (h.extraField?.length ?? 0);
        if (kopfBytes > 32 * 1024 * 1024) {
          throw const FormatException('pv_umzug_metadaten_budget');
        }
        _pruefeZipName(h.filename.replaceAll('\\', '/'), kopfnamen);
        final typ = (h.externalFileAttributes >> 16) & 0xf000;
        if (!{0, 0x4000, 0x8000}.contains(typ) || h.diskNumberStart != 0) {
          throw const FormatException('pv_umzug_zip_pfad');
        }
        if (++anzahl > dateigrenze) {
          throw const FormatException('pv_umzug_zip_pfad');
        }
        total += h.uncompressedSize;
        if (h.uncompressedSize < 0 ||
            total > 512 * 1024 * 1024 * 1024 ||
            h.uncompressedSize > zipBytes * 100 + 64 * 1024 * 1024) {
          throw const FormatException('pv_umzug_zip_groesse');
        }
      }
      final archive = ZipDecoder().decodeStream(
        input,
        verify: true,
        callback: (entry) {
          final name = entry.name.replaceAll('\\', '/');
          if (entry.isSymbolicLink || entry.size < 0) {
            throw const FormatException('pv_umzug_zip_pfad');
          }
          _pruefeZipName(name, namen);
          if (entry.size > zipBytes * 100 + 64 * 1024 * 1024) {
            throw const FormatException('pv_umzug_zip_groesse');
          }
        },
      );
      for (final entry in archive) {
        final name = entry.name.replaceAll('\\', '/');
        final key = name.toLowerCase();
        if (globaleNamen.containsKey(key) && globaleNamen[key] != name) {
          throw const FormatException('pv_umzug_zip_mehrdeutig');
        }
        globaleNamen[key] = name;
        if (entry.isDirectory) continue;
        final datei = File(p.joinAll([ziel, ...name.split('/')]));
        if (!p.isWithin(ziel, datei.path)) {
          throw const FormatException('pv_umzug_zip_pfad');
        }
        datei.parent.createSync(recursive: true);
        final staging = Directory(ziel).createTempSync('.pv-teil-');
        final teil = File(p.join(staging.path, 'inhalt'));
        final output = BegrenzterDateiAusgabestrom(teil.path, entry.size);
        try {
          entry.writeContent(output);
          if (output.length != entry.size) {
            throw const FormatException('pv_umzug_zip_groesse');
          }
        } catch (_) {
          output.closeSync();
          staging.deleteSync(recursive: true);
          rethrow;
        } finally {
          output.closeSync();
        }
        if (datei.existsSync()) {
          if (datei.lengthSync() != teil.lengthSync() ||
              await pruefsummeDerDatei(datei.path) !=
                  await pruefsummeDerDatei(teil.path)) {
            throw const FormatException('pv_umzug_zip_mehrdeutig');
          }
          teil.deleteSync();
        } else {
          teil.renameSync(datei.path);
        }
        staging.deleteSync(recursive: true);
      }
    } finally {
      input.closeSync();
    }
  }
}

void _pruefeZipName(String name, Set<String> namen) {
  final teile = name.split('/').where((s) => s.isNotEmpty);
  if (name.isEmpty ||
      utf8.encode(name).length > 4096 ||
      name.contains('//') ||
      name.startsWith('/') ||
      teile.any(
        (s) =>
            s == '..' ||
            s == '.' ||
            s.contains(':') ||
            RegExp(r'[\x00-\x1f]').hasMatch(s) ||
            RegExp(
              r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)',
              caseSensitive: false,
            ).hasMatch(s) ||
            s.endsWith('.') ||
            s.endsWith(' '),
      ) ||
      !namen.add(name.toLowerCase())) {
    throw const FormatException('pv_umzug_zip_pfad');
  }
}
