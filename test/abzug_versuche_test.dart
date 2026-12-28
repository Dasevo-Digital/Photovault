import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/einstellungen/gemeinsam.dart'
    show fehlertextMit;
import 'package:sqlite3/sqlite3.dart' as roh;

/// Das Holen der Bibliothek beim Anmelden (Build 62 der Handy-App): Das
/// erste Telefon, das die App über TestFlight neu anlegte, meldete nach
/// der Anmeldung nur „Unter dieser Adresse antwortet kein Server.“ – der
/// Download der rund 100 MB grossen Kopie war abgerissen, und die App gab
/// beim ersten Abriss auf. Jetzt versucht sie es mehrmals, erkennt eine
/// zu kurze Antwort und meldet, wie weit sie ist.
void main() {
  late Directory ordner;
  late List<int> kopie;

  setUpAll(() {
    // Eine kleine, aber echte Kopie: holeAbzug liest und ändert sie.
    final quelle = Directory.systemTemp.createTempSync('pv_abzug_quelle_');
    final pfad = p.join(quelle.path, 'library.sqlite');
    final db = roh.sqlite3.open(pfad);
    db.execute('CREATE TABLE pv_aenderungen (seq INTEGER PRIMARY KEY)');
    db.execute('INSERT INTO pv_aenderungen (seq) VALUES (41), (42)');
    db.execute('CREATE TABLE pv_schalter (mitschreiben INTEGER)');
    db.execute('INSERT INTO pv_schalter VALUES (1)');
    db.close();
    kopie = File(pfad).readAsBytesSync();
    quelle.deleteSync(recursive: true);
  });

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_abzug_');
  });

  tearDown(() => ordner.deleteSync(recursive: true));

  File ziel() => File(p.join(ordner.path, 'library.sqlite'));

  /// Eine Antwort mit [inhalt], die [laenge] Bytes ankündigt und nach
  /// [abriss] Bytes mit einem Fehler endet (oder einfach aufhört).
  http.StreamedResponse antwort(
    List<int> inhalt, {
    int? laenge,
    int? abriss,
    bool mitFehler = true,
  }) {
    final c = StreamController<List<int>>();
    () async {
      final bis = abriss ?? inhalt.length;
      for (var i = 0; i < bis; i += 1024) {
        c.add(inhalt.sublist(i, i + 1024 > bis ? bis : i + 1024));
        await Future<void>.delayed(Duration.zero);
      }
      if (abriss != null && mitFehler) {
        c.addError(
          const HttpException('Connection closed while receiving data'),
        );
      }
      await c.close();
    }();
    return http.StreamedResponse(
      c.stream,
      200,
      contentLength: laenge ?? inhalt.length,
    );
  }

  Serververbindung verbindung(
    Future<http.StreamedResponse> Function(int versuch) antworten,
  ) {
    var versuch = 0;
    return Serververbindung(
      Uri.parse('https://fotos.example.de/'),
      'token',
      client: MockClient.streaming((anfrage, _) {
        expect(anfrage.url.path, '/api/v1/abgleich/abzug');
        return antworten(++versuch);
      }),
    );
  }

  test(
    'ein abgerissener Download wird wiederholt, die Kopie kommt an',
    () async {
      final versuche = <(int, int)>[];
      final stand = <int>[];
      final v = verbindung(
        (versuch) async =>
            versuch == 1 ? antwort(kopie, abriss: 2048) : antwort(kopie),
      );
      final ergebnis = await Abgleich.holeAbzug(
        v,
        ziel(),
        pausen: const [Duration.zero, Duration.zero],
        neuerVersuch: (versuch, von) => versuche.add((versuch, von)),
        fortschritt: (erhalten, gesamt) {
          expect(gesamt, kopie.length);
          stand.add(erhalten);
        },
      );
      expect(ergebnis, 42, reason: 'der Stand der Kopie');
      expect(versuche, [(2, 3)]);
      expect(stand.last, kopie.length);
      expect(ziel().existsSync(), isTrue);
      expect(File('${ziel().path}.abzug').existsSync(), isFalse);
      expect(File('${ziel().path}.abzug.teil').existsSync(), isFalse);
    },
  );

  test(
    'eine zu kurze Antwort gilt als Abriss, nicht als fertige Kopie',
    () async {
      final v = verbindung(
        (_) async => antwort(
          kopie,
          laenge: kopie.length,
          abriss: kopie.length ~/ 2,
          mitFehler: false,
        ),
      );
      await expectLater(
        v.ladeHerunter('api/v1/abgleich/abzug', ziel()),
        throwsA(
          isA<KeineVerbindung>().having(
            (e) => '${e.grund}',
            'grund',
            contains('unvollständig'),
          ),
        ),
      );
      expect(ziel().existsSync(), isFalse);
      expect(File('${ziel().path}.teil').existsSync(), isFalse);
    },
  );

  test('scheitert jeder Versuch, kommt der letzte Fehler zurück', () async {
    var anfragen = 0;
    final v = verbindung((_) async {
      anfragen++;
      return antwort(kopie, abriss: 1024);
    });
    await expectLater(
      Abgleich.holeAbzug(
        v,
        ziel(),
        pausen: const [Duration.zero, Duration.zero],
      ),
      throwsA(isA<KeineVerbindung>()),
    );
    expect(anfragen, 3);
    expect(ziel().existsSync(), isFalse);
  });

  test('ein belegter Server wird abgewartet, eine Abweisung nicht', () async {
    var belegt = 0;
    final v = verbindung((versuch) async {
      if (versuch == 1) {
        belegt++;
        return http.StreamedResponse(
          Stream.value('{"fehler":"pv_abzug_belegt"}'.codeUnits),
          503,
        );
      }
      return antwort(kopie);
    });
    await Abgleich.holeAbzug(
      v,
      ziel(),
      pausen: const [Duration.zero, Duration.zero],
    );
    expect(belegt, 1);

    var anfragen = 0;
    final abgewiesen = verbindung((_) async {
      anfragen++;
      return http.StreamedResponse(Stream.value('{}'.codeUnits), 401);
    });
    await expectLater(
      Abgleich.holeAbzug(
        abgewiesen,
        File(p.join(ordner.path, 'zweite.sqlite')),
        pausen: const [Duration.zero, Duration.zero],
      ),
      throwsA(isA<Serverfehler>().having((e) => e.status, 'status', 401)),
    );
    expect(anfragen, 1, reason: 'abgemeldet bleibt abgemeldet');
  });

  test('ohne Platz am Server: gleich ein eigener Fehler (#736)', () async {
    var anfragen = 0;
    final v = verbindung((_) async {
      anfragen++;
      return http.StreamedResponse(
        Stream.value(
          '{"fehler":"zu wenig Platz","kennung":"pv_abzug_kein_platz",'
                  '"noetig":4096}'
              .codeUnits,
        ),
        507,
      );
    });
    await expectLater(
      Abgleich.holeAbzug(
        v,
        ziel(),
        pausen: const [Duration.zero, Duration.zero],
      ),
      throwsA(isA<AbzugOhnePlatz>().having((e) => e.noetig, 'noetig', 4096)),
    );
    expect(anfragen, 1);
    // Eine andere 507 bleibt ein Serverfehler.
    expect(AbzugOhnePlatz.aus(Serverfehler(507, '{"fehler":"voll"}')), isNull);
    // Der Rechner sagt es in Worten.
    final t = lookupAppTexte(const Locale('de'));
    expect(fehlertextMit(t, const AbzugOhnePlatz()), t.serverAbzugOhnePlatz);
  });
}
