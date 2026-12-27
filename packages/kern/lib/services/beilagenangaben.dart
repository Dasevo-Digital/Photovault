import 'dart:convert';
import 'package:drift/drift.dart' show BooleanExpressionOperators, Variable;
import 'package:uuid/uuid.dart';

import '../db/database.dart';
import 'urheberangaben.dart';

/// Was eine XMP-Beilage neben einem Foto über dieses sagt und beim Import
/// mitkommt (#346): Wer in darktable oder Lightroom sortiert hat, soll das
/// nicht noch einmal tun müssen.
///
/// Ein eigener kleiner Träger statt des XMP selbst: Beim Hochladen geht er
/// in den Metadaten mit, denn die Beilage liegt auf dem Rechner, das Foto
/// landet auf dem Server.
class Beilagenangaben {
  const Beilagenangaben({
    this.sterne,
    this.abgelehnt = false,
    this.farbe,
    this.beschreibung,
    this.schlagwoerter = const [],
    this.breite,
    this.laenge,
    this.aufgenommenAm,
    this.datierung,
    this.alben = const [],
    this.albumOrdner = const {},
    this.favorit = false,
    this.stapel,
    this.urheber,
    this.rechte,
  });

  /// 1 bis 5; `null`, wenn keine vergeben sind.
  final int? sterne;
  final bool abgelehnt;
  final String? farbe;
  final String? beschreibung;
  final List<String> schlagwoerter;
  final double? breite;
  final double? laenge;
  final DateTime? aufgenommenAm;
  final AufnahmeDatierung? datierung;
  final List<String> alben;

  /// In welchem Albenordner ein Album aus [alben] steht, wenn es neu
  /// angelegt wird (#661): Lightroom ordnet Sammlungen in Sammlungssätze.
  /// Ein Album, das es schon gibt, bleibt, wo es ist.
  final Map<String, String> albumOrdner;
  final bool favorit;

  /// Ein Stapel aus Lightroom (#661), zu dem das Foto gehört.
  final Stapelangabe? stapel;

  /// `dc:creator` und `dc:rights` (#542).
  final String? urheber;
  final String? rechte;

  /// So viel darf als Text in die Metadaten eines Uploads: Sie gehen als
  /// Kopfzeile über die Leitung.
  static const hoechstensBytes = 4096;
  static const hoechstensAlben = 100;

  Map<String, Object?> alsMap() => {
    'sterne': ?sterne,
    if (abgelehnt) 'abgelehnt': true,
    'farbe': ?farbe,
    'beschreibung': ?beschreibung,
    if (schlagwoerter.isNotEmpty) 'schlagwoerter': schlagwoerter,
    'breite': ?breite,
    'laenge': ?laenge,
    'aufgenommenAm': ?aufgenommenAm?.toUtc().toIso8601String(),
    'datierung': ?datierung?.alsJson(),
    if (alben.isNotEmpty) 'alben': alben,
    if (albumOrdner.isNotEmpty) 'albumOrdner': albumOrdner,
    if (favorit) 'favorit': true,
    'stapel': ?stapel?.alsMap(),
    'urheber': ?urheber,
    'rechte': ?rechte,
  };

  /// Als Text für den Upload. Passt er nicht, fehlen Beschreibung und
  /// Schlagwörter: Das Urteil ist der Teil, den niemand neu vergeben will.
  /// Passt es dann noch nicht, fehlen auch Urheber und Rechte (#542) – die
  /// trägt die Datei meist selbst, und sonst füllt sie die Vorlage. Zuletzt
  /// fallen die Albenordner weg (#661): Die Alben selbst kommen dann noch,
  /// und ganz zuletzt der Stapel.
  String alsText() {
    if (alben.toSet().length > hoechstensAlben) {
      throw const FormatException('pv_umzug_angaben_zu_gross');
    }
    final ganz = jsonEncode(alsMap());
    if (utf8.encode(ganz).length <= hoechstensBytes) return ganz;
    for (final (mitUrheber, mitOrdnern, mitStapel) in [
      (true, true, true),
      (false, true, true),
      (false, false, true),
      (false, false, false),
    ]) {
      final gekuerzt = jsonEncode(
        Beilagenangaben(
          sterne: sterne,
          abgelehnt: abgelehnt,
          farbe: farbe,
          breite: breite,
          laenge: laenge,
          aufgenommenAm: aufgenommenAm,
          datierung: datierung,
          alben: alben,
          albumOrdner: mitOrdnern ? albumOrdner : const {},
          favorit: favorit,
          stapel: mitStapel ? stapel : null,
          urheber: mitUrheber ? urheber : null,
          rechte: mitUrheber ? rechte : null,
        ).alsMap(),
      );
      if (utf8.encode(gekuerzt).length <= hoechstensBytes) return gekuerzt;
    }
    throw const FormatException('pv_umzug_angaben_zu_gross');
  }

  /// Aus [alsMap]; was nicht passt, fällt weg, statt den Upload scheitern
  /// zu lassen. `null`, wenn nichts bleibt.
  static Beilagenangaben? aus(Object? j) {
    if (j is! Map) return null;
    final s = j['sterne'];
    final tags = j['schlagwoerter'];
    final alben = j['alben'] is List
        ? {
            for (final a in j['alben'] as List)
              if (a is String && a.trim().isNotEmpty && a.length <= 200)
                a.trim(),
          }.toList()
        : <String>[];
    if (alben.length > hoechstensAlben) {
      throw const FormatException('pv_umzug_angaben_zu_gross');
    }
    // Nur für Alben dieser Beilage, und mit einem Namen, wie ihn auch ein
    // Album haben darf.
    final ordner = <String, String>{
      if (j['albumOrdner'] case final Map m)
        for (final e in m.entries)
          if (e.key case final String album when alben.contains(album.trim()))
            if (e.value case final String o
                when o.trim().isNotEmpty && o.length <= 200)
              album.trim(): o.trim(),
    };
    double? zahl(Object? v, double grenze) =>
        v is num && v.abs() <= grenze ? v.toDouble() : null;
    String? text(Object? v) => v is String && v.isNotEmpty ? v : null;
    final urheber = Urheberangaben.bereinigt(
      text(j['urheber']),
      text(j['rechte']),
    );
    final a = Beilagenangaben(
      sterne: s is int && s >= 1 && s <= 5 ? s : null,
      abgelehnt: j['abgelehnt'] == true,
      farbe: text(j['farbe']),
      beschreibung: text(j['beschreibung']),
      schlagwoerter: tags is List
          ? [
              for (final t in tags)
                if (t is String && t.isNotEmpty) t,
            ]
          : const [],
      breite: zahl(j['breite'], 90),
      laenge: zahl(j['laenge'], 180),
      aufgenommenAm: j['aufgenommenAm'] is String
          ? DateTime.tryParse(j['aufgenommenAm'] as String)
          : null,
      datierung: _datierung(j['datierung']),
      alben: alben,
      albumOrdner: ordner,
      favorit: j['favorit'] == true,
      stapel: Stapelangabe.aus(j['stapel']),
      urheber: urheber.urheber,
      rechte: urheber.rechte,
    );
    return a.alsMap().isEmpty ? null : a;
  }

  /// Aus [alsText]; `null` bei allem, was keiner ist.
  static Beilagenangaben? ausText(Object? text) {
    if (text is! String || utf8.encode(text).length > hoechstensBytes) {
      return null;
    }
    try {
      return aus(jsonDecode(text));
    } on FormatException {
      return null;
    }
  }

  /// Trägt alles an der neuen Aufnahme [id] ein. „Abgelehnt“ lässt sie in
  /// Ruhe: Wer ein Foto ausdrücklich importiert, will es auch haben.
  /// [mitSternen] ist `false`, wenn die Sichtung der Kammer das letzte Wort
  /// hat.
  Future<void> wendeAn(
    AppDatabase db,
    String id, {
    bool mitSternen = true,
  }) async {
    final aufnahme = id;
    // Beim Import ist die Datei womöglich gerade hinter ihr JPEG gerückt.
    // Dann ergänzt die Beilage die Hauptversion, statt ihre Angaben zu
    // ersetzen – wie beim Stapeln selbst, sonst hinge das Ergebnis davon ab,
    // welche Datei zuerst ankam.
    final ziel = await db.sichtbareFassung(id);
    final oben = ziel == id ? null : await db.assetById(ziel);
    id = ziel;
    if (sterne case final s? when mitSternen && s > (oben?.rating ?? -1)) {
      await db.fuehreAus(BewertungSetzen([id], s));
    }
    if (farbe != null && oben?.colorLabel == null) {
      await db.fuehreAus(FarbmarkeSetzen([id], farbe));
    }
    if (beschreibung case final b?
        when oben?.description?.trim().isNotEmpty != true) {
      await db.fuehreAus(BeschreibungSetzen([id], b));
    }
    // Urheber und Rechte (#542): Die Beilage ist, was jemand in darktable
    // oder Lightroom zu genau diesem Foto eingetragen hat. Sie geht dem vor,
    // was der Import aus der Datei las oder aus der Vorlage nahm – als
    // Ganzes, wie jede Quelle (siehe urheberangaben.dart). Die Hauptversion
    // eines Stapels ergänzt sie nur.
    final eigene = Urheberangaben.bereinigt(urheber, rechte);
    if (!eigene.leer &&
        (oben == null || (oben.urheber ?? oben.rechte) == null)) {
      await db.fuehreAus(UrheberangabenSetzen([id], eigene));
    }
    for (final t in schlagwoerter) {
      await db.fuehreAus(SchlagwortAnheften([id], t));
    }
    if (aufgenommenAm case final datum?) {
      await db.fuehreAus(
        AufnahmedatenSetzen([(id: id, zeitpunkt: datum, geschaetzt: false)]),
      );
    }
    if (datierung case final d?) {
      await db.fuehreAus(DatierungSetzen([id], d));
    }
    if (favorit) await db.fuehreAus(FavoritSetzen([id], true));
    for (final name in alben.toSet()) {
      final vorhanden = await (db.select(
        db.albums,
      )..where((t) => t.name.equals(name))).get();
      final albumId = vorhanden.isNotEmpty
          ? vorhanden.first.id
          : const Uuid().v5(
              Namespace.url.value,
              'photovault-umzugsalbum/$name',
            );
      if (vorhanden.isEmpty) {
        await db.fuehreAus(AlbumAnlegen(albumId, name, DateTime.now()));
        if (albumOrdner[name] case final ordner?) {
          await db.fuehreAus(
            AlbenEinordnen({
              albumId: (
                ordnerId: await _umzugsordner(db, ordner),
                position: null,
              ),
            }),
          );
        }
      }
      await db.fuehreAus(AlbumFuellen(albumId, [id]));
    }
    // Der Ort aus der Kamera bleibt: Er ist die genauere Angabe.
    if (breite != null && laenge != null) {
      final a = await db.assetById(id);
      if (a != null && a.latitude == null) {
        await db.fuehreAus(OrtSetzen([id], breite, laenge));
      }
    }
    // Zuletzt: Bis hier trägt die Aufnahme ihre eigenen Angaben, und das
    // Stapeln bringt sie aufs Titelbild wie jedes Stapeln.
    if (stapel case final s?) await s._stapele(db, aufnahme);
  }
}

/// Ein Stapel aus Lightroom (#661): [id] ist für alle Fotos des Stapels
/// dieselbe, [mitglieder] sind die Prüfsummen der übrigen, [titel] die des
/// obersten – auch beim obersten selbst. Die Fotos kommen einzeln an, in beliebiger Reihenfolge und
/// womöglich auf dem Server – darum sucht jedes beim Ankommen, wer vom
/// Stapel schon da ist, statt dass einer am Ende alles zusammenstellt.
class Stapelangabe {
  const Stapelangabe({
    required this.id,
    this.titel,
    this.mitglieder = const [],
  });

  final String id;
  final String? titel;
  final List<String> mitglieder;

  /// So viele Mitglieder nennt eine Beilage höchstens: Das Titelbild und
  /// die nächsten Nachbarn genügen, damit jedes Foto eines findet, das
  /// schon da ist.
  static const hoechstensMitglieder = 16;

  static final _summe = RegExp(r'^[0-9a-f]{64}$');
  static final _kennung = RegExp(r'^[0-9a-f-]{36}$');

  Map<String, Object?> alsMap() => {
    'id': id,
    'titel': ?titel,
    'mitglieder': mitglieder,
  };

  static Stapelangabe? aus(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], titel = j['titel'], m = j['mitglieder'];
    if (id is! String || !_kennung.hasMatch(id)) return null;
    final mitglieder = m is List
        ? {
            for (final s in m)
              if (s is String && _summe.hasMatch(s)) s,
          }.take(hoechstensMitglieder).toList()
        : <String>[];
    final t = titel is String && _summe.hasMatch(titel) ? titel : null;
    if (mitglieder.isEmpty && t == null) return null;
    return Stapelangabe(id: id, titel: t, mitglieder: mitglieder);
  }

  /// Nimmt [id] in den Stapel auf, mit dem, was von ihm schon da ist.
  /// Wer in einem anderen Stapel liegt – RAW und JPEG, eine Serie –,
  /// bleibt dort; ein Stapel im Stapel gibt es nicht.
  Future<void> _stapele(AppDatabase db, String id) async {
    final ich = await db.assetById(id);
    if (ich == null || (ich.stackId != null && ich.stackId != this.id)) return;
    final summen = {?titel, ...mitglieder}..remove(ich.checksum);
    final gefunden = summen.isEmpty
        ? const <AssetData>[]
        : await db
              .customSelect(
                'SELECT id FROM assets WHERE checksum IN '
                '(${List.filled(summen.length, '?').join(', ')})',
                variables: [for (final s in summen) Variable<String>(s)],
                readsFrom: {db.assets},
              )
              .get()
              .then(
                (zeilen) async => [
                  for (final z in zeilen)
                    ?await db.assetById(z.read<String>('id')),
                ],
              );
    final bekannt = <String, AssetData>{
      for (final a in await db.assetsInStack(this.id)) a.id: a,
      ich.id: ich,
      for (final a in gefunden)
        if (!a.isTrashed &&
            !a.isLocked &&
            (a.stackId == null || a.stackId == this.id))
          a.id: a,
    };
    if (bekannt.length < 2) return;
    final alle = bekannt.values;
    final oben =
        alle.where((a) => titel != null && a.checksum == titel).firstOrNull ??
        alle.where((a) => a.stackId == this.id && a.isStackCover).firstOrNull ??
        ich;
    // Sichtbar war, was in keinem Stapel lag, und das Titelbild dieses
    // Stapels. Ihre Angaben ziehen aufs neue Titelbild um – sonst
    // verschwände ein Foto aus seinem Album.
    final sichtbar = [
      for (final a in alle)
        if (a.id != oben.id && (a.stackId == null || a.isStackCover)) a,
    ];
    final ids = bekannt.keys.toList();
    if (sichtbar.isEmpty) {
      await db.fuehreAus(SerieBilden(this.id, ids, oben.id));
    }
    for (final a in sichtbar) {
      await db.fuehreAus(SerieBilden(this.id, ids, a.id));
      await db.fuehreAus(VariantenHauptbildSetzen(this.id, oben.id));
    }
  }
}

/// Der Albenordner [name] – der vorhandene gleichen Namens oder ein neuer.
/// Die Kennung hängt am Namen wie die eines Umzugsalbums: Zwei Geräte, die
/// denselben Katalog übernehmen, legen denselben Ordner an.
Future<String> _umzugsordner(AppDatabase db, String name) async {
  final id = const Uuid().v5(
    Namespace.url.value,
    'photovault-umzugsordner/$name',
  );
  final vorhanden = await (db.select(
    db.albumOrdner,
  )..where((t) => t.name.equals(name) | t.id.equals(id))).get();
  if (vorhanden.isNotEmpty) {
    return (vorhanden.where((o) => o.name == name).firstOrNull ??
            vorhanden.first)
        .id;
  }
  await db.fuehreAus(AlbumOrdnerAnlegen(id, name, DateTime.now()));
  return id;
}

AufnahmeDatierung? _datierung(Object? j) {
  if (j is! Map) return null;
  try {
    return AufnahmeDatierung.aus(j.cast<String, Object?>());
  } on Object {
    return null;
  }
}
