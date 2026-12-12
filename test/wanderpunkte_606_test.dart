import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/wanderobjekte.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/widgets/wanderpunkt_zeile.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    Future<void> punkt(int id, Wanderart art, double b, double l, String? n) =>
        db
            .into(db.wanderpunkte)
            .insert(
              WanderpunkteCompanion.insert(
                osmId: Value(id),
                artNr: art.index,
                breite: b,
                laenge: l,
                name: Value(n),
                hoehe: Value(art == Wanderart.gipfel ? 1141.2 : null),
              ),
            );
    await punkt(1, Wanderart.gipfel, 51.7991, 10.6156, 'Brocken');
    await punkt(2, Wanderart.wegweiser, 51.7992, 10.6157, 'Brockenstrasse');
    await punkt(3, Wanderart.huette, 51.8100, 10.6300, 'Hütte am Hang');
    await punkt(4, Wanderart.aussicht, 51.7993, 10.6158, null);
    Future<void> foto(String id, double? b, double? l) => db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: '$id.jpg',
            relativePath: 'originals/$id.jpg',
            checksum: id,
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025, 8),
            importedAt: DateTime(2026),
            latitude: Value(b),
            longitude: Value(l),
          ),
        );
    await foto('gipfel', 51.7995, 10.6160); // rund 50 m vom Kreuz
    await foto('hang', 51.7950, 10.6156); // rund 450 m tiefer
    await foto('ohne', null, null);
  });
  tearDown(() => db.close());

  test('der nächste benannte Punkt, ohne Wegweiser, im Umkreis', () async {
    final p = await db.naechsterWanderpunkt(51.7995, 10.6160);
    expect(p!.punkt.name, 'Brocken');
    expect(p.meter, inInclusiveRange(30, 80));
    expect(await db.naechsterWanderpunkt(51.7950, 10.6156), isNull);
  });

  test('die Suche nach dem Namen findet Fotos im Umkreis (#606)', () async {
    expect(await db.textfundstellen('Brocken'), ['gipfel']);
    expect(await db.textfundstellen('Brockenstrasse'), isEmpty);
    expect(await db.textfundstellen('Hütte'), isEmpty);
  });

  testWidgets('das Infoblatt nennt Gipfel, Höhe und Abstand', (tester) async {
    final asset = await db.assetById('gipfel');
    await tester.runAsync(
      () => tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            body: WanderpunktZeile(db: db, asset: asset!),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.text('Brocken'), findsOneWidget);
    expect(find.textContaining('Gipfel · 1141 m ·'), findsOneWidget);
  });
}
