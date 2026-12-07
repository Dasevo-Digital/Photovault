import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:kern/services/vault_crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'konten/serverdatenbank.dart';
import 'konten/tresorschluessel.dart';

/// Eine Generation der Serverdaten am Sicherungsziel.
typedef Servergeneration = ({
  String name,
  Directory ordner,
  DateTime angelegt,
  int schema,
  int konten,
});

/// Was beim Zurückspielen herauskam.
typedef Serverwiederherstellung = ({
  Servergeneration generation,

  /// Wohin der bisherige Stand gelegt wurde; `null` bei einer Probe oder
  /// wenn es keinen gab.
  Directory? vorher,

  /// Ob `aussensicherung.json` beiseitegelegt wurde, weil sie mit einem
  /// anderen Serverschlüssel verschlüsselt ist.
  bool aussensicherungNeu,
});

/// Sichert, was den Server selbst ausmacht (#533): `server.sqlite` mit
/// Konten, Geräten, Freigaben und Passkeys, und `server.schluessel`, ohne
/// den die TOTP-Geheimnisse, die Freigabe-Links und die Zugangsdaten der
/// Sicherungen nicht lesbar sind.
///
/// Bis 3.80 sicherte der Server nur die Bibliotheken. Nach dem Verlust des
/// Datenordners waren die Fotos wiederherstellbar, aber jedes Konto, jedes
/// Gerät und jede Freigabe musste neu entstehen.
///
/// **Am Ziel:** `PhotoVault-Server/` neben den Ordnern der Konten (die
/// heissen immer `Name_Kennung` und können so nicht gleich heissen), darin
/// `vault.key` (der Hauptschlüssel, mit der Passphrase verpackt, wie in
/// jeder Bibliothek) und unter `generations/` die letzten [behalten]
/// Stände. Jeder Stand hat `server.sqlite.enc`, `server.schluessel.enc` und
/// `generation.json` mit den Prüfsummen. Verschlüsselt ist mit dem
/// Hauptschlüssel der Sicherung – zum Zurückspielen genügen der Ordner und
/// die Passphrase, auch nach einem Umweg über den Speicher ausser Haus.
class Serverdatensicherung {
  Serverdatensicherung._();

  static const ordnerName = 'PhotoVault-Server';
  static const behalten = 7;
  static const datenbankName = 'server.sqlite.enc';
  static const schluesselName = 'server.schluessel.enc';
  static const _format = 1;

  /// Schreibt einen neuen Stand nach `<ziel>/PhotoVault-Server` und prüft
  /// ihn, bevor er gilt.
  ///
  /// **Konsistent:** `VACUUM INTO` schreibt eine vollständige Kopie samt
  /// dem, was erst im WAL steht. Ein Kopieren der Datei fing einen halben
  /// Stand ein.
  ///
  /// **Geprüft:** Die Kopie muss `PRAGMA quick_check` bestehen, und beide
  /// verschlüsselten Dateien werden danach vollständig entschlüsselt und
  /// mit der Prüfsumme des Klartexts verglichen. Erst dann wird der Stand
  /// sichtbar und ein alter darf gehen.
  static Future<Servergeneration> sichere({
    required Database datenbank,
    required File tresorDatei,
    required Directory ziel,
    required SecretKey schluessel,
    required ({Uint8List kdfSalt, Uint8List nonce, Uint8List wrapped}) verpackt,
    required Directory zwischen,
    required DateTime jetzt,
  }) async {
    final ordner = Directory(p.join(ziel.path, ordnerName));
    final generationen = Directory(p.join(ordner.path, 'generations'));
    await generationen.create(recursive: true);
    await _schreibeVaultKey(ordner, verpackt);

    await zwischen.create(recursive: true);
    final arbeit = await zwischen.createTemp('pv_serversicherung_');
    if (!Platform.isWindows) {
      await Process.run('chmod', ['700', arbeit.path]);
    }
    final am = jetzt.toUtc();
    final name =
        '${am.toIso8601String().replaceAll(':', '')}_'
        '${Random.secure().nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}';
    final stufe = Directory(p.join(generationen.path, '.$name'));
    try {
      final kopie = File(p.join(arbeit.path, 'server.sqlite'));
      datenbank.execute('VACUUM INTO ?', [kopie.path]);
      final angaben = _pruefeKopie(kopie);
      final tresor = await tresorDatei.readAsBytes();
      if (tresor.length != 32) {
        throw StateError('${tresorDatei.path} ist kein Schlüssel.');
      }
      final klarSchluessel = File(p.join(arbeit.path, 'server.schluessel'));
      await klarSchluessel.writeAsBytes(tresor, flush: true);

      await stufe.create();
      final dbSumme = await _summe(kopie);
      final schluesselSumme = sha256.convert(tresor).toString();
      final dbAus = File(p.join(stufe.path, datenbankName));
      final schluesselAus = File(p.join(stufe.path, schluesselName));
      await VaultCrypto.encryptFile(kopie, dbAus, schluessel);
      await VaultCrypto.encryptFile(klarSchluessel, schluesselAus, schluessel);
      // Die Probe: Was am Ziel liegt, ergibt entschlüsselt genau die
      // geprüfte Kopie.
      await VaultCrypto.pruefeDatei(
        dbAus,
        schluessel,
        erwartetePruefsumme: dbSumme,
      );
      await VaultCrypto.pruefeDatei(
        schluesselAus,
        schluessel,
        erwartetePruefsumme: schluesselSumme,
      );
      await File(p.join(stufe.path, 'generation.json')).writeAsString(
        jsonEncode({
          'format': _format,
          'angelegt': am.toIso8601String(),
          'schema': angaben.schema,
          'konten': angaben.konten,
          'datenbankSha256': dbSumme,
          'schluesselSha256': schluesselSumme,
        }),
        flush: true,
      );
      final fertig = Directory(p.join(generationen.path, name));
      await stufe.rename(fertig.path);
      await _raeumeAuf(ordner);
      return (
        name: name,
        ordner: fertig,
        angelegt: am,
        schema: angaben.schema,
        konten: angaben.konten,
      );
    } finally {
      await arbeit.delete(recursive: true);
      if (await stufe.exists()) await stufe.delete(recursive: true);
    }
  }

  static Future<void> _schreibeVaultKey(
    Directory ordner,
    ({Uint8List kdfSalt, Uint8List nonce, Uint8List wrapped}) v,
  ) async {
    final datei = File(p.join(ordner.path, 'vault.key'));
    final text = jsonEncode({
      'kdfSalt': base64.encode(v.kdfSalt),
      'nonce': base64.encode(v.nonce),
      'wrapped': base64.encode(v.wrapped),
    });
    if (await datei.exists() && await datei.readAsString() == text) return;
    final teil = File('${datei.path}.pv-teil');
    await teil.writeAsString(text, flush: true);
    await teil.rename(datei.path);
  }

  /// Ob die Kopie eine heile Serverdatenbank ist; ihr Schema und die Zahl
  /// der Konten.
  static ({int schema, int konten}) _pruefeKopie(File datei) {
    final db = sqlite3.open(datei.path, mode: OpenMode.readOnly);
    try {
      final befund = db.select('PRAGMA quick_check').first.columnAt(0);
      if (befund != 'ok') {
        throw StateError('server.sqlite ist beschädigt: $befund');
      }
      final schema = db.select('PRAGMA user_version').single.columnAt(0) as int;
      final konten =
          db.select('SELECT count(*) FROM konten').single.columnAt(0) as int;
      return (schema: schema, konten: konten);
    } finally {
      db.close();
    }
  }

  static Future<String> _summe(File f) async =>
      (await sha256.bind(f.openRead()).first).toString();

  /// Die vollständigen Stände in [ordner], der jüngste zuerst. Halbfertige
  /// (ohne `generation.json` oder ohne eine der Dateien) zählen nicht.
  static Future<List<Servergeneration>> generationen(Directory ordner) async {
    final g = Directory(p.join(ordner.path, 'generations'));
    if (!await g.exists()) return const [];
    final aus = <Servergeneration>[];
    await for (final d in g.list(followLinks: false)) {
      if (d is! Directory) continue;
      final name = p.basename(d.path);
      if (name.startsWith('.')) continue;
      try {
        final j =
            jsonDecode(
                  await File(p.join(d.path, 'generation.json')).readAsString(),
                )
                as Map;
        if (j['format'] != _format) continue;
        if (!await File(p.join(d.path, datenbankName)).exists() ||
            !await File(p.join(d.path, schluesselName)).exists()) {
          continue;
        }
        aus.add((
          name: name,
          ordner: d,
          angelegt: DateTime.parse('${j['angelegt']}'),
          schema: j['schema'] as int,
          konten: j['konten'] as int,
        ));
      } on FileSystemException {
        continue;
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
    aus.sort((a, b) => b.angelegt.compareTo(a.angelegt));
    return aus;
  }

  /// Nur eigene Stände: die vollständigen jenseits der jüngsten [behalten]
  /// und Reste abgebrochener Läufe.
  static Future<void> _raeumeAuf(Directory ordner) async {
    final alle = await generationen(ordner);
    for (final alt in alle.skip(behalten)) {
      await alt.ordner.delete(recursive: true);
    }
    final g = Directory(p.join(ordner.path, 'generations'));
    await for (final d in g.list(followLinks: false)) {
      if (d is Directory && p.basename(d.path).startsWith('.')) {
        await d.delete(recursive: true);
      }
    }
  }

  /// Findet den Ordner der Serverdaten: [quelle] selbst oder
  /// `PhotoVault-Server` darin. `null`, wenn es dort keinen gibt.
  static Directory? finde(Directory quelle) {
    for (final d in [Directory(p.join(quelle.path, ordnerName)), quelle]) {
      if (File(p.join(d.path, 'vault.key')).existsSync() &&
          Directory(p.join(d.path, 'generations')).existsSync()) {
        return d;
      }
    }
    return null;
  }

  /// Spielt einen Stand aus [ordner] zurück, mit [passphrase] – oder prüft
  /// ihn nur, wenn [ausfuehren] fehlt.
  ///
  /// Geprüft wird in jedem Fall alles: die Passphrase, beide Dateien gegen
  /// ihre Prüfsumme, die Datenbank mit `PRAGMA quick_check` und ihr Schema
  /// gegen das, was dieser Server kennt. Ausgeführt wird nur, was die
  /// Prüfung bestanden hat.
  ///
  /// Der bisherige Stand wird nicht gelöscht, sondern unter
  /// `vor-wiederherstellung-<Zeit>/` im Datenordner beiseitegelegt:
  /// `server.sqlite` samt WAL, `server.schluessel` und
  /// `sicherung-schluessel.json`. `sicherung-schluessel.json` entsteht aus
  /// dem zurückgespielten Schlüssel neu – die nächtliche Sicherung läuft
  /// danach ohne neues Einrichten weiter, mit derselben Passphrase.
  ///
  /// Der Server darf dabei nicht laufen; das prüft der Aufrufer.
  static Future<Serverwiederherstellung> zurueckspielen({
    required Directory ordner,
    required String passphrase,
    required Directory daten,
    required DateTime jetzt,
    String? generation,
    bool ausfuehren = false,
  }) async {
    final v =
        jsonDecode(await File(p.join(ordner.path, 'vault.key')).readAsString())
            as Map;
    final verpackt = (
      kdfSalt: base64.decode('${v['kdfSalt']}'),
      nonce: base64.decode('${v['nonce']}'),
      wrapped: base64.decode('${v['wrapped']}'),
    );
    final schluessel = await VaultCrypto.unwrapMitPassphrase(
      passphrase,
      kdfSalt: verpackt.kdfSalt,
      nonce: verpackt.nonce,
      wrapped: verpackt.wrapped,
    );
    final alle = await generationen(ordner);
    if (alle.isEmpty) {
      throw StateError('In ${ordner.path} liegt kein vollständiger Stand.');
    }
    final g = generation == null
        ? alle.first
        : alle.where((g) => g.name == generation).firstOrNull;
    if (g == null) {
      throw ArgumentError('Einen Stand „$generation“ gibt es dort nicht.');
    }
    final j =
        jsonDecode(
              await File(
                p.join(g.ordner.path, 'generation.json'),
              ).readAsString(),
            )
            as Map;
    if (g.schema > Serverdatenbank.schema) {
      throw StateError(
        'Der Stand hat Schema ${g.schema}, dieser Server kennt nur '
        '${Serverdatenbank.schema} – erst den Server aktualisieren.',
      );
    }

    final zwischen = Directory(p.join(daten.path, 'tmp'));
    await zwischen.create(recursive: true);
    final arbeit = await zwischen.createTemp('pv_zurueck_');
    try {
      if (!Platform.isWindows) {
        await Process.run('chmod', ['700', arbeit.path]);
      }
      final db = File(p.join(arbeit.path, 'server.sqlite'));
      final List<int> tresor;
      try {
        await VaultCrypto.decryptFile(
          File(p.join(g.ordner.path, datenbankName)),
          db,
          schluessel,
        );
        tresor = await VaultCrypto.decryptFileToBytes(
          File(p.join(g.ordner.path, schluesselName)),
          schluessel,
          hoechstens: 64,
        );
      } on SecretBoxAuthenticationError {
        throw StateError('Der Stand ${g.name} ist beschädigt.');
      } on FormatException {
        throw StateError('Der Stand ${g.name} ist beschädigt.');
      }
      if (await _summe(db) != j['datenbankSha256']) {
        throw StateError('server.sqlite des Stands passt nicht zur Prüfsumme.');
      }
      _pruefeKopie(db);
      if (tresor.length != 32 ||
          sha256.convert(tresor).toString() != j['schluesselSha256']) {
        throw StateError(
          'server.schluessel des Stands passt nicht zur Prüfsumme.',
        );
      }
      if (!ausfuehren) {
        return (generation: g, vorher: null, aussensicherungNeu: false);
      }

      // Beiseite, was jetzt da ist – mit den alten Namen, damit es sich
      // als Ganzes zurücklegen liesse.
      final stempel = jetzt.toUtc().toIso8601String().replaceAll(':', '');
      final vorher = Directory(
        p.join(daten.path, 'vor-wiederherstellung-$stempel'),
      );
      final dateien = [
        'server.sqlite',
        'server.sqlite-wal',
        'server.sqlite-shm',
        'server.schluessel',
        'sicherung-schluessel.json',
      ];
      final alterSchluessel = File(p.join(daten.path, 'server.schluessel'));
      final schluesselGleich =
          await alterSchluessel.exists() &&
          base64.encode(await alterSchluessel.readAsBytes()) ==
              base64.encode(tresor);
      final aussen = File(p.join(daten.path, 'aussensicherung.json'));
      final aussenWeg = !schluesselGleich && await aussen.exists();
      var beiseite = false;
      for (final n in [...dateien, if (aussenWeg) 'aussensicherung.json']) {
        final f = File(p.join(daten.path, n));
        if (!await f.exists()) continue;
        if (!beiseite) {
          await vorher.create(recursive: true);
          if (!Platform.isWindows) {
            await Process.run('chmod', ['700', vorher.path]);
          }
          beiseite = true;
        }
        await f.rename(p.join(vorher.path, n));
      }

      // Erst leer anlegen und einschränken, dann füllen – wie beim Anlegen.
      final neuerTresor = File(p.join(daten.path, 'server.schluessel'));
      await neuerTresor.create();
      if (!Platform.isWindows) {
        await Process.run('chmod', ['600', neuerTresor.path]);
      }
      await neuerTresor.writeAsBytes(tresor, flush: true);
      if (!Platform.isWindows) {
        await Process.run('chmod', ['600', db.path]);
      }
      await db.rename(p.join(daten.path, 'server.sqlite'));

      final roh = await schluessel.extractBytes();
      final sicherungsSchluessel = File(
        p.join(daten.path, 'sicherung-schluessel.json'),
      );
      final teil = File('${sicherungsSchluessel.path}.neu');
      await teil.writeAsString('');
      if (!Platform.isWindows) {
        await Process.run('chmod', ['600', teil.path]);
      }
      await teil.writeAsString(
        jsonEncode({
          'kdfSalt': base64.encode(verpackt.kdfSalt),
          'nonce': base64.encode(verpackt.nonce),
          'wrapped': base64.encode(verpackt.wrapped),
          'server': await Tresorschluessel(tresor).verschluessele(roh),
          'angelegt': jetzt.toUtc().toIso8601String(),
        }),
        flush: true,
      );
      await teil.rename(sicherungsSchluessel.path);
      return (
        generation: g,
        vorher: beiseite ? vorher : null,
        aussensicherungNeu: aussenWeg,
      );
    } finally {
      if (await arbeit.exists()) await arbeit.delete(recursive: true);
    }
  }
}
