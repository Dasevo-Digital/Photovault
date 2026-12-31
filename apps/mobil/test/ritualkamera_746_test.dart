import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/app_sperre.dart';
import 'package:photo_vault_mobil/rituale/ritualkanal.dart';

/// #746: Unter Android ist die Kamera des Systems eine fremde Activity. Ihr
/// Öffnen hält die App an, und mit der App-Sperre „Sofort“ sperrte sie nach
/// jedem Ritualfoto. Ein echter Wechsel aus der Kamera heraus sperrt
/// weiter.
void main() {
  late Duration laufzeit;
  late DateTime uhr;

  setUp(() {
    laufzeit = const Duration(hours: 3);
    uhr = DateTime(2026, 12, 31, 12);
  });

  void vergeht(Duration d) {
    laufzeit += d;
    uhr = uhr.add(d);
  }

  Future<AppSperre> offen({bool android = true}) async {
    final s = AppSperre(
      an: true,
      pruefe: (_) async => true,
      verfuegbar: () async => true,
      jetzt: () => uhr,
      laufzeit: () async => laufzeit.inMilliseconds,
      abdecken: (_) async {},
      teileZustand: (_) async {},
      beiSperre: () async {},
      android: android,
    );
    expect(await s.entsperre('x'), isTrue);
    return s;
  }

  void weg(AppSperre s) {
    s
      ..lebenslauf(AppLifecycleState.inactive)
      ..lebenslauf(AppLifecycleState.hidden)
      ..lebenslauf(AppLifecycleState.paused);
  }

  Future<void> zurueck(AppSperre s) async {
    s
      ..lebenslauf(AppLifecycleState.hidden)
      ..lebenslauf(AppLifecycleState.inactive)
      ..lebenslauf(AppLifecycleState.resumed);
    await pumpEventQueue();
  }

  /// Öffnet die Kamera: Die App geht weg; [foto] beendet sie, wie Android
  /// das Ergebnis vor der Rückkehr der App liefert.
  Future<(Future<String?>, Completer<String?>)> kamera(AppSperre s) async {
    final ergebnis = Completer<String?>();
    final aufnahme = s.mitKamera(() => ergebnis.future);
    weg(s);
    return (aufnahme, ergebnis);
  }

  test('ein Ritualfoto sperrt nicht', () async {
    final s = await offen();
    final (aufnahme, ergebnis) = await kamera(s);
    expect(s.verdeckt, isTrue);
    vergeht(const Duration(seconds: 40));
    ergebnis.complete('/cache/ritual.jpg');
    expect(await aufnahme, '/cache/ritual.jpg');
    await zurueck(s);
    expect(s.gesperrt, isFalse);
    expect(s.verdeckt, isFalse);

    // Die Kamera bleibt nicht hängen: Danach sperrt die Rückkehr wieder.
    weg(s);
    await zurueck(s);
    expect(s.gesperrt, isTrue);
  });

  test('auch ein Abbruch in der Kamera sperrt nicht', () async {
    final s = await offen();
    final (aufnahme, ergebnis) = await kamera(s);
    ergebnis.complete(null);
    expect(await aufnahme, isNull);
    await zurueck(s);
    expect(s.gesperrt, isFalse);
  });

  test('ging der Bildschirm aus, sperrt sie', () async {
    final s = await offen();
    final (aufnahme, ergebnis) = await kamera(s);
    s.kameraBildschirmAus();
    ergebnis.complete('/cache/ritual.jpg');
    await aufnahme;
    await zurueck(s);
    expect(s.gesperrt, isTrue);
  });

  test('dauert es länger als die Frist, sperrt sie', () async {
    final s = await offen();
    final (aufnahme, ergebnis) = await kamera(s);
    vergeht(AppSperre.kamerafrist + const Duration(seconds: 1));
    ergebnis.complete('/cache/ritual.jpg');
    await aufnahme;
    await zurueck(s);
    expect(s.gesperrt, isTrue);
  });

  test(
    'zurück in der App, während die Kamera noch offen ist: sperrt',
    () async {
      final s = await offen();
      final (aufnahme, ergebnis) = await kamera(s);
      // Eine Kamera in eigener Task: Home, dann wieder die App.
      s
        ..lebenslauf(AppLifecycleState.hidden)
        ..lebenslauf(AppLifecycleState.inactive)
        ..lebenslauf(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(s.gesperrt, isTrue);
      expect(s.verdeckt, isFalse);
      ergebnis.complete(null);
      await aufnahme;
    },
  );

  test('unter iOS ändert sich nichts', () async {
    final s = await offen(android: false);
    final (aufnahme, ergebnis) = await kamera(s);
    ergebnis.complete('/cache/ritual.jpg');
    await aufnahme;
    await zurueck(s);
    expect(s.gesperrt, isTrue, reason: 'dort liegt die Kamera über der App');
  });

  test('die Antwort von Android nennt Pfad und ausgegangenen Bildschirm', () {
    var aus = 0;
    void zaehle() => aus++;
    expect(
      Ritualkanal.aufnahme({
        'pfad': '/cache/a.jpg',
        'bildschirmAus': false,
      }, bildschirmAus: zaehle),
      '/cache/a.jpg',
    );
    expect(aus, 0);
    expect(
      Ritualkanal.aufnahme({
        'pfad': null,
        'bildschirmAus': true,
      }, bildschirmAus: zaehle),
      isNull,
    );
    expect(aus, 1);
    // iOS: nur der Pfad.
    expect(
      Ritualkanal.aufnahme('/tmp/b.jpg', bildschirmAus: zaehle),
      '/tmp/b.jpg',
    );
    expect(Ritualkanal.aufnahme(null), isNull);
  });
}
