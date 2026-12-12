import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:photo_vault_mobil/bilder.dart';
import 'package:photo_vault_mobil/einmal_geladen.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sicherung/hintergrund.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

/// Eine Kamerarolle, deren erste Abfrage wartet, bis der Test sie freigibt.
class _Rolle implements Kamerarolle {
  var abfragen = 0;
  final erste = Completer<void>();

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async {
    abfragen++;
    if (abfragen == 1) await erste.future;
    return const [];
  }

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => 0;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => const [];
}

Rasterzeile _zeile(String? fassung) => Rasterzeile(
  id: 'a',
  type: 'IMAGE',
  originalFileName: 'a.heic',
  relativePath: 'originals/a.heic',
  thumbnailRelativePath: null,
  fileCreatedAt: DateTime(2024),
  durationSeconds: null,
  isFavorite: false,
  isStackCover: false,
  stackId: null,
  stackSize: null,
  linkedAssetId: null,
  rating: 0,
  colorLabel: null,
  widthPx: 4000,
  heightPx: 3000,
  latitude: null,
  longitude: null,
  cameraMake: null,
  isLocked: false,
  fassung: fassung,
);

void main() {
  test('ein Netzwechsel lässt den Lauf sofort nachsehen (#595)', () async {
    final wechsel = StreamController<Object?>();
    var geprueft = 0;
    final abo = beobachteNetz(() => wechsel.stream, () async => geprueft++);
    expect(abo, isNotNull);
    wechsel
      ..add('wlan weg')
      ..addError(StateError('plugin'));
    await Future<void>.delayed(Duration.zero);
    expect(geprueft, 1, reason: 'Fehler des Plugins zählen nicht');
    await abo!.cancel();
    await wechsel.close();

    // Ohne Plugin (Tests, Hintergrund-Engine): kein Abo, kein Absturz.
    expect(
      beobachteNetz(() => throw MissingPluginException(), () async {}),
      isNull,
    );
  });

  test('nie zwei Zählungen zugleich, und danach genau eine (#595)', () async {
    final ordner = Directory.systemTemp.createTempSync('pv_zaehlen_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true)
      ..schliesse();
    final rolle = _Rolle();
    final d = Sicherungsdienst(
      ordner: ordner,
      server: Uri.parse('http://localhost:1/'),
      token: 'pv1_test',
      rolle: (_) => rolle,
      netz: (_) async => true,
      telefonalben: (_) async => const [],
    )..zugriff = Zugriff.erlaubt;
    addTearDown(d.dispose);

    final erste = d.zaehleUngesicherte();
    await Future<void>.delayed(Duration.zero);
    final zweite = d.zaehleUngesicherte();
    final dritte = d.zaehleUngesicherte();
    expect(rolle.abfragen, 1);
    rolle.erste.complete();
    await Future.wait([erste, zweite, dritte]);
    expect(rolle.abfragen, 2, reason: 'drei Anfragen, zwei Auflistungen');
    expect(d.ungesichert, isEmpty);
  });

  test('der Zoom dekodiert höchstens zoomKante Punkte (#595)', () {
    const bild = AssetImage('x.jpg');
    final b = begrenzt(bild, zoomKante) as ResizeImage;
    expect(b.imageProvider, same(bild));
    expect(b.width, zoomKante);
    expect(b.height, zoomKante);
    expect(b.policy, ResizeImagePolicy.fit);
    expect(b.allowUpscaling, isFalse);
  });

  test('der Stand einer Kachel folgt der gezeigten Fassung (#595)', () {
    expect(kachelstand(_zeile(null)), kachelstand(_zeile(null)));
    expect(
      kachelstand(_zeile('developed/a.jpg')),
      isNot(kachelstand(_zeile(null))),
    );
    expect(kachelstand(_zeile(null)), hasLength(8));
  });

  test('der Kachelvorrat liest, was er schrieb, und bleibt unter der '
      'Grenze (#595)', () async {
    final ordner = Directory.systemTemp.createTempSync('pv_kacheln_');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final v = Kachelvorrat(Directory('${ordner.path}/k'), grenze: 1000);
    expect(await v.lies('fehlt'), isNull);
    await v.schreibe('a/b-k800-1', Uint8List.fromList([1, 2, 3]));
    expect(await v.lies('a/b-k800-1'), [1, 2, 3]);

    for (var i = 0; i < 6; i++) {
      final f = File('${v.ordner.path}/alt$i.jpg')
        ..writeAsBytesSync(List.filled(300, i));
      f.setLastModifiedSync(DateTime(2020, 1, 1 + i));
    }
    await v.aufraeumen();
    final rest = v.ordner.listSync().whereType<File>().toList();
    final summe = rest.fold<int>(0, (s, f) => s + f.lengthSync());
    expect(summe, lessThanOrEqualTo(800));
    expect(
      rest.map((f) => f.uri.pathSegments.last),
      isNot(contains('alt0.jpg')),
      reason: 'das am längsten Ungebrauchte zuerst',
    );
  });

  testWidgets('EinmalGeladen lädt nur bei neuem Schlüssel (#595)', (
    tester,
  ) async {
    var geladen = 0;
    Widget bau(Object schluessel, int zaehler) => Directionality(
      textDirection: TextDirection.ltr,
      child: EinmalGeladen<int>(
        schluessel: schluessel,
        lade: () async => ++geladen,
        builder: (_, s) => Text('${s.data}-$zaehler'),
      ),
    );
    await tester.pumpWidget(bau('a', 1));
    await tester.pump();
    expect(find.text('1-1'), findsOneWidget);
    // Neu gebaut (Tastatur, Drehen, Meldung der Sitzung): nicht neu laden.
    await tester.pumpWidget(bau('a', 2));
    await tester.pump();
    expect(find.text('1-2'), findsOneWidget);
    expect(geladen, 1);
    await tester.pumpWidget(bau('b', 3));
    await tester.pump();
    expect(find.text('2-3'), findsOneWidget);
  });
}
