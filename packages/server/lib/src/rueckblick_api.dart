import 'dart:convert';

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/laendernamen.dart';
import 'package:kern/services/feiertage.dart';
import 'package:kern/services/jahresende.dart';
import 'package:kern/services/jahresrueckblick.dart';
import 'package:kern/services/kalendertermine.dart';
import 'package:kern/services/rueckblickseite.dart';
import 'package:shelf/shelf.dart';

import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'zeilen_json.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// „Rückblick“ und „Kalender“ für den Browser – dieselben Rechnungen wie am
/// Rechner und auf dem Telefon (rueckblickseite.dart im Kern, Issue #185).
class Rueckblickapi {
  Rueckblickapi(this.bibliotheken, {this.termine});

  final Bibliotheken bibliotheken;

  /// Die Termine eines Kontos aus dem Familienkalender (#763) – sie geben
  /// den Erinnerungen ihren Titel.
  final Future<List<Termin>> Function(String konto)? termine;

  Future<AppDatabase> _db(Request anfrage) async =>
      (await bibliotheken.fuer(kontoVon(anfrage).id)).bibliothek.db;

  /// Der Tag des Browsers (`?heute=JJJJ-MM-TT`), nicht der des Servers:
  /// Um Mitternacht liegt der Server womöglich in einer anderen Zeitzone.
  static DateTime _heute(Request anfrage) {
    final h = DateTime.tryParse(anfrage.url.queryParameters['heute'] ?? '');
    final jetzt = DateTime.now();
    return h == null
        ? DateTime(jetzt.year, jetzt.month, jetzt.day)
        : DateTime(h.year, h.month, h.day);
  }

  static List<Map<String, Object?>> _zeilen(Iterable<AssetData> a) => [
    for (final x in a) zeileAlsJson(Rasterzeile.aus(x)),
  ];

  /// Eine Zahlenzeile des Kerns (#695): `[{"art": "fotos", "anzahl": 12},
  /// …]`. Die Weboberfläche setzt nur noch die Wörter ein – was in der
  /// Zeile steht, ist dieselbe Regel wie am Rechner und auf dem Telefon.
  static List<Map<String, Object?>> _zeile(List<Zahlenteil> teile) => [
    for (final z in teile) {'art': z.art.name, 'anzahl': z.anzahl},
  ];

  static String _tag(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// `GET /api/v1/rueckblick?heute=` → Familientage, Erinnerungen der
  /// letzten zwei Wochen, gemerkte Erinnerungen, die schönsten Reisen und
  /// das Jahr für den Jahresrückblick.
  Future<Response> rueckblick(Request anfrage) async {
    final db = await _db(anfrage);
    final heute = _heute(anfrage);
    final tage = await familientageMitFotos(db, heute: heute);
    final e = await erinnerungsstand(db, heute: heute);
    final titel = Tagestitel(
      await termine?.call(kontoVon(anfrage).id) ?? const [],
    );
    return _json({
      'jahr': jahresrueckblickJahr(heute),
      'familientage': [
        for (final f in tage)
          {
            'art': f.tag.art.name,
            'jahre': f.tag.jahre,
            'inTagen': f.tag.inTagen,
            'verstorben': f.tag.verstorben,
            'rund': f.tag.rund,
            'namen': f.namen,
            'aufnahmen': _zeilen(f.fotos),
          },
      ],
      'gemerkt': [
        for (final g in e.gemerkt)
          if (g.dinge.isNotEmpty)
            {'id': g.e.id, 'titel': g.e.titel, 'aufnahmen': _zeilen(g.dinge)},
      ],
      'letzte': [
        for (final l in e.letzte)
          {
            'kennung': erinnerungsKennung(l.tag, l.jahreHer),
            'tag': _tag(l.tag),
            'jahreHer': l.jahreHer,
            // Der Termin an jenem Tag (#763), wenn der Kalender einen kennt.
            'termin': ?titel.fuer(
              DateTime(l.tag.year - l.jahreHer, l.tag.month, l.tag.day),
            ),
            'aufnahmen': _zeilen(l.dinge),
          },
      ],
      // Das nahe Fest über die Jahre (#605); `null` ausserhalb der Festtage.
      'feiertag': switch (e.feiertag) {
        null => null,
        final f => {
          'art': f.feiertag.name,
          'kennung': feiertagsKennung(f),
          'tag': _tag(feiertagstage(f.feiertag, f.diesesJahr).von),
          'jahre': [
            for (final j in f.jahre)
              {'jahr': j.jahr, 'aufnahmen': _zeilen(j.dinge)},
          ],
        },
      },
      'reisen': [
        for (final r in e.reisen)
          {
            'id': r.reise.id,
            'name': r.reise.name,
            'von': r.reise.von.toIso8601String(),
            'bis': r.reise.bis.toIso8601String(),
            'lieblinge': r.lieblinge,
          },
      ],
    });
  }

  /// `GET /api/v1/jahresrueckblick/<jahr>?sprache=` → Zahlen, Monate,
  /// Auswahl, Personen und Reisen eines Jahres; dazu (Fähigkeit
  /// `jahresrueckblick` in `/api/v1/zustand`) die Höhepunkte (#686), der
  /// Jahresfilm je Monat (#685) und die Monatsbesten für die Collage (#687).
  /// Länder stehen in der [sprache], Tage als `JJJJ-MM-TT`.
  Future<Response> jahresrueckblick(Request anfrage, String jahr) async {
    final j = int.tryParse(jahr);
    if (j == null || j < 1800 || j > 2200) {
      return _json({'fehler': 'jahr'}, status: 400);
    }
    final sprache = anfrage.url.queryParameters['sprache'] == 'en'
        ? 'en'
        : 'de';
    final i = await jahresinhalt(await _db(anfrage), j);
    final z = i.zahlen;
    return _json({
      'jahr': j,
      'fotos': z.fotos,
      'videos': z.videos,
      'tage': z.tage,
      'laender': [for (final l in z.laender) landAnzeige(l, sprache)]..sort(),
      'orte': z.orte.length,
      'jeMonat': z.jeMonat,
      'staerksterMonat': z.staerksterMonat,
      // Für die Schlusskarte des Jahresfilms (#695).
      'zahlenzeile': _zeile(jahreszahlenzeile(z)),
      'auswahl': _zeilen(i.auswahl),
      'personen': [
        for (final p in i.personen)
          {
            'id': p.person.id,
            'name': p.person.name,
            'bild': p.person.coverFaceCropPath,
            'anzahl': p.anzahl,
          },
      ],
      'reisen': [
        for (final r in i.reisen)
          {
            'id': r.id,
            'name': r.name,
            'von': r.von.toIso8601String(),
            'bis': r.bis.toIso8601String(),
          },
      ],
      'hoehepunkte': _hoehepunkte(i.hoehepunkte, z, sprache),
      'film': [
        for (final k in i.film)
          {'monat': k.monat, 'aufnahmen': _zeilen(k.fotos)},
      ],
      'monatsbeste': [
        for (final b in i.monatsbeste)
          {'monat': b.monat, 'aufnahme': zeileAlsJson(Rasterzeile.aus(b.foto))},
      ],
    });
  }

  /// `GET /api/v1/jahresrueckblick/tag/<JJJJ-MM-TT>` → die Aufnahmen des
  /// Tages, die der „Tag mit den meisten Aufnahmen“ zählt (#692):
  /// [aufnahmenDesTages] im Kern, also dieselbe Menge und derselbe
  /// Zeitbegriff wie `hoehepunkte.staerksterTag`, nach Datum.
  Future<Response> jahresrueckblickTag(Request anfrage, String tag) async {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(tag);
    final t = m == null
        ? null
        : DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    // 2026-02-31 wäre sonst still der 3. März.
    if (t == null || _tag(t) != tag || t.year < 1800 || t.year > 2200) {
      return _json({'fehler': 'tag'}, status: 400);
    }
    return _json({
      'tag': tag,
      'aufnahmen': _zeilen(await aufnahmenDesTages(await _db(anfrage), t)),
    });
  }

  /// Die Höhepunkte (#686); was nicht belegt ist, steht als `null` da.
  /// Beim Vorjahr dazu sein Unterschied je Fotos, Videos und Tage zu [z]
  /// und seine Zahlenzeile (#695).
  static Map<String, Object?> _hoehepunkte(
    Jahreshoehepunkte h,
    Jahreszahlen z,
    String sprache,
  ) => {
    'staerksterTag': switch (h.staerksterTag) {
      null => null,
      final t => {'tag': _tag(t.tag), 'fotos': t.fotos, 'videos': t.videos},
    },
    'zumErstenMal': switch (h.zumErstenMal) {
      null => null,
      final e => {
        'laender': [
          for (final l in e.laender)
            {'land': landAnzeige(l.land, sprache), 'tag': _tag(l.tag)},
        ],
        'orte': [
          for (final o in e.orte)
            {
              'ort': o.ort,
              'land': o.land == null ? null : landAnzeige(o.land, sprache),
              'tag': _tag(o.tag),
            },
        ],
      },
    },
    'vorjahr': switch (h.vorjahr) {
      null => null,
      final v => {
        'jahr': v.jahr,
        'fotos': v.fotos,
        'videos': v.videos,
        'tage': v.tage,
        'unterschiede': _zeile(vorjahresunterschiede(z, v)),
        'zahlenzeile': _zeile(vorjahreszeile(v)),
      },
    },
    'person': switch (h.person) {
      null => null,
      final p => {
        'id': p.person.id,
        'name': p.person.name,
        'bild': p.person.coverFaceCropPath,
        'anzahl': p.anzahl,
      },
    },
    'reise': switch (h.reise) {
      null => null,
      final r => {
        'id': r.reise.id,
        'name': r.reise.name,
        'von': r.reise.von.toIso8601String(),
        'bis': r.reise.bis.toIso8601String(),
        'tage': r.tage,
      },
    },
  };

  /// `GET /api/v1/jahresende?heute=JJJJ-MM-TT` → die Karte „Dein Jahr“
  /// für die Startansicht (#684): vom 20.12. bis 31.01. das Jahr, das zu
  /// Ende geht, mit seinen Zahlen und bis zu vier Vorschaubildern; sonst –
  /// oder wenn das Jahr leer ist – `{"jahr": null}`.
  ///
  /// Schlank, weil die Weboberfläche sie bei jedem Start fragt: keine
  /// Höhepunkte, keine Personen, keine Reisen. Ob die Karte weggeklickt
  /// ist, weiss nur der Browser (`localStorage`).
  Future<Response> jahresende(Request anfrage) async {
    final jahr = jahresendeJahr(_heute(anfrage));
    final k = jahr == null ? null : await jahreskarte(await _db(anfrage), jahr);
    if (k == null) return _json({'jahr': null});
    final z = k.zahlen;
    return _json({
      'jahr': k.jahr,
      'fotos': z.fotos,
      'videos': z.videos,
      'tage': z.tage,
      'laender': z.laender.length,
      'orte': z.orte.length,
      // Die Zeile der Karte, wie am Rechner und auf dem Telefon (#695).
      'zahlenzeile': _zeile(jahreszahlenzeile(z)),
      'vorschau': _zeilen(k.vorschau),
    });
  }

  /// Ein Jahr, mit dem DateTime rechnen kann: `/kalender/300000` endete
  /// sonst mit einem ArgumentError als 500.
  static int? _jahr(String text) {
    final j = int.tryParse(text);
    return j == null || j < 1 || j > 9999 ? null : j;
  }

  Map<String, Object?> _feld(Kalenderfeld f) => {
    'nummer': f.nummer,
    'anzahl': f.anzahl,
    if (f.titelbild case final t?)
      'titelbild': zeileAlsJson(Rasterzeile.aus(t)),
  };

  /// `GET /api/v1/kalender` → die Jahre mit Aufnahmen, neueste zuerst.
  Future<Response> jahre(Request anfrage) async => _json({
    'jahre': [
      for (final f in await kalenderjahre(await _db(anfrage))) _feld(f),
    ],
  });

  /// `GET /api/v1/kalender/<jahr>` → die Monate mit Aufnahmen.
  Future<Response> monate(Request anfrage, String jahr) async {
    final j = _jahr(jahr);
    if (j == null) return _json({'fehler': 'jahr'}, status: 400);
    return _json({
      'jahr': j,
      'monate': [
        for (final f in await kalendermonate(await _db(anfrage), j)) _feld(f),
      ],
    });
  }

  /// `GET /api/v1/kalender/<jahr>/<monat>` → die Aufnahmen des Monats,
  /// neueste zuerst.
  Future<Response> monat(Request anfrage, String jahr, String monat) async {
    final j = _jahr(jahr), m = int.tryParse(monat);
    if (j == null || m == null || m < 1 || m > 12) {
      return _json({'fehler': 'monat'}, status: 400);
    }
    return _json({
      'jahr': j,
      'monat': m,
      'aufnahmen': _zeilen(await (await _db(anfrage)).aufnahmenImMonat(j, m)),
    });
  }
}
