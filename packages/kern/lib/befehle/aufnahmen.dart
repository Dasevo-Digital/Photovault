part of 'befehl.dart';

/// Favorit an oder aus – für eine oder viele Aufnahmen.
final class FavoritSetzen extends Befehl<void> {
  const FavoritSetzen(this.ids, this.favorit);

  static FavoritSetzen aus(Map<String, Object?> w) =>
      FavoritSetzen(_kennungen(w['ids']), w['favorit']! as bool);

  final List<String> ids;
  final bool favorit;

  @override
  String get art => 'favoritSetzen';

  @override
  Map<String, Object?> get werte => {'ids': ids, 'favorit': favorit};

  @override
  Future<void> anwenden(AppDatabase db) => ids.length == 1
      ? db.setFavorite(ids.single, favorit)
      : db.setFavoriteBulk(ids, favorit);
}

/// Ins Archiv legen oder herausholen (#304).
final class ArchivSetzen extends Befehl<void> {
  const ArchivSetzen(this.ids, this.an);

  static ArchivSetzen aus(Map<String, Object?> w) =>
      ArchivSetzen(_kennungen(w['ids']), w['an']! as bool);

  final List<String> ids;
  final bool an;

  @override
  String get art => 'archivSetzen';

  @override
  Map<String, Object?> get werte => {'ids': ids, 'an': an};

  @override
  Future<void> anwenden(AppDatabase db) => db.setzeArchiviert(ids, an);
}

/// Sterne von 0 bis 5.
final class BewertungSetzen extends Befehl<void> {
  const BewertungSetzen(this.ids, this.bewertung);

  static BewertungSetzen aus(Map<String, Object?> w) =>
      BewertungSetzen(_kennungen(w['ids']), w['bewertung']! as int);

  final List<String> ids;
  final int bewertung;

  @override
  String get art => 'bewertungSetzen';

  @override
  Map<String, Object?> get werte => {'ids': ids, 'bewertung': bewertung};

  @override
  Future<void> anwenden(AppDatabase db) => ids.length == 1
      ? db.setRating(ids.single, bewertung)
      : db.setRatingBulk(ids, bewertung);
}

/// Die Farbmarke; `null` nimmt sie ab.
final class FarbmarkeSetzen extends Befehl<void> {
  const FarbmarkeSetzen(this.ids, this.farbe);

  static FarbmarkeSetzen aus(Map<String, Object?> w) =>
      FarbmarkeSetzen(_kennungen(w['ids']), w['farbe'] as String?);

  final List<String> ids;
  final String? farbe;

  @override
  String get art => 'farbmarkeSetzen';

  @override
  Map<String, Object?> get werte => {'ids': ids, 'farbe': farbe};

  @override
  Future<void> anwenden(AppDatabase db) => ids.length == 1
      ? db.setColorLabel(ids.single, farbe)
      : db.setColorLabelBulk(ids, farbe);
}

/// Die Beschreibung, die der Nutzer selbst schreibt.
final class BeschreibungSetzen extends Befehl<void> {
  const BeschreibungSetzen(this.ids, this.beschreibung);

  static BeschreibungSetzen aus(Map<String, Object?> w) =>
      BeschreibungSetzen(_kennungen(w['ids']), w['beschreibung']! as String);

  final List<String> ids;
  final String beschreibung;

  @override
  String get art => 'beschreibungSetzen';

  @override
  Map<String, Object?> get werte => {'ids': ids, 'beschreibung': beschreibung};

  @override
  Future<void> anwenden(AppDatabase db) => ids.length == 1
      ? db.setDescription(ids.single, beschreibung)
      : db.setDescriptionBulk(ids, beschreibung);
}

/// Die KI-Beschreibung als eigene übernehmen, wo noch keine steht (#541);
/// liefert, wie viele eine bekamen. Vorhandene Texte bleiben.
///
/// Ein Befehl, damit Rechner, Browser und Handy ihn gleich ausführen und er
/// verbunden über den Server läuft. [deutsch] ist die Sprache der
/// Oberfläche, auf der übernommen wurde (siehe [kiBeschreibungIn]).
final class KiBeschreibungUebernehmen extends Befehl<int> {
  const KiBeschreibungUebernehmen(this.ids, {required this.deutsch});

  static KiBeschreibungUebernehmen aus(Map<String, Object?> w) =>
      KiBeschreibungUebernehmen(
        _kennungen(w['ids']),
        deutsch: w['deutsch']! as bool,
      );

  final List<String> ids;
  final bool deutsch;

  @override
  String get art => 'kiBeschreibungUebernehmen';

  @override
  Map<String, Object?> get werte => {'ids': ids, 'deutsch': deutsch};

  @override
  Future<int> anwenden(AppDatabase db) =>
      db.uebernimmKiBeschreibungen(ids, deutsch: deutsch);
}

/// Favorit, Sterne und Farbmarke je Aufnahme auf einmal – so stellt das
/// Rückgängig einer Mehrfachmarkierung den Stand davor wieder her.
final class MarkierungenSetzen extends Befehl<void> {
  const MarkierungenSetzen(this.markierungen);

  static MarkierungenSetzen aus(Map<String, Object?> w) => MarkierungenSetzen({
    for (final e in (w['markierungen']! as Map).cast<String, Object?>().entries)
      e.key: () {
        final m = (e.value! as Map).cast<String, Object?>();
        return (
          favorit: m['favorit']! as bool,
          bewertung: m['bewertung']! as int,
          farbe: m['farbe'] as String?,
        );
      }(),
  });

  final Map<String, ({bool favorit, int bewertung, String? farbe})>
  markierungen;

  @override
  String get art => 'markierungenSetzen';

  @override
  Map<String, Object?> get werte => {
    'markierungen': {
      for (final e in markierungen.entries)
        e.key: {
          'favorit': e.value.favorit,
          'bewertung': e.value.bewertung,
          'farbe': e.value.farbe,
        },
    },
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.setzeMarkierungen(markierungen);
}

/// Ort von Hand: Koordinaten setzen oder (beide `null`) entfernen.
///
/// Mit [stadt] kommen die Namen gleich mit: Browser und Handy haben kein
/// Ortsverzeichnis, und auf dem Server füllt sie niemand nach. Ohne sie
/// stünde dort bis zum nächsten Nachtrag am Rechner nur eine Koordinate.
final class OrtSetzen extends Befehl<void> {
  const OrtSetzen(
    this.ids,
    this.breite,
    this.laenge, {
    this.land,
    this.region,
    this.stadt,
  });

  static OrtSetzen aus(Map<String, Object?> w) => OrtSetzen(
    _kennungen(w['ids']),
    (w['breite'] as num?)?.toDouble(),
    (w['laenge'] as num?)?.toDouble(),
    land: w['land'] as String?,
    region: w['region'] as String?,
    stadt: w['stadt'] as String?,
  );

  final List<String> ids;
  final double? breite;
  final double? laenge;
  final String? land;
  final String? region;
  final String? stadt;

  @override
  String get art => 'ortSetzen';

  @override
  Map<String, Object?> get werte => {
    'ids': ids,
    'breite': breite,
    'laenge': laenge,
    'land': ?land,
    'region': ?region,
    'stadt': ?stadt,
  };

  @override
  Future<void> anwenden(AppDatabase db) async {
    await (ids.length == 1
        ? db.setLocation(ids.single, breite, laenge)
        : db.setLocationBulk(ids, breite, laenge));
    final name = stadt;
    if (name != null) {
      await db.setLocationNamesBulk(
        ids,
        country: land,
        state: region,
        city: name,
      );
    }
  }
}

/// Kamera, Objektiv und Belichtung einer Aufnahme.
final class KameraangabenSetzen extends Befehl<void> {
  const KameraangabenSetzen(this.id, this.angaben);

  static KameraangabenSetzen aus(Map<String, Object?> w) {
    final a = _abbildung(w['angaben']);
    double? zahl(String k) => (a[k] as num?)?.toDouble();
    return KameraangabenSetzen(
      w['id']! as String,
      CameraInfo(
        make: a['make'] as String?,
        model: a['model'] as String?,
        lensModel: a['lensModel'] as String?,
        focalLengthMm: zahl('focalLengthMm'),
        fNumber: zahl('fNumber'),
        iso: a['iso'] as int?,
        exposureTimeSeconds: zahl('exposureTimeSeconds'),
        exposureBiasEv: zahl('exposureBiasEv'),
        focalLength35mm: zahl('focalLength35mm'),
      ),
    );
  }

  final String id;
  final CameraInfo angaben;

  @override
  String get art => 'kameraangabenSetzen';

  @override
  Map<String, Object?> get werte => {
    'id': id,
    'angaben': {
      'make': angaben.make,
      'model': angaben.model,
      'lensModel': angaben.lensModel,
      'focalLengthMm': angaben.focalLengthMm,
      'fNumber': angaben.fNumber,
      'iso': angaben.iso,
      'exposureTimeSeconds': angaben.exposureTimeSeconds,
      'exposureBiasEv': angaben.exposureBiasEv,
      'focalLength35mm': angaben.focalLength35mm,
    },
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.setCameraMetadata(id, angaben);
}

/// Urheber und Rechte (#542) an Aufnahmen, beide zugleich – so, wie sie die
/// Beilage eines Fotos nennt (`Beilagenangaben.wendeAn`).
final class UrheberangabenSetzen extends Befehl<void> {
  UrheberangabenSetzen(this.ids, Urheberangaben angaben)
    : urheber = angaben.urheber,
      rechte = angaben.rechte;

  static UrheberangabenSetzen aus(Map<String, Object?> w) =>
      UrheberangabenSetzen(
        _kennungen(w['ids']),
        Urheberangaben.bereinigt(
          w['urheber'] as String?,
          w['rechte'] as String?,
        ),
      );

  final List<String> ids;
  final String? urheber;
  final String? rechte;

  @override
  String get art => 'urheberangabenSetzen';

  @override
  Map<String, Object?> get werte => {
    'ids': ids,
    'urheber': urheber,
    'rechte': rechte,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setzeUrheberangaben(ids, Urheberangaben.bereinigt(urheber, rechte));
}

/// Die Bildbeschreibung von Hand (deutsch oder englisch); leer nimmt sie
/// zurück.
final class BildbeschreibungSetzen extends Befehl<void> {
  const BildbeschreibungSetzen(this.id, this.text, {required this.deutsch});

  static BildbeschreibungSetzen aus(Map<String, Object?> w) =>
      BildbeschreibungSetzen(
        w['id']! as String,
        w['text'] as String?,
        deutsch: w['deutsch']! as bool,
      );

  final String id;
  final String? text;
  final bool deutsch;

  @override
  String get art => 'bildbeschreibungSetzen';

  @override
  Map<String, Object?> get werte => {
    'id': id,
    'text': text,
    'deutsch': deutsch,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setAiCaptionVonHand(id, text, deutsch: deutsch);
}

/// Was zu einem Foto eingesprochen wurde (#609), als Text – durchsuchbar
/// und im Infoblatt unter „Gesprochen“. Es steht in derselben Spalte wie
/// der Ton eines Videos; Fotos haben sonst keinen. `null` nimmt es zurück.
final class SprachnotizSetzen extends Befehl<void> {
  const SprachnotizSetzen(this.id, this.text, {this.sprache});

  static SprachnotizSetzen aus(Map<String, Object?> w) => SprachnotizSetzen(
    w['id']! as String,
    w['text'] as String?,
    sprache: w['sprache'] as String?,
  );

  final String id;
  final String? text;
  final String? sprache;

  @override
  String get art => 'sprachnotizSetzen';

  @override
  Map<String, Object?> get werte => {
    'id': id,
    'text': text,
    'sprache': sprache,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setTranskript(id, text: text, sprache: sprache);
}

/// Ein geschätztes Aufnahmejahr übernehmen.
final class JahrSchaetzen extends Befehl<void> {
  const JahrSchaetzen(this.id, this.jahr);

  static JahrSchaetzen aus(Map<String, Object?> w) =>
      JahrSchaetzen(w['id']! as String, w['jahr']! as int);

  final String id;
  final int jahr;

  @override
  String get art => 'jahrSchaetzen';

  @override
  Map<String, Object?> get werte => {'id': id, 'jahr': jahr};

  @override
  Future<void> anwenden(AppDatabase db) => db.setzeGeschaetztesJahr(id, jahr);
}

/// Aufnahmedaten aus der Prüfung übernehmen (#203): je Aufnahme ein eigener
/// Zeitpunkt, aus dem Dateinamen oder aus der Datei selbst (siehe
/// [datumsvorschlaege]).
///
/// [geschaetzt] bleibt gesetzt, wenn der Name nur den Tag nennt: Dann
/// stimmt der Tag, die Uhrzeit aber nicht, und Serien und Erinnerungen
/// sollen sich weiter nicht darauf stützen.
final class AufnahmedatenSetzen extends Befehl<void> {
  const AufnahmedatenSetzen(this.daten);

  static AufnahmedatenSetzen aus(Map<String, Object?> w) =>
      AufnahmedatenSetzen([
        for (final e in (w['daten']! as List).cast<Map>())
          (
            id: e['id']! as String,
            zeitpunkt: DateTime.parse(e['zeitpunkt']! as String),
            geschaetzt: e['geschaetzt'] as bool? ?? false,
          ),
      ]);

  final List<({String id, DateTime zeitpunkt, bool geschaetzt})> daten;

  @override
  String get art => 'aufnahmedatenSetzen';

  @override
  Map<String, Object?> get werte => {
    'daten': [
      for (final d in daten)
        {
          'id': d.id,
          'zeitpunkt': d.zeitpunkt.toUtc().toIso8601String(),
          'geschaetzt': d.geschaetzt,
        },
    ],
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.setzeAufnahmedaten(daten);
}

/// Ein ausdrücklich bekannter Kalenderbereich ohne erfundene Uhrzeit.
final class DatierungSetzen extends Befehl<void> {
  const DatierungSetzen(this.ids, this.datierung);
  final List<String> ids;
  final AufnahmeDatierung datierung;
  static DatierungSetzen aus(Map<String, Object?> j) => DatierungSetzen(
    _kennungen(j['ids']),
    AufnahmeDatierung.aus((j['datierung'] as Map).cast<String, Object?>()),
  );
  @override
  String get art => 'datierungSetzen';
  @override
  Map<String, Object?> get werte => {
    'ids': ids,
    'datierung': datierung.alsJson(),
  };
  @override
  Future<void> anwenden(AppDatabase db) => db.setzeDatierung(ids, datierung);
}

/// Der Dateiname, unter dem eine Aufnahme geführt wird.
final class DateinameSetzen extends Befehl<void> {
  const DateinameSetzen(this.id, this.name);

  static DateinameSetzen aus(Map<String, Object?> w) =>
      DateinameSetzen(w['id']! as String, w['name']! as String);

  final String id;
  final String name;

  @override
  String get art => 'dateinameSetzen';

  @override
  Map<String, Object?> get werte => {'id': id, 'name': name};

  @override
  Future<void> anwenden(AppDatabase db) => db.setOriginalFileName(id, name);
}

/// In den Papierkorb legen.
///
/// Kennung und Zeitpunkt der Aktion entstehen mit dem Befehl, nicht erst
/// beim Anwenden (#395): Gerät und Server schreiben so dieselben Werte.
/// Bis 3.67.4 erzeugte jede Seite eigene, und wer gleich „Rückgängig“
/// tippte, ehe der Server geantwortet hatte, bekam einen Konflikt – die
/// Basis des Zurückholens nannte die Werte des Geräts. Ein Befehl älterer
/// Fassungen ohne sie bekommt beim Anwenden neue, wie bisher; eine ältere
/// Fassung übergeht die neuen Werte. Darum derselbe Name ([art]).
final class InDenPapierkorb extends Befehl<void> {
  InDenPapierkorb(this.ids, {String? aktion, DateTime? zeit})
    : aktion = aktion ?? const Uuid().v4(),
      zeit = zeit ?? DateTime.now();

  static InDenPapierkorb aus(Map<String, Object?> w) => InDenPapierkorb(
    _kennungen(w['ids']),
    aktion: w['aktion'] as String?,
    zeit: switch (w['zeit']) {
      final String z => DateTime.tryParse(z),
      _ => null,
    },
  );

  final List<String> ids;
  final String aktion;
  final DateTime zeit;

  @override
  String get art => 'inDenPapierkorb';

  @override
  Map<String, Object?> get werte => {
    'ids': ids,
    'aktion': aktion,
    'zeit': zeit.toUtc().toIso8601String(),
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.moveToTrash(ids, aktion: aktion, zeit: zeit);
}

/// Aus dem Papierkorb zurückholen.
final class AusDemPapierkorb extends Befehl<void> {
  const AusDemPapierkorb(this.ids);

  static AusDemPapierkorb aus(Map<String, Object?> w) =>
      AusDemPapierkorb(_kennungen(w['ids']));

  final List<String> ids;

  @override
  String get art => 'ausDemPapierkorb';

  @override
  Map<String, Object?> get werte => {'ids': ids};

  @override
  Future<void> anwenden(AppDatabase db) => db.restoreFromTrash(ids);
}
