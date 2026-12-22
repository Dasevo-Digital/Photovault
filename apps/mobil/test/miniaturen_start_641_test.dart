import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault_mobil/sitzung.dart';

import 'hilfen/testserver.dart';

/// #641: Der Vorrat der Miniaturen läuft nicht gleich beim Öffnen an,
/// sondern erst, wenn Zeitleiste, Abgleich und Kamerarolle angelaufen sind.
/// Gegen einen echten Server-Prozess, darum kein Widget-Test (siehe
/// sitzung_test.dart).
void main() {
  late Testserver server;
  late Serververbindung rechner;

  setUpAll(() async {
    server = await Testserver.starte('pv_mobil_641_');
    rechner = await server.verbinde('Rechner');
    await Testserver.hochladen(rechner, server.jpeg('strand.jpg', 30));
  });

  tearDownAll(() async {
    rechner.schliesse();
    await server.beende();
  });

  test('der erste Lauf des Vorrats wartet nach dem Öffnen', () async {
    final sitzung = Sitzung(
      ordner: () async => Directory(p.join(server.ordner.path, 'telefon')),
    );
    sitzung.imWlan = () async => true;
    sitzung.miniaturenNachStart = const Duration(seconds: 3);
    addTearDown(sitzung.beende);
    await sitzung.verbinde(
      server: server.adresse,
      konto: 'erika',
      geraet: 'Telefon',
      token: await server.anmelden('Telefon'),
    );
    final z = (await sitzung.db.alleRasterzeilen()).single;
    final miniatur = sitzung.paths.absolute(z.thumbnailRelativePath!);

    // Bis 3.87 lief er sofort an und holte die Miniatur gleich.
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(miniatur.existsSync(), isFalse, reason: 'noch nicht');
    expect(sitzung.miniaturenvorrat!.gesamt, isNull);

    for (var i = 0; i < 150 && !miniatur.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(miniatur.existsSync(), isTrue, reason: 'danach von selbst');
    expect(sitzung.miniaturenvorrat!.gesamt, 1);
  });
}
