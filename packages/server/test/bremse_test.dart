import 'package:photo_vault_server/src/konten/bremse.dart';
import 'package:test/test.dart';

/// Die Bremse je Adresse und je unbekanntem Namen (#426): Auch nach sehr
/// vielen Adressen zählt sie weiter, und Abgelaufenes vergisst sie.
void main() {
  var jetzt = DateTime.utc(2026, 11, 22, 12);
  setUp(() => jetzt = DateTime.utc(2026, 11, 22, 12));

  test('nach mehr als 10 000 Adressen bremst sie die nächste trotzdem', () {
    final b = Bremse(uhr: () => jetzt);
    for (var i = 0; i <= Bremse.hoechstensEintraege; i++) {
      b
        ..wartezeit('a$i')
        ..fehlschlag('a$i');
    }
    for (var i = 0; i < b.jeAdresse; i++) {
      expect(b.wartezeit('ich'), isNull);
      b.fehlschlag('ich');
    }
    expect(b.wartezeit('ich'), isNotNull);
  });

  test('abgelaufene Fehlschläge anderer Adressen machen Platz', () {
    final b = Bremse(uhr: () => jetzt);
    for (var i = 0; i < Bremse.hoechstensEintraege; i++) {
      b.fehlschlag('alt$i');
    }
    jetzt = jetzt.add(b.fenster + const Duration(minutes: 1));
    for (var i = 0; i < b.jeAdresse; i++) {
      b.fehlschlag('ich');
    }
    expect(b.wartezeit('ich'), isNotNull);
  });

  test('ein gesperrter unbekannter Name bleibt gesperrt, auch wenn sehr '
      'viele andere dazukommen', () {
    final b = Bremse(uhr: () => jetzt);
    for (var i = 0; i < Bremse.sperreUeberallAb; i++) {
      b.unbekanntFehlschlag('niemand');
    }
    expect(b.unbekanntGesperrtBis('niemand'), isNotNull);
    for (var i = 0; i < Bremse.hoechstensEintraege + 10; i++) {
      b.unbekanntFehlschlag('name$i');
    }
    expect(b.unbekanntGesperrtBis('niemand'), isNotNull);
  });

  test('je Name und Netz: gesperrt nur dort, ein Erfolg setzt nur dort '
      'zurück, IPv6 je /64 (#530)', () {
    final b = Bremse(uhr: () => jetzt);
    for (var i = 1; i < Bremse.sperreAb; i++) {
      expect(b.zaehle('konto:a', '2001:db8:1:2::$i'), isNull);
    }
    expect(b.zaehle('konto:a', '2001:db8:1:2::ff'), const Duration(minutes: 1));
    expect(b.gesperrtBis('konto:a', '2001:db8:1:2:ffff::1'), isNotNull);
    expect(b.gesperrtBis('konto:a', '2001:db8:1:3::1'), isNull);
    expect(b.gesperrtBis('konto:b', '2001:db8:1:2::1'), isNull);
    expect(b.irgendwoGesperrt('konto:a'), isTrue);
    b.erfolg('konto:a', '2001:db8:1:3::1');
    expect(b.gesperrtBis('konto:a', '2001:db8:1:2::1'), isNotNull);
    b.entsperre('konto:a');
    expect(b.irgendwoGesperrt('konto:a'), isFalse);
  });

  test('die Bremse je Adresse zählt IPv6 je /64', () {
    final b = Bremse(uhr: () => jetzt);
    for (var i = 0; i < b.jeAdresse; i++) {
      b.fehlschlag('2001:db8:5:6::${i + 1}');
    }
    expect(b.wartezeit('2001:db8:5:6:aaaa::1'), isNotNull);
    expect(b.wartezeit('2001:db8:5:7::1'), isNull);
  });
}
