// #707: Eine vom Nutzer angestossene Sicherung läuft unter iOS ausserhalb
// der App weiter (Weiterlaufen); die Sicherungsseite hält dabei das
// Display wach und sagt es.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/sicherung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/lauf.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';
import 'package:photo_vault_mobil/sicherung/weiterlaufen.dart';

import 'hilfen/attrappe.dart';

const _kanal = MethodChannel('test/weiterlaufen');

/// Fünf Einträge; die Datei des ersten kommt erst, wenn der Test es sagt.
class _Rolle implements Kamerarolle {
  final angefragt = <String>[];
  final erste = Completer<void>();

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => [
    for (var i = 0; i < 5; i++)
      Rolleneintrag(
        id: 'foto$i',
        geaendert: DateTime(2026, 6, 1, 12),
        aufgenommen: DateTime(2026, 6, 1, 12),
        video: false,
        dateien: (_) async {
          angefragt.add('foto$i');
          if (i == 0) await erste.future;
          return null;
        },
      ),
  ];

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => const [];
}

class _LaufenderDienst extends Sicherungsdienst {
  _LaufenderDienst(Directory ordner)
    : super(
        ordner: ordner,
        server: Uri.parse('http://localhost:1/'),
        token: 'pv1_test',
      );

  @override
  bool get laeuft => true;
}

const _halb = Fortschritt(
  gesamt: 10,
  sicher: 3,
  hochgeladen: 0,
  vorhanden: 3,
  fehlgeschlagen: 0,
  datei: 'IMG_0001.MOV',
  bytes: 25,
  von: 100,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> aufrufe;
  late bool annehmen;

  setUp(() {
    aufrufe = [];
    annehmen = true;
    bote.setMockMethodCallHandler(_kanal, (c) async {
      aufrufe.add(c);
      return c.method == 'beginne' ? annehmen : null;
    });
  });
  tearDown(() => bote.setMockMethodCallHandler(_kanal, null));

  /// Wie die App, wenn iOS die Zeit nimmt.
  Future<void> laufeAb() => bote.handlePlatformMessage(
    _kanal.name,
    _kanal.codec.encodeMethodCall(const MethodCall('abgelaufen')),
    (_) {},
  );

  test('#707 Fortschritt in Tausendsteln je Eintrag', () {
    expect(Weiterlaufen.einheiten(_halb), (3250, 10000));
    expect(
      Weiterlaufen.einheiten(
        const Fortschritt(
          gesamt: 2,
          sicher: 2,
          hochgeladen: 2,
          vorhanden: 0,
          fehlgeschlagen: 0,
        ),
      ),
      (2000, 2000),
    );
  });

  test('#770 auch während eine Zeitlupe gerendert wird', () {
    const rendert = Fortschritt(
      gesamt: 4,
      sicher: 1,
      hochgeladen: 1,
      vorhanden: 0,
      fehlgeschlagen: 0,
      vorbereitet: 0.4,
    );
    expect(Weiterlaufen.einheiten(rendert), (1400, 4000));
    // Lädt sie hoch, zählt die Datei.
    expect(Weiterlaufen.einheiten(_halb), (3250, 10000));
  });

  test('#707 beginnen, melden, enden; abgelaufen ruft beiAblauf', () async {
    var abgelaufen = 0;
    final w = Weiterlaufen(kanal: _kanal)..beiAblauf = () => abgelaufen++;

    w.melde(_halb);
    expect(aufrufe, isEmpty, reason: 'ohne Aufgabe nichts zu melden');
    await w.beginne();
    expect(w.aktiv, isTrue);
    expect(aufrufe.map((c) => c.method), ['beginne', 'melde']);
    final b = aufrufe.first.arguments as Map;
    expect(b['titel'], isNotEmpty);
    expect(b['untertitel'], isNotEmpty);
    final m = aufrufe[1].arguments as Map;
    expect(m['erledigt'], 3250);
    expect(m['gesamt'], 10000);
    expect(m['titel'], isNotEmpty);
    expect(m['untertitel'], contains('IMG_0001.MOV'));

    // Höchstens einmal je Sekunde.
    w.melde(_halb);
    await Future<void>.delayed(Duration.zero);
    expect(aufrufe.where((c) => c.method == 'melde'), hasLength(1));

    // Ein zweites Beginnen reicht nichts neu ein.
    await w.beginne();
    expect(aufrufe.where((c) => c.method == 'beginne'), hasLength(1));

    await laufeAb();
    expect(abgelaufen, 1);
    expect(w.aktiv, isFalse);
    await w.ende();
    expect(aufrufe.last.method, 'ende');
  });

  test('#707 lehnt iOS ab, meldet die App nichts', () async {
    annehmen = false;
    final w = Weiterlaufen(kanal: _kanal);
    await w.beginne();
    expect(w.aktiv, isFalse);
    w.melde(_halb);
    await Future<void>.delayed(Duration.zero);
    expect(aufrufe.map((c) => c.method), ['beginne']);
  });

  test('#707 endet der Lauf vor der Antwort von iOS, bleibt nichts '
      'hängen', () async {
    final antwort = Completer<bool>();
    bote.setMockMethodCallHandler(_kanal, (c) async {
      aufrufe.add(c);
      return c.method == 'beginne' && !antwort.isCompleted
          ? antwort.future
          : (c.method == 'beginne' ? annehmen : null);
    });
    final w = Weiterlaufen(kanal: _kanal);
    final erstes = w.beginne();
    await w.ende();
    antwort.complete(true);
    await erstes;
    expect(w.aktiv, isFalse, reason: 'der Lauf ist längst vorbei');
    expect(aufrufe.map((c) => c.method), ['beginne', 'ende', 'ende']);

    // Der nächste Lauf bekommt wieder eine Aufgabe.
    await w.beginne();
    expect(w.aktiv, isTrue);
    expect(aufrufe.last.method, 'beginne');
  });

  test('#707 die späte Antwort beendet nicht die Aufgabe des nächsten '
      'Laufs', () async {
    final antworten = <Completer<bool>>[];
    bote.setMockMethodCallHandler(_kanal, (c) async {
      aufrufe.add(c);
      if (c.method != 'beginne') return null;
      final a = Completer<bool>();
      antworten.add(a);
      return a.future;
    });
    final w = Weiterlaufen(kanal: _kanal);
    final erstes = w.beginne();
    await w.ende();
    final zweites = w.beginne();
    await Future<void>.delayed(Duration.zero);
    antworten[0].complete(true);
    await erstes;
    antworten[1].complete(true);
    await zweites;
    expect(w.aktiv, isTrue);
    expect(aufrufe.map((c) => c.method), ['beginne', 'ende', 'beginne']);
  });

  test('#707 ohne den Kanal (andere Plattform) kein Fehler', () async {
    final w = Weiterlaufen(kanal: const MethodChannel('test/gibt-es-nicht'));
    await w.beginne();
    expect(w.aktiv, isFalse);
    await w.verlassen();
    await w.ende();
  });

  group('im Dienst', () {
    late Directory ordner;
    setUp(() {
      ordner = Directory.systemTemp.createTempSync('pv_weiterlaufen_');
      Sicherungsstand.oeffne(ordner)
        ..einstellungen = const Sicherungseinstellungen(an: true)
        ..schliesse();
    });
    tearDown(() => ordner.deleteSync(recursive: true));

    Future<Sicherungsdienst> dienst(_Rolle rolle) async {
      final d = Sicherungsdienst(
        ordner: ordner,
        server: await starteAttrappe(),
        token: 'pv1_test',
        rolle: (_) => rolle,
        netz: (_) async => true,
        weiterlaufen: Weiterlaufen(kanal: _kanal),
      )..zugriff = Zugriff.erlaubt;
      addTearDown(d.dispose);
      return d;
    }

    Future<void> bis(bool Function() bedingung) async {
      for (var i = 0; i < 200 && !bedingung(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(bedingung(), isTrue);
    }

    test('„Jetzt sichern“ läuft weiter; endet die Zeit, hört der Lauf '
        'auf', () async {
      final rolle = _Rolle();
      final d = await dienst(rolle);

      final jetzt = d.sichereJetzt();
      await bis(() => rolle.angefragt.isNotEmpty);
      expect(aufrufe.map((c) => c.method), contains('beginne'));

      // In den Hintergrund: Die Aufgabe des Systems trägt ihn (und sonst
      // die kurze Hintergrundzeit), kein Abbruch wie unter Android.
      await d.imHintergrund();
      expect(aufrufe.last.method, 'verlassen');
      expect(d.laeuft, isTrue);

      await laufeAb();
      rolle.erste.complete();
      await jetzt;
      expect(rolle.angefragt, ['foto0'], reason: 'nach dem Ablauf nichts mehr');
      expect(aufrufe.last.method, 'ende');
      expect(d.laeuft, isFalse);

      await d.zurueckInDerApp();
      expect(aufrufe.map((c) => c.method), contains('zurueck'));
    });

    test('„Jetzt sichern“, während ein anderer Lauf die Sperre hält: '
        'das nächste Mal gibt es wieder eine Aufgabe', () async {
      final antwort = Completer<bool>();
      bote.setMockMethodCallHandler(_kanal, (c) async {
        aufrufe.add(c);
        if (c.method != 'beginne') return null;
        return antwort.isCompleted ? true : antwort.future;
      });
      final rolle = _Rolle()..erste.complete();
      final d = await dienst(rolle);
      final andere = Sicherungsstand.oeffne(ordner);
      addTearDown(andere.schliesse);
      expect(andere.sperre('hintergrund'), isTrue);

      await d.sichereJetzt();
      expect(d.wartet, Wartegrund.hintergrund);
      expect(aufrufe.map((c) => c.method), ['beginne', 'ende']);
      antwort.complete(true);
      await bis(() => aufrufe.length == 3);
      expect(aufrufe.last.method, 'ende');

      andere.gibFrei('hintergrund');
      await d.sichereJetzt();
      expect(
        aufrufe.where((c) => c.method == 'beginne'),
        hasLength(2),
        reason: 'der zweite Lauf reicht wieder ein',
      );
      expect(rolle.angefragt, hasLength(5));
    });

    test('ein Lauf, den die App selbst beginnt, reicht nichts ein', () async {
      final rolle = _Rolle()..erste.complete();
      final d = await dienst(rolle);
      await d.sichere();
      expect(rolle.angefragt, hasLength(5));
      expect(aufrufe.map((c) => c.method), isNot(contains('beginne')));
      expect(aufrufe.last.method, 'ende');
    });
  });

  testWidgets('#707 die Seite hält das Display wach, solange sie den Lauf '
      'zeigt', (tester) async {
    final geschaltet = <bool>[];
    final vorher = DisplayAn.schalte;
    DisplayAn.schalte = (an) async => geschaltet.add(an);
    addTearDown(() => DisplayAn.schalte = vorher);

    final ordner = Directory.systemTemp.createTempSync('pv_display_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true)
      ..schliesse();
    final d = _LaufenderDienst(ordner)..fortschritt = _halb;
    addTearDown(d.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Sicherungsseite(dienst: d),
      ),
    );
    await tester.pump();
    expect(
      find.text('Solange diese Seite offen ist, bleibt das Display an.'),
      findsOneWidget,
    );
    expect(geschaltet, [true]);

    await tester.pumpWidget(const SizedBox());
    expect(geschaltet, [true, false]);
  });
}
