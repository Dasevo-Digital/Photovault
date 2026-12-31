import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kern/protokoll.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';

import 'absender.dart';
import 'anmeldung_api.dart'
    show anfrageAusDerOberflaeche, cookieWert, webCookie;
import 'aussensicherung.dart';
import 'belegung.dart';
import 'bibliotheken.dart';
import 'konten/kontodienst.dart';
import 'sicherung.dart';
import 'speicher.dart';

/// Wie schlimm es um einen Bereich steht.
enum Gesundheitsstufe {
  ok,

  /// Ein Verwalter sollte es wissen; der Server tut, was er soll.
  warnung,

  /// Etwas, das der Server selbst nicht mehr kann: Uploads annehmen, in
  /// die Datenbank schreiben, sichern, eine Bibliothek öffnen.
  fehler,
}

/// Wie es dem Server geht (#535) – für Überwachung von aussen
/// (`GET /api/v1/gesundheit`), das Lebenszeichen im Docker-Bild und die
/// Benachrichtigungen ([Gesundheitsmeldungen]).
///
/// Bereiche: Speicher, Serverdatenbank (beschreibbar?), Sicherung, Sicherung
/// ausser Haus, Bibliotheken (lassen sich alle öffnen?), Telefone, die nicht
/// mehr sichern, und Warteschlangen (nur zur Auskunft). Jeder trägt eine [Gesundheitsstufe]; die des Ganzen
/// ist die schlimmste.
class Gesundheit {
  Gesundheit({
    required this.konten,
    required this.bibliotheken,
    this.speicher,
    this.sicherung,
    this.aussensicherung,
    this.oeffentlich,
    DateTime Function()? uhr,
  }) : _uhr = uhr ?? DateTime.now;

  final Kontodienst konten;
  final Bibliotheken bibliotheken;
  final Speicherwaechter? speicher;
  final Serversicherung? sicherung;
  final Aussensicherung? aussensicherung;

  /// Die Adresse von aussen (`PV_OEFFENTLICH`, #734).
  final Uri? oeffentlich;
  final DateTime Function() _uhr;

  static var _probe = 0;

  /// Was nur ein Verwalter sieht: Gründe und Namen der Konten.
  static const _vertraulich = {'fehler', 'reste', 'knapp', 'ueberfaellig'};

  static Gesundheitsstufe _schlimmste(Iterable<Gesundheitsstufe> s) =>
      s.fold(Gesundheitsstufe.ok, (a, b) => b.index > a.index ? b : a);

  /// Prüft alle Bereiche. Ohne [ausfuehrlich] fehlen die Texte der Fehler
  /// und die Namen der Konten – so sieht es, wer ohne Anmeldung aus dem
  /// Heimnetz fragt.
  Future<Map<String, Object?>> pruefe({bool ausfuehrlich = true}) async {
    final bereiche = <String, Map<String, Object?>>{
      'speicher': _speicher(),
      'datenbank': await _datenbank(),
      'sicherung': await _sicherung(),
      'aussensicherung': await _aussensicherung(),
      'bibliotheken': _bibliotheken(),
      'umzuege': await _umzuege(),
      'kontingente': await _kontingente(),
      'geraete': _geraete(),
      'warteschlangen': await _warteschlangen(),
    };
    return {
      'stufe': _schlimmste(
        bereiche.values.map((b) => b['stufe']! as Gesundheitsstufe),
      ).name,
      'zeit': _uhr().toUtc().toIso8601String(),
      'bereiche': {
        for (final e in bereiche.entries)
          e.key: {
            for (final f in e.value.entries)
              if (ausfuehrlich || !_vertraulich.contains(f.key)) f.key: f.value,
            'stufe': (e.value['stufe']! as Gesundheitsstufe).name,
          },
      },
    };
  }

  Map<String, Object?> _speicher() {
    final s = speicher;
    if (s == null) return {'stufe': Gesundheitsstufe.ok, 'gemessen': false};
    final j = s.alsJson();
    return {
      ...j,
      'zustand': j['stufe'],
      'stufe': switch (s.stufe) {
        // Auch voll, wenn laufende Uploads den Rest zugesagt bekamen.
        _ when s.voll => Gesundheitsstufe.fehler,
        Speicherstufe.ausreichend => Gesundheitsstufe.ok,
        Speicherstufe.knapp => Gesundheitsstufe.warnung,
        Speicherstufe.voll => Gesundheitsstufe.fehler,
        // Ohne Messung (kein df) lässt sich nichts sagen.
        null => Gesundheitsstufe.warnung,
      },
    };
  }

  /// Ob die Serverdatenbank und der Datenordner Schreiben annehmen. Eine
  /// Platte, die der Kern nach Fehlern nur noch lesend einhängt, sieht von
  /// aussen aus wie ein laufender Server: Er antwortet, nimmt aber keine
  /// Anmeldung und kein Foto mehr an.
  Future<Map<String, Object?>> _datenbank() async {
    try {
      konten.pruefeSchreibbar();
    } catch (e) {
      return {
        'stufe': Gesundheitsstufe.fehler,
        'fehler': 'server.sqlite nimmt kein Schreiben an: $e',
      };
    }
    // Je Prüfung ein eigener Name: Zwei gleichzeitige löschten sonst
    // einander die Probe weg.
    final probe = File(
      p.join(bibliotheken.eingang.path, '.pv-gesundheit-$pid-${_probe++}'),
    );
    try {
      await probe.parent.create(recursive: true);
      await probe.writeAsString(
        '${_uhr().millisecondsSinceEpoch}',
        flush: true,
      );
      await probe.delete();
    } catch (e) {
      return {
        'stufe': Gesundheitsstufe.fehler,
        'fehler': 'Der Datenordner nimmt kein Schreiben an: $e',
      };
    }
    return {'stufe': Gesundheitsstufe.ok};
  }

  Future<Map<String, Object?>> _sicherung() async {
    final s = sicherung;
    if (s == null) return {'stufe': Gesundheitsstufe.ok, 'zustand': 'aus'};
    final stand = await s.stand();
    final zustand = '${stand['stufe']}';
    return {
      'stufe': switch (zustand) {
        'ok' || 'aus' => Gesundheitsstufe.ok,
        'nichtEingerichtet' || 'veraltet' => Gesundheitsstufe.warnung,
        _ => Gesundheitsstufe.fehler,
      },
      'zustand': zustand,
      'letzterErfolg': ?stand['letzterErfolg'],
      'fehler': ?stand['fehler'],
      'laeuft': stand['laeuft'],
    };
  }

  Future<Map<String, Object?>> _aussensicherung() async {
    final a = aussensicherung;
    if (a == null) return {'stufe': Gesundheitsstufe.ok, 'zustand': 'aus'};
    final stand = await a.stand();
    final zustand = '${stand['stufe']}';
    return {
      'stufe': switch (zustand) {
        'fehler' => Gesundheitsstufe.fehler,
        'veraltet' => Gesundheitsstufe.warnung,
        _ => Gesundheitsstufe.ok,
      },
      'zustand': zustand,
      'letzterErfolg': ?stand['letzterErfolg'],
      'fehler': ?stand['fehler'],
      'laeuft': stand['laeuft'],
    };
  }

  Map<String, Object?> _bibliotheken() {
    final kaputt = bibliotheken.nichtGeoeffnet;
    return {
      'stufe': kaputt.isEmpty ? Gesundheitsstufe.ok : Gesundheitsstufe.fehler,
      'konten': konten.alle().length,
      'offen': bibliotheken.anzahlOffen,
      'nichtGeoeffnet': kaputt.length,
      if (kaputt.isNotEmpty)
        'fehler': [
          for (final e in kaputt.entries)
            {'konto': konten.konto(e.key)?.name ?? e.key, 'fehler': e.value},
        ],
    };
  }

  /// Umzüge, die auf dem Server liegen (#702), mit Grösse: Ein
  /// abgebrochener belegte bis 3.89 unsichtbar bis zu einer ganzen
  /// Bibliothek, und der Verwalter fand die Ursache nur mit `du`. Eine
  /// Warnung, sobald einer seit [Bibliotheken.umzugLiegtAb] ruht; ein
  /// laufender ist nur Auskunft.
  Future<Map<String, Object?>> _umzuege() async {
    final reste = await bibliotheken.umzugsreste();
    final grenze = _uhr().subtract(Bibliotheken.umzugLiegtAb);
    bool liegt(Umzugsrest r) => !(r.mass.zuletzt?.isAfter(grenze) ?? false);
    return {
      'stufe': reste.any(liegt)
          ? Gesundheitsstufe.warnung
          : Gesundheitsstufe.ok,
      'anzahl': reste.length,
      'bytes': reste.fold<int>(0, (n, r) => n + r.mass.bytes),
      if (reste.isNotEmpty)
        'reste': [
          for (final r in reste)
            {
              'konto': konten.konto(r.kontoId)?.name ?? r.kontoId,
              'bytes': r.mass.bytes,
              'zuletzt': ?r.mass.zuletzt?.toUtc().toIso8601String(),
              'liegt': liegt(r),
            },
        ],
    };
  }

  /// Konten mit Grenze (#698): eine Warnung, sobald eines
  /// [Belegungen.warnAb] davon belegt – der Verwalter erfährt es, bevor
  /// die Sicherung eines Telefons anhält.
  Future<Map<String, Object?>> _kontingente() async {
    final belegungen = belegungenVon(bibliotheken, konten);
    var mitGrenze = 0;
    final knapp = <Map<String, Object?>>[];
    for (final k in konten.alle()) {
      if (k.kontingent == null) continue;
      mitGrenze++;
      try {
        final s = await belegungen.stand(k.id);
        if (s.knapp || s.voll) {
          knapp.add({
            'konto': k.name,
            'belegt': s.belegt,
            'grenze': s.grenze,
            'anteil': s.alsJson()['anteil'],
            'voll': s.voll,
          });
        }
      } catch (e) {
        protokoll('Belegung von „${k.name}“ nicht gemessen: $e');
      }
    }
    return {
      'stufe': knapp.isEmpty ? Gesundheitsstufe.ok : Gesundheitsstufe.warnung,
      'mitGrenze': mitGrenze,
      'anzahl': knapp.length,
      if (knapp.isNotEmpty) 'knapp': knapp,
    };
  }

  /// Telefone, die nicht mehr sichern (#760) – die App gelöscht, der
  /// Zugriff auf die Fotos entzogen, iOS startet sie im Hintergrund nicht
  /// mehr. Bis 3.91 merkte das niemand, bis das Telefon kaputtging. Eine
  /// Warnung, sobald eines seit [Kontodienst.sicherungSchwelle] keinen
  /// Lauf ohne Fehler meldete; ein neuer Lauf nimmt sie zurück. Nur
  /// Telefone, die ihre Sicherung je gemeldet haben: Rechner und Browser
  /// sichern nicht.
  Map<String, Object?> _geraete() {
    final schwelle = konten.sicherungSchwelle;
    final jetzt = _uhr();
    final alle = konten.sicherndeGeraete();
    final ueberfaellig = [
      for (final g in alle)
        if (g.sicherungUeberfaellig(jetzt, schwelle)) g,
    ];
    return {
      'stufe': ueberfaellig.isEmpty
          ? Gesundheitsstufe.ok
          : Gesundheitsstufe.warnung,
      // Ohne Schwelle (PV_GERAETE_WARNUNG=aus) null.
      'schwelleTage': schwelle?.inDays,
      'sichernd': alle.length,
      'anzahl': ueberfaellig.length,
      if (ueberfaellig.isNotEmpty)
        'ueberfaellig': [
          for (final g in ueberfaellig)
            {
              'id': g.id,
              'konto': konten.konto(g.konto)?.name ?? g.konto,
              'name': g.name,
              'angelegt': g.angelegt.toUtc().toIso8601String(),
              ...g.sicherungAlsJson(null),
              'gewarnt': ?g.sicherungGewarnt?.toUtc().toIso8601String(),
            },
        ],
    };
  }

  Future<Map<String, Object?>> _warteschlangen() async {
    var laeuft = 0, offen = 0;
    for (final b in await bibliotheken.geoeffnete()) {
      if (b.auswertung.laeuft) laeuft++;
      if (b.auswertung.stand case final s?) offen += s.gesamt - s.erledigt;
    }
    return {
      'stufe': Gesundheitsstufe.ok,
      'auswertung': {'laeuft': laeuft, 'offen': offen},
      'videofassungen': bibliotheken.videofassungen.offen,
      'gastpruefung': konten.beitraege.inPruefung(),
    };
  }

  /// `GET /api/v1/gesundheit` – aus dem Heimnetz ohne Anmeldung (wie ein
  /// Werkzeug zur Überwachung fragt), sonst nur für Verwalter. 200, solange
  /// nichts auf `fehler` steht, sonst 503: Werkzeuge, die nur den Status
  /// ansehen, schlagen dann an.
  ///
  /// Die Gründe der Fehler und die Namen der Konten sieht nur ein
  /// Verwalter: Hinter einem Reverse Proxy, der die Adresse des Absenders
  /// nicht weitergibt, sähe sonst jeder aus dem Netz aus wie das Heimnetz.
  Future<Response> antwort(Request r, Absender von) async {
    final konto = _angemeldet(r, von);
    final verwalter = konto?.verwalter ?? false;
    if (!verwalter && !von.ausDemHeimnetz(r)) {
      return konto == null
          ? _json({'fehler': 'nicht angemeldet'}, status: 401)
          : _json({'fehler': 'Nur für Verwalter.'}, status: 403);
    }
    final g = await pruefe(ausfuehrlich: verwalter);
    return _json(g, status: g['stufe'] == 'fehler' ? 503 : 200);
  }

  /// Wer angemeldet ist, wie in `anmeldungNoetig` – der Pfad selbst ist
  /// offen, damit das Heimnetz ohne Anmeldung fragen kann.
  Konto? _angemeldet(Request r, Absender von) {
    final kopf = r.headers['authorization'];
    final String? token;
    var browser = false;
    if (kopf != null && kopf.startsWith('Bearer ')) {
      token = kopf.substring(7).trim();
    } else {
      token = cookieWert(r, webCookie);
      browser = token != null;
    }
    if (token == null) return null;
    if (browser && !anfrageAusDerOberflaeche(r, oeffentlich: oeffentlich)) {
      return null;
    }
    return konten.pruefeToken(token, von.von(r))?.konto;
  }

  static Response _json(Object? daten, {int status = 200}) => Response(
    status,
    body: jsonEncode(daten),
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  );
}

/// Ob der Server laut [gesundheit] (der Antwort von `/api/v1/gesundheit`)
/// als krank gilt – für das Lebenszeichen im Docker-Bild: nur bei vollem
/// Speicher oder einer Datenbank, die kein Schreiben annimmt. Eine
/// gescheiterte Sicherung macht den Container nicht krank; die melden
/// Gesundheit und Benachrichtigungen.
bool lebenszeichenKrank(Map<String, Object?> gesundheit) {
  final b = gesundheit['bereiche'];
  if (b is! Map) return false;
  bool fehler(String bereich) =>
      b[bereich] is Map && (b[bereich] as Map)['stufe'] == 'fehler';
  return fehler('speicher') || fehler('datenbank');
}
