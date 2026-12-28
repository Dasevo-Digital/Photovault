import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';

import 'kamerarolle.dart';
import 'photo_manager_rolle.dart';
import 'stand.dart';

/// Speicher auf dem Telefon freigeben (Issue #129): löscht dort, was
/// sicher auf dem Server liegt – und nur das.
///
/// Drei Bedingungen, jede für sich notwendig: Die Aufnahme steht im
/// Sicherungsstand als hochgeladen oder als schon vorhanden erkannt; ihr
/// Änderungsstand ist seither derselbe (eine Bearbeitung nach der
/// Sicherung wäre sonst weg); und der Server selbst bestätigt, dass die
/// Aufnahme dort noch liegt, nicht im Papierkorb.
///
/// **Warum den Server fragen und nicht nur die Kopie (#425).** Die Kopie
/// ist nur so aktuell wie der letzte Abgleich. Stand der still – das
/// Telefon lange offline, vom Server abgemeldet, ein anderes Schema –,
/// während am Rechner etwas in den Papierkorb ging und der Papierkorb
/// geleert wurde, führte die Kopie die Aufnahme weiter als vorhanden, und
/// das Telefon löschte die letzte Kopie. Die Kopie bleibt als zusätzlicher
/// Filter; entscheidend ist die Antwort des Servers. Ohne sie geht nichts.
///
/// Eine Serie bleibt ganz auf dem Telefon (#314). In der Fotos-App ist sie
/// ein einziges Bild, und was iOS mit den übrigen Bildern macht, wenn das
/// Titelbild geht, sagt es nicht zu.
///
/// Erst danach wählt der Nutzer aus, was davon gehen soll
/// ([Freigabewahl], #697) – die Auswahl nimmt nur weg, fügt nie hinzu.
class Speicherfreigabe {
  const Speicherfreigabe({
    required this.stand,
    required this.rolle,
    required this.db,
    required this.verbindung,
    this.telefonalben = PhotoManagerRolle.albenMitEintraegen,
    this.albenliste = _albenDesTelefons,
  });

  final Sicherungsstand stand;
  final Kamerarolle rolle;
  final AppDatabase db;

  /// Der Server, der bestätigt, was er noch hat.
  final Serververbindung verbindung;

  /// Die Einträge bestimmter Telefonalben und die Alben zur Wahl – für
  /// „diese Alben behalten“ (#697).
  final Future<List<Telefonalbum>> Function(List<String> alben) telefonalben;
  final Future<List<({String id, String name})>> Function() albenliste;

  /// So viele Kennungen je Anfrage (der Server nimmt bis zu 5000).
  static const _stueck = 1000;

  /// Die Kennungen auf dem Telefon, die weg können.
  ///
  /// Wirft [KeineVerbindung] oder [Serverfehler], wenn der Server nicht
  /// bestätigen kann – dann bleibt alles auf dem Telefon.
  Future<List<String>> kandidaten() async => [
    for (final k in await kandidatenMitAngaben()) k.lokal,
  ];

  /// Wie [kandidaten], je Aufnahme mit Datum, Art, Favorit und Grösse –
  /// für das Blatt davor (#697). Dieselben Bedingungen in derselben Folge.
  Future<List<Freigabekandidat>> kandidatenMitAngaben() async {
    final gesichert = stand.gesichertMitAufnahme();
    if (gesichert.isEmpty) return const [];
    final aufDemTelefon = <String, ({String aufnahme, Rolleneintrag e})>{};
    for (final e in await rolle.eintraege(videos: true)) {
      final g = gesichert[e.id];
      if (g != null &&
          e.serie == null &&
          g.geaendert == e.geaendert.millisecondsSinceEpoch &&
          !(await e.bearbeitetesVideo?.call() ?? false)) {
        aufDemTelefon[e.id] = (aufnahme: g.aufnahme, e: e);
      }
    }
    final inDerKopie = await db.vorhandeneAufnahmen([
      for (final x in aufDemTelefon.values) x.aufnahme,
    ]);
    final amServer = await _amServer(inDerKopie);
    final bleiben = [
      for (final MapEntry(key: lokal, value: x) in aufDemTelefon.entries)
        if (amServer.contains(x.aufnahme))
          (lokal: lokal, aufnahme: x.aufnahme, e: x.e),
    ];
    // Grösse und Favorit aus der Kopie – beim Live Photo mit dem Video.
    final aufnahmen = <String, AssetData>{
      for (final a in await db.assetsByIds([
        for (final x in bleiben) x.aufnahme,
      ]))
        a.id: a,
    };
    final partner = <String, AssetData>{
      for (final a in await db.assetsByIds([
        for (final a in aufnahmen.values) ?a.linkedAssetId,
      ]))
        a.id: a,
    };
    // Ob das Original auf dem Telefon liegt (#730) – je ein Aufruf, darum
    // in Stücken nebeneinander.
    final hier = <bool>[];
    for (var i = 0; i < bleiben.length; i += 32) {
      final ende = i + 32 > bleiben.length ? bleiben.length : i + 32;
      hier.addAll(
        await Future.wait([
          for (final x in bleiben.sublist(i, ende)) _liegtHier(x.e),
        ]),
      );
    }
    final aus = <Freigabekandidat>[];
    for (final (i, (:lokal, :aufnahme, :e)) in bleiben.indexed) {
      final a = aufnahmen[aufnahme];
      final p = partner[a?.linkedAssetId];
      aus.add(
        Freigabekandidat(
          lokal: lokal,
          aufnahme: aufnahme,
          aufgenommen: e.aufgenommen,
          video: e.video,
          favorit: e.favorit || (a?.isFavorite ?? false),
          bytes: (a?.fileSizeBytes ?? 0) + (p?.fileSizeBytes ?? 0),
          aufDemGeraet: hier[i],
        ),
      );
    }
    return aus;
  }

  /// Ob das Original von [e] auf dem Telefon liegt; weiss die Rolle es
  /// nicht oder scheitert die Frage, wie bisher ja.
  static Future<bool> _liegtHier(Rolleneintrag e) async {
    try {
      return await e.lokal?.call() ?? true;
    } on Object {
      return true;
    }
  }

  /// Welche von [ids] der Server als vorhanden meldet. `aufnahmen/liste`
  /// nennt nur, was dort liegt und weder im Papierkorb noch gesperrt ist.
  Future<Set<String>> _amServer(Set<String> ids) async {
    final liste = ids.toList();
    final da = <String>{};
    for (var i = 0; i < liste.length; i += _stueck) {
      final teil = liste.sublist(
        i,
        i + _stueck > liste.length ? liste.length : i + _stueck,
      );
      final antwort = await verbindung.schicke('api/v1/aufnahmen/liste', {
        'ids': teil,
      });
      for (final a in (antwort['aufnahmen']! as List).cast<Map>()) {
        final id = a['id'];
        // Nur, wonach gefragt wurde.
        if (id is String && ids.contains(id)) da.add(id);
      }
    }
    return da;
  }

  /// Was zuletzt behalten werden sollte (#697).
  Freigabewahl get wahl => Freigabewahl.ausJson(stand.freigabewahl);

  void merke(Freigabewahl w) => stand.freigabewahl = w.alsJson();

  /// Die Kennungen auf dem Telefon, die in einem der Alben [alben] liegen.
  Future<Set<String>> inAlben(Iterable<String> alben) async {
    if (alben.isEmpty) return const {};
    return {for (final a in await telefonalben(alben.toList())) ...a.eintraege};
  }

  /// Löscht [ids] vom Telefon; das System fragt dabei selbst noch einmal.
  /// Gibt zurück, wie viele wirklich gingen.
  Future<int> gib(List<String> ids) =>
      ids.isEmpty ? Future.value(0) : rolle.loesche(ids);
}

/// Eine Aufnahme auf dem Telefon, die sicher auf dem Server liegt – mit
/// dem, wonach das Blatt vor dem Löschen auswählt (#697).
class Freigabekandidat {
  const Freigabekandidat({
    required this.lokal,
    required this.aufnahme,
    required this.aufgenommen,
    required this.video,
    this.favorit = false,
    this.bytes = 0,
    this.aufDemGeraet = true,
  });

  /// Die Kennung auf dem Telefon.
  final String lokal;

  /// Die Kennung in der Bibliothek.
  final String aufnahme;

  /// Wann sie laut Telefon aufgenommen wurde.
  final DateTime aufgenommen;

  final bool video;

  /// Favorit auf dem Telefon oder in Photo Vault.
  final bool favorit;

  /// Wie viel Platz sie belegt, laut Bibliothek (beim Live Photo Bild und
  /// Video); 0, wenn unbekannt.
  final int bytes;

  /// Ob ihr Original auf dem Telefon liegt (#730). Mit iCloud-Fotos und
  /// „iPhone-Speicher optimieren“ liegt dort oft nur eine Vorschau, das
  /// Original in iCloud: Löschen gibt dann kaum Platz frei, und [bytes]
  /// zählt für die Vorschau des Blatts nicht mit.
  final bool aufDemGeraet;
}

/// Ab welchem Alter „Speicher freigeben“ löscht (#697).
enum Freigabealter { tage30, monate3, jahr1, alle }

/// Welche Art von Aufnahmen „Speicher freigeben“ löscht.
enum Freigabeart { fotos, videos, beides }

/// Was „Speicher freigeben“ behält (#697): neuere Aufnahmen, eine Art,
/// Favoriten und die Aufnahmen bestimmter Telefonalben. Wird gemerkt.
///
/// **Warum.** Vorher gab es nur alles oder nichts. Wer das Telefon als
/// Hauptkamera nutzt, will die letzten Wochen und die Favoriten zum
/// Zeigen behalten und nur alte Videos loswerden.
class Freigabewahl {
  const Freigabewahl({
    this.alter = Freigabealter.alle,
    this.art = Freigabeart.beides,
    this.favoritenBehalten = false,
    this.albenBehalten = const {},
  });

  factory Freigabewahl.ausJson(Map<String, Object?>? j) {
    if (j == null) return const Freigabewahl();
    T wert<T extends Enum>(List<T> werte, Object? name, T vorgabe) =>
        werte.where((w) => w.name == name).firstOrNull ?? vorgabe;
    return Freigabewahl(
      alter: wert(Freigabealter.values, j['alter'], Freigabealter.alle),
      art: wert(Freigabeart.values, j['art'], Freigabeart.beides),
      favoritenBehalten: j['favoriten'] == true,
      albenBehalten: {...?(j['alben'] as List?)?.whereType<String>()},
    );
  }

  final Freigabealter alter;
  final Freigabeart art;
  final bool favoritenBehalten;

  /// Die Kennungen der Telefonalben, deren Aufnahmen bleiben.
  final Set<String> albenBehalten;

  Map<String, Object?> alsJson() => {
    'alter': alter.name,
    'art': art.name,
    'favoriten': favoritenBehalten,
    'alben': [...albenBehalten],
  };

  Freigabewahl mit({
    Freigabealter? alter,
    Freigabeart? art,
    bool? favoritenBehalten,
    Set<String>? albenBehalten,
  }) => Freigabewahl(
    alter: alter ?? this.alter,
    art: art ?? this.art,
    favoritenBehalten: favoritenBehalten ?? this.favoritenBehalten,
    albenBehalten: albenBehalten ?? this.albenBehalten,
  );

  /// Was jünger ist als dieser Zeitpunkt, bleibt; `null` bei „alle“.
  DateTime? stichtag(DateTime jetzt) => switch (alter) {
    Freigabealter.tage30 => jetzt.subtract(const Duration(days: 30)),
    Freigabealter.monate3 => DateTime(
      jetzt.year,
      jetzt.month - 3,
      jetzt.day,
      jetzt.hour,
      jetzt.minute,
    ),
    Freigabealter.jahr1 => DateTime(
      jetzt.year - 1,
      jetzt.month,
      jetzt.day,
      jetzt.hour,
      jetzt.minute,
    ),
    Freigabealter.alle => null,
  };

  /// Was von [kandidaten] weg darf. [inAlben] sind die Kennungen der
  /// Aufnahmen in den behaltenen Alben.
  List<Freigabekandidat> waehle(
    Iterable<Freigabekandidat> kandidaten, {
    required Set<String> inAlben,
    required DateTime jetzt,
  }) {
    final bis = stichtag(jetzt);
    return [
      for (final k in kandidaten)
        if ((bis == null || k.aufgenommen.isBefore(bis)) &&
            switch (art) {
              Freigabeart.fotos => !k.video,
              Freigabeart.videos => k.video,
              Freigabeart.beides => true,
            } &&
            !(favoritenBehalten && k.favorit) &&
            !inAlben.contains(k.lokal))
          k,
    ];
  }
}

/// Die Alben der Fotos-App zur Wahl, ohne „Alle Fotos“.
Future<List<({String id, String name})>> _albenDesTelefons() async => [
  for (final a in await PhotoManagerRolle.albenZurAuswahl())
    if (!a.isAll) (id: a.id, name: a.name),
];
