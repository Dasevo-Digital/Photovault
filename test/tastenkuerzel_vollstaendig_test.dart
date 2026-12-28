import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/zweitfenster.dart';
import 'package:photo_vault/widgets/tastenkuerzel.dart';

/// **Jede Taste, die etwas tut, muss in der Tafel stehen.**
///
/// Die Übersicht gab es seit Langem, ihre eigene Klassendoku begründete sie
/// damit, dass Nutzer die Kürzel sonst „aus dem Quellcode kennen oder
/// erraten" müssten. Fassung 2.5.0 legte dem Raster neun neue Tasten bei –
/// Umschalt-Klick, Strg-Klick, die vier Pfeile, 0–5, 6–9, F, Esc, Eingabe –
/// und trug keine davon dort ein. Dazu kamen im Vollbild die Farbmarken
/// 6–9. Der Befund der 2.5.0-Runde war, dass die Bewertungen brachlagen,
/// weil der Weg dorthin fehlte; der Weg zu ihrem Ersatz fehlte genauso.
///
/// Dieser Prüfstand liest die Tastenbehandlung im Quelltext und verlangt
/// für jede dort behandelte Taste einen Eintrag in der Tafel.
void main() {
  /// Welche Tasten [rasterbedienung.dart] tatsächlich abfängt.
  Set<String> behandelteRastertasten() {
    final quelle = File('lib/widgets/rasterbedienung.dart').readAsStringSync();
    final rumpf = quelle.substring(
      quelle.indexOf('KeyEventResult rasterTaste'),
    );
    final gefunden = <String>{};
    for (final m in RegExp(r'LogicalKeyboardKey\.(\w+)').allMatches(rumpf)) {
      gefunden.add(m.group(1)!);
    }
    // Ziffern kommen nicht als LogicalKeyboardKey vor, sondern über
    // bewertungFuerZiffer/farbmarkeFuerZiffer.
    if (rumpf.contains('bewertungFuerZiffer')) gefunden.add('_ziffern0bis5');
    if (rumpf.contains('farbmarkeFuerZiffer')) gefunden.add('_ziffern6bis9');
    return gefunden;
  }

  /// Was in der Tafel für diese Taste stehen muss.
  const erwartet = <String, String>{
    'arrowLeft': '←',
    'arrowRight': '→',
    'arrowUp': '↑',
    'arrowDown': '↓',
    'escape': 'Esc',
    'enter': '⏎',
    'numpadEnter': '⏎',
    'keyF': 'F',
    // Zweites Fenster der Sichtung (#511), nur unter macOS.
    'keyZ': 'Z',
    '_ziffern0bis5': '0 – 5',
    '_ziffern6bis9': '6 – 9',
  };

  testWidgets('die Tafel nennt jede Taste, die das Raster abfängt', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(child: Tastenkuerzeltafel()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gezeigt = [
      for (final w in tester.widgetList<Text>(find.byType(Text))) w.data ?? '',
    ].join(' | ');

    final fehlen = <String>[];
    for (final taste in behandelteRastertasten()) {
      // Das zweite Fenster gibt es nur unter macOS (#511); anderswo
      // steht Z zu Recht nicht auf der Tafel.
      if (taste == 'keyZ' && !Zweitfenster.verfuegbar) continue;
      final zeichen = erwartet[taste];
      // Eine Taste, die dieser Prüfstand nicht kennt, ist ebenfalls ein
      // Befund: Sie kam dazu, ohne dass jemand an die Tafel dachte.
      if (zeichen == null) {
        fehlen.add('$taste (in diesem Prüfstand nicht eingetragen)');
        continue;
      }
      if (!gezeigt.contains(zeichen)) fehlen.add('$taste -> „$zeichen"');
    }
    expect(
      fehlen,
      isEmpty,
      reason:
          'Diese Tasten tun etwas, stehen aber in keiner Übersicht:\n'
          '${fehlen.join('\n')}',
    );

    // Und die beiden Mausgriffe, die kein LogicalKeyboardKey sind.
    expect(gezeigt, contains('Umschalt-Klick'));
    expect(gezeigt, anyOf(contains('⌘-Klick'), contains('Strg-Klick')));
  });

  group('die Taste davor (#742)', () {
    /// Alle Texte der Tafel, in [sprache] und mit oder ohne ⌘.
    Future<String> tafel(
      WidgetTester tester, {
      required bool mac,
      String sprache = 'de',
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(sprache),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Tastenkuerzeltafel(mitBefehlstaste: mac),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return [
        for (final w in tester.widgetList<Text>(find.byType(Text)))
          w.data ?? '',
      ].join(' | ');
    }

    testWidgets('unter Linux und Windows steht Strg, nirgends ⌘', (
      tester,
    ) async {
      final gezeigt = await tafel(tester, mac: false);
      expect(gezeigt, isNot(contains('⌘')));
      expect(gezeigt, contains('Strg+1 – Strg+0'));
      expect(gezeigt, contains('Strg+K'));
      expect(gezeigt, contains('Alles Weitere über Strg+K.'));
      expect(gezeigt, contains('Strg+9 Stammbaum'));
      expect(gezeigt, contains('Strg-Klick'));
      expect(gezeigt, contains('Strg + Wischen'));
    });

    testWidgets('auf Englisch Ctrl', (tester) async {
      final gezeigt = await tafel(tester, mac: false, sprache: 'en');
      expect(gezeigt, isNot(contains('⌘')));
      expect(gezeigt, isNot(contains('Strg')));
      expect(gezeigt, contains('Ctrl+1 – Ctrl+0'));
      expect(gezeigt, contains('Everything else via Ctrl+K.'));
      expect(gezeigt, contains('Ctrl-click'));
      expect(gezeigt, contains('Ctrl + swipe'));
    });

    testWidgets('am Mac ⌘', (tester) async {
      final gezeigt = await tafel(tester, mac: true);
      expect(gezeigt, isNot(contains('Strg')));
      expect(gezeigt, contains('⌘1 – ⌘0'));
      expect(gezeigt, contains('Alles Weitere über ⌘K.'));
      expect(gezeigt, contains('⌘-Klick'));
      expect(gezeigt, contains('⌘ + Wischen'));
    });
  });

  testWidgets('der Abschnitt Vollbildansicht nennt jede Taste der '
      'Einzelansicht', (tester) async {
    // Drittel-Raster (R) und Fokus-Peaking (P) wertete die Einzelansicht
    // aus, die Tafel nannte sie nicht.
    final quelle = File(
      'lib/screens/asset_viewer_screen.dart',
    ).readAsStringSync();
    final start = quelle.indexOf('KeyEventResult _handleKeyEvent');
    final rumpf = quelle.substring(start, quelle.indexOf('\n  }\n', start));
    final behandelt = <String>{
      for (final m in RegExp(r'LogicalKeyboardKey\.(\w+)').allMatches(rumpf))
        m.group(1)!,
      if (rumpf.contains('bewertungFuerZiffer')) '_ziffern0bis5',
      if (rumpf.contains('farbmarkeFuerZiffer')) '_ziffern6bis9',
    };
    final de = lookupAppTexte(const Locale('de'));
    final zeichen = <String, String>{
      'arrowLeft': '←',
      'arrowRight': '→',
      'space': de.kuerzelLeertaste,
      'escape': 'Esc',
      'backspace': '⌫',
      'delete': 'Delete',
      'keyF': 'F',
      'keyR': 'R',
      'keyP': 'P',
      'keyZ': 'Z',
      '_ziffern0bis5': '0 – 5',
      '_ziffern6bis9': '6 – 9',
    };

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(child: Tastenkuerzeltafel()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final abschnitt = find
        .ancestor(
          of: find.text(de.kuerzelVollbild),
          matching: find.byType(Column),
        )
        .first;
    final tasten = {
      for (final w in tester.widgetList<Text>(
        find.descendant(of: abschnitt, matching: find.byType(Text)),
      ))
        w.data ?? '',
    };

    final fehlen = <String>[];
    for (final taste in behandelt) {
      if (taste == 'keyZ' && !Zweitfenster.verfuegbar) continue;
      final z = zeichen[taste];
      if (z == null) {
        fehlen.add('$taste (in diesem Prüfstand nicht eingetragen)');
      } else if (!tasten.any((t) => t.split(' / ').contains(z))) {
        fehlen.add('$taste -> „$z"');
      }
    }
    expect(fehlen, isEmpty, reason: fehlen.join('\n'));
  });

  test('die Tafel ist nicht nur über „?" erreichbar', () {
    // Der eigentliche Befund: Eine Übersicht der Tastenkürzel hinter einem
    // Tastenkürzel, das nirgends genannt wird, ist keine Übersicht.
    final einstellungen = File(
      'lib/screens/settings_screen.dart',
    ).readAsStringSync();
    expect(
      einstellungen,
      contains('Tastenkuerzeltafel()'),
      reason: 'die Einstellungen sind der auffindbare Weg dorthin',
    );
  });
}
