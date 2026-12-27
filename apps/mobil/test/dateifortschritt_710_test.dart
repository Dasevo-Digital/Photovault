// #710: Während der Sicherung zeigt ein Kreis, wie weit die Datei ist, der
// Balken immer den Gesamtstand nach Anzahl, und die Unterzeile nennt die
// Geschwindigkeit und die Restzeit der Datei.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/sicherung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/hintergrund.dart';
import 'package:photo_vault_mobil/sicherung/lauf.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';
import 'package:photo_vault_mobil/sicherung/tempo.dart';

/// Ein Dienst, der gerade läuft – ohne Kamerarolle und Server.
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

void main() {
  const mb = 1024 * 1024;

  Future<_LaufenderDienst> zeige(
    WidgetTester tester,
    Fortschritt f, {
    Locale sprache = const Locale('de'),
  }) async {
    final ordner = Directory.systemTemp.createTempSync('pv_dateikreis_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true)
      ..schliesse();
    final dienst = _LaufenderDienst(ordner)..fortschritt = f;
    addTearDown(dienst.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: sprache,
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Sicherungsseite(dienst: dienst),
      ),
    );
    await tester.pump();
    return dienst;
  }

  testWidgets('#710 Kreis je Datei, Balken nach Anzahl, Tempo und Restzeit', (
    tester,
  ) async {
    await zeige(
      tester,
      const Fortschritt(
        gesamt: 10,
        sicher: 4,
        hochgeladen: 1,
        vorhanden: 3,
        fehlgeschlagen: 0,
        datei: 'IMG_0001.MOV',
        bytes: 30 * mb,
        von: 120 * mb,
        tempo: 2.5 * mb,
      ),
    );
    final kreis = tester.widget<Dateikreis>(find.byType(Dateikreis));
    expect(kreis.anteil, closeTo(0.25, 1e-9));
    // Der Balken zeigt die Anzahl, nicht die Datei.
    final balken = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(balken.value, closeTo(0.4, 1e-9));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // 90 MB bei 2,5 MB/s: 36 s.
    expect(
      find.text('Lädt IMG_0001.MOV hoch · 2,5 MB/s · noch 36 s'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'IMG_0001\.MOV: 25\s?% hochgeladen')),
      findsOneWidget,
    );
  });

  testWidgets('#710 ohne Datei dreht sich der Kreis, ohne Tempo fehlt es', (
    tester,
  ) async {
    await zeige(
      tester,
      const Fortschritt(
        gesamt: 10,
        sicher: 4,
        hochgeladen: 0,
        vorhanden: 4,
        fehlgeschlagen: 0,
      ),
    );
    expect(tester.widget<Dateikreis>(find.byType(Dateikreis)).anteil, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('#710 auf Englisch mit Punkt und „left“', (tester) async {
    await zeige(
      tester,
      const Fortschritt(
        gesamt: 2,
        sicher: 0,
        hochgeladen: 0,
        vorhanden: 0,
        fehlgeschlagen: 0,
        datei: 'IMG_0002.HEIC',
        bytes: 0,
        von: 600 * mb,
        tempo: 1.2 * mb,
      ),
      sprache: const Locale('en'),
    );
    expect(
      find.text('Uploading IMG_0002.HEIC · 1.2 MB/s · 9 min left'),
      findsOneWidget,
    );
  });

  test('#710 Uploadtempo: gleitender Mittelwert, neue Datei ohne Sprung', () {
    var jetzt = DateTime(2026, 12, 27, 12);
    final t = Uploadtempo(uhr: () => jetzt);
    t.melde('a', 0);
    expect(t.bytesJeSekunde, isNull);
    jetzt = jetzt.add(const Duration(milliseconds: 500));
    t.melde('a', mb);
    expect(t.bytesJeSekunde, isNull, reason: 'zu kurz gemessen');
    jetzt = jetzt.add(const Duration(milliseconds: 1500));
    t.melde('a', 4 * mb);
    expect(t.bytesJeSekunde, closeTo(2 * mb, 1));
    // Die nächste Datei geht an einer früheren Stelle weiter: zählt nicht
    // als 50 MB in einem Augenblick.
    jetzt = jetzt.add(const Duration(seconds: 1));
    t.melde('b', 50 * mb);
    jetzt = jetzt.add(const Duration(seconds: 1));
    t.melde('b', 52 * mb);
    expect(t.bytesJeSekunde, closeTo(6 * mb / 4, 1));
    // Was älter ist als das Fenster, fällt heraus.
    jetzt = jetzt.add(const Duration(seconds: 20));
    t.melde('b', 53 * mb);
    expect(t.bytesJeSekunde, isNull);
    jetzt = jetzt.add(const Duration(seconds: 2));
    t.melde('b', 54 * mb);
    expect(t.bytesJeSekunde, closeTo(mb / 2, 1));
  });

  test('#710 die Benachrichtigung unter Android nennt Prozent und Tempo', () {
    final t = lookupAppTexte(const Locale('de'));
    final stand = benachrichtigungsstand(
      t,
      const Fortschritt(
        gesamt: 10,
        sicher: 4,
        hochgeladen: 1,
        vorhanden: 3,
        fehlgeschlagen: 0,
        datei: 'IMG_0001.MOV',
        bytes: 42 * mb,
        von: 100 * mb,
        tempo: 2.4 * mb,
      ),
      'de',
    );
    expect(stand['titel'], t.sicherungStand(4, 10));
    expect(
      (stand['text']! as String).replaceAll('\u00a0', ' '),
      'Lädt IMG_0001.MOV hoch · 42 % · 2,4 MB/s',
    );
    expect(stand['prozent'], 42);
    final ohne = benachrichtigungsstand(
      t,
      const Fortschritt(
        gesamt: 10,
        sicher: 4,
        hochgeladen: 0,
        vorhanden: 0,
        fehlgeschlagen: 0,
      ),
      'de',
    );
    expect(ohne['text'], t.sicherungBenachrichtigungText);
    expect(ohne['prozent'], -1);
  });

  test('#710 Texte für Tempo und Restzeit', () {
    expect(tempoText(2.4 * mb, 'de'), '2,4 MB/s');
    expect(tempoText(2.4 * mb, 'en'), '2.4 MB/s');
    expect(tempoText(300 * 1024, 'de'), '300 KB/s');
    expect(dauerText(const Duration(seconds: 45)), '45 s');
    expect(dauerText(const Duration(seconds: 61)), '2 min');
    expect(dauerText(const Duration(minutes: 65)), '1 h 5 min');
    expect(dauerText(const Duration(hours: 2)), '2 h');
    expect(restzeit(10, 20, null), isNull);
    expect(restzeit(20, 20, 5), Duration.zero);
    expect(restzeit(0, 10, 3), const Duration(seconds: 4));
  });
}
