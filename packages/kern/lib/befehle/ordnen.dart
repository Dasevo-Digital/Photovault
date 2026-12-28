part of 'befehl.dart';

/// Duplikate in einer Aufnahme zusammenführen: [behaltenId] bleibt, die
/// anderen gehen in den Papierkorb, ihre Angaben gehen mit.
///
/// Zeitpunkt und Aktion des Papierkorbs bringt der Befehl mit wie
/// [InDenPapierkorb] (#395): Zog jede Kopie sie selbst, standen auf Gerät
/// und Server verschiedene Werte, und ein Zurückholen aus dem Papierkorb
/// vor dem Abgleich passte am Server nicht mehr.
final class DuplikateZusammenfuehren extends Befehl<void> {
  DuplikateZusammenfuehren({
    required this.behaltenId,
    required this.duplikatIds,
    this.beschreibungenVerbinden = true,
    String? aktion,
    DateTime? zeit,
  }) : aktion = aktion ?? const Uuid().v4(),
       zeit = zeit ?? DateTime.now();

  static DuplikateZusammenfuehren aus(Map<String, Object?> w) =>
      DuplikateZusammenfuehren(
        behaltenId: w['behaltenId']! as String,
        duplikatIds: _kennungen(w['duplikatIds']),
        beschreibungenVerbinden: w['beschreibungenVerbinden']! as bool,
        aktion: w['aktion'] as String?,
        zeit: switch (w['zeit']) {
          final String z => DateTime.tryParse(z),
          _ => null,
        },
      );

  final String behaltenId;
  final List<String> duplikatIds;
  final bool beschreibungenVerbinden;
  final String aktion;
  final DateTime zeit;

  @override
  String get art => 'duplikateZusammenfuehren';

  @override
  Map<String, Object?> get werte => {
    'behaltenId': behaltenId,
    'duplikatIds': duplikatIds,
    'beschreibungenVerbinden': beschreibungenVerbinden,
    'aktion': aktion,
    'zeit': zeit.toUtc().toIso8601String(),
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.fuehreDuplikateZusammen(
    behaltenId: behaltenId,
    duplikatIds: duplikatIds,
    beschreibungenVerbinden: beschreibungenVerbinden,
    aktion: aktion,
    zeit: zeit,
  );
}

/// Diese Fotos sind keine Duplikate voneinander – nicht mehr vorschlagen.
final class DuplikatgruppeIgnorieren extends Befehl<void> {
  const DuplikatgruppeIgnorieren(this.ids);

  static DuplikatgruppeIgnorieren aus(Map<String, Object?> w) =>
      DuplikatgruppeIgnorieren(_kennungen(w['ids']));

  final List<String> ids;

  @override
  String get art => 'duplikatgruppeIgnorieren';

  @override
  Map<String, Object?> get werte => {'ids': ids};

  @override
  Future<void> anwenden(AppDatabase db) => db.ignoriereDuplikatgruppe(ids);
}

/// Das Ignorieren einer Gruppe zurücknehmen.
final class DuplikatgruppeAufheben extends Befehl<void> {
  const DuplikatgruppeAufheben(this.ids);

  static DuplikatgruppeAufheben aus(Map<String, Object?> w) =>
      DuplikatgruppeAufheben(_kennungen(w['ids']));

  final List<String> ids;

  @override
  String get art => 'duplikatgruppeAufheben';

  @override
  Map<String, Object?> get werte => {'ids': ids};

  @override
  Future<void> anwenden(AppDatabase db) => db.hebeDuplikatgruppeAuf(ids);
}

/// Alle Ausnahmen der Duplikatsuche vergessen; liefert ihre Zahl.
final class DuplikatAusnahmenLoeschen extends Befehl<int> {
  const DuplikatAusnahmenLoeschen();

  static DuplikatAusnahmenLoeschen aus(Map<String, Object?> w) =>
      const DuplikatAusnahmenLoeschen();

  @override
  String get art => 'duplikatAusnahmenLoeschen';

  @override
  Map<String, Object?> get werte => const {};

  @override
  Future<int> anwenden(AppDatabase db) => db.loescheDuplikatAusnahmen();
}

/// Aufnahmen zu einer Serie stapeln, mit [titelId] obenauf.
final class SerieBilden extends Befehl<void> {
  const SerieBilden(this.serieId, this.ids, this.titelId);

  static SerieBilden aus(Map<String, Object?> w) => SerieBilden(
    w['serieId']! as String,
    _kennungen(w['ids']),
    w['titelId']! as String,
  );

  final String serieId;
  final List<String> ids;
  final String titelId;

  @override
  String get art => 'serieBilden';

  @override
  Map<String, Object?> get werte => {
    'serieId': serieId,
    'ids': ids,
    'titelId': titelId,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.createStack(serieId, ids, titelId);
}

/// Eine Serie wieder auflösen.
final class SerieAufloesen extends Befehl<void> {
  const SerieAufloesen(this.serieId);

  static SerieAufloesen aus(Map<String, Object?> w) =>
      SerieAufloesen(w['serieId']! as String);

  final String serieId;

  @override
  String get art => 'serieAufloesen';

  @override
  Map<String, Object?> get werte => {'serieId': serieId};

  @override
  Future<void> anwenden(AppDatabase db) async {
    await db.merkeSerienausnahmen(serieId);
    await db.unstackAssets(serieId);
  }
}

/// Mehrere Fassungen derselben Aufnahme unter einer Hauptversion stapeln.
final class VariantenBilden extends Befehl<void> {
  const VariantenBilden(this.variantenId, this.ids, this.hauptId);

  static VariantenBilden aus(Map<String, Object?> w) => VariantenBilden(
    w['variantenId']! as String,
    _kennungen(w['ids']),
    w['hauptId']! as String,
  );

  final String variantenId;
  final List<String> ids;
  final String hauptId;

  @override
  String get art => 'variantenBilden';

  @override
  Map<String, Object?> get werte => {
    'variantenId': variantenId,
    'ids': ids,
    'hauptId': hauptId,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.createStack(variantenstapelId(variantenId), ids, hauptId);
}

/// Einen Variantenstapel wieder in einzelne Aufnahmen zerlegen.
final class VariantenAufloesen extends Befehl<void> {
  const VariantenAufloesen(this.stackId);

  static VariantenAufloesen aus(Map<String, Object?> w) =>
      VariantenAufloesen(w['stackId']! as String);

  final String stackId;

  @override
  String get art => 'variantenAufloesen';

  @override
  Map<String, Object?> get werte => {'stackId': stackId};

  @override
  Future<void> anwenden(AppDatabase db) async {
    await db.merkeFormatausnahmen(stackId);
    await db.merkeKopieausnahmen(stackId);
    await db.unstackAssets(stackId);
  }
}

/// Die im Raster sichtbare Hauptversion eines Variantenstapels wechseln.
final class VariantenHauptbildSetzen extends Befehl<void> {
  const VariantenHauptbildSetzen(this.stackId, this.assetId);

  static VariantenHauptbildSetzen aus(Map<String, Object?> w) =>
      VariantenHauptbildSetzen(
        w['stackId']! as String,
        w['assetId']! as String,
      );

  final String stackId;
  final String assetId;

  @override
  String get art => 'variantenHauptbildSetzen';

  @override
  Map<String, Object?> get werte => {'stackId': stackId, 'assetId': assetId};

  @override
  Future<void> anwenden(AppDatabase db) => db.setStackCover(stackId, assetId);
}

/// Einen Serienvorschlag nicht mehr zeigen.
final class SerienvorschlagVerwerfen extends Befehl<void> {
  const SerienvorschlagVerwerfen(this.schluessel);

  static SerienvorschlagVerwerfen aus(Map<String, Object?> w) =>
      SerienvorschlagVerwerfen(w['schluessel']! as String);

  final String schluessel;

  @override
  String get art => 'serienvorschlagVerwerfen';

  @override
  Map<String, Object?> get werte => {'schluessel': schluessel};

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.verwirfSerienvorschlag(schluessel);
}

/// Diese Aufnahmen sind keine Dokumente – nicht mehr vorschlagen.
final class DokumentvorschlaegeVerwerfen extends Befehl<void> {
  const DokumentvorschlaegeVerwerfen(this.ids);

  static DokumentvorschlaegeVerwerfen aus(Map<String, Object?> w) =>
      DokumentvorschlaegeVerwerfen(_kennungen(w['ids']));

  final List<String> ids;

  @override
  String get art => 'dokumentvorschlaegeVerwerfen';

  @override
  Map<String, Object?> get werte => {'ids': ids};

  @override
  Future<void> anwenden(AppDatabase db) => db.verwirfDokumentvorschlaege(ids);
}

/// Beim Aufräumen behalten (#723): Die Liste [liste] bietet diese
/// Aufnahmen nicht mehr an. Mit `an: false` wieder vergessen – so nimmt
/// „Rückgängig“ ein Behalten zurück.
///
/// Den Zeitpunkt bringt der Befehl mit wie [InDenPapierkorb]: Sonst
/// stünden auf Gerät und Server verschiedene Werte.
final class AufraeumenBehalten extends Befehl<void> {
  AufraeumenBehalten(this.ids, this.liste, {this.an = true, DateTime? zeit})
    : zeit = zeit ?? DateTime.now();

  static AufraeumenBehalten aus(Map<String, Object?> w) => AufraeumenBehalten(
    _kennungen(w['ids']),
    Aufraeumliste.values.byName(w['liste']! as String).name,
    an: w['an'] as bool? ?? true,
    zeit: switch (w['zeit']) {
      final String z => DateTime.tryParse(z),
      _ => null,
    },
  );

  final List<String> ids;
  final String liste;
  final bool an;
  final DateTime zeit;

  @override
  String get art => 'aufraeumenBehalten';

  @override
  Map<String, Object?> get werte => {
    'ids': ids,
    'liste': liste,
    'an': an,
    'zeit': zeit.toUtc().toIso8601String(),
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setzeAufraeumBehalten(ids, liste, an: an, zeit: zeit);
}

/// Einen Ortsvorschlag nicht mehr zeigen.
final class OrtsvorschlagVerwerfen extends Befehl<void> {
  const OrtsvorschlagVerwerfen(this.schluessel);

  static OrtsvorschlagVerwerfen aus(Map<String, Object?> w) =>
      OrtsvorschlagVerwerfen(w['schluessel']! as String);

  final String schluessel;

  @override
  String get art => 'ortsvorschlagVerwerfen';

  @override
  Map<String, Object?> get werte => {'schluessel': schluessel};

  @override
  Future<void> anwenden(AppDatabase db) => db.verwirfOrtsvorschlag(schluessel);
}

/// Einen Ortsvorschlag für Aufnahmen ohne Ort übernehmen.
///
/// Mit den ausgeschriebenen Ortsnamen, soweit der Absender sie kennt
/// (#628): Er hat den GeoNames-Auszug, der Befehl trägt sie nur mit –
/// wie bei [OrteAusSpurSetzen]. Vorher schrieb die Oberfläche die Namen
/// hinterher selbst in die Datenbank, und das darf eine mit dem Server
/// verbundene Kopie nicht: „Übernehmen“ brach dort ab. Ein älterer
/// Server, der die Namen nicht liest, setzt nur den Ort, wie bisher.
final class OrtsvorschlagUebernehmen extends Befehl<void> {
  const OrtsvorschlagUebernehmen(
    this.ids,
    this.breite,
    this.laenge, {
    this.land,
    this.region,
    this.stadt,
  });

  static OrtsvorschlagUebernehmen aus(Map<String, Object?> w) =>
      OrtsvorschlagUebernehmen(
        _kennungen(w['ids']),
        (w['breite']! as num).toDouble(),
        (w['laenge']! as num).toDouble(),
        land: w['land'] as String?,
        region: w['region'] as String?,
        stadt: w['stadt'] as String?,
      );

  final List<String> ids;
  final double breite;
  final double laenge;
  final String? land;
  final String? region;
  final String? stadt;

  @override
  String get art => 'ortsvorschlagUebernehmen';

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
  Future<void> anwenden(AppDatabase db) => db.uebernimmOrtsvorschlag(
    ids,
    breite,
    laenge,
    land: land,
    region: region,
    stadt: stadt,
  );
}

/// Orte aus einer GPX-Spur auf Aufnahmen übertragen, samt Namen.
final class OrteAusSpurSetzen extends Befehl<void> {
  const OrteAusSpurSetzen(this.eintraege);

  static OrteAusSpurSetzen aus(Map<String, Object?> w) => OrteAusSpurSetzen([
    for (final e in (w['eintraege']! as List).cast<Map>())
      (
        assetId: e['assetId']! as String,
        breite: (e['breite']! as num).toDouble(),
        laenge: (e['laenge']! as num).toDouble(),
        land: e['land'] as String?,
        region: e['region'] as String?,
        ort: e['ort'] as String?,
      ),
  ]);

  final List<
    ({
      String assetId,
      double breite,
      double laenge,
      String? land,
      String? region,
      String? ort,
    })
  >
  eintraege;

  @override
  String get art => 'orteAusSpurSetzen';

  @override
  Map<String, Object?> get werte => {
    'eintraege': [
      for (final e in eintraege)
        {
          'assetId': e.assetId,
          'breite': e.breite,
          'laenge': e.laenge,
          'land': e.land,
          'region': e.region,
          'ort': e.ort,
        },
    ],
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.setzeOrte(eintraege);
}

/// Eine Erinnerung merken.
final class ErinnerungMerken extends Befehl<void> {
  const ErinnerungMerken({
    required this.erinnerungId,
    required this.titel,
    required this.tag,
    required this.ids,
  });

  static ErinnerungMerken aus(Map<String, Object?> w) => ErinnerungMerken(
    erinnerungId: w['erinnerungId']! as String,
    titel: w['titel']! as String,
    tag: DateTime.parse(w['tag']! as String),
    ids: _kennungen(w['ids']),
  );

  final String erinnerungId;
  final String titel;
  final DateTime tag;
  final List<String> ids;

  @override
  String get art => 'erinnerungMerken';

  @override
  Map<String, Object?> get werte => {
    'erinnerungId': erinnerungId,
    'titel': titel,
    'tag': tag.toIso8601String(),
    'ids': ids,
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.merkeErinnerung(
    id: erinnerungId,
    titel: titel,
    tag: tag,
    assetIds: ids,
  );
}

/// Eine gemerkte Erinnerung vergessen.
final class ErinnerungVergessen extends Befehl<void> {
  const ErinnerungVergessen(this.erinnerungId);

  static ErinnerungVergessen aus(Map<String, Object?> w) =>
      ErinnerungVergessen(w['erinnerungId']! as String);

  final String erinnerungId;

  @override
  String get art => 'erinnerungVergessen';

  @override
  Map<String, Object?> get werte => {'erinnerungId': erinnerungId};

  @override
  Future<void> anwenden(AppDatabase db) => db.vergissErinnerung(erinnerungId);
}

/// Ein Land oder einen Ort auf der Weltkarte markieren.
final class OrtsmarkeSetzen extends Befehl<void> {
  OrtsmarkeSetzen(Insertable<OrtsmarkenData> marke)
    : marke = _zeileAlsWerte(marke);

  const OrtsmarkeSetzen._(this.marke);

  static OrtsmarkeSetzen aus(Map<String, Object?> w) =>
      OrtsmarkeSetzen._(_abbildung(w['marke']));

  final Map<String, Object?> marke;

  @override
  String get art => 'ortsmarkeSetzen';

  @override
  Map<String, Object?> get werte => {'marke': marke};

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setzeOrtsmarke(_zeileAus(db.ortsmarken, marke));
}

/// Eine Markierung auf der Weltkarte entfernen.
final class OrtsmarkeLoeschen extends Befehl<void> {
  const OrtsmarkeLoeschen(this.markenart, this.schluessel);

  static OrtsmarkeLoeschen aus(Map<String, Object?> w) =>
      OrtsmarkeLoeschen(w['markenart']! as String, w['schluessel']! as String);

  final String markenart;
  final String schluessel;

  @override
  String get art => 'ortsmarkeLoeschen';

  @override
  Map<String, Object?> get werte => {
    'markenart': markenart,
    'schluessel': schluessel,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.loescheOrtsmarke(markenart, schluessel);
}

/// Einen eigenen Ort anlegen oder ändern (#542) – mit Mittelpunkt, Radius
/// und den Schaltern Privatzone und Zuhause. Trägt er „Zuhause“, verliert
/// jeder andere Ort das Zeichen.
final class EigenenOrtSpeichern extends Befehl<void> {
  const EigenenOrtSpeichern({
    required this.ortId,
    required this.name,
    required this.breite,
    required this.laenge,
    required this.radiusM,
    required this.angelegtAm,
    this.privatzone = false,
    this.zuhause = false,
  });

  /// Derselbe Ort als Befehl – für „Rückgängig“ nach Ändern oder Löschen.
  factory EigenenOrtSpeichern.von(EigenerOrtData o) => EigenenOrtSpeichern(
    ortId: o.id,
    name: o.name,
    breite: o.breite,
    laenge: o.laenge,
    radiusM: o.radiusM,
    angelegtAm: o.angelegtAm,
    privatzone: o.privatzone,
    zuhause: o.zuhause,
  );

  static EigenenOrtSpeichern aus(Map<String, Object?> w) {
    final breite = (w['breite']! as num).toDouble();
    final laenge = (w['laenge']! as num).toDouble();
    final radius = (w['radiusM']! as num).toDouble();
    // Auch aus dem Browser: Ein Kreis ausserhalb der Erde oder ohne
    // Ausdehnung wäre ein Ort, in dem nie etwas liegt.
    if (breite.abs() > 90 || laenge.abs() > 180 || !(radius > 0)) {
      throw const FormatException('Ort ausserhalb der Karte');
    }
    return EigenenOrtSpeichern(
      ortId: w['ortId']! as String,
      name: w['name']! as String,
      breite: breite,
      laenge: laenge,
      radiusM: radius,
      angelegtAm: DateTime.parse(w['angelegtAm']! as String),
      privatzone: w['privatzone'] as bool? ?? false,
      zuhause: w['zuhause'] as bool? ?? false,
    );
  }

  final String ortId;
  final String name;
  final double breite;
  final double laenge;
  final double radiusM;
  final DateTime angelegtAm;
  final bool privatzone;
  final bool zuhause;

  @override
  String get art => 'eigenenOrtSpeichern';

  @override
  Map<String, Object?> get werte => {
    'ortId': ortId,
    'name': name,
    'breite': breite,
    'laenge': laenge,
    'radiusM': radiusM,
    'angelegtAm': angelegtAm.toUtc().toIso8601String(),
    'privatzone': privatzone,
    'zuhause': zuhause,
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.speichereEigenenOrt(
    EigeneOrteCompanion.insert(
      id: ortId,
      name: name,
      breite: breite,
      laenge: laenge,
      radiusM: radiusM,
      angelegtAm: angelegtAm,
      privatzone: Value(privatzone),
      zuhause: Value(zuhause),
    ),
  );
}

/// Einen eigenen Ort löschen (#542). Die Fotos darin bleiben, wie sie sind
/// – der Ort hat an ihnen nichts geändert.
final class EigenenOrtLoeschen extends Befehl<void> {
  const EigenenOrtLoeschen(this.ortId);

  static EigenenOrtLoeschen aus(Map<String, Object?> w) =>
      EigenenOrtLoeschen(w['ortId']! as String);

  final String ortId;

  @override
  String get art => 'eigenenOrtLoeschen';

  @override
  Map<String, Object?> get werte => {'ortId': ortId};

  @override
  Future<void> anwenden(AppDatabase db) => db.loescheEigenenOrt(ortId);
}

/// Alle Entwicklungseinstellungen einer Aufnahme verwerfen.
final class EntwicklungZuruecksetzen extends Befehl<void> {
  const EntwicklungZuruecksetzen(this.id);

  static EntwicklungZuruecksetzen aus(Map<String, Object?> w) =>
      EntwicklungZuruecksetzen(w['id']! as String);

  final String id;

  @override
  String get art => 'entwicklungZuruecksetzen';

  @override
  Map<String, Object?> get werte => {'id': id};

  @override
  Future<void> anwenden(AppDatabase db) => db.resetDevelopSettings(id);
}

/// Eine Entwicklung speichern: die Regler und wo das gerenderte Bild
/// liegt. Die Datei selbst geht vorher ihren eigenen Weg (in einer
/// verbundenen Bibliothek zum Server, siehe `StoragePaths.abgelegt`);
/// der Befehl trägt nur ihren Pfad – wie bei jeder anderen Aufnahme auch.
final class EntwicklungsvarianteSpeichern extends Befehl<void> {
  const EntwicklungsvarianteSpeichern(this.variante, {this.aktivierenBeiStand});
  final DevelopVariantData variante;
  final String? aktivierenBeiStand;
  static EntwicklungsvarianteSpeichern aus(Map<String, Object?> w) =>
      EntwicklungsvarianteSpeichern(
        DevelopVariantData.fromJson(
          _abbildung(w['variante']).cast<String, dynamic>(),
        ),
        aktivierenBeiStand: w['aktivierenBeiStand'] as String?,
      );
  @override
  String get art => 'entwicklungsvarianteSpeichern';
  @override
  Map<String, Object?> get werte => {
    'variante': variante.toJson(),
    if (aktivierenBeiStand != null) 'aktivierenBeiStand': aktivierenBeiStand,
  };
  @override
  Future<void> anwenden(AppDatabase db) => db.transaction(() async {
    if (aktivierenBeiStand != null &&
        await db.entwicklungsBasis(variante.assetId) != aktivierenBeiStand) {
      throw StateError('pv_offline_konflikt');
    }
    await db.varianteSpeichern(variante);
    if (aktivierenBeiStand != null) {
      await db.varianteAktivieren(
        variante.assetId,
        variante.id,
        erwarteterStand: aktivierenBeiStand,
      );
    }
  });
}

final class EntwicklungsvarianteAktivieren extends Befehl<void> {
  const EntwicklungsvarianteAktivieren(
    this.assetId,
    this.id, {
    this.erwarteterStand,
  });
  final String assetId, id;
  final String? erwarteterStand;
  static EntwicklungsvarianteAktivieren aus(Map<String, Object?> w) =>
      EntwicklungsvarianteAktivieren(
        w['assetId'] as String,
        w['id'] as String,
        erwarteterStand: w['erwarteterStand'] as String?,
      );
  @override
  String get art => 'entwicklungsvarianteAktivieren';
  @override
  Map<String, Object?> get werte => {
    'assetId': assetId,
    'id': id,
    if (erwarteterStand != null) 'erwarteterStand': erwarteterStand,
  };
  @override
  Future<void> anwenden(AppDatabase db) =>
      db.varianteAktivieren(assetId, id, erwarteterStand: erwarteterStand);
}

final class EntwicklungsvarianteEntfernen extends Befehl<void> {
  const EntwicklungsvarianteEntfernen(this.assetId, this.id);
  final String assetId, id;
  static EntwicklungsvarianteEntfernen aus(Map<String, Object?> w) =>
      EntwicklungsvarianteEntfernen(w['assetId'] as String, w['id'] as String);
  @override
  String get art => 'entwicklungsvarianteEntfernen';
  @override
  Map<String, Object?> get werte => {'assetId': assetId, 'id': id};
  @override
  Future<void> anwenden(AppDatabase db) => db.varianteEntfernen(assetId, id);
}

final class EntwicklungSpeichern extends Befehl<void> {
  EntwicklungSpeichern(
    this.id,
    Insertable<DevelopSettingsData> einstellungen,
    this.pfad,
  ) : einstellungen = _zeileAlsWerte(einstellungen);

  const EntwicklungSpeichern._(this.id, this.einstellungen, this.pfad);

  static EntwicklungSpeichern aus(Map<String, Object?> w) =>
      EntwicklungSpeichern._(
        w['id']! as String,
        _abbildung(w['einstellungen']),
        w['pfad']! as String,
      );

  final String id;
  final Map<String, Object?> einstellungen;

  /// Der relative Pfad des gerenderten Bilds (`developed/<id>.jpg`).
  final String pfad;

  @override
  String get art => 'entwicklungSpeichern';

  @override
  Map<String, Object?> get werte => {
    'id': id,
    'einstellungen': einstellungen,
    'pfad': pfad,
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.saveDevelopResult(
    id,
    settings: _zeileAus(db.developSettings, einstellungen),
    developedRelativePath: pfad,
  );
}

/// Das Ergebnis einer KI-Restaurierung oder des KI-Entrauschens eintragen
/// (#284). Wie bei [EntwicklungSpeichern] geht die Datei vorher ihren
/// eigenen Weg; der Befehl trägt nur ihren Pfad. Bis 3.52 lief das am
/// Server vorbei: Handy und Browser sahen eine Restaurierung vom Rechner
/// nie.
final class RestaurierungSpeichern extends Befehl<void> {
  const RestaurierungSpeichern(this.id, this.pfad);

  static RestaurierungSpeichern aus(Map<String, Object?> w) =>
      RestaurierungSpeichern(w['id']! as String, w['pfad']! as String);

  final String id;

  /// Der relative Pfad des Ergebnisses (`restored/<id>-<zeit>.jpg`).
  final String pfad;

  @override
  String get art => 'restaurierungSpeichern';

  @override
  Map<String, Object?> get werte => {'id': id, 'pfad': pfad};

  @override
  Future<void> anwenden(AppDatabase db) => db.setzeRestauriert(id, pfad);
}

/// Eine Restaurierung zurücknehmen; das Foto zeigt wieder die
/// Entwicklung oder das Original.
final class RestaurierungZuruecksetzen extends Befehl<void> {
  const RestaurierungZuruecksetzen(this.id);

  static RestaurierungZuruecksetzen aus(Map<String, Object?> w) =>
      RestaurierungZuruecksetzen(w['id']! as String);

  final String id;

  @override
  String get art => 'restaurierungZuruecksetzen';

  @override
  Map<String, Object?> get werte => {'id': id};

  @override
  Future<void> anwenden(AppDatabase db) => db.verwirfRestaurierung(id);
}

/// Die Regler einer Maske ändern (ihre Form bleibt).
final class MaskeneinstellungAendern extends Befehl<void> {
  MaskeneinstellungAendern(this.maskeId, Insertable<DevelopMaskData> aenderung)
    : aenderung = _zeileAlsWerte(aenderung);

  const MaskeneinstellungAendern._(this.maskeId, this.aenderung);

  static MaskeneinstellungAendern aus(Map<String, Object?> w) =>
      MaskeneinstellungAendern._(
        w['maskeId']! as int,
        _abbildung(w['aenderung']),
      );

  final int maskeId;
  final Map<String, Object?> aenderung;

  @override
  String get art => 'maskeneinstellungAendern';

  @override
  Map<String, Object?> get werte => {
    'maskeId': maskeId,
    'aenderung': aenderung,
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.updateDevelopMaskAdjustments(
    maskeId,
    _zeileAus(db.developMasks, aenderung),
  );
}

/// Eine neue Maske für [assetId] (#109). Erst liegt die Datei unter
/// [pfad] – im verbundenen Betrieb schon am Server –, dann kommt der
/// Befehl, der auf sie zeigt. Die Kennung zieht der Befehl selbst (#107),
/// damit ein späteres Ändern oder Löschen auf dem Server dieselbe Maske
/// trifft.
final class MaskeAnlegen extends Befehl<void> {
  MaskeAnlegen(
    this.assetId,
    this.pfad,
    this.name, {
    this.form,
    int? id,
    DateTime? angelegt,
  }) : id = id ?? _neueZahlkennung(),
       angelegt = angelegt ?? DateTime.now();

  static MaskeAnlegen aus(Map<String, Object?> w) => MaskeAnlegen(
    w['assetId']! as String,
    w['pfad']! as String,
    w['name']! as String,
    form: w['form'] as String?,
    id: w['id']! as int,
    angelegt: DateTime.parse(w['angelegt']! as String),
  );

  final int id;
  final String assetId;
  final String pfad;
  final String name;

  /// Die Form als JSON ([MaskShapeDefinition]) – `null` bei einer Maske aus
  /// der KI-Auswahl oder der Tiefenkarte.
  final String? form;
  final DateTime angelegt;

  @override
  String get art => 'maskeAnlegen';

  @override
  Map<String, Object?> get werte => {
    'id': id,
    'assetId': assetId,
    'pfad': pfad,
    'name': name,
    'form': form,
    'angelegt': angelegt.toUtc().toIso8601String(),
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.createDevelopMask(
    DevelopMasksCompanion.insert(
      id: Value(id),
      assetId: assetId,
      maskRelativePath: pfad,
      label: name,
      createdAt: angelegt,
      shapeDefinitionJson: Value(form),
    ),
  );
}

/// Eine Vektormaske neu gezeichnet (#109): die neue [form] und die Datei
/// dazu – unter einem neuen [pfad], damit verbundene Geräte nicht die alte
/// vorhalten (wie #258).
final class MaskenformAendern extends Befehl<void> {
  const MaskenformAendern(this.maskeId, this.form, this.pfad);

  static MaskenformAendern aus(Map<String, Object?> w) => MaskenformAendern(
    w['maskeId']! as int,
    w['form']! as String,
    w['pfad']! as String,
  );

  final int maskeId;
  final String form;
  final String pfad;

  @override
  String get art => 'maskenformAendern';

  @override
  Map<String, Object?> get werte => {
    'maskeId': maskeId,
    'form': form,
    'pfad': pfad,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.updateDevelopMaskShape(maskeId, form, pfad: pfad);
}

/// Eine Maske weg (#109). Ihre Datei räumt jedes Gerät bei sich selbst.
final class MaskeLoeschen extends Befehl<void> {
  const MaskeLoeschen(this.maskeId);

  static MaskeLoeschen aus(Map<String, Object?> w) =>
      MaskeLoeschen(w['maskeId']! as int);

  final int maskeId;

  @override
  String get art => 'maskeLoeschen';

  @override
  Map<String, Object?> get werte => {'maskeId': maskeId};

  @override
  Future<void> anwenden(AppDatabase db) => db.deleteDevelopMask(maskeId);
}

/// Ein Video zugeschnitten (#109): von [start] bis [ende] Sekunden, das
/// Ergebnis unter [pfad] – erst die Datei, dann der Befehl.
final class SchnittSpeichern extends Befehl<void> {
  const SchnittSpeichern(this.assetId, this.start, this.ende, this.pfad);

  static SchnittSpeichern aus(Map<String, Object?> w) => SchnittSpeichern(
    w['assetId']! as String,
    (w['start']! as num).toDouble(),
    (w['ende']! as num).toDouble(),
    w['pfad']! as String,
  );

  final String assetId;
  final double start;
  final double ende;
  final String pfad;

  @override
  String get art => 'schnittSpeichern';

  @override
  Map<String, Object?> get werte => {
    'assetId': assetId,
    'start': start,
    'ende': ende,
    'pfad': pfad,
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.saveVideoTrim(
    assetId,
    startSeconds: start,
    endSeconds: ende,
    trimmedRelativePath: pfad,
  );
}

/// Ein Video bearbeitet (#542): geschnitten von [start] bis [ende] und
/// dazu gedreht, ohne Ton, im Ausschnitt, im Tempo oder beruhigt –
/// [bearbeitung] ist `Videobearbeitung.json`. Das Ergebnis liegt wie bei
/// [SchnittSpeichern] unter [pfad], erst die Datei, dann der Befehl.
///
/// Ein eigener Befehl statt eines weiteren Feldes an [SchnittSpeichern]:
/// Eine ältere Fassung kennte das Feld nicht und speicherte still nur den
/// Schnitt (siehe [Befehl.art]).
final class VideobearbeitungSpeichern extends Befehl<void> {
  const VideobearbeitungSpeichern(
    this.assetId,
    this.start,
    this.ende,
    this.pfad,
    this.bearbeitung,
  );

  static VideobearbeitungSpeichern aus(Map<String, Object?> w) =>
      VideobearbeitungSpeichern(
        w['assetId']! as String,
        (w['start']! as num).toDouble(),
        (w['ende']! as num).toDouble(),
        w['pfad']! as String,
        w['bearbeitung'] as String?,
      );

  final String assetId;
  final double start;
  final double ende;
  final String pfad;
  final String? bearbeitung;

  @override
  String get art => 'videobearbeitungSpeichern';

  @override
  Map<String, Object?> get werte => {
    'assetId': assetId,
    'start': start,
    'ende': ende,
    'pfad': pfad,
    'bearbeitung': bearbeitung,
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.saveVideoTrim(
    assetId,
    startSeconds: start,
    endSeconds: ende,
    trimmedRelativePath: pfad,
    bearbeitungJson: bearbeitung,
  );
}

/// Ein Video wieder ganz (#109).
final class SchnittZuruecksetzen extends Befehl<void> {
  const SchnittZuruecksetzen(this.assetId);

  static SchnittZuruecksetzen aus(Map<String, Object?> w) =>
      SchnittZuruecksetzen(w['assetId']! as String);

  final String assetId;

  @override
  String get art => 'schnittZuruecksetzen';

  @override
  Map<String, Object?> get werte => {'assetId': assetId};

  @override
  Future<void> anwenden(AppDatabase db) => db.resetVideoTrim(assetId);
}
