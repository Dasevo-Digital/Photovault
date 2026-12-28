import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:kern/abgleich/verbindung.dart';

import 'geteilte_alben.dart';
import 'l10n/teilen_texte.dart';

// Neues von der Familie (#721) – wie im Browser (web/app.js,
// zeigeNeuigkeiten): Über den Alben je Ort und Tag eine Karte mit dem, was
// seit dem letzten Blick neu ist – in Alben, die andere mit diesem Konto
// teilen, in Bibliotheken, die es sehen darf, und in den eigenen Alben, in
// denen andere etwas tun. Ein Tippen öffnet den Ort; das Öffnen markiert
// ihn als gesehen. Was das Konto heute nicht mehr sehen darf, schickt der
// Server gar nicht erst.

String _k(String s) => Uri.encodeComponent(s);

/// Eine Karte: was an einem Ort an einem Tag neu ist.
class Neuigkeit {
  const Neuigkeit({
    required this.ort,
    required this.art,
    required this.ziel,
    required this.name,
    required this.zuletzt,
    this.besitzer,
    this.fotos = 0,
    this.kommentare = 0,
    this.gefaellt = 0,
    this.beschriftungen = 0,
    this.neuGeteilt = false,
    this.zeitkapsel = false,
    this.von = const [],
    this.kommentar,
    this.bilder = const [],
  });

  factory Neuigkeit.aus(Map<String, Object?> j) {
    int zahl(String k) => (j[k] as num?)?.toInt() ?? 0;
    return Neuigkeit(
      ort: '${j['ort']}',
      art: '${j['art']}',
      ziel: '${j['ziel']}',
      name: '${j['name'] ?? ''}',
      besitzer: j['besitzer'] as String?,
      zuletzt:
          DateTime.tryParse('${j['zuletzt']}')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      fotos: zahl('fotos'),
      kommentare: zahl('kommentare'),
      gefaellt: zahl('gefaellt'),
      beschriftungen: zahl('beschriftungen'),
      neuGeteilt: j['neuGeteilt'] == true,
      zeitkapsel: j['zeitkapsel'] == true,
      von: [for (final n in (j['von'] as List? ?? const [])) '$n'],
      kommentar: switch (j['kommentar']) {
        {'name': final n, 'text': final t} => ('$n', '$t'),
        _ => null,
      },
      bilder: [
        for (final b in (j['bilder'] as List? ?? const []))
          if (b case {'id': final String id}) (id, b['stand'] as String?),
      ],
    );
  }

  /// `geteilt:<Teilung>`, `partner:<Konto>` oder `album:<Album>`.
  final String ort;

  /// `geteilt`, `partner` oder `album` (ein eigenes).
  final String art;

  /// Die Teilung, das Konto oder das eigene Album.
  final String ziel;
  final String name;
  final String? besitzer;
  final DateTime zuletzt;
  final int fotos;
  final int kommentare;
  final int gefaellt;
  final int beschriftungen;
  final bool neuGeteilt;
  final bool zeitkapsel;
  final List<String> von;

  /// Der jüngste Kommentar: wer und was.
  final (String, String)? kommentar;

  /// Kennung und Stand je Bild.
  final List<(String, String?)> bilder;
}

/// Was `GET /api/v1/neuigkeiten` sagt. [stand] geht mit „Alles gesehen“
/// zurück (siehe [neuigkeitenGesehen]); ein älterer Server schickt keinen.
typedef Neuigkeiten = ({
  List<Neuigkeit> karten,
  Map<String, int> orte,
  String? stand,
});

final _gemerkt = Expando<(DateTime, Future<Neuigkeiten?>)>();

/// Zählt hoch, sobald etwas als gesehen gilt – Karten und Marken hören
/// darauf und fragen neu.
final neuigkeitenStand = ValueNotifier<int>(0);

/// Das Neue für das Konto hinter [v] – `null` bei einem Server, der es
/// nicht kennt. Die Karten und die Marken an den geteilten Alben fragen
/// im selben Augenblick: Sie bekommen dieselbe Antwort.
Future<Neuigkeiten?> holeNeuigkeiten(Serververbindung v) {
  final g = _gemerkt[v];
  if (g != null &&
      DateTime.now().difference(g.$1) < const Duration(seconds: 2)) {
    return g.$2;
  }
  Future<Neuigkeiten?> frage() async {
    try {
      // Die Karten je Tag in der Ortszeit des Geräts (Minuten vor UTC).
      final d = await v.hole(
        'api/v1/neuigkeiten',
        parameter: {'versatz': '${DateTime.now().timeZoneOffset.inMinutes}'},
      );
      return (
        karten: [
          for (final x in (d['karten'] as List? ?? const []))
            Neuigkeit.aus((x as Map).cast<String, Object?>()),
        ],
        orte: {
          for (final MapEntry(:key, :value)
              in ((d['orte'] as Map?) ?? const {}).entries)
            if (value is num) '$key': value.toInt(),
        },
        stand: d['stand'] is String ? d['stand'] as String : null,
      );
    } on Serverfehler catch (f) {
      if (f.status == 404) return null;
      rethrow;
    }
  }

  final f = frage();
  _gemerkt[v] = (DateTime.now(), f);
  // Ein Fehler soll beim nächsten Blick neu gefragt werden.
  f.catchError((Object _) {
    _gemerkt[v] = null;
    return null;
  });
  return f;
}

/// [orte] gelten als gesehen; `*` für alles. Offline bleibt es neu – beim
/// nächsten Mal.
///
/// [stand] ist der aus der Abfrage, deren Karten „Alles gesehen“ meint
/// ([Neuigkeiten.stand]): Der Server markiert nur bis dahin, was danach
/// kam, bleibt neu. Ohne ihn markiert er bis jetzt – richtig für einen
/// Ort, den die App gerade öffnet und ganz zeigt.
Future<void> neuigkeitenGesehen(
  Serververbindung? v,
  List<String> orte, {
  String? stand,
}) async {
  if (v == null || orte.isEmpty) return;
  try {
    await v.anfrage(
      'POST',
      'api/v1/neuigkeiten/gesehen',
      kopf: const {'content-type': 'application/json'},
      inhalt: utf8.encode(jsonEncode({'orte': orte, 'stand': ?stand})),
    );
  } on KeineVerbindung {
    return;
  }
  _gemerkt[v] = null;
  neuigkeitenStand.value++;
}

/// Über den Alben: „Neues von der Familie“ – oder nichts, solange es
/// nichts Neues gibt. [oeffne] führt in ein eigenes Album (die Apps zeigen
/// es selbst). Ein Server ohne Neuigkeiten bekommt die Karte der neuen
/// Beiträge ([NeueBeitraege]) wie bisher.
class NeuesVonDerFamilie extends StatefulWidget {
  const NeuesVonDerFamilie({
    super.key,
    required this.zugang,
    required this.oeffne,
  });

  /// `null` ohne Server.
  final Teilungszugang? zugang;
  final Future<void> Function(String albumId, String name) oeffne;

  /// So viele Karten zeigt der Abschnitt, bevor er „weitere“ anbietet.
  static const zuerst = 5;

  @override
  State<NeuesVonDerFamilie> createState() => _NeuesVonDerFamilieState();
}

class _NeuesVonDerFamilieState extends State<NeuesVonDerFamilie> {
  List<Neuigkeit> _karten = const [];

  /// Der Stand der Abfrage hinter [_karten].
  String? _stand;

  /// Kennt der Server keine Neuigkeiten, die alte Karte.
  var _alt = false;
  var _alle = false;

  @override
  void initState() {
    super.initState();
    neuigkeitenStand.addListener(_lade);
    _lade();
  }

  @override
  void dispose() {
    neuigkeitenStand.removeListener(_lade);
    super.dispose();
  }

  Future<void> _lade() async {
    final v = widget.zugang?.verbindung;
    if (v == null) return;
    try {
      final n = await holeNeuigkeiten(v);
      if (!mounted) return;
      setState(() {
        _alt = n == null;
        _karten = n?.karten ?? const [];
        _stand = n?.stand;
      });
    } on KeineVerbindung {
      // Offline: beim nächsten Öffnen.
    } on Serverfehler {
      // Bleibt, wie es war.
    }
  }

  Future<void> _oeffne(Neuigkeit n) async {
    final z = widget.zugang;
    if (z == null) return;
    final v = z.verbindung;
    final navigator = Navigator.of(context);
    switch (n.art) {
      case 'geteilt':
        await neuigkeitenGesehen(v, [n.ort]);
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => GeteiltesAlbumSeite(
              zugang: z,
              album: GeteiltesAlbum(
                id: n.ziel,
                name: n.name,
                besitzer: n.besitzer ?? '',
                beitragen: false,
                anzahl: 0,
              ),
            ),
          ),
        );
      case 'partner':
        await neuigkeitenGesehen(v, [n.ort]);
        // Wie die Kachel unter „Geteilt mit mir“: mit dem Schalter für
        // die eigene Zeitleiste, wie er steht.
        GeteiltesAlbum? bibliothek;
        try {
          final p = await v.hole('api/v1/partner');
          for (final x in (p['mitMir'] as List? ?? const [])) {
            if (x case {'konto': final konto} when '$konto' == n.ziel) {
              bibliothek = GeteiltesAlbum.partner(x.cast<String, Object?>());
            }
          }
        } on Object {
          // Dann eben ohne den Stand des Schalters.
        }
        bibliothek ??= GeteiltesAlbum.partner({
          'konto': n.ziel,
          'name': n.name,
        });
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PartnerBibliothekSeite(zugang: z, bibliothek: bibliothek!),
          ),
        );
      default:
        await neuigkeitenGesehen(v, [n.ort]);
        // Auch die Beiträge darin sind gesehen (#295).
        await beitraegeGesehen(v, n.ziel);
        await widget.oeffne(n.ziel, n.name);
    }
    await _lade();
  }

  String _was(TeilenTexte t, Neuigkeit n) => [
    if (n.zeitkapsel)
      t.neuesZeitkapsel
    else if (n.neuGeteilt)
      n.art == 'partner' ? t.neuesNeuFreigegeben : t.neuesNeuGeteilt,
    if (n.fotos > 0) t.neuesFotos(n.fotos),
    if (n.kommentare > 0) t.neuesKommentare(n.kommentare),
    if (n.gefaellt > 0) t.neuesGefaellt(n.gefaellt),
    if (n.beschriftungen > 0) t.neuesBeschriftungen(n.beschriftungen),
  ].join(' · ');

  Widget _bild(BuildContext context, Neuigkeit n) {
    final farben = Theme.of(context).colorScheme;
    final flaeche = ColoredBox(
      color: farben.surfaceContainerHighest,
      child: Icon(
        n.art == 'album' ? Icons.photo_album_outlined : Icons.groups_outlined,
        color: farben.onSurfaceVariant,
      ),
    );
    final z = widget.zugang!;
    final erstes = n.bilder.firstOrNull;
    final ImageProvider? bild = switch ((n.art, erstes)) {
      (_, null) => null,
      ('geteilt', (final id, final stand)?) => GeteiltesAlbum(
        id: n.ziel,
        name: n.name,
        besitzer: n.besitzer ?? '',
        beitragen: false,
        anzahl: 0,
      ).bild(z.verbindung, z.ablage, id, 'miniatur', stand),
      ('partner', (final id, final stand)?) => GeteiltesAlbum.partner({
        'konto': n.ziel,
        'name': n.name,
      }).bild(z.verbindung, z.ablage, id, 'miniatur', stand),
      (_, (final id, final stand)?) => FernBild(
        z.verbindung,
        'api/v1/aufnahmen/${_k(id)}/miniatur'
        '${stand == null ? '' : '?v=${_k(stand)}'}',
      ),
    };
    return SizedBox.square(
      dimension: 56,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: bild == null
            ? flaeche
            : Image(
                image: ResizeImage(
                  bild,
                  width: (56 * MediaQuery.devicePixelRatioOf(context)).ceil(),
                ),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => flaeche,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = widget.zugang;
    if (z == null) return const SliverToBoxAdapter(child: SizedBox.shrink());
    if (_alt) {
      return NeueBeitraege(verbindung: z.verbindung, oeffne: widget.oeffne);
    }
    if (_karten.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final t = teilenTexte(context);
    final klein = Theme.of(context).textTheme.bodySmall;
    final datum = MaterialLocalizations.of(context);
    final gezeigt = _alle
        ? _karten
        : _karten.take(NeuesVonDerFamilie.zuerst).toList();
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.neuesTitel,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () => neuigkeitenGesehen(z.verbindung, [
                        '*',
                      ], stand: _stand),
                      child: Text(t.neuesAllesGesehen),
                    ),
                  ],
                ),
              ),
              for (final n in gezeigt)
                ListTile(
                  leading: _bild(context, n),
                  title: Text(
                    n.art == 'partner'
                        ? t.partnerBibliothekVon(n.name)
                        : n.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_was(t, n)),
                      Text(
                        n.von.isEmpty
                            ? datum.formatMediumDate(n.zuletzt)
                            : t.neuesVon(
                                n.von.join(', '),
                                datum.formatMediumDate(n.zuletzt),
                              ),
                        style: klein,
                      ),
                      if (n.kommentar case (final wer, final text))
                        Text(
                          t.neuesKommentar(wer, text),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: klein,
                        ),
                    ],
                  ),
                  trailing: n.fotos > 0
                      ? Badge(label: Text(t.neuesMarke(n.fotos)))
                      : const Icon(Icons.chevron_right),
                  onTap: () => _oeffne(n),
                ),
              if (!_alle && _karten.length > NeuesVonDerFamilie.zuerst)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: TextButton(
                    onPressed: () => setState(() => _alle = true),
                    child: Text(
                      t.neuesWeitere(
                        _karten.length - NeuesVonDerFamilie.zuerst,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
