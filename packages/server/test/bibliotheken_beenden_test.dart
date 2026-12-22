import 'dart:io';

import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:test/test.dart';

/// Das Beenden schliesst jeden Bereich, auch wenn sich währenddessen noch
/// einer öffnet oder einer sich nicht öffnen liess (#688).
///
/// `schliesseAlle` lief über die Map selbst und wartete darin. Wurde der
/// Server kurz nach dem Start beendet, während er noch Bibliotheken
/// öffnete, kam ein Bereich hinzu, und das Beenden brach mit „Concurrent
/// modification during iteration“ ab – ohne die übrigen Bibliotheken, die
/// Serverdatenbank und die Laufsperre freizugeben.
void main() {
  late Directory ordner;
  late Bibliotheken bibliotheken;
  const a = '11111111-2222-3333-4444-555555555555';
  const b = '22222222-3333-4444-5555-666666666666';

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_bibl_beenden_');
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
  });

  tearDown(() async {
    await Process.run('chmod', ['-R', 'u+rwx', ordner.path]);
    await ordner.delete(recursive: true);
  });

  test('ein Bereich, der sich während des Beendens öffnet, wird '
      'mit geschlossen', () async {
    final erster = bibliotheken.fuer(a);
    final ende = bibliotheken.schliesseAlle();
    // schliesseAlle wartet jetzt auf den ersten Bereich; der zweite kommt
    // hinzu wie beim Start, wenn der Server seine Bibliotheken öffnet.
    final zweiter = bibliotheken.fuer(b);

    await ende;

    expect(bibliotheken.anzahlOffen, 0);
    expect((await erster).bibliothek.wirdGeschlossen, isTrue);
    expect((await zweiter).bibliothek.wirdGeschlossen, isTrue);
  });

  test('ein Bereich, der sich nicht öffnen liess, hält das Beenden '
      'nicht auf', () async {
    final kaputt = Directory('${ordner.path}/bibliotheken/$a')
      ..createSync(recursive: true);
    await Process.run('chmod', ['000', kaputt.path]);

    final gescheitert = bibliotheken.fuer(a);
    // Der Aufrufer hört zu; geprüft wird hier nur das Beenden.
    final fehler = expectLater(gescheitert, throwsA(anything));
    final heil = bibliotheken.fuer(b);

    await bibliotheken.schliesseAlle();
    await fehler;

    expect(bibliotheken.anzahlOffen, 0);
    expect((await heil).bibliothek.wirdGeschlossen, isTrue);
  });
}
