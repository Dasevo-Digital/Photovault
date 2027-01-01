import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/widgets/seitenverhaeltnis.dart';

/// Feste Seitenverhältnisse beim Zuschneiden (#616).
void main() {
  const flaeche = Size(600, 400);

  test('die Werte, auch getauscht und als Original', () {
    expect(Seitenverhaeltnis.frei.wert(1.5), isNull);
    expect(Seitenverhaeltnis.quadrat.wert(1.5), 1);
    expect(Seitenverhaeltnis.dreiZwei.wert(1.5), 1.5);
    expect(Seitenverhaeltnis.dreiZwei.wert(1.5, getauscht: true), 2 / 3);
    expect(Seitenverhaeltnis.vierFuenf.wert(1.5), 0.8);
    expect(Seitenverhaeltnis.neunSechzehn.wert(1), 9 / 16);
    expect(Seitenverhaeltnis.original.wert(0.75), 0.75);
    expect(Seitenverhaeltnis.original.wert(0.75, getauscht: true), 4 / 3);
    expect(Seitenverhaeltnis.frei.tauschbar, isFalse);
    expect(Seitenverhaeltnis.quadrat.tauschbar, isFalse);
    expect(Seitenverhaeltnis.sechzehnNeun.tauschbar, isTrue);
  });

  test('mittig: das grösste Rechteck im Verhältnis', () {
    expect(
      mittigMitVerhaeltnis(1, flaeche),
      const Rect.fromLTWH(100, 0, 400, 400),
    );
    final breit = mittigMitVerhaeltnis(16 / 9, flaeche);
    expect(breit.width, 600);
    expect(breit.height, closeTo(337.5, 1e-9));
    expect(breit.center, flaeche.center(Offset.zero));
  });

  group('rahmenMitVerhaeltnis', () {
    test('folgt dem Zeiger entlang der Diagonale', () {
      final r = rahmenMitVerhaeltnis(
        const Offset(100, 100),
        const Offset(300, 300),
        1,
        flaeche,
      );
      expect(r, const Rect.fromLTWH(100, 100, 200, 200));
      // Nur waagerecht gezogen: wächst trotzdem, halb so schnell.
      final waag = rahmenMitVerhaeltnis(
        const Offset(100, 100),
        const Offset(300, 100),
        1,
        flaeche,
      );
      expect(waag, const Rect.fromLTWH(100, 100, 100, 100));
    });

    test('nach links oben gezogen liegt es links oben', () {
      final r = rahmenMitVerhaeltnis(
        const Offset(400, 300),
        const Offset(250, 200),
        3 / 2,
        flaeche,
      );
      expect(r.right, 400);
      expect(r.bottom, 300);
      expect(r.width / r.height, closeTo(1.5, 1e-9));
      expect(r.width, closeTo(150, 1e-9));
    });

    test('am Rand wird es kleiner, nicht schief', () {
      final r = rahmenMitVerhaeltnis(
        const Offset(500, 100),
        const Offset(900, 380),
        4 / 5,
        flaeche,
      );
      expect(r.right, lessThanOrEqualTo(600));
      expect(r.bottom, lessThanOrEqualTo(400));
      expect(r.width / r.height, closeTo(0.8, 1e-9));
      expect(r.width, closeTo(100, 1e-9));
    });

    test('mindestens so gross wie verlangt', () {
      final r = rahmenMitVerhaeltnis(
        const Offset(100, 100),
        const Offset(101, 101),
        2,
        flaeche,
        mindest: 40,
      );
      expect(r.height, 40);
      expect(r.width, 80);
    });

    test('ein Anfasser klappt nicht über die feste Ecke', () {
      final r = rahmenMitVerhaeltnis(
        const Offset(100, 100),
        const Offset(50, 60),
        1,
        flaeche,
        mindest: 40,
        rechts: true,
        unten: true,
      );
      expect(r, const Rect.fromLTWH(100, 100, 40, 40));
    });
  });

  testWidgets('die Knöpfe melden Wahl und Tauschen', (tester) async {
    Seitenverhaeltnis? gewaehlt;
    bool? getauscht;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: SeitenverhaeltnisAuswahl(
            wert: Seitenverhaeltnis.dreiZwei,
            getauscht: false,
            beiWahl: (w, g) {
              gewaehlt = w;
              getauscht = g;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('16:9'));
    expect((gewaehlt, getauscht), (Seitenverhaeltnis.sechzehnNeun, false));
    await tester.tap(find.byIcon(Icons.crop_rotate));
    expect((gewaehlt, getauscht), (Seitenverhaeltnis.dreiZwei, true));
  });
}
