import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/gesichterwahl.dart';
import 'package:photo_vault/services/export_service.dart';

void main() {
  final aufnahme = DateTime(2026, 6, 1);

  test('alle verdeckt jedes Gesicht, wie bisher', () {
    const w = Gesichterwahl.alle();
    expect(w.verdeckt(personId: null, aufnahme: aufnahme), isTrue);
    expect(w.verdeckt(personId: 'anna', aufnahme: aufnahme), isTrue);
    expect(Exportvorgabe.datenschutz().gesichterwahl.alle, isTrue);
  });

  test('gezielt: Unbenannte, Kinder unter einem Alter, bestimmte (#604)', () {
    const w = Gesichterwahl(
      unbenannte: true,
      kinderUnter: 14,
      personen: {'gast'},
    );
    expect(w.verdeckt(personId: null, aufnahme: aufnahme), isTrue);
    expect(w.verdeckt(personId: 'gast', aufnahme: aufnahme), isTrue);
    // 13 Jahre und 364 Tage: noch Kind.
    expect(
      w.verdeckt(
        personId: 'kind',
        geburt: DateTime(2012, 6, 2),
        aufnahme: aufnahme,
      ),
      isTrue,
    );
    // Am 14. Geburtstag nicht mehr.
    expect(
      w.verdeckt(
        personId: 'kind',
        geburt: DateTime(2012, 6, 1),
        aufnahme: aufnahme,
      ),
      isFalse,
    );
    // Ohne Geburtsdatum weiss die App das Alter nicht.
    expect(w.verdeckt(personId: 'oma', aufnahme: aufnahme), isFalse);
  });

  test('nur Unbenannte: die Familie bleibt sichtbar', () {
    const w = Gesichterwahl(unbenannte: true);
    expect(w.verdeckt(personId: 'anna', aufnahme: aufnahme), isFalse);
    expect(w.leer, isFalse);
    expect(const Gesichterwahl().leer, isTrue);
  });

  test('Alter in vollen Jahren', () {
    expect(alterAm(DateTime(2000, 2, 29), DateTime(2001, 2, 28)), 0);
    expect(alterAm(DateTime(2000, 2, 29), DateTime(2001, 3, 1)), 1);
  });
}
