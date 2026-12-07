import 'dart:io';

import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:test/test.dart';

/// Die Kommandozeile `photo_vault_server konto …`: Rückgabewerte wie bei
/// Werkzeugen üblich – 0, 64 für einen falschen Aufruf (mit Hilfe), 1 für
/// ein Konto, das es nicht gibt.
void main() {
  late Directory ordner;
  late Einstellungen e;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_verwaltung_');
    e = Einstellungen.ausUmgebung({'PV_DATEN': ordner.path, 'PV_TOTP': 'frei'});
  });
  tearDown(() => ordner.delete(recursive: true));

  test('Hilfe und falsche Aufrufe', () async {
    expect(await verwalte(['hilfe'], e), 0);
    expect(await verwalte(['konto'], e), 64);
    expect(await verwalte(['kaffee'], e), 64);
  });

  test(
    'ein unbekannter Unterbefehl ist ein falscher Aufruf, auch mit Namen',
    () async {
      // Bisher suchte er zuerst das Konto: „Ein Konto „x“ gibt es nicht.“, 1.
      expect(await verwalte(['konto', 'loeschen', 'x'], e), 64);
      expect(await verwalte(['konto', 'loeschen'], e), 64);
    },
  );

  test('ein bekannter Unterbefehl für ein Konto, das es nicht gibt', () async {
    expect(await verwalte(['konto', 'passwort', 'niemand'], e), 1);
    expect(await verwalte(['konto', 'entsperren'], e), 64);
    expect(await verwalte(['konto', 'liste'], e), 0);
  });

  test('sicherung …: ohne Ziel ein falscher Aufruf, ohne Serverdaten 1, '
      'und die Serverdatenbank bleibt unberührt (#533)', () async {
    expect(await verwalte(['sicherung'], e), 64);
    expect(await verwalte(['sicherung', 'liste'], e), 64);
    final leer = Directory('${ordner.path}/leer')..createSync();
    expect(await verwalte(['sicherung', 'liste', '--von=${leer.path}'], e), 1);
    expect(
      await verwalte([
        'sicherung',
        'zurueckspielen',
        '--von=${leer.path}',
        '--ausfuehren',
      ], e),
      1,
    );
    // Das Zurückspielen tauscht sie aus – angelegt wird sie dafür nicht.
    expect(e.serverdatenbank.existsSync(), isFalse);
  });

  test('abmelden --alle widerruft auch die API-Schlüssel (#542)', () async {
    Kontodienst oeffne(Serverdatenbank sdb) => Kontodienst(
      sdb,
      Tresorschluessel.ladeOderLegeAn(e.tresorschluessel),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    var sdb = Serverdatenbank.oeffne(e.serverdatenbank);
    var konten = oeffne(sdb);
    final erika = await konten.legeAn('erika', 'ein langes passwort');
    konten.meldeAn(erika.id, 'Telefon', 'x');
    konten.apischluessel.lege(erika.id, name: 'Rahmen', rahmen: true);
    sdb.schliesse();

    expect(await verwalte(['konto', 'abmelden', 'erika', '--alle'], e), 0);

    sdb = Serverdatenbank.oeffne(e.serverdatenbank);
    konten = oeffne(sdb);
    expect(konten.geraete(erika.id), isEmpty);
    expect(konten.apischluessel.liste(erika.id), isEmpty);
    sdb.schliesse();
  });
}
