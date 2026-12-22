import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/personenpassung.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/unpassende_gesichter_screen.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/services/meldungsdienst.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';
import 'package:photo_vault/widgets/automatisch_zugeordnet_marke.dart';

/// Unpassende Gesichter einer Person zuerst (#627).
///
/// Der Anlass: Unter fast tausend bestätigten Gesichtern einer Person lag
/// eines, das kaum zu ihrem Kern passte. Solche Fehlgriffe ziehen den Kern
/// zum Fremden hin und holen immer neue Vorschläge desselben Fremden nach –
/// finden liess sich der eine aber nur, wenn man alle durchsah.
void main() {
  Float32List v(List<double> werte) => Float32List.fromList(werte);

  group('die Rechnung', () {
    test('der Fremde unter den Bestätigten steht vorn', () {
      final ergebnis = passungZurPerson([
        (id: 'a1', vektor: v([1, 0.1, 0]), bestaetigt: true),
        (id: 'fremd', vektor: v([0, 1, 0]), bestaetigt: true),
        (id: 'a2', vektor: v([1, 0, 0.1]), bestaetigt: true),
        (id: 'a3', vektor: v([1, 0, 0]), bestaetigt: true),
      ]);
      expect(ergebnis.first.id, 'fremd');
      expect(ergebnis.first.wert, lessThan(0.2));
      // Die übrigen liegen weit darüber – nicht ganz bei 1, weil der
      // Fremde in ihrem Kern steckt. Genau das ist der Schaden.
      expect(ergebnis.skip(1).every((e) => e.wert! > 0.8), isTrue);
    });

    test('ein Gesicht wird am Kern ohne sich selbst gemessen', () {
      // Mit sich selbst im Kern läge der Fremde bei 1/√5 ≈ 0,45 und sähe
      // passender aus, als er ist – bei einer kleinen Person ein grosser
      // Unterschied. Ohne sich: genau 0, er hat mit den anderen nichts
      // gemein.
      final ergebnis = {
        for (final e in passungZurPerson([
          (id: 'a1', vektor: v([1, 0, 0]), bestaetigt: true),
          (id: 'a2', vektor: v([1, 0, 0]), bestaetigt: true),
          (id: 'fremd', vektor: v([0, 1, 0]), bestaetigt: true),
        ]))
          e.id: e.wert,
      };
      expect(ergebnis['fremd'], closeTo(0, 1e-9));
      expect(ergebnis['a1'], closeTo(1 / math.sqrt2, 1e-9));
    });

    test('automatische Zuordnungen bilden den Kern nicht mit, werden '
        'aber gemessen', () {
      // Dieselbe Regel wie in der Wiedererkennung (#626). Sonst höben
      // drei automatisch zugeordnete Gesichter desselben Fremden sich
      // gegenseitig nach oben.
      final ergebnis = passungZurPerson([
        (id: 'a1', vektor: v([1, 0, 0]), bestaetigt: true),
        (id: 'a2', vektor: v([1, 0, 0]), bestaetigt: true),
        for (var i = 0; i < 3; i++)
          (id: 'auto$i', vektor: v([0, 1, 0]), bestaetigt: false),
      ]);
      final werte = {for (final e in ergebnis) e.id: e.wert};
      expect(werte['auto0'], closeTo(0, 1e-9));
      expect(werte['a1'], closeTo(1, 1e-9));
      expect(
        ergebnis.take(3).map((e) => e.id),
        everyElement(startsWith('auto')),
      );
    });

    test('ohne Vergleich kein Wert, und es steht am Ende', () {
      // Das einzige bestätigte Gesicht hat nichts, woran es sich messen
      // liesse – ihm lässt sich nichts nachsagen.
      final ergebnis = passungZurPerson([
        (id: 'allein', vektor: v([1, 0, 0]), bestaetigt: true),
        (id: 'auto', vektor: v([0, 1, 0]), bestaetigt: false),
      ]);
      expect([for (final e in ergebnis) e.id], ['auto', 'allein']);
      expect(ergebnis.last.wert, isNull);
      expect(passungZurPerson(const []), isEmpty);
    });
  });

  group('die Ansicht', () {
    late Directory wurzel;
    late AppDatabase db;
    late LibraryState bib;

    Future<void> gesicht(
      String id,
      List<double> werte, {
      bool automatisch = false,
    }) => db
        .into(db.faces)
        .insert(
          FacesCompanion.insert(
            id: id,
            assetId: 'a1',
            personId: const Value('p1'),
            boxX: 0.2,
            boxY: 0.2,
            boxW: 0.2,
            boxH: 0.2,
            cropRelativePath: Value('faces/$id.jpg'),
            embedding: Value(blobFromEmbeddingFloats(v(werte))),
            automatischZugeordnet: Value(automatisch),
          ),
        );

    setUp(() async {
      wurzel = Directory.systemTemp.createTempSync('pv_unpassend_');
      db = AppDatabase(NativeDatabase.memory());
      final pfade = await StoragePaths.forTesting(
        Directory(p.join(wurzel.path, 'lib')),
      );
      bib = LibraryState()
        ..db = db
        ..paths = pfade
        ..backupService = BackupService(db, pfade);
      melde.verlaufLeeren();
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: 'a1',
              originalFileName: 'a1.jpg',
              relativePath: 'originals/a1.jpg',
              checksum: 'c1',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2026, 1, 1),
              importedAt: DateTime(2026, 1, 1),
            ),
          );
      await db.createPerson(PeopleCompanion.insert(id: 'p1', name: 'Anna'));
      await gesicht('a1', [1, 0.1, 0]);
      await gesicht('a2', [1, 0, 0.1]);
      await gesicht('a3', [1, 0, 0]);
      await gesicht('fremd', [0, 1, 0]);
      await gesicht('auto', [0.6, 0.8, 0], automatisch: true);
    });

    tearDown(() async {
      await db.close();
      wurzel.deleteSync(recursive: true);
    });

    Future<void> zeige(WidgetTester tester) async {
      final person = await (db.select(
        db.people,
      )..where((t) => t.id.equals('p1'))).getSingle();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          theme: buildDarkTheme(),
          home: UnpassendeGesichterScreen(library: bib, person: person),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tippe(WidgetTester tester, String id) async {
      await tester.tap(find.byKey(ValueKey(id)));
      // Die Kachel wartet, ob ein Doppelklick folgt.
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
    }

    testWidgets('das unpassendste Gesicht steht oben links', (tester) async {
      await zeige(tester);
      final orte = {
        for (final id in ['a1', 'a2', 'a3', 'fremd', 'auto'])
          id: tester.getTopLeft(find.byKey(ValueKey(id))),
      };
      final reihenfolge = orte.keys.toList()
        ..sort((a, b) {
          final dy = orte[a]!.dy.compareTo(orte[b]!.dy);
          return dy != 0 ? dy : orte[a]!.dx.compareTo(orte[b]!.dx);
        });
      // Danach das automatisch zugeordnete, das halb danebenliegt.
      expect(reihenfolge.take(2), ['fremd', 'auto']);
      // Die Ähnlichkeit steht an der Kachel, die automatische Zuordnung
      // ist gekennzeichnet.
      expect(find.text('0.03'), findsOneWidget);
      expect(find.byType(AutomatischZugeordnetMarke), findsOneWidget);
    });

    testWidgets('nichts ist vorausgewählt; Gewähltes wird gelöst', (
      tester,
    ) async {
      await zeige(tester);
      expect(find.text('Nichts ausgewählt'), findsOneWidget);

      await tippe(tester, 'fremd');
      await tester.tap(find.text('Ein Gesicht von Anna lösen'));
      await tester.pumpAndSettle();

      final uebrig = {for (final f in await db.facesForPerson('p1')) f.id};
      expect(uebrig, {'a1', 'a2', 'a3', 'auto'});
      // Die Liste ist neu gemessen und ohne das Gelöste.
      expect(find.byKey(const ValueKey('fremd')), findsNothing);
      expect(find.text('Nichts ausgewählt'), findsOneWidget);
      expect(melde.verlauf.first.text, 'Ein Gesicht ist wieder unbenannt.');
    });

    testWidgets('mehrere gehen als ein Befehl (#652)', (tester) async {
      final befehle = <Befehl<Object?>>[];
      db.befehlsbeobachter.add((b, _) => befehle.add(b));
      await zeige(tester);
      await tippe(tester, 'fremd');
      await tippe(tester, 'auto');
      await tester.tap(find.text('2 Gesichter von Anna lösen'));
      await tester.pumpAndSettle();

      expect(befehle, hasLength(1));
      expect((befehle.single as ZuordnungenLoesen).gesichtIds.toSet(), {
        'fremd',
        'auto',
      });
      final uebrig = {for (final f in await db.facesForPerson('p1')) f.id};
      expect(uebrig, {'a1', 'a2', 'a3'});
      expect(melde.verlauf.first.text, '2 Gesichter sind wieder unbenannt.');
    });

    testWidgets('ohne Erkennungsdaten ein Satz statt eines leeren Rasters', (
      tester,
    ) async {
      await (db.delete(db.faces)).go();
      await zeige(tester);
      expect(
        find.text('Anna hat noch keine Gesichter mit Erkennungsdaten.'),
        findsOneWidget,
      );
    });
  });
}
