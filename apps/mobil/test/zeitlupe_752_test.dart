import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/sicherung.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

class _LeereRolle implements Kamerarolle {
  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => [];

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => ids;
}

/// #752: Eine Zeitlupe, deren Fassung dreimal scheiterte, lief bis dahin
/// ohne Hinweis für immer in Echtzeit im Archiv. Die Sicherungsseite nennt
/// sie jetzt und versucht sie auf Wunsch gleich noch einmal.
void main() {
  testWidgets('die Sicherungsseite nennt Zeitlupen ohne Fassung; „Erneut '
      'versuchen“ gibt sie frei', (tester) async {
    final ordner = Directory.systemTemp.createTempSync('pv_zeitlupe_752_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final s = Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true);
    for (var i = 0; i < Sicherungsstand.videofassungVersuche; i++) {
      s
        ..videofassungGescheitert('a')
        ..videofassungGescheitert('b');
    }
    s
      ..videofassungGescheitert('c')
      ..merkeVideofassung('d', 'zeitlupe:ohne')
      ..schliesse();
    final d = Sicherungsdienst(
      ordner: ordner,
      server: Uri.parse('http://127.0.0.1:9'),
      token: 'pv1_test',
      rolle: (_) => _LeereRolle(),
      netz: (_) async => false,
    )..zugriff = Zugriff.erlaubt;
    addTearDown(d.dispose);
    expect(d.zeitlupenOhneFassung, 2);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Sicherungsseite(dienst: d),
      ),
    );
    final t = AppTexte.of(tester.element(find.byType(Sicherungsseite)));
    final zeile = find.widgetWithText(
      ListTile,
      t.sicherungZeitlupenOhneFassung(2),
    );
    await tester.scrollUntilVisible(
      zeile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(zeile, findsOneWidget);
    expect(find.text(t.sicherungZeitlupenHinweis), findsOneWidget);

    await tester.tap(
      find.descendant(of: zeile, matching: find.text(t.sicherungErneut)),
    );
    await tester.pump();
    expect(d.zeitlupenOhneFassung, 0);
    expect(zeile, findsNothing);
  });
}
