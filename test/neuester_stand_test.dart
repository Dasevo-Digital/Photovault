import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/neuester_stand.dart';

/// **Der Rückblick in Entdecken lud bei jedem Importschritt neu – und
/// danach noch lange weiter (#648).**
///
/// Er hing als `erinnerungsAenderungen().asyncMap(_laden)` an der
/// Bibliothek. Die meldet sich bei einem Import alle 400 ms, und `asyncMap`
/// arbeitet jede Meldung einzeln ab: Dauerte ein Laden länger als die
/// Abstände, stauten sich die Meldungen und wurden nach dem Import Lauf
/// für Lauf nachgeholt. Den Tag legte der Abschnitt einmal je
/// Programmstart fest.
///
/// Hier geprüft an einem Strom, der schneller feuert, als geladen wird,
/// und an einer Uhr, die über Mitternacht läuft.
void main() {
  test('gleich nach dem Öffnen wirkt die erste Änderung sofort', () {
    // Der Strom der Bibliothek meldet sich beim Abonnieren sofort einmal;
    // das Laden dazu darf kein Fenster sperren. Sonst blieb ein eben
    // ausgeschlossener Familientag bis zu fünf Sekunden stehen.
    fakeAsync((zeit) {
      final aenderungen = StreamController<void>();
      var laeufe = 0;
      neuesterStand<int>(
        aenderungen: aenderungen.stream,
        laden: (_) async => ++laeufe,
        fenster: const Duration(seconds: 5),
        jetzt: () => DateTime(2026, 12, 22, 12),
      ).listen((_) {});

      aenderungen.add(null); // beim Öffnen
      zeit.elapse(const Duration(milliseconds: 100));
      expect(laeufe, 1);

      aenderungen.add(null); // die erste echte Änderung
      zeit.elapse(const Duration(milliseconds: 100));
      expect(laeufe, 2, reason: 'nicht erst nach dem Fenster');

      // Ab jetzt greift das Fenster.
      aenderungen.add(null);
      zeit.elapse(const Duration(seconds: 1));
      expect(laeufe, 2);
      zeit.elapse(const Duration(seconds: 5));
      expect(laeufe, 3);
      unawaited(aenderungen.close());
    });
  });

  test('kein Rückstau: Meldungen während des Ladens werden ein Nachlauf', () {
    fakeAsync((zeit) {
      final aenderungen = StreamController<void>();
      var gemeldet = 0;
      var laeufe = 0;
      final ergebnisse = <int>[];
      neuesterStand<int>(
        aenderungen: aenderungen.stream,
        // Ein Laden dauert zwei Sekunden – länger als der Abstand der
        // Meldungen, wie bei einer grossen Bibliothek im Import. Es
        // liefert, wie viele Änderungen es beim Start gesehen hat.
        laden: (_) async {
          laeufe++;
          final stand = gemeldet;
          await Future<void>.delayed(const Duration(seconds: 2));
          return stand;
        },
        fenster: const Duration(seconds: 5),
        jetzt: () => DateTime(2026, 12, 22, 12),
      ).listen(ergebnisse.add);

      // Ein Import: 30 Sekunden lang alle 400 ms eine Meldung.
      for (var i = 0; i < 75; i++) {
        gemeldet++;
        aenderungen.add(null);
        zeit.elapse(const Duration(milliseconds: 400));
      }
      // Mit asyncMap wären es hier 15 Läufe gewesen, und 60 weitere
      // hätten gewartet – zwei Minuten Nachlauf nach dem Import.
      expect(laeufe, lessThanOrEqualTo(7), reason: 'einer je fünf Sekunden');

      zeit.elapse(const Duration(seconds: 10));
      final danach = laeufe;
      expect(laeufe, lessThanOrEqualTo(8));
      expect(ergebnisse.last, 75, reason: 'der letzte Stand kommt an');

      // Und dann ist Ruhe.
      zeit.elapse(const Duration(hours: 1));
      expect(laeufe, danach);
      unawaited(aenderungen.close());
    });
  });

  test('die erste Meldung lädt sofort, nicht erst nach dem Fenster', () {
    fakeAsync((zeit) {
      final aenderungen = StreamController<void>();
      final ergebnisse = <String>[];
      neuesterStand<String>(
        aenderungen: aenderungen.stream,
        laden: (_) async => 'geladen',
      ).listen(ergebnisse.add);

      aenderungen.add(null);
      zeit.flushMicrotasks();
      expect(ergebnisse, ['geladen']);

      // Nach einer Pause wirkt auch der nächste Handgriff sofort.
      zeit.elapse(const Duration(seconds: 30));
      aenderungen.add(null);
      zeit.flushMicrotasks();
      expect(ergebnisse, ['geladen', 'geladen']);
      unawaited(aenderungen.close());
    });
  });

  test('nach Mitternacht lädt der Strom von selbst für den neuen Tag', () {
    fakeAsync((zeit) {
      var uhr = DateTime(2026, 12, 21, 23, 58, 30);
      final aenderungen = StreamController<void>();
      final tage = <DateTime>[];
      neuesterStand<DateTime>(
        aenderungen: aenderungen.stream,
        laden: (heute) async => heute,
        jetzt: () => uhr,
      ).listen(tage.add);

      aenderungen.add(null);
      zeit.flushMicrotasks();
      expect(tage, [DateTime(2026, 12, 21)]);

      // Keine Änderung an der Bibliothek, nur die Zeit vergeht.
      for (var i = 0; i < 3; i++) {
        uhr = uhr.add(const Duration(minutes: 1));
        zeit.elapse(const Duration(minutes: 1));
      }
      expect(tage, [DateTime(2026, 12, 21), DateTime(2026, 12, 22)]);
      unawaited(aenderungen.close());
    });
  });

  test('beim Zurückholen wird der Tag sofort geprüft, ohne Fenster', () {
    fakeAsync((zeit) {
      var uhr = DateTime(2026, 12, 21, 22);
      final aenderungen = StreamController<void>();
      final zurueck = StreamController<void>();
      final tage = <DateTime>[];
      neuesterStand<DateTime>(
        aenderungen: aenderungen.stream,
        laden: (heute) async => heute,
        jetzt: () => uhr,
        // Im Hintergrund laufen keine Zeitgeber; die Rückkehr ist der
        // Anlass.
        tagespruefung: const Duration(days: 1),
        tagPruefen: zurueck.stream,
      ).listen(tage.add);

      aenderungen.add(null);
      zeit.flushMicrotasks();
      // Am selben Tag zurück: kein unnötiges Laden.
      zurueck.add(null);
      zeit.flushMicrotasks();
      expect(tage, [DateTime(2026, 12, 21)]);

      // Am nächsten Morgen zurück – noch innerhalb des Fensters, das die
      // Uhr des Programms sieht, denn im Hintergrund stand sie still.
      uhr = DateTime(2026, 12, 22, 7);
      zurueck.add(null);
      zeit.flushMicrotasks();
      expect(tage, [DateTime(2026, 12, 21), DateTime(2026, 12, 22)]);
      unawaited(aenderungen.close());
      unawaited(zurueck.close());
    });
  });

  test('ein Fehler beim Laden beendet den Strom nicht', () {
    fakeAsync((zeit) {
      final aenderungen = StreamController<void>();
      var mal = 0;
      final ergebnisse = <int>[];
      final fehler = <Object>[];
      neuesterStand<int>(
        aenderungen: aenderungen.stream,
        laden: (_) async {
          if (++mal == 1) throw StateError('Datenbank beschäftigt');
          return mal;
        },
      ).listen(ergebnisse.add, onError: fehler.add);

      aenderungen.add(null);
      zeit.flushMicrotasks();
      expect(fehler, hasLength(1));

      zeit.elapse(const Duration(seconds: 10));
      aenderungen.add(null);
      zeit.flushMicrotasks();
      expect(ergebnisse, [2]);
      unawaited(aenderungen.close());
    });
  });

  test('ein Fehler der Änderungsmeldung bleibt nicht unbehandelt', () {
    // `erinnerungsAenderungen()` fragt die Bibliothek. Schliesst sie,
    // während der Abschnitt steht, kommt ein Fehler im Strom an – ohne
    // eigenen Abnehmer ein unbehandelter Fehler der Zone (rot im
    // Katalogtest unter Linux, beim Schliessen am Testende).
    fakeAsync((zeit) {
      final aenderungen = StreamController<void>();
      var laeufe = 0;
      final fehler = <Object>[];
      neuesterStand<int>(
        aenderungen: aenderungen.stream,
        laden: (_) async => ++laeufe,
        fenster: const Duration(seconds: 1),
      ).listen((_) {}, onError: fehler.add);
      aenderungen.add(null);
      zeit.flushMicrotasks();
      expect(laeufe, 1);

      aenderungen.addError(StateError('Bibliothek geschlossen'));
      zeit.elapse(const Duration(seconds: 2));
      expect(laeufe, 1, reason: 'ein Fehler ist keine Änderung');
      expect(fehler, isEmpty);

      aenderungen.add(null);
      zeit.elapse(const Duration(seconds: 2));
      expect(laeufe, 2, reason: 'die nächste Meldung lädt wie sonst');
      unawaited(aenderungen.close());
    });
  });

  test('nach dem Abmelden lädt nichts mehr', () {
    fakeAsync((zeit) {
      final aenderungen = StreamController<void>.broadcast();
      var laeufe = 0;
      final abo = neuesterStand<int>(
        aenderungen: aenderungen.stream,
        laden: (_) async => ++laeufe,
      ).listen((_) {});
      aenderungen.add(null);
      zeit.flushMicrotasks();
      aenderungen.add(null);
      unawaited(abo.cancel());
      zeit.elapse(const Duration(hours: 2));
      expect(laeufe, 1);
      expect(aenderungen.hasListener, isFalse);
    });
  });
}
