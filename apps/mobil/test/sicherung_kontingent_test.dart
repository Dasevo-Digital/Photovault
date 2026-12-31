// #698: Hat das eigene Konto seine Speichergrenze erreicht, hält die
// Sicherung an wie bei vollem Server (#531) – und sagt, dass es am Konto
// liegt, nicht am Server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/sicherung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/lauf.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

import 'hilfen/attrappe.dart';

class _Rolle implements Kamerarolle {
  _Rolle(this.ids, this.datei);

  final List<String> ids;
  final File datei;
  final geholt = <String>[];

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => [
    for (final id in ids)
      Rolleneintrag(
        id: id,
        geaendert: DateTime(2026, 6, 1),
        aufgenommen: DateTime(2026, 6, 1, 12),
        video: false,
        dateien: (_) async {
          geholt.add(id);
          return [Rollendatei(teil: 'bild', name: '$id.JPG', datei: datei)];
        },
      ),
  ];

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => ids;
}

const _kontoVoll = {
  'stufe': 'ausreichend',
  'konto': {'belegt': 1000, 'grenze': 1000, 'stufe': 'voll'},
};

void main() {
  late Directory ordner;
  late Sicherungsstand stand;
  late File datei;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_kontingent_');
    stand = Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true);
    datei = File('${ordner.path}/IMG_1.JPG')..writeAsBytesSync([1, 2, 3]);
  });

  tearDown(() {
    stand.schliesse();
    ordner.deleteSync(recursive: true);
  });

  Future<Laufbericht> laufe(
    Kamerarolle rolle,
    Future<http.Response> Function(http.Request) antworte,
  ) async {
    final v = Serververbindung(
      Uri.parse('http://localhost:1/'),
      'pv1_test',
      client: MockClient(antworte),
    );
    try {
      return await Sicherungslauf(
        rolle: rolle,
        verbindung: v,
        stand: stand,
        wer: 'app',
        gruppe: 1,
        pruefTakt: const Duration(milliseconds: 20),
        wiederholung: const [Duration(milliseconds: 10)],
      ).laufe();
    } finally {
      v.schliesse();
    }
  }

  test('507 mit pv_kontingent_voll: der Lauf hört auf, mit eigenem '
      'Grund', () async {
    final rolle = _Rolle(['e1', 'e2'], datei);
    final bericht = await laufe(rolle, (r) async {
      final pfad = r.url.path;
      if (pfad.endsWith('/api/v1/speicher')) {
        return http.Response(jsonEncode({'stufe': 'ausreichend'}), 200);
      }
      if (pfad.endsWith('/api/v1/pruefsummen')) {
        return http.Response(jsonEncode({'vorhanden': {}}), 200);
      }
      if (r.method == 'POST' && pfad.endsWith('/api/v1/hochladen')) {
        return http.Response(
          jsonEncode({'fehler': 'Grenze', 'code': 'pv_kontingent_voll'}),
          507,
        );
      }
      return http.Response('', 404);
    });

    expect(bericht.abbruch, Laufabbruch.kontingentVoll);
    expect(bericht.fehlgeschlagen, 0);
    expect(bericht.geschafft, isFalse);
    expect(stand.fehler, isEmpty);
  });

  test('sagt der Server vorher, dass das Konto voll ist, wird nichts '
      'bereitgestellt', () async {
    final rolle = _Rolle(['e1'], datei);
    final anfragen = <String>[];
    final bericht = await laufe(rolle, (r) async {
      anfragen.add('${r.method} ${r.url.path}');
      return http.Response(jsonEncode(_kontoVoll), 200);
    });

    expect(bericht.abbruch, Laufabbruch.kontingentVoll);
    expect(rolle.geholt, isEmpty);
    // Danach nur noch die Meldung an den Verwalter (#760).
    expect(anfragen, ['GET /api/v1/speicher', 'POST /api/v1/geraete/stand']);
    // Der Grund übersteht das Speichern des Berichts.
    expect(
      Laufbericht.ausJson(
        jsonDecode(jsonEncode(bericht.alsJson())) as Map<String, Object?>,
      ).abbruch,
      Laufabbruch.kontingentVoll,
    );
  });

  testWidgets('die Sicherungsseite nennt die Grenze des Kontos, „Jetzt '
      'sichern“ auch', (tester) async {
    final vorher = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = vorher);
    final server = await tester.runAsync(
      () => starteAttrappe((r) async {
        if (r.uri.path != '/api/v1/speicher') return false;
        r.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(_kontoVoll));
        return true;
      }),
    );
    final eigener = Directory.systemTemp.createTempSync('pv_kontovoll_');
    addTearDown(() => eigener.deleteSync(recursive: true));
    Sicherungsstand.oeffne(eigener)
      ..einstellungen = const Sicherungseinstellungen(an: true)
      ..schliesse();
    final rolle = _Rolle(['e1'], datei);
    final d = Sicherungsdienst(
      ordner: eigener,
      server: server!,
      token: 'pv1_test',
      rolle: (_) => rolle,
      netz: (_) async => true,
    )..zugriff = Zugriff.erlaubt;
    addTearDown(d.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Sicherungsseite(dienst: d),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Sicherungsseite)));
    final antwort = await tester.runAsync(d.sichereJetzt);
    await tester.pump();

    expect(antwort, Sicherungsantwort.kontingentVoll, reason: '${d.fehler}');
    expect(d.wartet, Wartegrund.kontingentVoll);
    expect(rolle.geholt, isEmpty);
    expect(find.text(t.sicherungKontingentVoll), findsWidgets);
    expect(find.text(t.sicherungServerVoll), findsNothing);
  });
}
