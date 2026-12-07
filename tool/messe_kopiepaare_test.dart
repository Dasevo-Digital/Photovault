// **Was die Vorauswahl der Messenger-Kopien kostet (#513, #536).**
//
// Künstliche Bibliothek in der Grössenordnung, an der das Öffnen mit
// eingeschalteten Formatstapeln 34,5 s CPU brauchte: 6000 mögliche Kopien
// (Bilder ohne Kamera und Ort) gegen 40 000 Originale, Einbettungen mit 512
// Werten. Die Seitenverhältnisse wie in einer Handy- und Kamerabibliothek,
// überwiegend 4:3 und 3:2; die Vektoren in Gruppen ähnlicher Bilder, damit
// auch Paare knapp an der Schwelle vorkommen.
//
//   flutter test tool/messe_kopiepaare_test.dart
//
// Gemessen wird erst nur `kopiepaare` im laufenden Isolate, dann
// `stapleMessengerKopien` an derselben Bibliothek in einer Datenbank im
// Speicher (ohne Miniaturen: Die zweite Stufe findet keine und bleibt
// billig): einmal voll, dann wie beim nächsten Öffnen. Läuft nicht in der
// normalen Testreihe mit (liegt nicht unter test/).
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/auswertung/kopienstapeln.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/messengerkopien.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;

const _dim = 512;

/// Masse (Breite, Höhe) mit ihrem Anteil.
const _originalMasse = [
  (4032, 3024, 45),
  (3024, 4032, 25),
  (6000, 4000, 15),
  (4000, 6000, 5),
  (3840, 2160, 10),
];

const _kopieMasse = [
  (1600, 1200, 25),
  (2048, 1536, 15),
  (1536, 2048, 20),
  (1620, 1080, 10),
  (1080, 1620, 5),
  (1920, 1080, 10),
  // Bildschirmfotos: Zu ihnen gibt es kein Original mit Kamera.
  (1170, 2532, 15),
];

(int, int) _masse(math.Random z, List<(int, int, int)> tabelle) {
  var wurf = z.nextInt(100);
  for (final (b, h, anteil) in tabelle) {
    if (wurf < anteil) return (b, h);
    wurf -= anteil;
  }
  return (tabelle.first.$1, tabelle.first.$2);
}

double _gauss(math.Random z) {
  final u = 1 - z.nextDouble();
  return math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * z.nextDouble());
}

Float32List _normiert(List<double> v) {
  var n = 0.0;
  for (final x in v) {
    n += x * x;
  }
  n = math.sqrt(n);
  return Float32List.fromList([for (final x in v) x / n]);
}

/// Eine künstliche Bibliothek: Gruppen ähnlicher Bilder um eine gemeinsame
/// Richtung (wie bei Bildeinbettungen, die alle grob in dieselbe Richtung
/// zeigen), dazu [echteKopien] Kopien nah an einem Original.
Kopiesuche kuenstlicheBibliothek({
  int kopien = 6000,
  int originale = 40000,
  int gruppen = 2000,
  int echteKopien = 150,
  int seed = 513,
}) {
  final z = math.Random(seed);
  List<double> zufall() => [for (var i = 0; i < _dim; i++) _gauss(z)];
  final gemeinsam = _normiert(zufall());
  final mitten = [for (var g = 0; g < gruppen; g++) _normiert(zufall())];

  Float32List vektor(int gruppe) {
    final g = 0.70 + 0.1 * z.nextDouble();
    final m = 0.45 + 0.2 * z.nextDouble();
    final rauschen = 0.35 / math.sqrt(_dim);
    final mitte = mitten[gruppe];
    return _normiert([
      for (var i = 0; i < _dim; i++)
        g * gemeinsam[i] + m * mitte[i] + rauschen * _gauss(z),
    ]);
  }

  final orig = <Kopiebild>[];
  for (var i = 0; i < originale; i++) {
    final (b, h) = _masse(z, _originalMasse);
    orig.add((
      id: 'o$i',
      breite: b,
      hoehe: h,
      vektor: vektor(z.nextInt(gruppen)),
    ));
  }
  final kop = <Kopiebild>[];
  for (var i = 0; i < kopien; i++) {
    if (i < echteKopien) {
      final o = orig[z.nextInt(originale)];
      final klein = 0.25 + 0.25 * z.nextDouble();
      final rauschen = 0.15 / math.sqrt(_dim);
      kop.add((
        id: 'k$i',
        breite: (o.breite * klein).round(),
        hoehe: (o.hoehe * klein).round(),
        vektor: _normiert([
          for (var j = 0; j < _dim; j++) o.vektor[j] + rauschen * _gauss(z),
        ]),
      ));
      continue;
    }
    final (b, h) = _masse(z, _kopieMasse);
    kop.add((
      id: 'k$i',
      breite: b,
      hoehe: h,
      vektor: vektor(z.nextInt(gruppen)),
    ));
  }
  return Kopiesuche(kop, orig);
}

void main() {
  test('kopiepaare: 6000 Kopien gegen 40 000 Originale', () {
    final uhr = Stopwatch()..start();
    final suche = kuenstlicheBibliothek();
    print('Daten erzeugt in ${uhr.elapsedMilliseconds} ms');

    // Aufwärmen, damit der Übersetzer die Schleifen schon kennt.
    kopiepaare(Kopiesuche(suche.kopien.take(50).toList(), suche.originale));

    var vergleiche = 0;
    for (final k in suche.kopien) {
      final r = k.breite / k.hoehe;
      for (final o in suche.originale) {
        final v = o.breite / o.hoehe;
        if (v >= r * 0.98 && v <= r * 1.02) vergleiche++;
      }
    }
    print(
      'Paare im Spielraum der Seitenverhältnisse: '
      '${(vergleiche / 1e6).toStringAsFixed(1)} Mio.',
    );

    for (final (name, s) in [
      ('voll', suche),
      (
        '10 neue Kopien gegen alle Originale',
        Kopiesuche(suche.kopien.take(10).toList(), suche.originale),
      ),
      (
        'alle Kopien gegen 10 neue Originale',
        Kopiesuche(suche.kopien, suche.originale.skip(1000).take(10).toList()),
      ),
    ]) {
      final laeufe = identical(s, suche) ? 2 : 5;
      final zeiten = <int>[];
      var paare = 0;
      for (var i = 0; i < laeufe; i++) {
        uhr.reset();
        paare = kopiepaare(s).length;
        zeiten.add(uhr.elapsedMilliseconds);
      }
      zeiten.sort();
      print(
        '${name.padRight(40)} ${zeiten.first.toString().padLeft(7)} ms '
        '(bester von $laeufe), $paare Paare',
      );
    }
  }, timeout: const Timeout(Duration(minutes: 30)));

  test('stapleMessengerKopien: Öffnen an derselben Bibliothek', () async {
    final temp = Directory.systemTemp.createTempSync('pv_messe_kopien_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pfade = await StoragePaths.oeffne(
      Directory(p.join(temp.path, 'lib')),
    );
    final suche = kuenstlicheBibliothek();
    final vorher = DateTime.now().subtract(const Duration(days: 2));
    await db.transaction(() async {
      for (final (bild, kamera) in [
        for (final k in suche.kopien) (k, null),
        for (final o in suche.originale) (o, 'iPhone 14'),
      ]) {
        await db.insertAsset(
          AssetsCompanion.insert(
            id: bild.id,
            originalFileName: '${bild.id}.jpg',
            relativePath: 'originals/${bild.id}.jpg',
            checksum: bild.id,
            type: 'IMAGE',
            fileCreatedAt: vorher,
            importedAt: vorher,
            cameraModel: Value(kamera),
            widthPx: Value(bild.breite),
            heightPx: Value(bild.hoehe),
          ),
        );
        await db.saveEmbedding(bild.id, bild.vektor);
      }
    });
    await db.setzeFormateStapeln(true);
    final uhr = Stopwatch()..start();
    await stapleMessengerKopien(db, pfade);
    print(
      'erstes Öffnen (voll)                    ${uhr.elapsedMilliseconds} ms',
    );
    for (var i = 0; i < 3; i++) {
      uhr.reset();
      await stapleMessengerKopien(db, pfade);
      print(
        'nächstes Öffnen                         ${uhr.elapsedMilliseconds} ms',
      );
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
