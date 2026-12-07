// #539: Die Rangfolge der Inhaltssuche rechnet der Server. Vorher holte
// das Telefon nur den Suchvektor und lud dafür alle Bildvektoren in den
// Speicher der Oberfläche (97 MB bei 50.000 Fotos).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/alben.dart';
import 'package:photo_vault_mobil/seiten/raster.dart';
import 'package:photo_vault_mobil/seiten/suche.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Was der Server zu sehen bekam.
class _Server {
  final suchen = <Map<String, List<String>>>[];
  final vektoren = <String>[];

  /// Die Kennungen, die `api/v1/suche` liefert; `null` heisst 404.
  List<String>? rangfolge = const [];

  Future<http.Response> antworte(http.Request r) async {
    if (r.url.path == '/api/v1/suche') {
      suchen.add(r.url.queryParametersAll);
      final k = rangfolge;
      return k == null
          ? http.Response('{"fehler": "kein Modell"}', 404)
          : http.Response(jsonEncode({'kennungen': k, 'aufnahmen': []}), 200);
    }
    if (r.url.path == '/api/v1/suche/text') {
      vektoren.add('${(jsonDecode(r.body) as Map)['text']}');
      return http.Response(
        jsonEncode({
          'vektor': [1.0, 0.0],
          'text': 'x',
        }),
        200,
      );
    }
    return http.Response('{}', 404);
  }
}

Future<(Sitzung, AppDatabase, _Server)> _sitzung(
  WidgetTester tester,
  Map<String, (int, int)> aufnahmen,
) async {
  final ordner = Directory.systemTemp.createTempSync('pv_inhalt_');
  addTearDown(() => ordner.deleteSync(recursive: true));
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.runAsync(() async {
    for (final MapEntry(key: id, value: (jahr, sterne)) in aufnahmen.entries) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'pruef-$id',
          type: 'IMAGE',
          fileCreatedAt: DateTime(jahr, 7, 4),
          importedAt: DateTime(2026),
          rating: Value(sterne),
        ),
      );
    }
  });
  final pfade = (await tester.runAsync(() => StoragePaths.forTesting(ordner)))!;
  final server = _Server();
  final verbindung = Serververbindung(
    Uri.parse('https://fotos.example/'),
    't',
    client: MockClient(server.antworte),
  );
  return (
    Sitzung()
      ..db = db
      ..paths = pfade
      ..abgleich = Abgleich(db, verbindung),
    db,
    server,
  );
}

Future<void> _ruhe(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

Future<AppTexte> _zeige(WidgetTester tester, Widget seite) async {
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppTexte.localizationsDelegates,
      supportedLocales: AppTexte.supportedLocales,
      home: Scaffold(body: seite),
    ),
  );
  await tester.pumpAndSettle();
  return AppTexte.of(tester.element(find.byWidget(seite)));
}

Future<void> _suche(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await _ruhe(tester);
}

List<String> _raster(WidgetTester tester) => [
  for (final z
      in tester.widget<AufnahmenRaster>(find.byType(AufnahmenRaster)).zeilen)
    z.id,
];

Future<void> _abbauen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
}

void main() {
  const aufnahmen = {
    'strand19': (2019, 5),
    'strand20': (2020, 0),
    'berg19': (2019, 4),
  };

  testWidgets('der Server rechnet die Rangfolge, das Telefon zeigt sie', (
    tester,
  ) async {
    final (sitzung, _, server) = await _sitzung(tester, aufnahmen);
    // Eine Kennung, die das Telefon (noch) nicht hat, fällt weg.
    server.rangfolge = ['strand20', 'fehlt', 'strand19'];
    await _zeige(tester, Suche(sitzung: sitzung));

    await _suche(tester, 'Strand');
    expect(_raster(tester), ['strand20', 'strand19']);
    expect(server.vektoren, isEmpty, reason: 'kein Suchvektor mehr');
    final q = server.suchen.single;
    expect(q['text'], ['Strand']);
    expect(q['modus'], ['inhalt']);
    expect(q['anzahl'], ['1']);
    await _abbauen(tester);
  });

  testWidgets('was der Satzleser findet, geht als Filter mit', (tester) async {
    final (sitzung, _, server) = await _sitzung(tester, aufnahmen);
    server.rangfolge = ['strand19'];
    await _zeige(tester, Suche(sitzung: sitzung));

    await _suche(tester, 'Strand 2019');
    expect(_raster(tester), ['strand19']);
    final q = server.suchen.single;
    expect(q['text'], ['Strand']);
    expect(q['von'], ['2019-01-01']);
    expect(q['bis'], ['2019-12-31']);
    await _abbauen(tester);
  });

  testWidgets('Kriterien, die der Server nicht kennt: das Telefon rechnet', (
    tester,
  ) async {
    final (sitzung, db, server) = await _sitzung(tester, aufnahmen);
    await tester.runAsync(() async {
      for (final (id, v) in [
        ('strand19', [1.0, 0.0]),
        ('berg19', [0.0, 1.0]),
        ('strand20', [1.0, 0.1]),
      ]) {
        await db.saveEmbedding(id, Float32List.fromList(v));
      }
    });
    await _zeige(tester, Suche(sitzung: sitzung));

    // „mit 4 Sternen“ kennt der Server nicht. Er nennte die besten 200
    // aller Fotos, und erst danach nach Sternen zu sieben verlöre Treffer.
    await _suche(tester, 'Strand mit 4 Sternen');
    expect(server.suchen, isEmpty);
    expect(server.vektoren, ['Strand']);
    expect(_raster(tester), ['strand19', 'berg19']);
    // Der Vorrat hielte sonst seine Uhr über das Testende hinaus offen.
    sitzung.gibSpeicherFrei();
    await _abbauen(tester);
  });

  testWidgets('ohne Modell auf dem Server: im Text suchen', (tester) async {
    final (sitzung, _, server) = await _sitzung(tester, aufnahmen);
    server.rangfolge = null;
    final t = await _zeige(tester, Suche(sitzung: sitzung));

    await _suche(tester, 'strand');
    expect(find.text(t.sucheKeinModell), findsOneWidget);
    expect(_raster(tester).toSet(), {'strand19', 'strand20'});
    await _abbauen(tester);
  });

  testWidgets('ein intelligentes Album nach Inhalt fragt ebenso den Server', (
    tester,
  ) async {
    final (sitzung, db, server) = await _sitzung(tester, aufnahmen);
    server.rangfolge = ['berg19', 'strand19'];
    final suche = (await tester.runAsync(() async {
      await db.createSavedSearch(
        's1',
        'Berge',
        SearchFilters(
          query: 'Berg',
          startDate: DateTime(2019),
          endDate: DateTime(2019, 12, 31),
        ),
      );
      return (await db.gespeicherteSuchen()).single;
    }))!;
    await _zeige(
      tester,
      IntelligentesAlbumSeite(sitzung: sitzung, suche: suche),
    );
    await _ruhe(tester);

    final q = server.suchen.single;
    expect(q['text'], ['Berg']);
    expect(q['von'], ['2019-01-01']);
    expect(server.vektoren, isEmpty);
    expect(_raster(tester), ['berg19', 'strand19']);
    await _abbauen(tester);
  });

  test('Speicherdruck gibt den Vorrat der Bildvektoren frei', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final sitzung = Sitzung()
      ..db = db
      ..abgleich = Abgleich(
        db,
        Serververbindung(Uri.parse('https://fotos.example/'), 't'),
      );
    final vorher = await db.einbettungenImSpeicher();
    expect(identical(await db.einbettungenImSpeicher(), vorher), isTrue);
    sitzung.gibSpeicherFrei();
    expect(identical(await db.einbettungenImSpeicher(), vorher), isFalse);
  });
}
