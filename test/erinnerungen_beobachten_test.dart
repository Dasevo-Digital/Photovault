import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:teilen_ui/erinnerungen_beobachten.dart';

/// **„Erinnerungen“ und „Jahresrückblick“ luden bei jedem Importschritt neu
/// (#679).**
///
/// Die Seiten hingen ohne Drossel an den Erinnerungstabellen: Ein Import
/// oder eine Gesichtsanalyse meldet alle 400 ms eine Änderung, und jede
/// lud die ganze Seite neu – auch wenn das vorige Laden noch lief. Jetzt
/// gilt dasselbe wie in Entdecken (#648): die erste Änderung sofort,
/// danach höchstens ein Laden je Fenster, nie zwei zugleich.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> aendere() async => db.markTablesUpdated([db.assets]);

  testWidgets('gedrosselt: sofort, dann höchstens eins je Fenster', (
    tester,
  ) async {
    final seite = _Seite(db: db, dauer: const Duration(milliseconds: 300));
    await tester.pumpWidget(seite);
    await tester.pump(const Duration(seconds: 1));
    expect(seite.laeufe, 0, reason: 'geladen hat die Seite beim Öffnen');

    // Die erste Änderung wirkt sofort, nicht erst nach dem Fenster.
    await aendere();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(seite.laeufe, 1);

    // Ein Import: 30 Sekunden lang alle 400 ms eine Meldung.
    for (var i = 0; i < 75; i++) {
      await aendere();
      await tester.pump(const Duration(milliseconds: 400));
    }
    final waehrend = seite.laeufe;
    // Vorher hätte jede Meldung neu geladen; jetzt höchstens eins je fünf
    // Sekunden (dazu das erste).
    expect(waehrend, inInclusiveRange(4, 1 + 30 ~/ 5 + 1));

    // Nach dem Import genau ein Nachlauf mit dem letzten Stand, dann Ruhe.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    final danach = seite.laeufe;
    expect(danach - waehrend, lessThanOrEqualTo(1));
    await tester.pump(const Duration(minutes: 2));
    expect(seite.laeufe, danach, reason: 'kein Rückstau nach dem Import');
    expect(seite.hoechstensZugleich, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await aendere();
    await tester.pump(const Duration(seconds: 10));
    expect(seite.laeufe, danach, reason: 'geschlossen lädt nichts mehr');
  });

  testWidgets('ein langes Laden schiebt das nächste hinter sich', (
    tester,
  ) async {
    // Länger als das Fenster, wie bei einer grossen Bibliothek.
    final seite = _Seite(db: db, dauer: const Duration(seconds: 8));
    await tester.pumpWidget(seite);
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 50; i++) {
      await aendere();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(seconds: 30));
    expect(seite.hoechstensZugleich, 1);
    expect(seite.laeufe, inInclusiveRange(2, 4));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  });
}

/// Was die Seite beim Laden zählt.
class _Zaehler {
  var laeufe = 0;
  var zugleich = 0;
  var hoechstensZugleich = 0;
}

class _Seite extends StatefulWidget {
  _Seite({required this.db, required this.dauer});

  final AppDatabase db;
  final Duration dauer;
  final _zaehler = _Zaehler();

  int get laeufe => _zaehler.laeufe;
  int get hoechstensZugleich => _zaehler.hoechstensZugleich;

  @override
  State<_Seite> createState() => _SeiteState();
}

class _SeiteState extends State<_Seite> with ErinnerungenBeobachten<_Seite> {
  @override
  AppDatabase get erinnerungsDb => widget.db;

  @override
  Future<void> erinnerungenNeuLaden() async {
    final z = widget._zaehler;
    z.laeufe++;
    if (++z.zugleich > z.hoechstensZugleich) {
      z.hoechstensZugleich = z.zugleich;
    }
    await Future<void>.delayed(widget.dauer);
    z.zugleich--;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
