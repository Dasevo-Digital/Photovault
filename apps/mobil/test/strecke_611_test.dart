// #611: Das Handy zeichnet die Strecke für eine Kamera ohne GPS auf.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/strecke.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:photo_vault_mobil/strecke/streckenaufzeichnung.dart';

import 'hilfen/kopie.dart';

class _Quelle implements Standortquelle {
  _Quelle([this.erlaubnis = Standorterlaubnis.ja]);

  final Standorterlaubnis erlaubnis;
  final strom = StreamController<Standort>.broadcast();

  @override
  Future<Standorterlaubnis> erlaube() async => erlaubnis;

  @override
  Stream<Standort> folge() => strom.stream;
}

final _t0 = DateTime.utc(2026, 7, 4, 9);

/// Ein Punkt [meterNord] Meter nördlich des Anfangs, [sekunden] nach
/// dem Start.
Standort _p(
  double meterNord,
  int sekunden, {
  double genauigkeit = 8,
  double? hoehe = 500,
}) => (
  zeit: _t0.add(Duration(seconds: sekunden)),
  breite: 47.0 + meterNord / 111195,
  laenge: 11.0,
  hoehe: hoehe,
  genauigkeit: genauigkeit,
);

void main() {
  late Directory ordner;
  late File datei;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_strecke_');
    datei = File('${ordner.path}/strecke.jsonl');
  });
  tearDown(() => ordner.deleteSync(recursive: true));

  // Die Uhr steht beim Start der Punkte: Ältere als der Start nähme die
  // Aufzeichnung nicht (#619).
  Streckenaufzeichnung neu(Standortquelle q) => Streckenaufzeichnung(
    datei: () async => datei,
    quelle: q,
    jetzt: () => _t0,
  );

  test('ungenaue, rückwärts laufende und stehende Punkte fallen weg', () async {
    final a = neu(_Quelle());
    expect(await a.nimm(_p(0, 0)), isTrue);
    expect(
      await a.nimm(_p(100, 10, genauigkeit: 80)),
      isFalse,
      reason: 'zu ungenau',
    );
    expect(await a.nimm(_p(100, 0)), isFalse, reason: 'nicht nach dem letzten');
    expect(await a.nimm(_p(3, 20)), isFalse, reason: 'steht noch');
    // Wer länger steht, bekommt trotzdem wieder einen Punkt – sonst
    // hätte die Spur bei einer Rast eine Lücke.
    expect(await a.nimm(_p(3, 150)), isTrue);
    expect(await a.nimm(_p(1003, 600)), isTrue);
    expect(a.punkte, hasLength(3));
    expect(a.laengeKm, closeTo(1.003, 0.002));
  });

  test('jeder Punkt liegt sofort in der Datei – nach einem Neustart '
      'liegt die Strecke noch da', () async {
    final q = _Quelle();
    final a = neu(q);
    expect(await a.starte(), Standorterlaubnis.ja);
    expect(a.laeuft, isTrue);
    q.strom.add(_p(0, 0));
    q.strom.add(_p(500, 300));
    await pumpEventQueue();
    // Anhalten wartet, bis beide Punkte in der Datei stehen – unter Last
    // ist das Schreiben sonst noch nicht durch.
    await a.pausiere();
    expect(datei.readAsLinesSync(), hasLength(2));

    // Die App wird beendet, eine halbe Zeile bleibt zurück.
    datei.writeAsStringSync('[47.1, 11', mode: FileMode.append);
    final b = neu(_Quelle());
    await b.laden();
    expect(b.laeuft, isFalse);
    expect(b.liegtVor, isTrue);
    expect(b.punkte, hasLength(2));
    expect(b.punkte.last.zeit, _t0.add(const Duration(seconds: 300)));
    expect(b.laengeKm, closeTo(0.5, 0.002));
  });

  test('beenden gibt die Spur als Befehl und leert die Datei', () async {
    final db = testkopie();
    addTearDown(db.close);
    final a = neu(_Quelle());
    await a.nimm(_p(0, 0, hoehe: 500));
    await a.nimm(_p(400, 200, hoehe: 520));
    await a.nimm(_p(800, 400, hoehe: 540));
    // Und der Server legt sie wie jede andere Spur an.
    final spur = await a.beende(
      id: 's1',
      name: 'Strecke vom 4. Juli',
      jetzt: DateTime.utc(2026, 7, 4, 18),
      speichere: db.fuehreAus,
    );
    expect(spur, isNotNull);
    expect(spur!.id, 's1');
    expect(spur.quelle, 'handy');
    expect(spur.punkte, hasLength(3));
    expect(spur.punkte.first.zeit, _t0);
    expect(spur.laengeKm, closeTo(0.8, 0.002));
    expect(spur.aufstieg, closeTo(40, 0.1));
    expect(datei.existsSync(), isFalse);
    expect(a.punkte, isEmpty);

    final s = (await db.alleSpuren()).single;
    expect(s.von!.isAtSameMomentAs(_t0), isTrue);
    expect(s.punktzahl, 3);
  });

  test('unter zwei Punkten gibt es keine Spur', () async {
    final a = neu(_Quelle());
    await a.nimm(_p(0, 0));
    var gespeichert = false;
    expect(
      await a.beende(
        id: 'x',
        name: 'x',
        jetzt: _t0,
        speichere: (_) async => gespeichert = true,
      ),
      isNull,
    );
    expect(gespeichert, isFalse);
    expect(datei.existsSync(), isFalse);
  });

  test('ohne Erlaubnis läuft nichts', () async {
    final a = neu(_Quelle(Standorterlaubnis.nein));
    expect(await a.starte(), Standorterlaubnis.nein);
    expect(a.laeuft, isFalse);
  });

  testWidgets('Seite: starten, Punkte sehen, speichern legt die Spur an', (
    tester,
  ) async {
    final db = testkopie();
    addTearDown(db.close);
    final befehle = <Befehl<Object?>>[];
    db.befehlsbeobachter.add((b, _) => befehle.add(b));
    final sitzung = Sitzung()..db = db;
    final q = _Quelle();
    final a = neu(q);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: StreckeSeite(sitzung: sitzung, aufzeichnung: a),
      ),
    );
    await tester.runAsync(pumpEventQueue);
    await tester.pump();

    await tester.tap(find.text('Aufzeichnung starten'));
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    expect(find.text('Aufzeichnung läuft'), findsOneWidget);

    await tester.runAsync(() async {
      q.strom.add(_p(0, 0));
      q.strom.add(_p(1500, 900));
      await pumpEventQueue();
      // Das Schreiben der Datei braucht echte Zeit.
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.textContaining('1,5 km · 2 Punkte'), findsOneWidget);

    await tester.tap(find.text('Beenden und speichern'));
    // Datei und Datenbank arbeiten echt; dazwischen muss die Testuhr
    // die Fortsetzungen weiterreichen.
    // Jeder Schritt der Datei (anlegen, schreiben, löschen) braucht eine
    // Runde. Die Datei geht erst nach dem Befehl (#619): bis zur Meldung.
    for (
      var i = 0;
      i < 60 && find.textContaining('Strecke gespeichert').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    await tester.pump();
    expect(befehle.whereType<SpurAnlegen>(), hasLength(1));
    expect(find.text('Aufzeichnung starten'), findsOneWidget);
    expect(find.textContaining('Strecke gespeichert (1,5 km)'), findsOneWidget);
    // Die Uhr der Seite hält sonst den Test offen.
    await tester.pumpWidget(const SizedBox());
  });
}
