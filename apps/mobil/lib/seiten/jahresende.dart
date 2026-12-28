import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/jahresende.dart';
import 'package:kern/services/jahresrueckblick.dart'
    show Jahreszahl, Jahreszahlen, Zahlenteil, jahreszahlenzeile;
import 'package:kern/services/neuester_stand.dart';
import 'package:kern/services/rueckblickseite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:zierbild/bibliothek_eintraege.dart';

import '../bilder.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'rueckblick.dart' show Jahresrueckblick;

/// Wo sich das Telefon merkt, für welche Jahre die Karte „Dein Jahr“
/// weggeklickt ist (#684): je Gerät, neben der Einstellung der App-Sperre.
Future<JahresendeMerker> jahresendeMerkerDesGeraets() async => JahresendeMerker(
  File(
    p.join(
      (await getApplicationSupportDirectory()).path,
      JahresendeMerker.dateiname,
    ),
  ),
);

/// Die Zahlen eines Jahres in einer Zeile – „1.234 Fotos · 56 Videos ·
/// 187 Tage · 5 Länder“. Dieselbe Zeile steht auf der Karte zum
/// Jahresende und auf der Schlusskarte des Jahresfilms (#685); was darin
/// steht, regelt der Kern für alle Oberflächen ([jahreszahlenzeile], #695).
String jahreszahlenZeile(AppTexte t, Jahreszahlen z) =>
    zahlenzeileText(t, jahreszahlenzeile(z));

/// Eine Zahlenzeile des Kerns in Worten.
String zahlenzeileText(AppTexte t, List<Zahlenteil> teile) =>
    [for (final z in teile) zahlwort(t, z.art, z.anzahl)].join(' · ');

/// „1 Foto“, „1.234 Fotos“, „5 Länder“.
String zahlwort(AppTexte t, Jahreszahl art, int n) => switch (art) {
  Jahreszahl.fotos => t.jrFotosAnzahl(n),
  Jahreszahl.videos => t.jrVideosAnzahl(n),
  Jahreszahl.tage => t.jrTageAnzahl(n),
  Jahreszahl.laender => t.jrLaenderAnzahl(n),
};

/// **Die Karte „Dein Jahr 2026“ oben in der Zeitleiste (#684).**
///
/// Der Jahresrückblick steckt unter Bibliothek › Rückblick und sieht das
/// ganze Jahr gleich aus; zum Jahreswechsel, wenn man ihn am ehesten sucht,
/// wies nichts auf ihn hin. Vom 20. Dezember bis zum 31. Januar steht
/// deshalb über dem Streifen „Vor x Jahren“ eine Karte mit den Zahlen und
/// ein paar Fotos des Jahres, das zu Ende geht ([jahresendkarte] im Kern,
/// dieselben Zahlen und derselbe Erinnerungsfilter wie auf der Seite des
/// Rückblicks). Ein Tipp öffnet den [Jahresrueckblick].
///
/// Wer sie wegklickt, sieht sie für dieses Jahr auf diesem Telefon nicht
/// wieder ([JahresendeMerker], eine kleine Datei im Ordner der App); im
/// nächsten Dezember kommt sie für das neue Jahr.
///
/// **Wann sie neu lädt** – wie der Erinnerungsstreifen (#642) über
/// [neuesterStand]: beim Öffnen, bei Änderungen der Bibliothek, die den
/// Rückblick betreffen (neue oder gesperrte Aufnahmen, der
/// Erinnerungsfilter), höchstens einmal je Minute, und wenn ein neuer Tag
/// beginnt – auch beim Zurückkehren aus dem Hintergrund. So erscheint sie
/// am Morgen des 20. Dezember und ist am 1. Februar wieder weg, ohne dass
/// die App neu starten muss.
class JahresendKarte extends StatefulWidget {
  const JahresendKarte({
    super.key,
    required this.sitzung,
    this.heute,
    @visibleForTesting this.uhr = DateTime.now,
    @visibleForTesting this.merker,
  });

  final Sitzung sitzung;

  /// Für Tests; sonst der heutige Tag. Gelesen bei jedem Laden.
  final DateTime? heute;

  /// Die Uhr, wenn [heute] fehlt – für Tests, die den Tageswechsel erleben.
  final DateTime Function() uhr;

  /// Für Tests; sonst die Datei im Ordner der App
  /// ([jahresendeMerkerDesGeraets]).
  final JahresendeMerker? merker;

  @override
  State<JahresendKarte> createState() => _JahresendKarteState();
}

class _JahresendKarteState extends State<JahresendKarte> {
  final _aenderungen = StreamController<void>();
  final _tagPruefen = StreamController<void>();
  late final AppLifecycleListener _lebenslauf;
  late final StreamSubscription<void> _bibliothek;
  late final Stream<Jahreskarte?> _karte = neuesterStand(
    aenderungen: _aenderungen.stream,
    laden: _lade,
    fenster: const Duration(minutes: 1),
    jetzt: () => widget.heute ?? widget.uhr(),
    tagPruefen: _tagPruefen.stream,
  );

  /// Was hier weggeklickt wurde: Die Karte ist sofort weg, auch wenn das
  /// Merken in der Datei scheitert oder noch läuft.
  final _weg = <int>{};

  JahresendeMerker? _merker;

  @override
  void initState() {
    super.initState();
    // Das erste Laden; der Strom hält die Meldung, bis jemand zuhört.
    _aenderungen.add(null);
    // Die erste Meldung ist der Stand beim Abonnieren, keine Änderung.
    // Ein Fehler ist keine Änderung: Er kommt etwa, wenn die Bibliothek
    // beim Abmelden schliesst, solange die Seite noch steht.
    _bibliothek = widget.sitzung.db.erinnerungsAenderungen().skip(1).listen((
      _,
    ) {
      if (!_aenderungen.isClosed) _aenderungen.add(null);
    }, onError: (Object _, StackTrace _) {});
    _lebenslauf = AppLifecycleListener(onResume: () => _tagPruefen.add(null));
  }

  @override
  void dispose() {
    _lebenslauf.dispose();
    unawaited(_bibliothek.cancel());
    unawaited(_aenderungen.close());
    unawaited(_tagPruefen.close());
    super.dispose();
  }

  @override
  void didUpdateWidget(JahresendKarte alt) {
    super.didUpdateWidget(alt);
    if (alt.heute != widget.heute) _tagPruefen.add(null);
  }

  Future<JahresendeMerker?> _holeMerker() async {
    if (_merker case final m?) return m;
    try {
      return _merker = widget.merker ?? await jahresendeMerkerDesGeraets();
    } on Object catch (f) {
      // Ohne Ordner kein Merken – die Karte erscheint dann eben wieder.
      debugPrint('Jahresende: kein Ort zum Merken: $f');
      return null;
    }
  }

  Future<Jahreskarte?> _lade(DateTime heute) async {
    // Ausserhalb des Zeitraums nichts lesen, auch nicht die Datei.
    if (jahresendeJahr(heute) == null) return null;
    final weggeklickt = {...?await (await _holeMerker())?.weggeklickt()};
    return jahresendkarte(
      widget.sitzung.db,
      heute: heute,
      weggeklickt: {...weggeklickt, ..._weg},
    );
  }

  Future<void> _wegklicken(int jahr) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.maybeOf(context);
    setState(() => _weg.add(jahr));
    bote?.showSnackBar(
      SnackBar(
        content: Text(
          t.jahresendeAusgeblendet(t.navBibliothek, t.bibRueckblick),
        ),
      ),
    );
    try {
      await (await _holeMerker())?.wegklicken(jahr);
    } on Object catch (f) {
      debugPrint('Jahresende: nicht gemerkt: $f');
    }
  }

  void _oeffne(int jahr) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Jahresrueckblick(sitzung: widget.sitzung, jahr: jahr),
    ),
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<Jahreskarte?>(
    stream: _karte,
    builder: (context, s) {
      final k = s.data;
      if (k == null || _weg.contains(k.jahr)) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: _Karte(
          sitzung: widget.sitzung,
          karte: k,
          onTap: () => _oeffne(k.jahr),
          onWeg: () => _wegklicken(k.jahr),
        ),
      );
    },
  );
}

class _Karte extends StatelessWidget {
  const _Karte({
    required this.sitzung,
    required this.karte,
    required this.onTap,
    required this.onWeg,
  });

  final Sitzung sitzung;
  final Jahreskarte karte;
  final VoidCallback onTap;
  final VoidCallback onWeg;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final titel = t.rbJahr(karte.jahr);
    final zahlen = jahreszahlenZeile(t, karte.zahlen);
    final text = Theme.of(context).textTheme;
    // Weiss auf dem Verlauf der Rückblick-Farben, hell wie dunkel: Die
    // Karte soll auffallen und sieht in beiden Modi gleich aus.
    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Ein Knopf für Bildschirmleser: Titel, Zahlen und Hinweis in
          // einem Satz, die Fotos sind Schmuck.
          MergeSemantics(
            child: Semantics(
              button: true,
              onTapHint: t.jahresendeOeffnen,
              child: InkWell(
                onTap: onTap,
                child: Ink(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Bibliotheksfarben.rueckblick,
                        Bibliotheksfarben.kalender,
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Rechts Platz für den Knopf zum Ausblenden.
                      Padding(
                        padding: const EdgeInsets.only(right: 36),
                        child: Text(
                          titel,
                          style: text.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (zahlen.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          zahlen,
                          style: text.bodyMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (karte.vorschau.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ExcludeSemantics(
                          child: Row(
                            children: [
                              // Immer vier Plätze: Weniger Fotos stehen
                              // gleich gross links.
                              for (var i = 0; i < 4; i++) ...[
                                if (i > 0) const SizedBox(width: 6),
                                Expanded(
                                  child: i < karte.vorschau.length
                                      ? AspectRatio(
                                          aspectRatio: 1,
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            child: Miniatur(
                                              paths: sitzung.paths,
                                              relativ: karte
                                                  .vorschau[i]
                                                  .thumbnailRelativePath,
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.jahresendeHinweis,
                              style: text.bodySmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const ExcludeSemantics(
                            child: Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton(
              tooltip: t.jahresendeAusblenden,
              color: Colors.white,
              icon: const Icon(Icons.close_rounded),
              onPressed: onWeg,
            ),
          ),
        ],
      ),
    );
  }
}
