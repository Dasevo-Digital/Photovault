// #542: Teilen am Telefon hält Privatzonen ein – ein Foto von dort geht
// ohne Ort hinaus, ein Video bleibt liegen; was ausserhalb liegt, geht
// Bit für Bit als Original.
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/als_jpeg.dart' show teilordnerWurzel;
import 'package:photo_vault_mobil/seiten/auswahl.dart';
import 'package:photo_vault_mobil/seiten/betrachter.dart';
import 'package:photo_vault_mobil/seiten/weitergabe.dart';
import 'package:photo_vault_mobil/sitzung.dart';

import 'hilfen/kopie.dart';

/// Zuhause bei 54°19' N, 10°7' E – die Privatzone.
const _zuhause = (breite: 54 + 19 / 60, laenge: 10 + 7 / 60);

/// Der Urlaub weit weg in den Alpen.
const _urlaub = (breite: 47 + 25 / 60, laenge: 10 + 59 / 60);

/// Ein JPEG mit Kamera und – mit [ort] – Ort im EXIF, wie vom Telefon.
Uint8List _jpeg({({double breite, double laenge})? ort}) {
  final bild = img.Image(width: 48, height: 32);
  img.fill(bild, color: img.ColorRgb8(40, 160, 90));
  bild.exif.imageIfd.model = 'Kamera-Modell';
  if (ort == null) {
    return Uint8List.fromList(img.encodeJpg(bild, quality: 90));
  }
  final gps = bild.exif.gpsIfd;
  img.IfdValueRational grad(double wert) {
    final g = wert.floor();
    final m = ((wert - g) * 60).round();
    return img.IfdValueRational(g, 1)
      ..value.addAll(img.IfdValueRational(m, 1).value)
      ..value.addAll(img.IfdValueRational(0, 1).value);
  }

  gps[1] = img.IfdValueAscii('N');
  gps[2] = grad(ort.breite);
  gps[3] = img.IfdValueAscii('E');
  gps[4] = grad(ort.laenge);
  return Uint8List.fromList(img.encodeJpg(bild, quality: 90));
}

bool _mitGps(Uint8List bytes) =>
    !(img.decodeJpgExif(bytes)?.gpsIfd.isEmpty ?? true);

/// Was geteilt wurde: Name und Inhalt jeder Datei.
typedef _Geteilt = List<({String name, Uint8List bytes})>;

void main() {
  late Directory ordner;
  late AppDatabase db;
  late Sitzung sitzung;
  late List<_Geteilt> geteilt;
  late List<String> abgerufen;
  late Map<String, Uint8List> originale;

  /// Was der Server unter `ohneort` liefert: dasselbe Bild ohne Ort.
  final ohneOrt = _jpeg();

  /// Eine Kopie mit Fotos zuhause (in der Zone), einem im Urlaub, einem
  /// Video zuhause und der Videohälfte eines Live Photos ohne eigenen Ort.
  /// Der Server liefert unter `ohneort` dasselbe Bild ohne GPS.
  Future<void> aufbauen(WidgetTester tester, {bool zone = true}) async {
    ordner = Directory.systemTemp.createTempSync('pv_privatzone_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    // Die Kopien ohne Ort in einem eigenen Ordner – den räumt kein anderer
    // Test weg, der gleichzeitig eine Sitzung startet.
    teilordnerWurzel = Directory('${ordner.path}/temp')..createSync();
    addTearDown(() => teilordnerWurzel = null);
    db = testkopie();
    addTearDown(db.close);
    abgerufen = [];
    originale = {
      'heim': _jpeg(ort: _zuhause),
      'heic': _jpeg(ort: _zuhause),
      'weg': _jpeg(ort: _urlaub),
      'film': Uint8List.fromList(List.filled(64, 7)),
    };
    // Der Server zum Schein beantwortet nur `ohneort` – im Testlauf gehen
    // keine echten Anfragen hinaus.
    final server = MockClient((r) async {
      abgerufen.add(r.url.path);
      final m = RegExp(
        r'^/api/v1/aufnahmen/([^/]+)/ohneort$',
      ).firstMatch(r.url.path);
      if (m == null || !originale.containsKey(m[1])) {
        return http.Response('', 404);
      }
      return http.Response.bytes(
        ohneOrt,
        200,
        headers: {'content-type': 'image/jpeg'},
      );
    });
    final pfade = (await tester.runAsync(
      () => StoragePaths.forTesting(ordner),
    ))!;
    await tester.runAsync(() async {
      Future<void> lege(
        String id,
        String name,
        String typ,
        ({double breite, double laenge})? ort, {
        String? verknuepft,
      }) async {
        final relativ = 'originals/$id${typ == 'VIDEO' ? '.mov' : '.jpg'}';
        final f = pfade.absolute(relativ);
        await f.parent.create(recursive: true);
        await f.writeAsBytes(originale[id] ?? [1, 2, 3]);
        await db.insertAsset(
          AssetsCompanion.insert(
            id: id,
            originalFileName: name,
            relativePath: relativ,
            checksum: 'pruef-$id',
            type: typ,
            fileCreatedAt: DateTime(2025),
            importedAt: DateTime(2026),
            latitude: Value(ort?.breite),
            longitude: Value(ort?.laenge),
            linkedAssetId: Value(verknuepft),
          ),
        );
      }

      await lege('heim', 'IMG_0001.JPG', 'IMAGE', _zuhause);
      await lege('heic', 'IMG_0002.HEIC', 'IMAGE', _zuhause);
      await lege('weg', 'IMG_0003.JPG', 'IMAGE', _urlaub);
      await lege('film', 'IMG_0004.MOV', 'VIDEO', _zuhause);
      await lege('live', 'IMG_0001.MOV', 'VIDEO', null, verknuepft: 'heim');
      if (zone) {
        await db.fuehreAus(
          EigenenOrtSpeichern(
            ortId: 'heim',
            name: 'Zuhause',
            breite: _zuhause.breite,
            laenge: _zuhause.laenge,
            radiusM: 300,
            angelegtAm: DateTime(2026, 12, 7),
            privatzone: true,
          ),
        );
      }
    });
    sitzung = Sitzung()
      ..db = db
      ..paths = pfade
      ..abgleich = Abgleich(
        db,
        Serververbindung(
          Uri.parse('https://fotos.example/'),
          't',
          client: server,
        ),
      );
    geteilt = [];
    final vorher = teileDateien;
    teileDateien = (dateien, namen) async => geteilt.add([
      for (final (i, d) in dateien.indexed)
        (name: namen[i], bytes: File(d.path).readAsBytesSync()),
    ]);
    addTearDown(() => teileDateien = vorher);
  }

  /// Lässt echte Ein- und Ausgabe laufen, bis [da] gilt (höchstens etwa
  /// zehn Sekunden – im vollen Testlauf ist die Platte langsamer). [ruhig]:
  /// danach warten, bis nichts mehr läuft – nicht beim Video, das lädt
  /// weiter.
  Future<void> bis(
    WidgetTester tester,
    bool Function() da, {
    bool ruhig = true,
  }) async {
    for (var i = 0; i < 500 && !da(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(da(), isTrue);
    if (ruhig) await tester.pumpAndSettle();
  }

  Widget app(Widget home) => MaterialApp(
    locale: const Locale('de'),
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    home: home,
  );

  Future<List<Rasterzeile>> zeilen(
    WidgetTester tester,
    List<String> ids,
  ) async {
    final alle = (await tester.runAsync(() => db.assetsByIds(ids)))!;
    return [
      for (final id in ids) Rasterzeile.aus(alle.firstWhere((a) => a.id == id)),
    ];
  }

  Future<AppTexte> blatt(WidgetTester tester, List<String> ids) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final z = await zeilen(tester, ids);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: const SizedBox.expand(),
          bottomSheet: Auswahlleiste(
            sitzung: sitzung,
            zeilen: z,
            aufheben: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppTexte.of(tester.element(find.byType(Auswahlleiste)));
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('mehrere Originale: aus der Zone ohne Ort, ein Video von dort '
      'bleibt liegen, alles andere Bit für Bit', (tester) async {
    await aufbauen(tester);
    final t = await blatt(tester, ['heim', 'heic', 'weg', 'film']);
    await tippe(tester, find.text(t.auswahlTeilen));
    // Das Blatt sagt vorher, dass es ohne Ort hinausgeht.
    expect(find.textContaining(t.teilenPrivatzone), findsOneWidget);
    await tippe(tester, find.text(t.teilenOriginal));
    await bis(tester, () => geteilt.isNotEmpty);

    final dateien = geteilt.single;
    expect(
      [for (final d in dateien) d.name],
      [
        'IMG_0001.JPG',
        // Kein HEIC mehr, sondern das JPEG vom Server.
        'IMG_0002.jpg',
        'IMG_0003.JPG',
      ],
    );
    for (final d in dateien.take(2)) {
      expect(d.bytes, ohneOrt, reason: d.name);
      expect(_mitGps(d.bytes), isFalse, reason: d.name);
    }
    expect(_mitGps(originale['heim']!), isTrue);
    expect(dateien[2].bytes, originale['weg'], reason: 'Bit für Bit');
    expect(abgerufen, [
      '/api/v1/aufnahmen/heim/ohneort',
      '/api/v1/aufnahmen/heic/ohneort',
    ]);
    expect(find.text(t.teilenPrivatzoneAusgelassen(1)), findsOneWidget);
  });

  testWidgets('ohne Privatzone gehen alle Originale unverändert', (
    tester,
  ) async {
    await aufbauen(tester, zone: false);
    final t = await blatt(tester, ['heim', 'film']);
    await tippe(tester, find.text(t.auswahlTeilen));
    expect(find.textContaining(t.teilenPrivatzone), findsNothing);
    await tippe(tester, find.text(t.teilenOriginal));
    await bis(tester, () => geteilt.isNotEmpty);
    expect(
      [for (final d in geteilt.single) d.bytes],
      [originale['heim'], originale['film']],
    );
    expect(abgerufen, isEmpty);
  });

  testWidgets('nur Videos aus der Zone: nichts geteilt, nur der Hinweis', (
    tester,
  ) async {
    await aufbauen(tester);
    final t = await blatt(tester, ['film']);
    await tippe(tester, find.text(t.auswahlTeilen));
    await tippe(tester, find.text(t.teilenOriginal));
    await bis(
      tester,
      () => find.text(t.teilenPrivatzoneAusgelassen(1)).evaluate().isNotEmpty,
    );
    expect(geteilt, isEmpty);
    expect(find.text(t.betrachterNichtGeladen), findsNothing);
  });

  testWidgets('„Aufs Gerät“ legt das Original ab – auch aus der Zone, es ist '
      'die eigene Ablage', (tester) async {
    await aufbauen(tester);
    final ablage = _Ablage();
    final vorher = Auswahlleiste.ablage;
    Auswahlleiste.ablage = ablage;
    addTearDown(() => Auswahlleiste.ablage = vorher);
    final t = await blatt(tester, ['heim']);
    await tippe(tester, find.text(t.auswahlHerunterladen));
    await bis(tester, () => ablage.gespeichert.isNotEmpty);
    expect(ablage.gespeichert.single, originale['heim']);
    expect(abgerufen, isEmpty);
  });

  group('Betrachter', () {
    Future<AppTexte> betrachter(WidgetTester tester, String id) async {
      await tester.pumpWidget(
        app(
          Betrachter(
            sitzung: sitzung,
            zeilen: await zeilen(tester, [id]),
            start: 0,
          ),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      return AppTexte.of(tester.element(find.byType(Betrachter)));
    }

    Future<void> ende(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
    }

    testWidgets('ein Foto aus der Zone geht als Original ohne Ort', (
      tester,
    ) async {
      await aufbauen(tester);
      final t = await betrachter(tester, 'heim');
      await tester.tap(find.byTooltip(t.betrachterTeilen));
      await bis(
        tester,
        () => find.text(t.teilenOriginal).evaluate().isNotEmpty,
      );
      expect(find.textContaining(t.teilenPrivatzone), findsOneWidget);
      await tester.tap(find.text(t.teilenOriginal));
      await bis(tester, () => geteilt.isNotEmpty);
      final d = geteilt.single.single;
      expect(d.name, 'IMG_0001.JPG');
      expect(d.bytes, ohneOrt);
      expect(_mitGps(d.bytes), isFalse);
      await ende(tester);
    });

    testWidgets('ein Video aus der Zone wird nicht geteilt', (tester) async {
      await aufbauen(tester);
      final t = await betrachter(tester, 'film');
      await tester.tap(find.byTooltip(t.betrachterTeilen));
      await bis(
        tester,
        () => find.text(t.teilenPrivatzoneVideo).evaluate().isNotEmpty,
        ruhig: false,
      );
      expect(geteilt, isEmpty);
      expect(abgerufen, isEmpty);
      await ende(tester);
    });
  });

  testWidgets('die Videohälfte eines Live Photos fragt ihr Foto; ohne '
      'Server geht aus der Zone nichts', (tester) async {
    await aufbauen(tester);
    // Der Fehler, den [f] wirft – gefangen noch in der echten Zeit.
    Future<Object?> fehler(Future<Object?> Function() f) async =>
        tester.runAsync<Object?>(() async {
          try {
            await f();
            return null;
          } on Object catch (e) {
            return e;
          }
        });

    final live = (await tester.runAsync(() => db.assetById('live')))!;
    expect(live.latitude, isNull);
    expect(
      await fehler(() => Weitergabe(sitzung).datei(live)),
      isA<OrtNichtEntfernbar>(),
    );

    sitzung.abgleich = null;
    final heim = (await tester.runAsync(() => db.assetById('heim')))!;
    final weg = (await tester.runAsync(() => db.assetById('weg')))!;
    expect(
      await fehler(() => Weitergabe(sitzung).datei(heim)),
      isA<KeineVerbindung>(),
    );
    final draussen = (await tester.runAsync(
      () => Weitergabe(sitzung).datei(weg),
    ))!;
    expect(draussen.ohneOrt, isFalse);
    expect(draussen.datei.readAsBytesSync(), originale['weg']);
  });

  test('der Name folgt dem, was ankommt', () {
    expect(nameOhneOrt('IMG_1.JPG', jpeg: true), 'IMG_1.JPG');
    expect(nameOhneOrt('IMG_1.jpeg', jpeg: true), 'IMG_1.jpeg');
    expect(nameOhneOrt('IMG_1.HEIC', jpeg: true), 'IMG_1.jpg');
    expect(nameOhneOrt('Scan.dng', jpeg: true), 'Scan.jpg');
    expect(nameOhneOrt('Bild.gif', jpeg: false), 'Bild.gif');
  });
}

/// Die Fotomediathek zum Schein: merkt, welche Bytes abgelegt wurden.
class _Ablage extends Geraeteablage {
  final gespeichert = <Uint8List>[];

  @override
  Future<bool> zugriff() async => true;

  @override
  Future<({String id, DateTime geaendert})?> speichere(
    File f,
    Rasterzeile z,
    Geraeteangaben angaben,
  ) async {
    gespeichert.add(f.readAsBytesSync());
    return (id: 'lokal-${z.id}', geaendert: DateTime(2026));
  }
}
