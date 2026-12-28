part of '../database.dart';

/// Die Listen zum Durchsehen beim Aufräumen (#723). Der Name steht als
/// `liste` in [AufraeumBehalten] und in den Adressen von Server und Web.
enum Aufraeumliste {
  /// Bildschirmfotos: nach dem Namen ([bildschirmfotonamen]) oder ein PNG
  /// ohne Kameradaten, wie iPhone und iPad sie ablegen.
  bildschirmfotos,

  /// Der Rest von „Empfangen“ (wie der Suchfilter): Bilder und Videos aus
  /// Messengern und Fotos ohne Kameradaten.
  empfangen,

  /// Fotos mit einem Schärfewert unter der Schwelle der Suche
  /// („unscharf“), das unschärfste zuerst.
  unscharf,

  /// Videos, das grösste zuerst.
  grosseVideos,

  /// Ein Monat nach dem anderen, alles darin.
  monat,
}

/// Ein Monat mit Aufnahmen, die beim Durchsehen „Monat für Monat“ noch
/// nicht behalten wurden.
typedef Aufraeummonat = ({int jahr, int monat, int anzahl});

/// Die Listen zum Aufräumen und was dort behalten wurde (#723).
///
/// Angeboten wird nur, was die Zeitleiste zeigt: nichts aus dem Archiv,
/// dem Papierkorb oder dem gesperrten Ordner. Was ins Archiv gelegt wird,
/// fällt so von selbst aus der Liste.
extension AufraeumAbfragen on AppDatabase {
  static String _bedingung(Aufraeumliste liste) => switch (liste) {
    Aufraeumliste.bildschirmfotos => _bildschirmfoto,
    Aufraeumliste.empfangen => '${empfangenSql()} AND NOT $_bildschirmfoto',
    Aufraeumliste.unscharf =>
      "type = 'IMAGE' AND sharpness_score IS NOT NULL "
          'AND sharpness_score <= $blurryScoreThreshold',
    Aufraeumliste.grosseVideos => "type = 'VIDEO'",
    // Wie [aufnahmenImMonat]: Ein Datum, das nur Jahr oder Zeitraum
    // kennt, hat keinen Monat.
    Aufraeumliste.monat =>
      "NOT (datum_von IS NOT NULL AND datum_genauigkeit IN ('jahr', 'zeitraum'))",
  };

  static String _ordnung(Aufraeumliste liste) => switch (liste) {
    Aufraeumliste.unscharf => 'sharpness_score ASC, id',
    Aufraeumliste.grosseVideos => 'file_size_bytes DESC, id',
    _ => 'file_created_at DESC, id',
  };

  static final _bildschirmfoto =
      "(type = 'IMAGE' AND (${[for (final m in bildschirmfotonamen) "lower(original_file_name) LIKE '$m'"].join(' OR ')} "
      "OR ((camera_make IS NULL OR camera_make = '') "
      "AND lower(original_file_name) LIKE '%.png')))";

  static const _nichtBehalten =
      'id NOT IN (SELECT asset_id FROM aufraeum_behalten WHERE liste = ?)';

  /// Was [liste] zum Durchsehen anbietet, höchstens [grenze] Aufnahmen.
  ///
  /// Für [Aufraeumliste.monat] der Monat [jahr]/[monat] (in Ortszeit, wie
  /// die Zeitleiste), sonst bleiben beide leer.
  Future<List<AssetData>> aufraeumliste(
    Aufraeumliste liste, {
    int? jahr,
    int? monat,
    int grenze = 500,
  }) async {
    if (liste == Aufraeumliste.monat) {
      if (jahr == null || monat == null) return const [];
      final behalten = await _behalteneIds(liste);
      return [
        for (final a in await aufnahmenImMonat(jahr, monat))
          if (!behalten.contains(a.id)) a,
      ].take(grenze).toList();
    }
    return customSelect(
      'SELECT * FROM assets WHERE $zeitleisteSichtbar '
      'AND ${_bedingung(liste)} AND $_nichtBehalten '
      'ORDER BY ${_ordnung(liste)} LIMIT ?',
      variables: [Variable<String>(liste.name), Variable<int>(grenze)],
      readsFrom: {assets, aufraeumBehalten},
    ).map((z) => assets.map(z.data)).get();
  }

  /// Wie viele Aufnahmen jede Liste noch anbietet, und ihr Platz in Bytes –
  /// für die Übersicht und den Bibliothekszustand. Für
  /// [Aufraeumliste.monat] alles, was dort noch nicht behalten wurde.
  Future<Map<Aufraeumliste, ({int anzahl, int bytes})>> aufraeumzahlen() async {
    final zahlen = <Aufraeumliste, ({int anzahl, int bytes})>{};
    for (final liste in Aufraeumliste.values) {
      final z = await customSelect(
        'SELECT COUNT(*) AS n, COALESCE(SUM(file_size_bytes), 0) AS b '
        'FROM assets WHERE $zeitleisteSichtbar '
        'AND ${_bedingung(liste)} AND $_nichtBehalten',
        variables: [Variable<String>(liste.name)],
        readsFrom: {assets, aufraeumBehalten},
      ).getSingle();
      zahlen[liste] = (anzahl: z.read<int>('n'), bytes: z.read<int>('b'));
    }
    return zahlen;
  }

  /// Die Monate mit Aufnahmen, die „Monat für Monat“ noch anbietet, der
  /// älteste zuerst.
  ///
  /// In Dart gezählt, mit denselben Grenzen wie [aufnahmenImMonat]: die
  /// Aufnahmezeit in Ortszeit, ein geschätztes Datum (`datum_von`) als
  /// Kalendertag; eines, das nur Jahr oder Zeitraum kennt, hat keinen
  /// Monat.
  Future<List<Aufraeummonat>> aufraeummonate() async {
    final zaehler = <(int, int), int>{};
    for (final z in await customSelect(
      'SELECT datum_von, datum_genauigkeit, file_created_at FROM assets '
      'WHERE $zeitleisteSichtbar AND $_nichtBehalten',
      variables: [Variable<String>(Aufraeumliste.monat.name)],
      readsFrom: {assets, aufraeumBehalten},
    ).get()) {
      final von = z.readNullable<DateTime>('datum_von');
      final DateTime d;
      if (von != null) {
        if (const {
          'jahr',
          'zeitraum',
        }.contains(z.readNullable<String>('datum_genauigkeit'))) {
          continue;
        }
        d = von.toUtc();
      } else {
        d = z.read<DateTime>('file_created_at').toLocal();
      }
      final k = (d.year, d.month);
      zaehler[k] = (zaehler[k] ?? 0) + 1;
    }
    final monate = zaehler.keys.toList()
      ..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return [
      for (final (jahr, monat) in monate)
        (jahr: jahr, monat: monat, anzahl: zaehler[(jahr, monat)]!),
    ];
  }

  Future<Set<String>> _behalteneIds(Aufraeumliste liste) async => {
    for (final z in await (select(
      aufraeumBehalten,
    )..where((t) => t.liste.equals(liste.name))).get())
      z.assetId,
  };

  /// Siehe `AufraeumenBehalten`.
  Future<void> setzeAufraeumBehalten(
    List<String> ids,
    String liste, {
    required bool an,
    required DateTime zeit,
  }) => batch((b) {
    for (final id in ids.toSet()) {
      if (an) {
        b.insert(
          aufraeumBehalten,
          AufraeumBehaltenCompanion.insert(
            assetId: id,
            liste: liste,
            behaltenAm: zeit,
          ),
          mode: InsertMode.insertOrReplace,
        );
      } else {
        b.deleteWhere(
          aufraeumBehalten,
          (t) => t.assetId.equals(id) & t.liste.equals(liste),
        );
      }
    }
  });
}
