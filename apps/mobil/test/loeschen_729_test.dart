// #729: Löschen vom Telefon unter Android – ab Android 11 in den
// Papierkorb der Galerie, unter Android 10 höchstens ein paar auf einmal,
// unter Android 7 bis 9 mit Schreibrecht, und jeder Fehler mit Meldung.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/loeschen.dart';
import 'package:photo_vault_mobil/sicherung/photo_manager_rolle.dart';

void main() {
  test('die Löschweise folgt der Android-Version', () {
    expect(PhotoManagerRolle.loeschweiseFuer(35), Loeschweise.papierkorb);
    expect(PhotoManagerRolle.loeschweiseFuer(30), Loeschweise.papierkorb);
    expect(PhotoManagerRolle.loeschweiseFuer(29), Loeschweise.einzeln);
    expect(PhotoManagerRolle.loeschweiseFuer(28), Loeschweise.sofort);
    expect(PhotoManagerRolle.loeschweiseFuer(24), Loeschweise.sofort);
    // Unbekannt: wie das Neueste, mit Rückfrage des Systems.
    expect(PhotoManagerRolle.loeschweiseFuer(null), Loeschweise.papierkorb);
  });

  test('das Manifest trägt das Schreibrecht nur bis Android 9', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      RegExp(
        r'android:name="android\.permission\.WRITE_EXTERNAL_STORAGE"\s*'
        r'android:maxSdkVersion="28"',
      ).hasMatch(manifest),
      isTrue,
    );
  });

  test('die Rolle löscht ab Android 11 über den Papierkorb', () {
    // Der Weg selbst läuft nur am Gerät; hier, dass er im Code steht und
    // nicht wieder auf das endgültige Löschen zurückfällt.
    final quelle = File(
      'lib/sicherung/photo_manager_rolle.dart',
    ).readAsStringSync();
    expect(quelle, contains('PhotoManager.editor.android.moveToTrash('));
  });

  test('was im Papierkorb der Galerie liegt, ist nicht mehr da', () async {
    // photo_manager findet ab Android 11 auch Einträge im Papierkorb. Sonst
    // galt ein gelöschtes Foto 30 Tage lang weiter als „auf dem Telefon“.
    AssetEntity eintrag(String id, {bool imKorb = false}) =>
        AssetEntity(id: id, typeInt: 1, width: 1, height: 1, isTrashed: imKorb);
    final telefon = {
      'da': eintrag('da'),
      'korb': eintrag('korb', imKorb: true),
      'auch': eintrag('auch'),
    };
    final da = await PhotoManagerRolle.aufDemTelefon([
      'da',
      'korb',
      'weg',
      'auch',
    ], holen: (id) async => telefon[id]);
    expect([for (final a in da) a.id], ['da', 'auch']);

    // vorhanden() und das Löschen in den Papierkorb gehen beide darüber.
    final quelle = File(
      'lib/sicherung/photo_manager_rolle.dart',
    ).readAsStringSync();
    expect('await aufDemTelefon('.allMatches(quelle), hasLength(2));
    expect(quelle, isNot(contains('await AssetEntity.fromId(')));
  });

  group('vomGeraetLoeschen', () {
    late ScaffoldMessengerState bote;
    late AppTexte t;

    Future<void> baue(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (c) {
                bote = ScaffoldMessenger.of(c);
                t = AppTexte.of(c);
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
    }

    final ids = [for (var i = 0; i < 25; i++) 'f$i'];

    testWidgets('unter Android 10 höchstens einige auf einmal', (tester) async {
      await baue(tester);
      List<String>? gefragt;
      final r = await vomGeraetLoeschen(
        bote,
        t,
        ids,
        (x) async => (gefragt = x).length,
        weise: () async => Loeschweise.einzeln,
      );
      expect(gefragt, ids.sublist(0, einzelnHoechstens));
      expect(r, (geloescht: einzelnHoechstens, offen: 5));
      expect(mitRest(t, 'Fertig.', r!), 'Fertig. ${t.vomGeraetRest(5)}');
    });

    testWidgets('sonst alle auf einmal', (tester) async {
      await baue(tester);
      for (final w in [
        Loeschweise.papierkorb,
        Loeschweise.zuletztGeloescht,
        Loeschweise.sofort,
      ]) {
        List<String>? gefragt;
        final r = await vomGeraetLoeschen(
          bote,
          t,
          ids,
          (x) async => (gefragt = x).length,
          weise: () async => w,
        );
        expect(gefragt, ids, reason: '$w');
        expect(r, (geloescht: 25, offen: 0));
        expect(mitRest(t, 'Fertig.', r!), 'Fertig.');
      }
    });

    testWidgets('lehnt das System ab, kommt eine Meldung', (tester) async {
      // Vorher verschwand bei „Speicher freigeben“ nur die Suchmeldung.
      await baue(tester);
      final r = await vomGeraetLoeschen(
        bote,
        t,
        ids,
        (_) async => throw PlatformException(code: 'deleteWithIds failed'),
        weise: () async => Loeschweise.sofort,
      );
      expect(r, isNull);
      await tester.pump();
      expect(find.text(t.vomGeraetFehler), findsOneWidget);
    });

    testWidgets('jede Löschweise hat ihren eigenen Hinweis', (tester) async {
      await baue(tester);
      final hinweise = {
        for (final w in Loeschweise.values) loeschhinweis(t, w),
      };
      expect(hinweise, hasLength(Loeschweise.values.length));
      expect(
        loeschhinweis(t, Loeschweise.einzeln),
        t.loeschenAuchTelefonHinweisAndroid10(einzelnHoechstens),
      );
    });
  });
}
