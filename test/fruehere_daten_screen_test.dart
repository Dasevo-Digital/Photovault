import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/fruehere_daten_screen.dart';
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/services/platform/folder_access.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';

/// Der Startbildschirm für Daten einer früheren Kennung, die das System
/// dieser Fassung nicht freigibt (#510). Bis dahin hing die App in diesem
/// Fall auf der Ladeanzeige.
class _Zustand extends LibraryState {
  _Zustand(this._sperre);
  final FruehereDatenGesperrt _sperre;
  int geklaert = 0;
  Object? fehler;
  @override
  FruehereDatenGesperrt? get fruehereGesperrt => _sperre;
  @override
  Future<void> fruehereDatenGeklaert() async {
    geklaert++;
    if (fehler case final f?) throw f;
  }
}

class _Dialog implements FolderAccess {
  String? antwort;
  String? startOrdner;
  @override
  bool get usesAccessToken => true;
  @override
  Future<PickedFolder?> pickFolder({String? message}) async => null;

  @override
  Future<String?> gibOrdnerFrei(String ordner, {String? message}) async {
    startOrdner = ordner;
    return antwort;
  }

  @override
  Future<String?> resolveRoot({String? path, String? token}) async => path;
}

void main() {
  late Directory tmp;
  late Directory alt;
  late Directory neu;
  late _Dialog dialog;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('pv_fruehere');
    alt = Directory(p.join(tmp.path, 'alt', 'PhotoVault'))
      ..createSync(recursive: true);
    File(p.join(alt.path, 'library.sqlite')).writeAsStringSync('db');
    neu = Directory(p.join(tmp.path, 'neu', 'PhotoVault'));
    dialog = _Dialog();
    LibraryLocation.nutzeFuerTests(anker: tmp, zugriff: dialog);
  });
  tearDown(() {
    LibraryLocation.zuruecksetzenFuerTests();
    tmp.deleteSync(recursive: true);
  });

  Future<_Zustand> zeige(WidgetTester tester, {bool macos = true}) async {
    final zustand = _Zustand(FruehereDatenGesperrt(alt, neu));
    // Der Text ist lang; im kleinen Testfenster lägen die Knöpfe sonst
    // unterhalb des sichtbaren Bereichs.
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        theme: buildLightTheme(),
        home: FruehereDatenScreen(library: zustand, macos: macos),
      ),
    );
    return zustand;
  }

  testWidgets('nennt den alten Ort und bietet alle Wege an', (tester) async {
    await zeige(tester);
    expect(find.text('Bisherige Daten freigeben'), findsOneWidget);
    expect(find.text(alt.path), findsOneWidget);
    expect(find.text('Ordner freigeben …'), findsOneWidget);
    expect(find.text('Ohne die bisherigen Daten beginnen'), findsOneWidget);
    expect(find.text('Photo Vault beenden'), findsOneWidget);
  });

  testWidgets('der Dialog öffnet am alten Ort; ein anderer Ordner wird '
      'abgewiesen, der richtige übernommen', (tester) async {
    final zustand = await zeige(tester);

    dialog.antwort = p.join(alt.path, 'library');
    await tester.runAsync(() async {
      await tester.tap(find.text('Ordner freigeben …'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(dialog.startOrdner, alt.path);
    expect(find.textContaining('Das war ein anderer Ordner'), findsOneWidget);
    expect(zustand.geklaert, 0);
    expect(alt.existsSync(), isTrue);

    dialog.antwort = alt.path;
    await tester.runAsync(() async {
      await tester.tap(find.text('Ordner freigeben …'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    // Unter Last dauert der Umzug länger als eine feste Wartezeit.
    for (var i = 0; i < 100 && zustand.geklaert == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(zustand.geklaert, 1);
    expect(File(p.join(neu.path, 'library.sqlite')).existsSync(), isTrue);
    expect(alt.existsSync(), isFalse);
  });

  testWidgets('abgebrochener Dialog ändert nichts', (tester) async {
    final zustand = await zeige(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Ordner freigeben …'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(zustand.geklaert, 0);
    expect(find.textContaining('Das war ein anderer Ordner'), findsNothing);
    expect(alt.existsSync(), isTrue);
  });

  testWidgets('Neubeginn erst nach Rückfrage; die alten Daten bleiben', (
    tester,
  ) async {
    final zustand = await zeige(tester);
    await tester.tap(find.text('Ohne die bisherigen Daten beginnen'));
    await tester.pumpAndSettle();
    expect(find.text('Ohne die bisherigen Daten beginnen?'), findsOneWidget);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(zustand.geklaert, 0);

    await tester.tap(find.text('Ohne die bisherigen Daten beginnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neu beginnen'));
    await tester.pump();
    for (var i = 0; i < 20 && zustand.geklaert == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(zustand.geklaert, 1);
    expect(File(p.join(alt.path, 'library.sqlite')).existsSync(), isTrue);
    expect(
      await tester.runAsync(
        () => LibraryLocation.uebernimmFruehereKennung(neu, [alt]),
      ),
      isA<Directory>().having((d) => d.path, 'path', neu.path),
      reason: 'der nächste Start fragt nicht wieder',
    );
  });

  testWidgets('außerhalb von macOS: kein Ordnerdialog, sondern Erneut '
      'versuchen', (tester) async {
    final zustand = await zeige(tester, macos: false);
    expect(find.text('Ordner freigeben …'), findsNothing);
    expect(find.textContaining('Prüfe die Zugriffsrechte'), findsOneWidget);
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pump();
    expect(zustand.geklaert, 1);
    expect(dialog.startOrdner, isNull);
  });

  testWidgets('ein Fehler danach steht da, und die Knöpfe gehen wieder', (
    tester,
  ) async {
    final zustand = await zeige(tester, macos: false);
    zustand.fehler = StateError('kaputt');
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pump();
    expect(find.textContaining('Das hat nicht geklappt'), findsOneWidget);
    final knopf = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Erneut versuchen'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(knopf.onPressed, isNotNull);
  });
}
