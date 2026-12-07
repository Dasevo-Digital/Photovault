import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/screens/albums_screen.dart';
import 'package:photo_vault/screens/calendar_screen.dart';
import 'package:photo_vault/screens/people_screen.dart';
import 'package:photo_vault/screens/timeline_year_overview.dart';
import 'package:photo_vault/services/backup_service.dart';
import 'package:photo_vault/state/library_state.dart';
import 'package:photo_vault/theme/app_theme.dart';

class _Mitschrift extends QueryInterceptor {
  final abfragen = <String>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    abfragen.add(statement);
    return executor.runSelect(statement, args);
  }
}

/// Baut [kind] bei jedem [_WirtState.neu] neu – wie es jeder Neuaufbau
/// darüber tut (ein Fenster, das seine Grösse ändert, ein Wechsel des
/// Themas, ein `notifyListeners` der Bibliothek).
class _Wirt extends StatefulWidget {
  const _Wirt({super.key, required this.kind});

  final Widget Function() kind;

  @override
  State<_Wirt> createState() => _WirtState();
}

class _WirtState extends State<_Wirt> {
  /// Ein neues Kind bei jedem Aufbau, wie bei jedem Neuaufbau darüber.
  void neu() => setState(() {});

  @override
  Widget build(BuildContext context) => widget.kind();
}

/// #536: Kalender, Jahresübersicht, Alben und Personen erzeugten ihre
/// Datenströme in `build()`. Jeder Neuaufbau – ein Klick in der
/// Mehrfachauswahl daneben, eine Änderung der Fenstergrösse – kündigte das
/// alte Abo und schloss ein neues, und das neue fragte die Datenbank von
/// vorn. Jetzt hält der Zustand den Strom.
void main() {
  late Directory wurzel;
  late _Mitschrift mitschrift;
  late AppDatabase db;
  late LibraryState library;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_stroeme_');
    mitschrift = _Mitschrift();
    db = AppDatabase(NativeDatabase.memory().interceptWith(mitschrift));
    final pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    library = LibraryState()
      ..db = db
      ..paths = pfade
      ..backupService = BackupService(db, pfade);
    for (var i = 0; i < 3; i++) {
      await db
          .into(db.assets)
          .insert(
            AssetsCompanion.insert(
              id: 'a$i',
              originalFileName: 'a$i.jpg',
              relativePath: 'originals/a$i.jpg',
              checksum: 'c$i',
              type: 'IMAGE',
              fileCreatedAt: DateTime(2024 + i, 3, 5, 10),
              importedAt: DateTime(2026),
            ),
          );
    }
    await db.fuehreAus(AlbumAnlegen('alb', 'Sommer', DateTime(2026)));
    await db.createPerson(PeopleCompanion.insert(id: 'p1', name: 'Anna'));
  });

  tearDown(() async {
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  /// Die Ströme aller [StreamBuilder] unter [kind], in Baumreihenfolge.
  List<Stream<Object?>?> stroeme(WidgetTester tester) => [
    for (final w in tester.widgetList(
      find.byWidgetPredicate((w) => w is StreamBuilder),
    ))
      (w as StreamBuilder).stream,
  ];

  /// Zeigt [kind] in einem [_Wirt] und baut es fünfmal neu. Prüft, dass
  /// jeder [StreamBuilder] darunter seinen Strom behält, und gibt zurück,
  /// wie oft dabei eine Abfrage lief, auf die [passt] zutrifft.
  Future<int> abfragenBeiNeuaufbau(
    WidgetTester tester,
    Widget Function() kind,
    bool Function(String sql) passt,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final wirt = GlobalKey<_WirtState>();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        theme: buildDarkTheme(),
        home: Scaffold(
          body: _Wirt(key: wirt, kind: kind),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      mitschrift.abfragen.where(passt),
      isNotEmpty,
      reason: 'die Abfrage läuft beim ersten Aufbau',
    );
    final vorher = stroeme(tester);
    expect(vorher, isNotEmpty);
    mitschrift.abfragen.clear();
    for (var i = 0; i < 5; i++) {
      wirt.currentState!.neu();
      await tester.pumpAndSettle();
      final jetzt = stroeme(tester);
      expect(jetzt, hasLength(vorher.length));
      for (var j = 0; j < jetzt.length; j++) {
        expect(
          identical(jetzt[j], vorher[j]),
          isTrue,
          reason: 'Strom ${j + 1} von ${jetzt.length} neu erzeugt',
        );
      }
    }
    final n = mitschrift.abfragen.where(passt).length;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    return n;
  }

  bool jahre(String sql) => sql.contains("strftime('%Y'");

  testWidgets('Kalender', (tester) async {
    expect(
      await abfragenBeiNeuaufbau(
        tester,
        () => CalendarScreen(library: library),
        jahre,
      ),
      0,
    );
  });

  testWidgets('Monate eines Jahres', (tester) async {
    expect(
      await abfragenBeiNeuaufbau(
        tester,
        () => MonatsuebersichtScreen(library: library, jahr: 2025),
        (sql) => sql.contains("strftime('%m'"),
      ),
      0,
    );
  });

  testWidgets('Jahresübersicht der Zeitleiste', (tester) async {
    expect(
      await abfragenBeiNeuaufbau(
        tester,
        () => TimelineYearOverview(library: library),
        jahre,
      ),
      0,
    );
  });

  testWidgets('Alben und intelligente Alben', (tester) async {
    expect(
      await abfragenBeiNeuaufbau(
        tester,
        () => AlbumsScreen(library: library),
        (sql) =>
            sql.contains('FROM "albums"') ||
            sql.contains('FROM "saved_searches"'),
      ),
      0,
    );
  });

  testWidgets('Personen', (tester) async {
    expect(
      await abfragenBeiNeuaufbau(
        tester,
        () => PeopleScreen(library: library),
        (sql) => sql.startsWith('SELECT * FROM "people"'),
      ),
      0,
    );
  });
}
