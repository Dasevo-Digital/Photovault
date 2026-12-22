import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/jahresrueckblick.dart';
import 'package:photo_vault/services/diashow.dart';
import 'package:photo_vault/services/flugvideo.dart';

/// Die Diashow als Video: wann was zu sehen ist, und dass der Lauf durch
/// die Videoausgabe kommt.
void main() {
  group('Takt', () {
    Diashowtakt takt(int ms, int anzahl) =>
        diashowTakt(Duration(milliseconds: ms), anzahl);

    test('erst die Titelkarte, gegen Ende blendet das erste Foto ein', () {
      expect(takt(0, 3).titel, isTrue);
      expect(takt(0, 3).naechster, isNull);
      final ende = takt(diashowTitel.inMilliseconds - 400, 3);
      expect(ende.titel, isTrue);
      expect(ende.naechster, 0);
      expect(ende.ueberblendung, closeTo(0.5, 0.01));
    });

    test('jedes Foto kommt dran, in der Reihe', () {
      final gesehen = <int>{};
      final ende = diashowDauer(5).inMilliseconds;
      for (var ms = 0; ms < ende; ms += 100) {
        final t = takt(ms, 5);
        if (!t.titel) gesehen.add(t.index);
      }
      expect(gesehen, {0, 1, 2, 3, 4});
    });

    test('überblendet wird nur zwischen zwei Fotos, nie nach dem letzten', () {
      final vorEnde1 =
          diashowTitel.inMilliseconds + diashowJeBild.inMilliseconds - 400;
      final t = takt(vorEnde1, 3);
      expect(t.index, 0);
      expect(t.naechster, 1);
      expect(t.ueberblendung, closeTo(0.5, 0.01));
      final letztes = takt(diashowDauer(3).inMilliseconds - 100, 3);
      expect(letztes.index, 2);
      expect(letztes.naechster, isNull);
    });

    test('nach dem Ende bleibt das letzte Foto stehen', () {
      expect(takt(diashowDauer(2).inMilliseconds + 5000, 2).index, 1);
    });
  });

  group('Jahresfilm mit Kapiteln (#685)', () {
    test('ohne Kapitel taktet der Ablauf genau wie bisher', () {
      for (final n in [0, 1, 3, 5]) {
        final ablauf = diashowAblauf(n);
        expect(diashowAblaufDauer(ablauf), diashowDauer(n));
        final ende = diashowDauer(n).inMilliseconds + 3000;
        for (var ms = 0; ms < ende; ms += 7) {
          final alt = diashowTakt(Duration(milliseconds: ms), n);
          final neu = diashowMoment(Duration(milliseconds: ms), ablauf);
          final jetzt = ablauf[neu.abschnitt];
          final grund = '$n Fotos, $ms ms';
          expect(jetzt.teil == Diashowteil.titel, alt.titel, reason: grund);
          expect(
            neu.naechster == null ? null : ablauf[neu.naechster!].nummer,
            alt.naechster,
            reason: grund,
          );
          expect(neu.ueberblendung, closeTo(alt.ueberblendung, 1e-9));
          if (!alt.titel) {
            expect(jetzt.nummer, alt.index, reason: grund);
            expect(neu.fortschritt, closeTo(alt.fortschritt, 1e-9));
          }
        }
      }
    });

    test('Titel, je Kapitel Karte und Fotos, dann der Schluss', () {
      final ablauf = jahresfilmAblauf([2, 0, 3]);
      expect(
        [for (final a in ablauf) '${a.teil.name}${a.nummer}'],
        [
          'titel0',
          'kapitel0',
          'foto0',
          'foto1',
          // Ein Kapitel ohne Fotos fällt samt Karte weg.
          'kapitel2',
          'foto2',
          'foto3',
          'foto4',
          'schluss0',
        ],
      );
      expect(
        diashowAblaufDauer(ablauf),
        diashowTitel + diashowKapitel * 2 + diashowJeBild * 5 + diashowSchluss,
      );
      expect(
        jahresfilmAblauf([1], schlusskarte: false).last.teil,
        Diashowteil.foto,
      );
    });

    test('kein Foto geht verloren, jede Karte kommt, in der Reihe', () {
      final ablauf = jahresfilmAblauf([3, 1, 4]);
      final gesehen = <String>[];
      final ende = diashowAblaufDauer(ablauf).inMilliseconds;
      for (var ms = 0; ms < ende; ms += 50) {
        final a =
            ablauf[diashowMoment(Duration(milliseconds: ms), ablauf).abschnitt];
        final name = '${a.teil.name}${a.nummer}';
        if (gesehen.isEmpty || gesehen.last != name) gesehen.add(name);
      }
      expect(gesehen, [for (final a in ablauf) '${a.teil.name}${a.nummer}']);
    });

    test('übergeblendet wird nur in den nächsten, nie nach dem Schluss', () {
      final ablauf = jahresfilmAblauf([2, 2]);
      final ende = diashowAblaufDauer(ablauf).inMilliseconds;
      for (var ms = 0; ms < ende + 5000; ms += 13) {
        final m = diashowMoment(Duration(milliseconds: ms), ablauf);
        if (m.naechster case final n?) {
          expect(n, m.abschnitt + 1);
          expect(m.ueberblendung, inInclusiveRange(0, 1));
        }
      }
      // Vom letzten Foto des ersten Kapitels in die Karte des zweiten.
      final bisKarte =
          diashowTitel +
          diashowKapitel +
          diashowJeBild * 2 -
          const Duration(milliseconds: 400);
      final m = diashowMoment(bisKarte, ablauf);
      expect(ablauf[m.abschnitt].teil, Diashowteil.foto);
      expect(ablauf[m.naechster!].teil, Diashowteil.kapitel);
      expect(ablauf[m.naechster!].nummer, 1);
      expect(m.ueberblendung, closeTo(0.5, 0.01));
      // Die Schlusskarte steht am Ende und bleibt.
      for (final nach in [ende - 100, ende + 5000]) {
        final s = diashowMoment(Duration(milliseconds: nach), ablauf);
        expect(ablauf[s.abschnitt].teil, Diashowteil.schluss);
        expect(s.naechster, isNull);
      }
    });

    test('ein volles Jahr bleibt unter drei Minuten', () {
      final film = jahresfilm([
        for (var m = 1; m <= 12; m++)
          for (var i = 0; i < 20; i++)
            (
              id: '$m-$i',
              wann: DateTime(2026, m, 1 + i),
              video: false,
              favorit: false,
              bewertung: i % 5,
              schaerfe: null,
              land: null,
              ort: null,
              datumGeraten: false,
              monatOffen: false,
              tagOffen: false,
            ),
      ]);
      final ablauf = jahresfilmAblauf([for (final k in film) k.ids.length]);
      expect(ablauf.where((a) => a.teil == Diashowteil.kapitel), hasLength(12));
      expect(diashowAblaufDauer(ablauf), lessThan(const Duration(minutes: 3)));
    });
  });

  testWidgets('der Lauf kommt mit allen Bildern durch die Ausgabe', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final ordner = Directory.systemTemp.createTempSync('pv_diashow');
      addTearDown(() => ordner.deleteSync(recursive: true));
      // Zwei kleine Fotos und ein kaputtes, das das Video nicht aufhält.
      Future<File> foto(String name, Color farbe) async {
        final r = ui.PictureRecorder();
        ui.Canvas(r).drawColor(farbe, BlendMode.src);
        final bild = await r.endRecording().toImage(40, 30);
        final png = await bild.toByteData(format: ui.ImageByteFormat.png);
        return File('${ordner.path}/$name.png')
          ..writeAsBytesSync(png!.buffer.asUint8List());
      }

      final dateien = [
        await foto('a', Colors.red),
        File('${ordner.path}/kaputt.jpg')..writeAsStringSync('kein Bild'),
        await foto('b', Colors.blue),
      ];
      final merk = File('${ordner.path}/aufruf.txt');
      final ffmpeg = File('${ordner.path}/ffmpeg.sh')
        ..writeAsStringSync('''
#!/bin/sh
# Die Frage nach den Kodierern (h264Schalter): keine Liste, also libx264.
[ "\$2" = "-encoders" ] && exit 0
n=\$(cat | wc -c)
echo "bytes=\$n" > "${merk.path}"
for letztes in "\$@"; do :; done
: > "\$letztes"
''');
      await Process.run('chmod', ['+x', ffmpeg.path]);

      final e = await schreibeDiashow(
        ziel: File('${ordner.path}/rueckblick.mp4'),
        dateien: dateien,
        titel: 'Im Oktober vor 5 Jahren',
        breite: 32,
        hoehe: 18,
        bilderJeSekunde: 4,
        ffmpeg: ffmpeg.path,
      );
      expect(e.ausgang, Videoausgang.fertig, reason: '${e.meldung}');
      final bilder = (diashowDauer(3).inMilliseconds * 4 / 1000).round();
      expect(
        RegExp(r'bytes=\s*(\d+)').firstMatch(merk.readAsStringSync())!.group(1),
        '${bilder * 32 * 18 * 4}',
      );
    });
  }, skip: Platform.isWindows);

  testWidgets('der Jahresfilm kommt mit Karten und Fotos durch die Ausgabe', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final ordner = Directory.systemTemp.createTempSync('pv_jahresfilm');
      addTearDown(() => ordner.deleteSync(recursive: true));
      Future<File> foto(String name, Color farbe) async {
        final r = ui.PictureRecorder();
        ui.Canvas(r).drawColor(farbe, BlendMode.src);
        final bild = await r.endRecording().toImage(40, 30);
        final png = await bild.toByteData(format: ui.ImageByteFormat.png);
        return File('${ordner.path}/$name.png')
          ..writeAsBytesSync(png!.buffer.asUint8List());
      }

      final rot = await foto('rot', Colors.red);
      final blau = await foto('blau', Colors.blue);
      final kaputt = File('${ordner.path}/kaputt.jpg')
        ..writeAsStringSync('kein Bild');
      final merk = File('${ordner.path}/aufruf.txt');
      final ffmpeg = File('${ordner.path}/ffmpeg.sh')
        ..writeAsStringSync('''
#!/bin/sh
[ "\$2" = "-encoders" ] && exit 0
n=\$(cat | wc -c)
echo "bytes=\$n" > "${merk.path}"
for letztes in "\$@"; do :; done
: > "\$letztes"
''');
      await Process.run('chmod', ['+x', ffmpeg.path]);

      final bilder = Diashowbilder.jahresfilm(
        titel: '2026',
        untertitel: 'Mein Jahr',
        kapitel: [
          (titel: 'Januar', untertitel: null, dateien: [rot, kaputt]),
          (titel: 'Februar', untertitel: null, dateien: const []),
          (titel: 'März', untertitel: '2 Fotos', dateien: [blau, rot]),
        ],
        schluss: (titel: '2026', untertitel: '4 Fotos · 3 Tage'),
        breite: 32,
        hoehe: 18,
      );
      expect(bilder.anzahl, 4);
      final dauer =
          diashowTitel +
          diashowKapitel * 2 +
          diashowJeBild * 4 +
          diashowSchluss;
      expect(bilder.dauer, dauer);
      final e = await schreibeDiashowbilder(
        ziel: File('${ordner.path}/jahresfilm.mp4'),
        bilder: bilder,
        bilderJeSekunde: 4,
        ffmpeg: ffmpeg.path,
      );
      expect(e.ausgang, Videoausgang.fertig, reason: '${e.meldung}');
      final zahl = (dauer.inMilliseconds * 4 / 1000).round();
      expect(
        RegExp(r'bytes=\s*(\d+)').firstMatch(merk.readAsStringSync())!.group(1),
        '${zahl * 32 * 18 * 4}',
      );
    });
  }, skip: Platform.isWindows);

  test('mehr als 40 Fotos kürzt der Jahresfilm von hinten', () {
    final f = File('gibt-es-nicht.jpg');
    final bilder = Diashowbilder.jahresfilm(
      titel: '2026',
      kapitel: [
        (titel: 'Januar', untertitel: null, dateien: List.filled(30, f)),
        (titel: 'Februar', untertitel: null, dateien: List.filled(30, f)),
        (titel: 'März', untertitel: null, dateien: List.filled(3, f)),
      ],
    );
    expect(bilder.anzahl, diashowHoechstensBilder);
    expect(
      [
        for (final a in bilder.ablauf)
          if (a.teil == Diashowteil.kapitel) a.nummer,
      ],
      [0, 1],
    );
    expect(bilder.ablauf.last.teil, Diashowteil.foto, reason: 'ohne Schluss');
  });
}
