import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/einstellungen/einstellungsstand.dart';
import 'package:photo_vault/screens/einstellungen/server.dart';
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/state/library_state.dart';

/// Die Einstellungen des verbundenen Rechners sagen, ob er gerade über das
/// Heimnetz oder von aussen mit dem Server spricht (#699) – aber nur, wenn
/// der Server eine Heimadresse meldet.
void main() {
  late Directory ordner;
  late LibraryState bib;

  setUp(() async {
    ordner = Directory.systemTemp.createTempSync('pv_heimnetz_ui_');
    LibraryLocation.nutzeFuerTests(anker: ordner);
    bib = LibraryState()
      ..db = AppDatabase(NativeDatabase.memory())
      ..paths = await StoragePaths.forTesting(
        Directory('${ordner.path}/library'),
      )
      ..verbindung = Verbindungsdatei(
        server: Uri.parse('https://fotos.example.de/'),
        konto: 'erika',
        geraet: 'Rechner',
        token: 't',
      );
  });
  tearDown(() async {
    bib.heimnetz?.schliesse();
    await bib.db.close();
    LibraryLocation.zuruecksetzenFuerTests();
    ordner.deleteSync(recursive: true);
  });

  Future<AppTexte> zeige(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: SingleChildScrollView(
              child: ServerGruppe(
                Einstellungsstand(
                  bib,
                  kontext: () => context,
                  aktiv: () => true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return AppTexte.of(tester.element(find.byType(Scaffold)));
  }

  testWidgets('ohne Heimadresse steht dazu nichts da', (tester) async {
    final t = await zeige(tester);
    expect(find.text(t.serverImHeimnetz), findsNothing);
    expect(find.text(t.serverVonAussen), findsNothing);
  });

  testWidgets('von aussen, bis die Heimadresse antwortet', (tester) async {
    bib.heimnetz = Heimnetz(
      Heimadresse(Uri.parse('https://nas.example:8791/'), 'ab' * 32),
      const Duration(seconds: 1),
      const Duration(minutes: 5),
      (_) => MockClient((_) async => http.Response('{}', 200)),
    );
    var t = await zeige(tester);
    expect(find.text(t.serverVonAussen), findsOneWidget);
    expect(await bib.heimnetz!.pruefe(), isTrue);
    t = await zeige(tester);
    expect(find.text(t.serverImHeimnetz), findsOneWidget);
    expect(find.text(t.serverVonAussen), findsNothing);
  });
}
