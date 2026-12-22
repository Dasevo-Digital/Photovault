import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/jahresende.dart';
import 'package:kern/services/neuester_stand.dart';
import 'package:kern/services/rueckblickseite.dart';
import '../l10n/app_localizations.dart';
import '../screens/jahresrueckblick_screen.dart';
import '../services/library_location.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import 'asset_thumbnail_tile.dart';

/// **Die Karte „Dein Jahr“ zum Jahresende (#684)** – oben auf der
/// Zeitleiste vom 20.12. bis zum 31.01. ([jahresendeJahr]), mit den Zahlen
/// des Jahres, ein paar Vorschaubildern und dem Weg in den Rückblick.
///
/// Der Rückblick steckt sonst unter „Entdecken“; zum Jahreswechsel, wenn
/// man ihn sucht, weist diese Karte auf ihn hin. Wer sie wegklickt, sieht
/// sie für dieses Jahr nicht wieder – gemerkt je Gerät im Datenordner
/// ([JahresendeMerker]). Lässt sich die Datei dort nicht lesen, bleibt die
/// Karte weg: Sie käme sonst nach dem Wegklicken bei jedem Start wieder.
///
/// Geladen wird schlank ([jahresendkarte]) und gedrosselt
/// ([neuesterStand]): Während eines Imports meldet die Bibliothek alle
/// paar hundert Millisekunden eine Änderung, die Karte rechnet höchstens
/// alle zehn Sekunden neu. Über Mitternacht und nach dem Aufwachen prüft
/// sie den Tag – am 20.12. erscheint sie, am 01.02. geht sie, ohne Neustart.
/// Ausserhalb des Zeitraums fragt sie weder die Datenbank noch die Datei.
class JahresendeKarte extends StatefulWidget {
  const JahresendeKarte({
    super.key,
    required this.library,
    this.jetzt,
    this.merker,
  });

  final LibraryState library;

  /// Die Uhr – für Tests; sonst [DateTime.now]. Gelesen bei jedem Laden.
  final DateTime Function()? jetzt;

  /// Wo das Wegklicken gemerkt wird – für Tests; sonst die Datei
  /// [JahresendeMerker.dateiname] im Datenordner der App.
  final JahresendeMerker? merker;

  @override
  State<JahresendeKarte> createState() => _JahresendeKarteState();
}

class _JahresendeKarteState extends State<JahresendeKarte> {
  /// Die gemerkten Jahre, einmal gelesen – `null`, wenn es keinen Ort
  /// dafür gibt (dann keine Karte, siehe oben).
  Future<({JahresendeMerker merker, Set<int> jahre})?>? _gemerkt;

  /// In dieser Sitzung weggeklickt – wirkt sofort, auch bevor die Datei
  /// geschrieben ist.
  final Set<int> _weg = {};

  /// Meldet die Rückkehr aus dem Hintergrund, damit der Tag gleich
  /// geprüft wird und nicht erst beim nächsten Minutentakt.
  final _wieder = StreamController<void>.broadcast();
  late final AppLifecycleListener _lebenslauf = AppLifecycleListener(
    onResume: () => _wieder.add(null),
  );

  late final Stream<Jahreskarte?> _karte = neuesterStand(
    aenderungen: widget.library.db.erinnerungsAenderungen(),
    laden: _laden,
    // Jedes Mal vom Widget gelesen: Ein Test stellt die Uhr um.
    jetzt: () => (widget.jetzt ?? DateTime.now)(),
    fenster: const Duration(seconds: 10),
    tagPruefen: _wieder.stream,
  );

  @override
  void initState() {
    super.initState();
    _lebenslauf;
  }

  @override
  void dispose() {
    _lebenslauf.dispose();
    unawaited(_wieder.close());
    super.dispose();
  }

  Future<({JahresendeMerker merker, Set<int> jahre})?> _lies() async {
    try {
      final merker =
          widget.merker ??
          JahresendeMerker(
            File(
              p.join(
                (await LibraryLocation.datenordner()).path,
                JahresendeMerker.dateiname,
              ),
            ),
          );
      return (merker: merker, jahre: await merker.weggeklickt());
    } on Object {
      return null;
    }
  }

  Future<Jahreskarte?> _laden(DateTime heute) async {
    if (jahresendeJahr(heute) == null) return null;
    final gemerkt = await (_gemerkt ??= _lies());
    if (gemerkt == null) return null;
    return jahresendkarte(
      widget.library.db,
      heute: heute,
      weggeklickt: {...gemerkt.jahre, ..._weg},
    );
  }

  Future<void> _wegklicken(int jahr) async {
    setState(() => _weg.add(jahr));
    final gemerkt = await _gemerkt;
    try {
      await gemerkt?.merker.wegklicken(jahr);
    } on FileSystemException {
      // Dann bleibt sie nur in dieser Sitzung weg.
    }
  }

  void _ansehen(BuildContext context, int jahr) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          JahresrueckblickScreen(library: widget.library, jahr: jahr),
    ),
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<Jahreskarte?>(
    stream: _karte,
    builder: (context, schnappschuss) {
      final karte = schnappschuss.data;
      if (schnappschuss.hasError ||
          karte == null ||
          _weg.contains(karte.jahr)) {
        return const SizedBox.shrink();
      }
      return _Karte(
        library: widget.library,
        karte: karte,
        ansehen: () => _ansehen(context, karte.jahr),
        wegklicken: () => _wegklicken(karte.jahr),
      );
    },
  );
}

/// Die Karte selbst: links Titel, Zahlen und „Ansehen“, rechts so viele
/// Vorschaubilder, wie neben dem Text Platz haben, oben rechts das Kreuz.
class _Karte extends StatelessWidget {
  const _Karte({
    required this.library,
    required this.karte,
    required this.ansehen,
    required this.wegklicken,
  });

  final LibraryState library;
  final Jahreskarte karte;
  final VoidCallback ansehen;
  final VoidCallback wegklicken;

  /// Kante eines Vorschaubilds.
  static const _bild = 84.0;

  /// So breit muss der Text mindestens bleiben, bevor ein Bild daneben
  /// darf.
  static const _textMindestens = 280.0;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final thema = Theme.of(context);
    final farben = thema.colorScheme;
    final jahr = karte.jahr;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Semantics(
        container: true,
        child: Card(
          key: const ValueKey('jahresendeKarte'),
          margin: EdgeInsets.zero,
          color: farben.primaryContainer,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: ansehen,
            child: LayoutBuilder(
              builder: (context, grenzen) {
                // Abzüglich Rand und Kreuz.
                final platz =
                    grenzen.maxWidth -
                    _textMindestens -
                    AppSpacing.lg -
                    AppSpacing.xs -
                    kMinInteractiveDimension;
                final bilder = karte.vorschau
                    .take((platz / (_bild + AppSpacing.sm)).floor().clamp(0, 4))
                    .toList();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  color: farben.onPrimaryContainer,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    t.jahresrueckblickTitel(jahr),
                                    style: thema.textTheme.titleLarge?.copyWith(
                                      color: farben.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              jahreskennzahlen(t, karte.zahlen),
                              style: thema.textTheme.bodyLarge?.copyWith(
                                color: farben.onPrimaryContainer,
                              ),
                            ),
                            Text(
                              t.jahresendeText,
                              style: thema.textTheme.bodySmall?.copyWith(
                                color: farben.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Tooltip(
                              message: t.jahresendeOeffnen(jahr),
                              child: FilledButton.icon(
                                onPressed: ansehen,
                                icon: const Icon(Icons.arrow_forward),
                                label: Text(t.jahresendeAnsehen),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final a in bilder)
                        Padding(
                          padding: const EdgeInsets.only(left: AppSpacing.sm),
                          // Schmuck: Was zu sehen ist, sagen Titel und
                          // Zahlen. Ein Tippen öffnet wie die Karte den
                          // Rückblick, nicht das einzelne Foto.
                          child: ExcludeSemantics(
                            child: SizedBox.square(
                              dimension: _bild,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: AssetThumbnailTile(
                                  asset: Rasterzeile.aus(a),
                                  paths: library.paths,
                                  onTap: ansehen,
                                ),
                              ),
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: t.jahresendeAusblenden(jahr),
                        icon: const Icon(Icons.close),
                        color: farben.onPrimaryContainer,
                        visualDensity: VisualDensity.compact,
                        onPressed: wegklicken,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
