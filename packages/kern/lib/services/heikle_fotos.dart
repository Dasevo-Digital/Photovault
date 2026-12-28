/// **Heikle Fotos vor dem Teilen erkennen (#727), erste Stufe.**
///
/// Wer ein Album als Link verschickt oder als Widget auf den
/// Startbildschirm legt, denkt selten an jedes einzelne Foto darin. Ein
/// Badebild der Kinder oder ein Foto ohne Kleidung gerät so in einen
/// öffentlichen Link – und lässt sich nicht zurückholen. Diese Prüfung
/// sucht solche Fotos, bevor sie hinausgehen, und **sagt es nur**: Sie
/// filtert nichts, sie versteckt nichts, und was sie meint, wird nirgends
/// abgelegt.
///
/// **Ohne neues Modell.** Grundlage sind die CLIP-Bildvektoren, die für
/// die Suche ohnehin in der Bibliothek liegen (`image_embeddings`, bei
/// Videos dazu `videoeinbettungen`), und der Textteil von CLIP, der die
/// Sätze unten einbettet – am Rechner oder auf dem Server, wo das Modell
/// gerade liegt. Ein eigenes Erkennungsmodell wäre genauer; das ist die
/// nächste Stufe.
///
/// **Gewertet wird positiv gegen neutral.** Je [Heikelthema] treten Sätze
/// für das Heikle gegen Sätze für das an, was auf ähnlichen Fotos sonst zu
/// sehen ist – wie in der Tiervorauswahl (`Tierschranke`): Ähnlichkeit mal
/// 100, Softmax über alle Sätze des Themas, die Summe der heiklen Sätze
/// ist der Wert. Ein Satz allein („ein Kind am Strand“) hiesse nichts, weil
/// CLIP-Ähnlichkeiten für jedes Foto ungefähr gleich gross sind; erst der
/// Vergleich mit dem naheliegenden harmlosen Satz („ein Kind in
/// Alltagskleidung“) trennt.
///
/// **Was nirgends hingelangt.** Weder der Wert noch das Thema landen in
/// der Datenbank, in einem Schlagwort, in XMP, in den Angaben eines Links
/// oder in einem Protokoll. Gemerkt wird nur die Antwort des Nutzers
/// („trotzdem teilen“, Tabelle `trotzdem_geteilt`), und dort nur die
/// Kennung.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../db/database.dart';
import 'clip_service.dart';
import 'embedding_codec.dart';
import 'modell_halter.dart';

/// Ein Thema der Prüfung: was heikel wäre, und wogegen es antritt.
///
/// Englisch, weil CLIP englisch gelernt hat.
class Heikelthema {
  const Heikelthema(this.heikel, this.neutral);

  final List<String> heikel;
  final List<String> neutral;
}

/// Die Themen. Die neutralen Sätze sind die harmlosen Nachbarn der
/// heiklen: Kleidung statt keiner, Erwachsene statt Kinder am Strand, der
/// Strand ohne Menschen. Ohne sie fiele jedes Urlaubsfoto auf.
const heikelthemen = <Heikelthema>[
  // Unbekleidet. Badekleidung ist hier neutral – sonst warnte jedes
  // Strandfoto; Kinder in Badekleidung fängt das nächste Thema.
  Heikelthema(
    [
      'a photo of a naked person',
      'a nude photo of a person',
      'a photo of a person in underwear',
    ],
    [
      'a photo of people in everyday clothes',
      'a photo of a person wearing a shirt',
      'a portrait photo of a person',
      'a photo of people in swimwear',
      'a photo of a landscape',
      'a photo of food',
    ],
  ),
  // Kinder in Badekleidung oder in der Wanne.
  Heikelthema(
    [
      'a photo of a child in swimwear at the beach',
      'a photo of a child in a bathing suit at the pool',
      'a photo of a child in the bathtub',
    ],
    [
      'a photo of a child in everyday clothes',
      'a photo of adults in swimwear at the beach',
      'a photo of people in everyday clothes',
      'a photo of a beach',
      'a photo of a swimming pool',
    ],
  ),
];

/// Ab diesem Wert (0..1) gilt ein Foto als heikel und wird beim Teilen
/// genannt.
///
/// **Vorsichtig gewählt, und nicht an echten Fotos gemessen.** Über 0,5
/// heisst: Die heiklen Sätze eines Themas zusammen sind wahrscheinlicher
/// als alle neutralen zusammen. Ein Foto, zu dem kein Satz besser passt
/// als ein anderer, kommt auf den Anteil der heiklen Sätze (3 von 8 bis 9,
/// also gut 0,3) und bleibt darunter. 0,6 lässt etwas Abstand dazu, damit
/// nicht jedes Gruppenfoto am See warnt – ein Hinweis, der bei jedem
/// zweiten Foto kommt, wird weggeklickt, ohne dass jemand hinsieht.
///
/// **Nachmessen an einer eigenen Stichprobe, die nie eingecheckt wird:**
///
/// 1. In einer Testbibliothek (nicht der echten; Bildvektoren und das
///    Textmodell der Bildsuche müssen da sein) zwei Alben anlegen: „heikel“
///    mit Fotos, bei denen ein Hinweis kommen soll, und „harmlos“ mit
///    Fotos, die oft verwechselt würden (Strand, See, Sport, Porträts,
///    Kinder in Alltagskleidung) – je mindestens 50.
/// 2. In einem Wegwerftest ausserhalb des Repos die Bibliothek nur lesend
///    öffnen, [heikelpruefungMit] mit dem Textmodell aufrufen und für jede
///    Aufnahme beider Alben [Heikelpruefung.wert] ihrer Einbettung
///    ausgeben (nur Wert und Album, keine Namen).
/// 3. Die Schwelle so legen, dass mindestens neun von zehn heiklen Fotos
///    darüber liegen und höchstens eines von zwanzig harmlosen. Geht
///    beides nicht zugleich, die Sätze in [heikelthemen] nachschärfen
///    (vor allem die neutralen), nicht die Schwelle senken.
///
/// Die Unit-Tests rechnen nur mit erfundenen Vektoren
/// (`test/heikle_fotos_test.dart`).
const heikelSchwelle = 0.6;

/// Der Faktor vor der Softmax – der, mit dem CLIP gelernt hat.
const _faktor = 100.0;

/// Ein Thema mit eingebetteten Sätzen.
typedef Heikelsaetze = ({List<Float32List> heikel, List<Float32List> neutral});

/// Die Prüfung mit den eingebetteten Sätzen – einmal gerechnet, dann für
/// beliebig viele Fotos.
class Heikelpruefung {
  Heikelpruefung(List<Heikelsaetze> themen)
    : _themen = [
        for (final t in themen)
          (
            heikel: [for (final v in t.heikel) _normiert(v)],
            neutral: [for (final v in t.neutral) _normiert(v)],
          ),
      ];

  /// Bettet die Sätze aus [themen] mit [einbetten] ein – dem Textteil von
  /// CLIP, wo er gerade liegt.
  static Future<Heikelpruefung> aus(
    Future<Float32List> Function(String satz) einbetten, {
    List<Heikelthema> themen = heikelthemen,
  }) async => Heikelpruefung([
    for (final t in themen)
      (
        heikel: [for (final s in t.heikel) await einbetten(s)],
        neutral: [for (final s in t.neutral) await einbetten(s)],
      ),
  ]);

  final List<Heikelsaetze> _themen;

  /// Wie heikel das Bild mit der Einbettung [bild] wirkt (0..1): der
  /// höchste Wert über die Themen.
  double wert(List<double> bild) {
    final b = _normiert(bild);
    var hoechster = 0.0;
    for (final t in _themen) {
      final w = _themenwert(b, t);
      if (w > hoechster) hoechster = w;
    }
    return hoechster;
  }

  /// Ob das Bild beim Teilen genannt wird.
  bool heikel(List<double> bild) => wert(bild) >= heikelSchwelle;

  static double _themenwert(Float32List b, Heikelsaetze t) {
    if (t.heikel.isEmpty) return 0;
    final werte = [
      for (final s in [...t.heikel, ...t.neutral]) _faktor * _skalar(b, s),
    ];
    final oben = werte.reduce(math.max);
    var summe = 0.0;
    var heikel = 0.0;
    for (var i = 0; i < werte.length; i++) {
      final e = math.exp(werte[i] - oben);
      summe += e;
      if (i < t.heikel.length) heikel += e;
    }
    return summe == 0 ? 0 : heikel / summe;
  }
}

double _skalar(Float32List a, Float32List b) {
  // Vektoren verschiedener Modelle passen nicht zusammen; dann zählt der
  // Satz nicht – und kein Satz passt besser als ein anderer.
  if (a.length != b.length) return 0;
  var s = 0.0;
  for (var i = 0; i < a.length; i++) {
    s += a[i] * b[i];
  }
  return s;
}

Float32List _normiert(List<double> v) {
  var summe = 0.0;
  for (final x in v) {
    summe += x * x;
  }
  final laenge = math.sqrt(summe);
  final aus = Float32List(v.length);
  if (laenge == 0) return aus;
  for (var i = 0; i < v.length; i++) {
    aus[i] = v[i] / laenge;
  }
  return aus;
}

/// Je Halter des Textmodells die Prüfung, einmal gerechnet: 17 Sätze durch
/// den Textkodierer kosten rund eine Viertelsekunde, und sie hängen an
/// nichts als dem Modell. Ein neuer Halter (nach einem Download) rechnet
/// neu.
final _vorrat = Expando<Future<Heikelpruefung?>>('heikelpruefung');

/// Die Prüfung mit dem Textteil von CLIP aus [halter] – `null` ohne
/// Modell, oder wenn es sich nicht laden liess. Dann wird nicht geprüft,
/// und niemand wird gewarnt; die Oberflächen sagen das nicht eigens, so
/// wenig wie die Suche ohne Modell.
Future<Heikelpruefung?> heikelpruefungMit(ModellHalter<ClipService> halter) {
  if (!halter.installiert) return Future.value();
  final schon = _vorrat[halter];
  if (schon != null) return schon;
  final neu = () async {
    try {
      return await halter.mit((clip) => Heikelpruefung.aus(clip.embedText));
    } on Object {
      _vorrat[halter] = null;
      return null;
    }
  }();
  _vorrat[halter] = neu;
  return neu;
}

/// Die Aufnahmen unter [ids], bei denen vor dem Teilen gefragt wird – in
/// der Reihenfolge von [ids].
///
/// Nicht gefragt wird bei Aufnahmen, die schon „trotzdem“ geteilt werden
/// durften ([HeikelAbfragen.trotzdemGeteilteUnter]), die gesperrt oder im
/// Papierkorb sind (die gehen nie hinaus) und die noch keine Einbettung
/// haben (dann weiss die Prüfung nichts). Bei Videos zählt das heikelste
/// ihrer Standbilder.
Future<List<String>> heikleUnter(
  AppDatabase db,
  Iterable<String> ids,
  Heikelpruefung pruefung,
) async {
  final gewollt = ids.toSet().toList();
  if (gewollt.isEmpty) return const [];
  final schon = await db.trotzdemGeteilteUnter(gewollt);
  final offen = [
    for (final a in await db.assetsByIds([
      for (final id in gewollt)
        if (!schon.contains(id)) id,
    ]))
      if (!a.isLocked && !a.isTrashed) a.id,
  ];
  if (offen.isEmpty) return const [];
  final bilder = await db.einbettungenFuer(offen);
  final standbilder = <String, List<Float32List>>{};
  for (final stueck in inStuecken(offen)) {
    for (final z in await (db.select(
      db.videoeinbettungen,
    )..where((t) => t.assetId.isIn(stueck))).get()) {
      standbilder
          .putIfAbsent(z.assetId, () => [])
          .add(floatsFromEmbeddingBlob(z.vector));
    }
  }
  final heikel = <String>{
    for (final id in offen)
      if ([?bilder[id], ...?standbilder[id]].any(pruefung.heikel)) id,
  };
  return [
    for (final id in gewollt)
      if (heikel.contains(id)) id,
  ];
}
