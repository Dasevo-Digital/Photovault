import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/database.dart';

/// Woher eine Aufnahme stammt, die ein Konto aus der Partnerfreigabe oder
/// einem geteilten Album in die eigene Bibliothek übernommen hat (#700) –
/// gespeichert in `assets.herkunft`.
///
/// Die Aufnahme ist danach eine eigene: Sie bleibt, wenn die Freigabe
/// endet oder der andere sein Original löscht. Die Herkunft sagt nur noch,
/// von wem und aus welcher Freigabe sie kam; [name] ist der Name des Kontos
/// zur Zeit der Übernahme.
class Herkunft {
  const Herkunft({
    required this.art,
    required this.konto,
    required this.name,
    required this.aufnahme,
    required this.am,
    this.album,
    this.albumName,
  });

  /// Aus der Bibliothek eines Partners (#293).
  static const partner = 'partner';

  /// Aus einem Album, das ein anderes Konto teilt (#105).
  static const geteiltesAlbum = 'album';

  /// [partner] oder [geteiltesAlbum].
  final String art;

  /// Die Kennung des Kontos, von dem sie kam.
  final String konto;
  final String name;

  /// Die Kennung der Aufnahme dort.
  final String aufnahme;
  final DateTime am;

  /// Bei [geteiltesAlbum] die Teilung und der Name des Albums.
  final String? album;
  final String? albumName;

  /// Liest [text] aus `assets.herkunft`; `null` für nichts oder Unlesbares.
  static Herkunft? aus(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      final j = jsonDecode(text);
      if (j is! Map) return null;
      final art = j['art'];
      final konto = j['konto'];
      final aufnahme = j['aufnahme'];
      final am = DateTime.tryParse('${j['am']}');
      if (art is! String || konto is! String || aufnahme is! String) {
        return null;
      }
      return Herkunft(
        art: art,
        konto: konto,
        name: j['name'] is String ? j['name'] as String : konto,
        aufnahme: aufnahme,
        am: am ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        album: j['album'] as String?,
        albumName: j['albumName'] as String?,
      );
    } on FormatException {
      return null;
    }
  }

  String alsText() => jsonEncode({
    'art': art,
    'konto': konto,
    'name': name,
    'aufnahme': aufnahme,
    'am': am.toUtc().toIso8601String(),
    'album': ?album,
    'albumName': ?albumName,
  });

  /// Woran sich dieselbe Quelle wiedererkennen lässt (siehe
  /// [uebernommeneQuellen]).
  String get quelle => '$konto:$aufnahme';
}

/// Trägt bei der eben übernommenen Aufnahme [id] die Angaben ihrer
/// [quelle] ein (#700): Aufnahmezeit samt Datierung, Beschreibung, Urheber
/// und Rechte – den Ort nur mit [mitOrt], sonst keinen – und die
/// [herkunft].
///
/// Urheber und Rechte kommen aus der Quelle und nicht aus der Vorlage
/// dieser Bibliothek: Das Foto hat der andere gemacht. Persönliche Marken
/// (Favorit, Bewertung, Farbe), Personen und Schlagwörter bleiben bei ihm.
Future<void> uebernimmAngaben(
  AppDatabase db,
  String id,
  AssetData quelle, {
  required bool mitOrt,
  required Herkunft herkunft,
}) => (db.update(db.assets)..where((t) => t.id.equals(id))).write(
  AssetsCompanion(
    fileCreatedAt: Value(quelle.fileCreatedAt),
    zeitversatzMinuten: Value(quelle.zeitversatzMinuten),
    datumGeschaetzt: Value(quelle.datumGeschaetzt),
    datumVon: Value(quelle.datumVon),
    datumBis: Value(quelle.datumBis),
    datumGenauigkeit: Value(quelle.datumGenauigkeit),
    datumQuelle: Value(quelle.datumQuelle),
    datumHinweis: Value(quelle.datumHinweis),
    // Die Zeit steht fest; der Nachtrag sucht in der Datei keine andere.
    datumGeprueft: const Value(true),
    description: Value(quelle.description),
    urheber: Value(quelle.urheber),
    rechte: Value(quelle.rechte),
    latitude: Value(mitOrt ? quelle.latitude : null),
    longitude: Value(mitOrt ? quelle.longitude : null),
    locationCountry: Value(mitOrt ? quelle.locationCountry : null),
    locationState: Value(mitOrt ? quelle.locationState : null),
    locationCity: Value(mitOrt ? quelle.locationCity : null),
    ortGeerbt: Value(mitOrt && quelle.ortGeerbt),
    herkunft: Value(herkunft.alsText()),
  ),
);

/// Die Aufnahme in [db], die schon aus [konto] / [aufnahme] übernommen
/// wurde – auch im Papierkorb; `null`: keine.
Future<String?> uebernommeneAufnahme(
  AppDatabase db, {
  required String konto,
  required String aufnahme,
}) async {
  final z = await db
      .customSelect(
        'SELECT id FROM assets WHERE herkunft IS NOT NULL '
        "AND json_extract(herkunft, '\$.konto') = ? "
        "AND json_extract(herkunft, '\$.aufnahme') = ? LIMIT 1",
        variables: [Variable<String>(konto), Variable<String>(aufnahme)],
        readsFrom: {db.assets},
      )
      .getSingleOrNull();
  return z?.read<String>('id');
}

/// Alle Quellen, aus denen [db] schon etwas übernommen hat, als
/// [Herkunft.quelle] – damit eine Zeitleiste, die die Fotos eines Partners
/// einmischt, die übernommenen nicht doppelt zeigt.
Future<Set<String>> uebernommeneQuellen(AppDatabase db) async {
  final zeilen = await db
      .customSelect(
        "SELECT json_extract(herkunft, '\$.konto') AS k, "
        "json_extract(herkunft, '\$.aufnahme') AS a "
        'FROM assets WHERE herkunft IS NOT NULL AND is_trashed = 0',
        readsFrom: {db.assets},
      )
      .get();
  return {
    for (final z in zeilen)
      if (z.readNullable<String>('k') case final k?)
        if (z.readNullable<String>('a') case final a?) '$k:$a',
  };
}
