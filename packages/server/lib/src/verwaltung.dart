import 'dart:convert';
import 'dart:io';

import 'package:kern/services/vault_crypto.dart' show PassphraseFalsch;
import 'package:path/path.dart' as p;
import 'package:qr/qr.dart';

import 'bibliotheken.dart';
import 'einstellungen.dart';
import 'konten/kontodienst.dart';
import 'konten/passwort.dart';
import 'konten/serverdatenbank.dart';
import 'konten/totp.dart';
import 'konten/tresorschluessel.dart';
import 'laufsperre.dart';
import 'serverdaten_sicherung.dart';
import 'sicherungsdoppel.dart';

/// Die Unterbefehle von `konto`, wie sie [hilfe] nennt.
const _befehle = {
  'anlegen',
  'liste',
  'passwort',
  'totp-zuruecksetzen',
  'entsperren',
  'geraete',
  'abmelden',
  'oidc-loesen',
  'sicherungsdoppel',
};

/// Die Unterbefehle von `sicherung`.
const _sicherungsbefehle = {'liste', 'zurueckspielen'};

const hilfe = '''
Photo Vault Server

  photo_vault_server                     den Server starten
  photo_vault_server konto anlegen NAME [--verwalter] [--totp-spaeter]
  photo_vault_server konto liste
  photo_vault_server konto passwort NAME          neues Passwort, alle Geräte abmelden
  photo_vault_server konto totp-zuruecksetzen NAME
  photo_vault_server konto entsperren NAME        nach zu vielen Fehlversuchen
  photo_vault_server konto geraete NAME
  photo_vault_server konto abmelden NAME (GERÄT | --alle)
                                                  --alle widerruft auch die
                                                  API-Schlüssel
  photo_vault_server konto oidc-loesen NAME
  photo_vault_server konto sicherungsdoppel NAME [--seit=JJJJ-MM-TT] [--ausfuehren]
                                                  Doppel aus der Sicherung des
                                                  Telefons zeigen bzw. in den
                                                  Papierkorb legen (Server
                                                  vorher anhalten)
  photo_vault_server sicherung liste [--von=ORDNER]
                                                  Stände der Serverdaten (Konten,
                                                  Geräte, Schlüssel) in der
                                                  Sicherung
  photo_vault_server sicherung zurueckspielen [STAND] [--von=ORDNER] [--ausfuehren]
                                                  einen Stand mit der Passphrase
                                                  prüfen bzw. zurückspielen
                                                  (Server vorher anhalten)

Die Einstellungen kommen wie beim Server aus der Umgebung (PV_DATEN …,
die Sicherung aus PV_SICHERUNG, sonst --von).
Unter Docker: docker exec -it CONTAINER photo_vault_server konto …
''';

/// Die Verwaltung auf der Kommandozeile. Gibt den Rückgabewert des
/// Programms zurück.
///
/// Über die Kommandozeile und nicht über die Schnittstelle, weil das erste
/// Konto entstehen muss, bevor sich jemand anmelden kann – und wer auf der
/// Maschine einen Befehl ausführen darf, darf ohnehin alles.
Future<int> verwalte(List<String> argumente, Einstellungen e) async {
  // Vor dem Öffnen der Serverdatenbank: Das Zurückspielen tauscht sie aus.
  if (argumente.length >= 2 &&
      argumente.first == 'sicherung' &&
      _sicherungsbefehle.contains(argumente[1])) {
    return _sicherung(argumente[1], argumente.skip(2).toList(), e);
  }
  // Ein unbekannter Unterbefehl bekommt die Hilfe, bevor ein Konto gesucht
  // wird: „konto loeschen x“ meldete sonst, das Konto gebe es nicht.
  if (argumente.isEmpty ||
      argumente.first != 'konto' ||
      argumente.length < 2 ||
      !_befehle.contains(argumente[1])) {
    stdout.write(hilfe);
    return argumente.isEmpty || argumente.first == 'hilfe' ? 0 : 64;
  }
  final sdb = Serverdatenbank.oeffne(e.serverdatenbank);
  final konten = Kontodienst(
    sdb,
    Tresorschluessel.ladeOderLegeAn(e.tresorschluessel),
    totpPflicht: e.totpPflicht,
    sicherungSchwelle: e.geraeteWarnung,
  );
  try {
    final befehl = argumente[1];
    final rest = argumente.skip(2).toList();
    if (befehl == 'liste') return _liste(konten);
    final namen = rest.where((a) => !a.startsWith('--')).toList();
    if (namen.isEmpty) {
      stderr.writeln('Welches Konto?');
      return 64;
    }
    final name = namen.first;
    if (befehl == 'anlegen') {
      return await _anlegen(
        konten,
        e,
        name,
        verwalter: rest.contains('--verwalter'),
        totpSpaeter: rest.contains('--totp-spaeter'),
      );
    }
    final konto = konten.kontoNamens(name);
    if (konto == null) {
      stderr.writeln('Ein Konto „$name“ gibt es nicht.');
      return 1;
    }
    switch (befehl) {
      case 'passwort':
        final neu = _neuesPasswort();
        if (neu == null) return 1;
        await konten.setzePasswort(konto.id, neu);
        stdout.writeln('Passwort gesetzt, alle Geräte abgemeldet.');
      case 'totp-zuruecksetzen':
        konten.totpZuruecksetzen(konto.id);
        stdout.writeln(
          e.totpPflicht
              ? 'TOTP gelöscht. Die nächste Anmeldung richtet es neu ein.'
              : 'TOTP gelöscht.',
        );
      case 'entsperren':
        konten.entsperre(konto.id);
        stdout.writeln('Entsperrt.');
      case 'geraete':
        for (final g in konten.geraete(konto.id)) {
          stdout.writeln(
            '${g.id}  ${g.name}  zuletzt ${_zeit(g.zuletzt)}'
            '${g.adresse == null ? '' : '  von ${g.adresse}'}'
            '${sicherungszeile(g, DateTime.now(), konten.sicherungSchwelle)}',
          );
        }
      case 'abmelden':
        if (rest.contains('--alle')) {
          stdout.writeln('${konten.alleAbmelden(konto.id)} Geräte abgemeldet.');
          // Wer alle Geräte hinauswirft, will meist auch die Schlüssel
          // los sein (#542): Sie melden sich ohne Passwort an.
          final weg = konten.apischluessel.widerrufeAlle(konto.id);
          stdout.writeln('$weg API-Schlüssel widerrufen.');
        } else if (namen.length > 1) {
          final ok = konten.abmelden(konto.id, namen[1]);
          stdout.writeln(ok ? 'Abgemeldet.' : 'Kein solches Gerät.');
          if (!ok) return 1;
        } else {
          stderr.writeln('Welches Gerät? (Kennung oder --alle)');
          return 64;
        }
      case 'oidc-loesen':
        stdout.writeln('${konten.loeseOidc(konto.id)} Verknüpfungen gelöst.');
      case 'sicherungsdoppel':
        DateTime? seit;
        for (final a in rest) {
          if (!a.startsWith('--seit=')) continue;
          seit = DateTime.tryParse(a.substring('--seit='.length));
          if (seit == null) {
            stderr.writeln('--seit braucht ein Datum wie 2026-11-30.');
            return 64;
          }
        }
        return await raeumeSicherungsdoppelAuf(
          Directory(p.join(e.bibliotheken.path, konto.id)),
          seit: seit,
          ausfuehren: rest.contains('--ausfuehren'),
        );
      default:
        stdout.write(hilfe);
        return 64;
    }
    return 0;
  } on ArgumentError catch (f) {
    stderr.writeln(f.message);
    return 1;
  } on StateError catch (f) {
    stderr.writeln(f.message);
    return 1;
  } finally {
    sdb.schliesse();
  }
}

int _liste(Kontodienst konten) {
  final alle = konten.alle();
  if (alle.isEmpty) {
    stdout.writeln(
      'Noch kein Konto. Das erste legt die App beim Verbinden an (aus dem '
      'Heimnetz) – oder: photo_vault_server konto anlegen NAME',
    );
  }
  for (final k in alle) {
    stdout.writeln(
      '${k.name}${k.verwalter ? ' (Verwalter)' : ''}  '
      'TOTP ${k.hatTotp ? 'ja' : 'nein'}  '
      '${konten.geraete(k.id).length} Geräte  angelegt ${_zeit(k.angelegt)}',
    );
  }
  return 0;
}

Future<int> _anlegen(
  Kontodienst konten,
  Einstellungen e,
  String name, {
  required bool verwalter,
  required bool totpSpaeter,
}) async {
  final erstes = konten.alle().isEmpty;
  final passwort = _neuesPasswort();
  if (passwort == null) return 1;
  final konto = await konten.legeAn(name, passwort, verwalter: verwalter);
  stdout.writeln(
    'Konto „${konto.name}“ angelegt${konto.verwalter ? ' (Verwalter)' : ''}.',
  );
  if (erstes && Bibliotheken.uebernimmStandard(e.bibliotheken, konto.id)) {
    stdout.writeln(
      'Die bisherige Bibliothek (bibliotheken/standard) gehört jetzt diesem '
      'Konto.',
    );
  }
  if (totpSpaeter) {
    stdout.writeln(
      e.totpPflicht
          ? 'TOTP wird bei der ersten Anmeldung eingerichtet.'
          : 'Ohne TOTP.',
    );
    return 0;
  }

  final geheimnis = Totp.neuesGeheimnis();
  final adresse = Totp.adresse(geheimnis, konto.name);
  stdout
    ..writeln()
    ..writeln('Zwei-Faktor-Anmeldung (TOTP): Diesen Code mit einer')
    ..writeln('Authenticator-App einlesen …')
    ..writeln()
    ..write(qrImTerminal(adresse))
    ..writeln()
    ..writeln('… oder das Geheimnis abtippen:')
    ..writeln('  ${_gruppiert(Totp.base32(geheimnis))}')
    ..writeln();
  for (var versuch = 0; versuch < 3; versuch++) {
    stdout.write('Code aus der App: ');
    final code = stdin.readLineSync(encoding: utf8)?.trim() ?? '';
    final codes = await konten.richteTotpEin(konto.id, geheimnis, code);
    if (codes != null) {
      stdout
        ..writeln()
        ..writeln('TOTP eingerichtet. Wiederherstellungscodes – jeder gilt')
        ..writeln('einmal, falls das Telefon fehlt. Jetzt sicher aufbewahren,')
        ..writeln('sie werden nicht noch einmal gezeigt:')
        ..writeln();
      for (final c in codes) {
        stdout.writeln('  $c');
      }
      return 0;
    }
    stdout.writeln('Der Code passt nicht.');
  }
  stdout.writeln(
    'TOTP nicht eingerichtet – das Konto besteht. Die erste Anmeldung '
    'richtet es ein, oder: konto totp-zuruecksetzen und neu anlegen.',
  );
  return 1;
}

/// Fragt zweimal nach dem Passwort, ohne es anzuzeigen. Ohne Terminal
/// (in einem Skript) gilt die erste Zeile der Eingabe.
String? _neuesPasswort() {
  if (!stdin.hasTerminal) {
    final p = stdin.readLineSync(encoding: utf8) ?? '';
    return _taugt(p) ? p : null;
  }
  stdout.write('Passwort (mindestens ${Passwort.mindestlaenge} Zeichen): ');
  stdin.echoMode = false;
  try {
    final p1 = stdin.readLineSync(encoding: utf8) ?? '';
    stdout
      ..writeln()
      ..write('Noch einmal: ');
    final p2 = stdin.readLineSync(encoding: utf8) ?? '';
    stdout.writeln();
    if (p1 != p2) {
      stderr.writeln('Die beiden Eingaben unterscheiden sich.');
      return null;
    }
    return _taugt(p1) ? p1 : null;
  } finally {
    stdin.echoMode = true;
  }
}

bool _taugt(String p) {
  try {
    Kontodienst.pruefeNeuesPasswort(p);
    return true;
  } on ArgumentError catch (f) {
    stderr.writeln(f.message);
    return false;
  }
}

/// `sicherung liste` und `sicherung zurueckspielen` (#533).
Future<int> _sicherung(
  String befehl,
  List<String> rest,
  Einstellungen e,
) async {
  String? von;
  for (final a in rest) {
    if (a.startsWith('--von=')) von = a.substring('--von='.length);
  }
  final quelle = von != null ? Directory(p.absolute(von)) : e.sicherung;
  if (quelle == null) {
    stderr.writeln(
      'Wo liegt die Sicherung? PV_SICHERUNG setzen oder --von=ORDNER angeben.',
    );
    return 64;
  }
  final ordner = Serverdatensicherung.finde(quelle);
  if (ordner == null) {
    stderr.writeln(
      'In ${quelle.path} liegen keine Serverdaten '
      '(Ordner ${Serverdatensicherung.ordnerName}).',
    );
    return 1;
  }
  if (befehl == 'liste') {
    final alle = await Serverdatensicherung.generationen(ordner);
    if (alle.isEmpty) stdout.writeln('Noch kein vollständiger Stand.');
    for (final g in alle) {
      stdout.writeln(
        '${g.name}  ${_zeit(g.angelegt)}  ${g.konten} Konten  '
        'Schema ${g.schema}',
      );
    }
    return 0;
  }
  final ausfuehren = rest.contains('--ausfuehren');
  if (ausfuehren && await Laufsperre.gehalten(e.daten)) {
    stderr.writeln(
      'Ein Server nutzt ${e.daten.path} noch – erst anhalten. (Kennt das '
      'Dateisystem keine Dateisperren, steht das hier immer.)',
    );
    return 1;
  }
  final stand = rest.where((a) => !a.startsWith('--')).firstOrNull;
  final passphrase = _passphrase();
  if (passphrase == null || passphrase.isEmpty) return 1;
  try {
    final r = await Serverdatensicherung.zurueckspielen(
      ordner: ordner,
      passphrase: passphrase,
      daten: e.daten,
      jetzt: DateTime.now(),
      generation: stand,
      ausfuehren: ausfuehren,
    );
    final g = r.generation;
    stdout.writeln(
      'Stand ${g.name} vom ${_zeit(g.angelegt)}: ${g.konten} Konten, '
      'Schema ${g.schema} – geprüft, entschlüsselt einwandfrei.',
    );
    if (!ausfuehren) {
      stdout.writeln(
        'Nichts geändert. Zum Zurückspielen den Server anhalten und mit '
        '--ausfuehren wiederholen.',
      );
      return 0;
    }
    stdout.writeln('server.sqlite und server.schluessel zurückgespielt.');
    if (r.vorher != null) {
      stdout.writeln('Der bisherige Stand liegt in ${r.vorher!.path}.');
    }
    if (r.aussensicherungNeu) {
      stdout.writeln(
        'Die Sicherung ausser Haus war mit dem bisherigen Schlüssel '
        'eingerichtet und muss neu eingerichtet werden.',
      );
    }
    stdout.writeln(
      'Die Bibliotheken kommen über die App zurück (siehe README, '
      '„Sicherung aufs NAS“).',
    );
    return 0;
  } on PassphraseFalsch {
    stderr.writeln('Die Passphrase passt nicht.');
    return 1;
  } on ArgumentError catch (f) {
    stderr.writeln(f.message);
    return 1;
  } on StateError catch (f) {
    stderr.writeln(f.message);
    return 1;
  }
}

/// Fragt nach der Passphrase der Sicherung, ohne sie anzuzeigen. Ohne
/// Terminal gilt die erste Zeile der Eingabe.
String? _passphrase() {
  if (!stdin.hasTerminal) return stdin.readLineSync(encoding: utf8);
  stdout.write('Passphrase der Sicherung: ');
  stdin.echoMode = false;
  try {
    return stdin.readLineSync(encoding: utf8);
  } finally {
    stdin.echoMode = true;
    stdout.writeln();
  }
}

String _gruppiert(String s) => [
  for (var i = 0; i < s.length; i += 4)
    s.substring(i, i + 4 > s.length ? s.length : i + 4),
].join(' ');

String _zeit(DateTime t) => t.toLocal().toString().substring(0, 16);

/// Wie es um die Sicherung eines Telefons steht (#760), für
/// `konto geraete` – leer bei Geräten, die keine melden.
String sicherungszeile(Geraet g, DateTime jetzt, Duration? schwelle) {
  if (g.sicherungGemeldet == null) return '';
  final gesichert = g.sicherungErfolg;
  final tage = gesichert == null ? null : jetzt.difference(gesichert).inDays;
  return [
    '  gesichert ',
    switch (tage) {
      null => 'noch nie',
      0 => 'heute',
      1 => 'gestern',
      final n => 'vor $n Tagen',
    },
    if (g.sicherungOffen case final offen?) ', $offen offen',
    if (g.sicherungFehler case final f?) ', letzter Lauf: $f',
    if (g.sicherungUeberfaellig(jetzt, schwelle)) '  ÜBERFÄLLIG',
  ].join();
}

/// [daten] als QR-Code aus Halbblöcken – zwei Zeilen des Codes je
/// Textzeile, schwarz auf weiss, unabhängig von den Farben des Terminals.
String qrImTerminal(String daten) {
  final bild = QrImage(
    QrCode.fromData(data: daten, errorCorrectLevel: QrErrorCorrectLevel.L),
  );
  const rand = 2;
  final n = bild.moduleCount;
  bool dunkel(int z, int s) =>
      z >= 0 && s >= 0 && z < n && s < n && bild.isDark(z, s);
  const schwarz = 16, weiss = 231;
  final aus = StringBuffer();
  for (var z = -rand; z < n + rand; z += 2) {
    aus.write('  ');
    for (var s = -rand; s < n + rand; s++) {
      final oben = dunkel(z, s) ? schwarz : weiss;
      final unten = dunkel(z + 1, s) ? schwarz : weiss;
      aus.write('\x1b[38;5;${oben}m\x1b[48;5;${unten}m▀');
    }
    aus.writeln('\x1b[0m');
  }
  return aus.toString();
}
