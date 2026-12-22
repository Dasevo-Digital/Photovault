import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../db/database.dart';
import 'bildsuche.dart';
import 'search_filters.dart';
import 'suchsatz.dart';

/// Die Suche in Browser (über den Server) und Telefon: nach Bildinhalt
/// oder Text, eingeschränkt durch dieselben Filter wie am Rechner – und
/// auch ohne Suchtext, nur nach Filtern („alle Videos mit Anna 2024 in
/// Italien“).

enum Suchart { inhalt, text }

/// Die Filter, die Browser und Telefon anbieten – ein Ausschnitt aus
/// [SearchFilters], der sich als Adresse schreiben lässt.
class Suchfilter {
  const Suchfilter({
    this.personen = const [],
    this.land,
    this.stadt,
    this.von,
    this.bis,
    this.art = MediaTypeFilter.all,
    this.favoriten = false,
    this.kamera,
    this.ohneAlbum = false,
    this.herkunft = Aufnahmeherkunft.alle,
  });

  /// Alle müssen auf der Aufnahme sein.
  final List<String> personen;
  final String? land;
  final String? stadt;

  /// Einschliesslich beider Tage.
  final DateTime? von;
  final DateTime? bis;
  final MediaTypeFilter art;
  final bool favoriten;

  /// Das Kameramodell.
  final String? kamera;

  /// Nur Aufnahmen, die in keinem Album liegen.
  final bool ohneAlbum;

  /// Aus einer Kamera oder empfangen, siehe [Aufnahmeherkunft].
  final Aufnahmeherkunft herkunft;

  bool get leer =>
      personen.isEmpty &&
      land == null &&
      stadt == null &&
      von == null &&
      bis == null &&
      art == MediaTypeFilter.all &&
      !favoriten &&
      kamera == null &&
      !ohneAlbum &&
      herkunft == Aufnahmeherkunft.alle;

  SearchFilters get alsFilter => SearchFilters(
    personIds: personen,
    locationCountry: land,
    locationCity: stadt,
    startDate: von,
    endDate: bis,
    mediaType: art,
    favoritesOnly: favoriten,
    cameraModel: kamera,
    notInAnyAlbum: ohneAlbum,
    herkunft: herkunft,
  );

  /// Für die Adresse: `person` (mehrfach), `land`, `stadt`, `von`, `bis`
  /// (`JJJJ-MM-TT`), `art` (`bild`/`video`), `favoriten=1`, `kamera`,
  /// `ohneAlbum=1`, `herkunft` (`kamera`/`empfangen`).
  static Suchfilter ausParametern(Map<String, List<String>> p) {
    String? eins(String name) {
      final w = p[name];
      final s = w == null || w.isEmpty ? '' : w.first.trim();
      return s.isEmpty ? null : s;
    }

    DateTime? tag(String name) {
      final s = eins(name);
      return s == null ? null : DateTime.tryParse(s);
    }

    return Suchfilter(
      personen: [
        for (final x in p['person'] ?? const <String>[])
          if (x.trim().isNotEmpty) x.trim(),
      ],
      land: eins('land'),
      stadt: eins('stadt'),
      von: tag('von'),
      bis: tag('bis'),
      art: switch (eins('art')) {
        'bild' => MediaTypeFilter.image,
        'video' => MediaTypeFilter.video,
        _ => MediaTypeFilter.all,
      },
      favoriten: eins('favoriten') == '1',
      kamera: eins('kamera'),
      ohneAlbum: eins('ohneAlbum') == '1',
      herkunft: switch (eins('herkunft')) {
        'kamera' => Aufnahmeherkunft.kamera,
        'empfangen' => Aufnahmeherkunft.empfangen,
        _ => Aufnahmeherkunft.alle,
      },
    );
  }

  /// Das Gegenstück zu [ausParametern] – für eine Suche auf dem Server.
  Map<String, List<String>> get alsParameter {
    String tag(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    return {
      if (personen.isNotEmpty) 'person': personen,
      if (land != null) 'land': [land!],
      if (stadt != null) 'stadt': [stadt!],
      if (von != null) 'von': [tag(von!)],
      if (bis != null) 'bis': [tag(bis!)],
      if (art != MediaTypeFilter.all)
        'art': [art == MediaTypeFilter.video ? 'video' : 'bild'],
      if (favoriten) 'favoriten': ['1'],
      if (kamera != null) 'kamera': [kamera!],
      if (ohneAlbum) 'ohneAlbum': ['1'],
      if (herkunft != Aufnahmeherkunft.alle) 'herkunft': [herkunft.name],
    };
  }

  /// [f] als [Suchfilter] – oder `null`, wenn [f] mehr verlangt, als sich
  /// so schreiben lässt: Sterne, Farben, Schlagwörter, „ohne Anna“ und
  /// alles andere, was nur der Rechner anbietet. Suchtext und Textart
  /// zählen nicht mit.
  ///
  /// Verglichen wird über [SearchFilters.toJson]: So fällt auch ein Feld,
  /// das später dazukommt, nicht unbemerkt unter den Tisch.
  static Suchfilter? ausKriterien(SearchFilters f) {
    DateTime? tag(DateTime? d) =>
        d == null ? null : DateTime(d.year, d.month, d.day);
    final s = Suchfilter(
      personen: f.personIds,
      land: f.locationCountry,
      stadt: f.locationCity,
      von: tag(f.startDate),
      bis: tag(f.endDate),
      art: f.mediaType,
      favoriten: f.favoritesOnly,
      kamera: f.cameraModel,
      ohneAlbum: f.notInAnyAlbum,
      herkunft: f.herkunft,
    );
    String ohneText(SearchFilters x) => jsonEncode(
      x.copyWith(query: '', textMode: SearchTextMode.context).toJson(),
    );
    return ohneText(s.alsFilter) == ohneText(f) ? s : null;
  }
}

/// Sucht. Ohne [text] nur nach [filter], nach Datum geordnet; nach Text
/// in Namen, Beschreibungen, erkanntem Text, Schlagwörtern, Orten und
/// Personen; nach Inhalt mit dem eingebetteten Suchtext [vektor], nach
/// Ähnlichkeit geordnet – Videos mit allen ihren Standbildern.
Future<List<AssetData>> suchlauf(
  AppDatabase db, {
  String text = '',
  Suchart art = Suchart.text,
  Suchfilter filter = const Suchfilter(),
  Float32List? vektor,
}) async => db.assetsByIds(
  await suchlaufKennungen(
    db,
    text: text,
    art: art,
    filter: filter,
    vektor: vektor,
  ),
);

/// [suchlauf], aber nur die Kennungen in ihrer Reihenfolge – nach Datum
/// oder, bei der Inhaltssuche, nach Ähnlichkeit. Damit laden Browser und
/// Handy die Zeilen seitenweise statt alle auf einmal (Issue #186): An
/// 45.000 künstlichen Aufnahmen brauchte ein häufiges Wort mit allen
/// 36.000 vollen Zeilen 390 ms.
///
/// [kriterien] steht, wenn gesetzt, für [filter]: alle Kriterien der Suche
/// am Rechner – etwa, was der Satzleser aus „Anna 2019 mit 4 Sternen“
/// gelesen hat (#540), samt Bewertung und Farbmarke, die [Suchfilter] nicht
/// kennt.
Future<List<String>> suchlaufKennungen(
  AppDatabase db, {
  String text = '',
  Suchart art = Suchart.text,
  Suchfilter filter = const Suchfilter(),
  SearchFilters? kriterien,
  Float32List? vektor,
}) async {
  final f = kriterien ?? filter.alsFilter;
  if (text.trim().isEmpty) return db.searchAssetIdsNachDatum(f);
  if (art == Suchart.text) {
    final ids = await db.textfundstellen(text.trim());
    return ids.isEmpty
        ? const []
        : db.searchAssetIdsNachDatum(f, restrictToIds: ids);
  }
  if (vektor == null) return const [];
  final kandidaten = _suchkandidaten(
    await db.einbettungenImSpeicher(),
    await db.videoeinbettungenImSpeicher(),
  );
  // Ohne Filter (#645) nicht alle sichtbaren Kennungen als Menge, sondern
  // nur die wenigen mit Einbettung, die die Suche ohnehin auslässt – das
  // Ergebnis ist dasselbe.
  if (f.isEmpty) {
    return rangfolgeDerBildsuche(
      vektor,
      kandidaten,
      null,
      ausser: await db.ausserhalbDerSuche(),
    );
  }
  final erlaubt = (await db.searchAssetIds(f)).toSet();
  return rangfolgeDerBildsuche(vektor, kandidaten, erlaubt);
}

/// Die Kandidaten zu den beiden Vorräten, je Paar einmal gebaut (#645):
/// [suchkandidatenAus] legt mit Videos eine neue Karte aller Bilder an,
/// bei 200.000 Fotos je Suche. Die Vorräte ändern sich nicht, solange sie
/// gelten – derselbe Vorrat heisst also dieselben Kandidaten. Am Bildvorrat
/// gehängt: Gibt die Datenbank ihn frei, geht diese Karte mit.
final _kandidatenZu =
    Expando<
      (Map<String, List<Float32List>> videos, Map<String, Float32List> alle)
    >();

Map<String, Float32List> _suchkandidaten(
  Map<String, Float32List> bilder,
  Map<String, List<Float32List>> videos,
) {
  final schon = _kandidatenZu[bilder];
  if (schon != null && identical(schon.$1, videos)) return schon.$2;
  final alle = suchkandidatenAus(bilder, videos);
  _kandidatenZu[bilder] = (videos, alle);
  return alle;
}

/// Was sich in den Filtern wählen lässt: die benannten Personen, die
/// Länder mit ihren Städten und die Kameramodelle – nur, was in der
/// Bibliothek vorkommt.
typedef Suchauswahl = ({
  List<PersonData> personen,
  List<({String land, List<String> staedte})> orte,
  List<String> kameras,
});

Future<Suchauswahl> suchauswahl(AppDatabase db) async {
  final personen = [
    for (final p in await db.select(db.people).get())
      if (p.name.trim().isNotEmpty) p,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  final zeilen =
      await (db.selectOnly(db.assets, distinct: true)
            ..addColumns([db.assets.locationCountry, db.assets.locationCity])
            ..where(
              db.assets.locationCountry.isNotNull() &
                  db.assets.isTrashed.equals(false) &
                  db.assets.isLocked.equals(false),
            ))
          .get();
  final staedte = <String, Set<String>>{};
  for (final z in zeilen) {
    final land = z.read(db.assets.locationCountry)!;
    final stadt = z.read(db.assets.locationCity);
    final s = staedte.putIfAbsent(land, () => {});
    if (stadt != null && stadt.isNotEmpty) s.add(stadt);
  }
  return (
    personen: personen,
    orte: [
      for (final land in staedte.keys.toList()..sort())
        (land: land, staedte: staedte[land]!.toList()..sort()),
    ],
    kameras: await db.distinctCameraModels(),
  );
}

/// Die Wörter, gegen die der Satzleser ([deuteSuchsatz]) prüft: Personen,
/// Schlagwörter, Kameras und Orte der Bibliothek.
///
/// Einmalige Abfragen und keine Ströme: Ein `watch(...).first` hängt einen
/// Beobachter an die Tabelle, lässt bei Abbruch einen Zeitgeber zurück und
/// wirft in einer frisch angelegten Bibliothek „Bad state: No element".
Future<Suchvokabular> suchvokabular(AppDatabase db) async {
  final personen = await db.allePersonen();
  final schlagwoerter = await db.alleTags();
  final tiere = await db.alleTiere();
  return Suchvokabular(
    personen: {for (final p in personen) p.id: p.name},
    tiere: {for (final t in tiere) t.id: t.name},
    schlagwoerter: {for (final t in schlagwoerter) t.id: t.name},
    kameras: await db.distinctCameraModels(),
    laender: await db.distinctCountries(),
    regionen: await db.distinctAlleStates(),
    staedte: await db.distinctAlleCities(),
    eigeneOrte: {for (final o in await db.alleEigenenOrte()) o.id: o.name},
  );
}
