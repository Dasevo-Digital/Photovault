import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';

import 'anmeldung_api.dart';
import 'bibliotheken.dart';
import 'hochladen.dart';
import 'ordnermass.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);

/// Zieht eine Bibliothek, die bisher nur auf einem Rechner lag, auf den
/// Server – samt allem: Aufnahmen, Personen, Bearbeitungen, Tresor.
///
/// **Nur in eine leere Bibliothek.** Zwei Bibliotheken zusammenzuführen
/// ist etwas anderes; der Umzug ersetzt die leere Bibliothek des Kontos.
/// Sie wird dabei nicht gelöscht, sondern beiseitegelegt
/// (`bibliotheken/<Konto>.vor-umzug-<Zeit>`).
///
/// **Der Ablauf.** `beginnen` legt einen Zwischenordner an. Die Dateien
/// kommen per tus mit ihrem Pfad in der Bibliothek und ihrer Prüfsumme;
/// was schon dort liegt, nennt `stand`, sodass ein unterbrochener Umzug
/// weitergeht, statt von vorn zu beginnen. Die Datenbank kommt zuletzt
/// (`art=datenbank`). `abschliessen` tauscht den Zwischenordner gegen die
/// leere Bibliothek und öffnet sie – mit der Migration auf das Schema
/// dieses Servers und dem Protokoll für den Abgleich.
///
/// **Verwerfen (#702).** `DELETE /api/v1/umzug` entfernt einen begonnenen
/// Umzug. Ist die Bibliothek nicht mehr leer, wird er nie mehr fertig;
/// dann verwerfen ihn `beginnen` und `abschliessen` gleich selbst, und
/// sonst der Takt des Papierkorbs ([Bibliotheken.raeumeUmzuegeAuf]).
class Umzugsdienst {
  Umzugsdienst(this.bibliotheken);

  final Bibliotheken bibliotheken;
  final _hochladen = <String, Hochladen>{};

  Directory _zwischen(String kontoId) => bibliotheken.umzugsordner(kontoId);

  Future<int> _aufnahmen(String kontoId) async {
    final db = (await bibliotheken.fuer(kontoId)).bibliothek.db;
    return (await db
            .customSelect('SELECT count(*) AS n FROM assets')
            .getSingle())
        .read<int>('n');
  }

  /// Hochladen in den Zwischenordner des Kontos.
  Hochladen hochladen(Request anfrage) {
    final id = kontoVon(anfrage).id;
    return _hochladen.putIfAbsent(
      id,
      () => Hochladen(
        bibliotheken.umzugseingang(id),
        null,
        pfad: '/api/v1/umzug/hochladen',
        abschluss: (teil, a) => _lege(id, teil, a),
        speicher: bibliotheken.speicher,
      ),
    );
  }

  Future<Map<String, Object?>> _lege(
    String kontoId,
    File teil,
    Map<String, Object?> a,
  ) async {
    final soll = a['sha256'] as String?;
    if (soll != null) {
      final ist = (await sha256.bind(teil.openRead()).first).toString();
      if (ist != soll) {
        await teil.delete();
        return {'ausgang': 'failed', 'fehler': 'Prüfsumme stimmt nicht'};
      }
    }
    final zwischen = _zwischen(kontoId);
    final ziel = a['art'] == 'datenbank'
        ? File(p.join(zwischen.path, 'library.sqlite'))
        : File(p.join(zwischen.path, 'library', a['pfad']! as String));
    if (!p.isWithin(zwischen.path, ziel.path)) {
      await teil.delete();
      return {'ausgang': 'failed', 'fehler': 'Pfad ausserhalb'};
    }
    return bibliotheken.imUmzug(kontoId, () async {
      // Verworfen, während die Datei noch kam: nicht wieder anlegen, was
      // eben weggeräumt wurde (#702).
      if (!await Directory(p.join(zwischen.path, 'library')).exists()) {
        await teil.delete();
        return {'ausgang': 'failed', 'fehler': 'pv_umzug_verworfen'};
      }
      await ziel.parent.create(recursive: true);
      await teil.rename(ziel.path);
      return {'ausgang': 'imported'};
    });
  }

  static Response _nichtLeer(String text) =>
      _json({'fehler': text, 'code': 'pv_umzug_nicht_leer'}, status: 409);

  Future<Response> beginnen(Request anfrage) async {
    final id = kontoVon(anfrage).id;
    final bereit = await bibliotheken.imUmzug(id, () async {
      if (await _aufnahmen(id) > 0) return false;
      await Directory(
        p.join(_zwischen(id).path, 'library'),
      ).create(recursive: true);
      return true;
    });
    if (!bereit) {
      // Was von einem früheren Versuch liegt, wird nie mehr fertig.
      await _verwirf(id, 'die Bibliothek ist nicht leer');
      return _nichtLeer(
        'Die Bibliothek dieses Kontos ist nicht leer – ein Umzug geht nur '
        'in eine leere.',
      );
    }
    return _json({'bereit': true});
  }

  /// `DELETE /api/v1/umzug` – verwirft den begonnenen Umzug des Kontos
  /// (#702). → 200 `{verworfen, bytes}`; ohne Umzug `verworfen: false`.
  Future<Response> verwerfen(Request anfrage) async {
    final mass = await _verwirf(kontoVon(anfrage).id, 'auf Wunsch des Kontos');
    return _json({'verworfen': mass != null, 'bytes': mass?.bytes ?? 0});
  }

  /// Ein Umzug geht nur in eine leere Bibliothek; dieser wird nie mehr
  /// fertig und belegte sonst für immer seinen Platz.
  Future<Response> _nichtMehrLeer(String id) async {
    await _verwirf(id, 'die Bibliothek ist nicht mehr leer');
    return _nichtLeer('Die Bibliothek ist nicht mehr leer.');
  }

  Future<Ordnermass?> _verwirf(String id, String grund) {
    // Der Hochlader hält nichts, was bleiben müsste; ein neuer Umzug
    // bekommt einen frischen.
    _hochladen.remove(id);
    return bibliotheken.verwirfUmzug(id, grund: grund);
  }

  /// Was schon im Zwischenordner liegt: Pfad → Grösse.
  Future<Response> stand(Request anfrage) async {
    final zwischen = _zwischen(kontoVon(anfrage).id);
    final bib = Directory(p.join(zwischen.path, 'library'));
    final dateien = <String, int>{};
    if (await bib.exists()) {
      await for (final e in bib.list(recursive: true)) {
        if (e is File) {
          dateien[p.posix.joinAll(
            p.split(p.relative(e.path, from: bib.path)),
          )] = await e
              .length();
        }
      }
    }
    return _json({
      'dateien': dateien,
      'datenbank': await File(p.join(zwischen.path, 'library.sqlite')).exists(),
    });
  }

  Future<Response> abschliessen(Request anfrage) async {
    final id = kontoVon(anfrage).id;
    if (await _aufnahmen(id) > 0) return _nichtMehrLeer(id);
    final zwischen = _zwischen(id);
    final datenbank = File(p.join(zwischen.path, 'library.sqlite'));
    if (!await datenbank.exists()) {
      return _json({'fehler': 'Die Datenbank fehlt noch.'}, status: 409);
    }
    // Eine Bibliothek von Photo Vault, lesbar und ganz?
    try {
      final db = sqlite3.open(datenbank.path, mode: OpenMode.readOnly);
      try {
        final ok = db.select('PRAGMA quick_check').first.columnAt(0);
        if (ok != 'ok') throw StateError('quick_check: $ok');
        db.select('SELECT count(*) FROM assets');
      } finally {
        db.close();
      }
    } on Object catch (e) {
      return _json({'fehler': 'Die Datenbank taugt nicht: $e'}, status: 400);
    }
    // Prüfen und tauschen in einem Zug: Dazwischen darf kein Verwerfen
    // fallen (#702).
    final getauscht = await bibliotheken.imUmzug(id, () async {
      if (await _aufnahmen(id) > 0) return false;
      if (!await datenbank.exists()) return null;
      await bibliotheken.schliesse(id);
      final jetzt = Directory(p.join(bibliotheken.wurzel.path, id));
      if (await jetzt.exists()) {
        final stempel = DateTime.now()
            .toUtc()
            .toIso8601String()
            .replaceAll(RegExp(r'[^0-9]'), '')
            .substring(0, 14);
        await jetzt.rename(
          p.join(bibliotheken.wurzel.path, '$id.vor-umzug-$stempel'),
        );
      }
      await zwischen.rename(jetzt.path);
      return true;
    });
    if (getauscht == null) {
      return _json({'fehler': 'Die Datenbank fehlt noch.'}, status: 409);
    }
    if (!getauscht) return _nichtMehrLeer(id);
    // Den Eingang räumt das Öffnen gleich auf (#269); der Hochlader dazu
    // hat nichts mehr zu tun.
    _hochladen.remove(id);
    final b = await bibliotheken.fuer(id);
    return _json({
      'stand': await b.bibliothek.protokoll.stand(),
      'aufnahmen': await _aufnahmen(id),
    });
  }
}
