import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/zweitfenster.dart';

/// Das zweite Fenster der Sichtung (#511): wer zeigt, wer die Tasten
/// bekommt, was hinübergeht, und was darin steht.
class _Quelle implements Zweitquelle {
  final tasten = <KeyEvent>[];
  @override
  KeyEventResult zweitTaste(KeyEvent event) {
    tasten.add(event);
    return KeyEventResult.handled;
  }
}

const _kanal = MethodChannel('photo_vault/zweitfenster');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory wurzel;
  late AppDatabase db;
  late StoragePaths pfade;

  setUp(() async {
    wurzel = Directory.systemTemp.createTempSync('pv_zweit_');
    db = AppDatabase(NativeDatabase.memory());
    pfade = await StoragePaths.forTesting(
      Directory(p.join(wurzel.path, 'lib')),
    );
    Zweitfenster.instanz.zuruecksetzen();
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'a',
            originalFileName: 'IMG_0001.JPG',
            relativePath: 'originals/a.jpg',
            checksum: 'c',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2024),
            importedAt: DateTime(2026),
            rating: const Value(3),
            isFavorite: const Value(true),
          ),
        );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kanal, null);
    Zweitfenster.instanz.zuruecksetzen();
    await db.close();
    wurzel.deleteSync(recursive: true);
  });

  test('die letzte Quelle bekommt die Tasten, eine abgemeldete nicht '
      'mehr', () {
    final z = Zweitfenster.instanz;
    final raster = _Quelle(), vollbild = _Quelle();
    const taste = KeyDownEvent(
      physicalKey: PhysicalKeyboardKey.digit3,
      logicalKey: LogicalKeyboardKey.digit3,
      timeStamp: Duration.zero,
    );
    expect(z.taste(taste), KeyEventResult.ignored);
    z.zeige('a', db: db, pfade: pfade, quelle: raster);
    z.zeige('b', db: db, pfade: pfade, quelle: vollbild);
    expect(z.kennung, 'b');
    expect(z.taste(taste), KeyEventResult.handled);
    expect(vollbild.tasten, hasLength(1));
    expect(raster.tasten, isEmpty);
    z.meldeAb(raster);
    expect(z.taste(taste), KeyEventResult.handled, reason: 'fremde Abmeldung');
    z.meldeAb(vollbild);
    expect(z.taste(taste), KeyEventResult.ignored);
    expect(z.kennung, 'b', reason: 'das Foto bleibt stehen');
  });

  test('eine Taste übersteht den Weg über den Kanal', () {
    const unten = KeyDownEvent(
      physicalKey: PhysicalKeyboardKey.arrowRight,
      logicalKey: LogicalKeyboardKey.arrowRight,
      timeStamp: Duration.zero,
    );
    final zurueck = tasteAusKarte(tasteAlsKarte(unten)!)!;
    expect(zurueck, isA<KeyDownEvent>());
    expect(zurueck.logicalKey, LogicalKeyboardKey.arrowRight);
    const gehalten = KeyRepeatEvent(
      physicalKey: PhysicalKeyboardKey.digit5,
      logicalKey: LogicalKeyboardKey.digit5,
      timeStamp: Duration.zero,
    );
    expect(tasteAusKarte(tasteAlsKarte(gehalten)!), isA<KeyRepeatEvent>());
    const los = KeyUpEvent(
      physicalKey: PhysicalKeyboardKey.digit5,
      logicalKey: LogicalKeyboardKey.digit5,
      timeStamp: Duration.zero,
    );
    expect(tasteAlsKarte(los), isNull);
  });

  test(
    'Tasten aus dem Fenster erreichen die Quelle, „geschlossen“ schliesst',
    () async {
      final z = Zweitfenster.instanz;
      final quelle = _Quelle();
      z.zeige('a', db: db, pfade: pfade, quelle: quelle);
      await z.vonNativ(
        MethodCall('taste', {
          'schluessel': LogicalKeyboardKey.keyF.keyId,
          'wiederholung': false,
        }),
      );
      expect(quelle.tasten.single.logicalKey, LogicalKeyboardKey.keyF);
      await z.vonNativ(const MethodCall('geschlossen'));
      expect(z.offen, isFalse);
    },
  );

  test('ohne native Anbindung bleibt es zu', () async {
    expect(Zweitfenster.instanz.offen, isFalse);
    expect(await Zweitfenster.instanz.oeffnen(titel: 'x'), isFalse);
  });

  test('geöffnet geht Bilddatei samt Angaben hinüber und folgt der '
      'Datenbank', () async {
    final gesendet = <Map<String, Object?>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kanal, (aufruf) async {
          if (aufruf.method == 'oeffne') return true;
          if (aufruf.method == 'zeige') {
            gesendet.add((aufruf.arguments as Map).cast<String, Object?>());
          }
          return null;
        });
    final z = Zweitfenster.instanz;
    z.zeige('a', db: db, pfade: pfade, quelle: _Quelle());
    expect(await z.oeffnen(titel: 'Probe'), isTrue);
    expect(z.offen, isTrue);
    for (var i = 0; i < 20 && gesendet.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(gesendet.last['name'], 'IMG_0001.JPG');
    expect(gesendet.last['sterne'], 3);
    expect(gesendet.last['favorit'], isTrue);
    expect(gesendet.last['pfad'], pfade.absolute('originals/a.jpg').path);

    await db.fuehreAus(const BewertungSetzen(['a'], 5));
    for (var i = 0; i < 20 && gesendet.last['sterne'] != 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(gesendet.last['sterne'], 5);
    await z.schliessen();
    expect(z.offen, isFalse);
  }, skip: !Zweitfenster.verfuegbar);

  testWidgets('die Seite der zweiten Engine zeigt Name, Sterne und Favorit '
      'und reicht Tasten weiter, Esc schliesst', (tester) async {
    final inhalt = ValueNotifier<Zweitinhalt?>(null);
    final tasten = <KeyEvent>[];
    var geschlossen = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppTexte.localizationsDelegates,
        supportedLocales: AppTexte.supportedLocales,
        home: ZweitfensterSeite(
          inhalt: inhalt,
          beiTaste: (e) {
            tasten.add(e);
            return true;
          },
          beiSchliessen: () => geschlossen++,
        ),
      ),
    );
    expect(find.textContaining('Hauptfenster'), findsOneWidget);
    inhalt.value = const Zweitinhalt(
      pfad: '/gibt/es/nicht.jpg',
      name: 'IMG_0002.JPG',
      sterne: 2,
      farbe: 'red',
      favorit: true,
    );
    await tester.pump();
    expect(find.text('IMG_0002.JPG'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNWidgets(2));
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    expect(
      tasten.whereType<KeyDownEvent>().single.logicalKey,
      LogicalKeyboardKey.digit4,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(geschlossen, 1);
    inhalt.dispose();
  });
}
