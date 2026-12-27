import 'package:kern/abgleich/konten.dart';
import 'package:kern/abgleich/speicher.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:test/test.dart';

/// Belegung je Konto und eine Grenze (#698), wie der Server sie meldet.
void main() {
  test('der Speicher nennt das Konto nur mit Grenze', () {
    final ohne = Serverspeicher.ausJson({'stufe': 'ausreichend'});
    expect(ohne.konto, isNull);

    final mit = Serverspeicher.ausJson({
      'stufe': 'ausreichend',
      'konto': {
        'gesamt': 900,
        'belegt': 950,
        'papierkorb': 100,
        'grenze': 1000,
        'stufe': 'knapp',
      },
    });
    expect(mit.konto?.belegt, 950);
    expect(mit.konto?.grenze, 1000);
    expect(mit.konto?.papierkorb, 100);
    expect(mit.konto?.knapp, isTrue);
    expect(mit.konto?.voll, isFalse);
    expect(Serverspeicher.anders(ohne, mit), isTrue);
    expect(Serverspeicher.anders(mit, mit), isFalse);
  });

  test('507 mit pv_kontingent_voll ist die Grenze des Kontos, sonst der '
      'Server', () {
    expect(
      Serverspeicher.kontingentVoll(
        Serverfehler(507, '{"fehler":"…","code":"pv_kontingent_voll"}'),
      ),
      isTrue,
    );
    expect(
      Serverspeicher.kontingentVoll(
        Serverfehler(507, 'Der Speicher ist voll.'),
      ),
      isFalse,
    );
    expect(
      Serverspeicher.kontingentVoll(Serverfehler(409, 'pv_kontingent_voll')),
      isFalse,
    );
  });

  test('ein Konto der Liste trägt seine Belegung, von einem älteren Server '
      'keine', () {
    final alt = Kontoeintrag.ausJson({'id': 'a', 'name': 'eins'});
    expect(alt.belegung, isNull);
    final neu = Kontoeintrag.ausJson({
      'id': 'a',
      'name': 'eins',
      'belegung': {'gesamt': 5, 'belegt': 7, 'stufe': 'ausreichend'},
    });
    expect(neu.belegung?.belegt, 7);
    expect(neu.belegung?.grenze, isNull);
  });
}
