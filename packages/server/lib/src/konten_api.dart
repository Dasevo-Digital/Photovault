import 'dart:convert';

import 'package:kern/protokoll.dart';
import 'package:shelf/shelf.dart';

import 'absender.dart';
import 'anmeldung_api.dart';
import 'belegung.dart';
import 'bibliotheken.dart';
import 'konten/kontodienst.dart';

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  },
);

/// `/api/v1/konten` – die Konten des Servers, nur für Verwalter: anlegen,
/// Passwort neu setzen, TOTP zurücksetzen, entsperren, entfernen. Dasselbe
/// wie `photo_vault_server konto …`, nur ohne Zugang zum Rechner.
class Kontenapi {
  Kontenapi(this.konten, this.bibliotheken, [Absender? absender])
    : absender = absender ?? Absender();

  final Kontodienst konten;
  final Bibliotheken bibliotheken;

  /// Für Bremse und Sperre beim Bestätigen (#530).
  final Absender absender;

  Response? _nurVerwalter(Request anfrage) => kontoVon(anfrage).verwalter
      ? null
      : _json({'fehler': 'Nur für Verwalter.'}, status: 403);

  Belegungen get _belegungen => belegungenVon(bibliotheken, konten);

  Map<String, Object?> _alsJson(
    Konto k,
    Request anfrage, {
    Umzugsrest? umzug,
    Kontostand? belegung,
  }) => {
    'id': k.id,
    'name': k.name,
    'verwalter': k.verwalter,
    'totp': k.hatTotp,
    // Überall oder in einem Netz (#530).
    'gesperrt': konten.gesperrt(k),
    'geraete': konten.geraete(k.id).length,
    // Die Telefone, die ihre Sicherung melden (#760): Der Verwalter sieht
    // so für die ganze Familie, welches zuletzt wann gesichert hat.
    'sicherung': [
      for (final g in konten.geraete(k.id))
        if (g.sicherungGemeldet != null)
          {
            'name': g.name,
            ...g.sicherungAlsJson(konten.sicherungUeberfaellig(g)),
          },
    ],
    'angelegt': k.angelegt.toUtc().toIso8601String(),
    'du': k.id == kontoVon(anfrage).id,
    // Bytes; fehlt ohne Grenze (#698).
    'kontingent': ?k.kontingent,
    // Was die Bibliothek belegt, nach Art (#698) – siehe [Kontostand].
    if (belegung != null) 'belegung': belegung.alsJson(),
    // Ein Umzug, der auf dem Server liegt (#702) – verwerfen mit
    // `DELETE /api/v1/konten/<id>/umzug`.
    if (umzug != null)
      'umzug': {
        'bytes': umzug.mass.bytes,
        'dateien': umzug.mass.dateien,
        'zuletzt': ?umzug.mass.zuletzt?.toUtc().toIso8601String(),
      },
  };

  Future<Response> liste(Request anfrage) async {
    if (_nurVerwalter(anfrage) case final nein?) return nein;
    final umzuege = {
      for (final u in await bibliotheken.umzugsreste()) u.kontoId: u,
    };
    final alle = konten.alle();
    final belegungen = <String, Kontostand>{};
    for (final k in alle) {
      try {
        belegungen[k.id] = await _belegungen.stand(k.id);
      } catch (e) {
        // Ohne Zahl, aber die Liste kommt.
        protokoll('Belegung von „${k.name}“ nicht gemessen: $e');
      }
    }
    return _json({
      'konten': [
        for (final k in alle)
          _alsJson(
            k,
            anfrage,
            umzug: umzuege[k.id],
            belegung: belegungen[k.id],
          ),
      ],
    });
  }

  /// `{bytes}` – die Grenze eines Kontos (#698), auch des eigenen; `null`
  /// oder 0 hebt sie auf. → 200 mit dem Konto samt [Kontostand].
  Future<Response> kontingent(Request anfrage, String id) async {
    if (_nurVerwalter(anfrage) case final nein?) return nein;
    final k = konten.konto(id);
    if (k == null) {
      return _json({'fehler': 'Kein solches Konto.'}, status: 404);
    }
    final koerper = await _koerper(anfrage);
    final bytes = koerper?['bytes'];
    if (koerper == null ||
        !koerper.containsKey('bytes') ||
        (bytes != null && (bytes is! int || bytes < 0))) {
      return _json({'fehler': 'bytes fehlt oder ist keine Zahl'}, status: 400);
    }
    final grenze = bytes == 0 ? null : bytes as int?;
    konten.setzeKontingent(k.id, grenze);
    protokoll(
      grenze == null
          ? 'Grenze von „${k.name}“ aufgehoben von „${kontoVon(anfrage).name}“'
          : 'Grenze von „${k.name}“ auf '
                '${(grenze / 1073741824).toStringAsFixed(1)} GB gesetzt von '
                '„${kontoVon(anfrage).name}“',
    );
    return _json(
      _alsJson(
        konten.konto(k.id)!,
        anfrage,
        belegung: await _belegungen.stand(k.id),
      ),
    );
  }

  /// `GET /api/v1/konto/belegung` – was die eigene Bibliothek belegt, für
  /// jedes Konto (#698); siehe [Kontostand.alsJson].
  Future<Response> eigeneBelegung(Request anfrage) async =>
      _json((await _belegungen.stand(kontoVon(anfrage).id)).alsJson());

  /// Verwirft den Umzug eines Kontos, der auf dem Server liegt (#702) –
  /// auch den eigenen. Die Bibliothek des Kontos bleibt, wie sie ist.
  /// → 200 `{verworfen, bytes}`.
  Future<Response> umzugVerwerfen(Request anfrage, String id) async {
    if (_nurVerwalter(anfrage) case final nein?) return nein;
    final k = konten.konto(id);
    if (k == null) {
      return _json({'fehler': 'Kein solches Konto.'}, status: 404);
    }
    final mass = await bibliotheken.verwirfUmzug(
      k.id,
      grund: 'vom Verwalter „${kontoVon(anfrage).name}“',
    );
    return _json({'verworfen': mass != null, 'bytes': mass?.bytes ?? 0});
  }

  /// `{name, passwort, verwalter?}`
  Future<Response> anlegen(Request anfrage) async {
    if (_nurVerwalter(anfrage) case final nein?) return nein;
    final k = await _koerper(anfrage);
    final name = k?['name'], passwort = k?['passwort'];
    if (name is! String || passwort is! String) {
      return _json({'fehler': 'name und passwort fehlen'}, status: 400);
    }
    try {
      final neu = await konten.legeAn(
        name,
        passwort,
        verwalter: k!['verwalter'] == true,
      );
      protokoll('Konto „${neu.name}“ angelegt von „${kontoVon(anfrage).name}“');
      return _json(_alsJson(neu, anfrage), status: 201);
    } on ArgumentError catch (f) {
      return _json({'fehler': '${f.message}'}, status: 400);
    } on StateError catch (f) {
      return _json({'fehler': f.message}, status: 409);
    }
  }

  /// Das Konto [id], solange es ein anderes als das eigene ist – das eigene
  /// ändert jeder unter `/konto`.
  (Konto?, Response?) _anderes(Request anfrage, String id) {
    if (_nurVerwalter(anfrage) case final nein?) return (null, nein);
    final k = konten.konto(id);
    if (k == null) {
      return (null, _json({'fehler': 'Kein solches Konto.'}, status: 404));
    }
    if (k.id == kontoVon(anfrage).id) {
      return (
        null,
        _json({'fehler': 'Das eigene Konto nicht hier.'}, status: 409),
      );
    }
    return (k, null);
  }

  /// `{neu}` – setzt ein Passwort und meldet alle Geräte des Kontos ab.
  Future<Response> passwort(Request anfrage, String id) async {
    final (k, nein) = _anderes(anfrage, id);
    if (k == null) return nein!;
    final neu = (await _koerper(anfrage))?['neu'];
    if (neu is! String) return _json({'fehler': 'neu fehlt'}, status: 400);
    try {
      await konten.setzePasswort(k.id, neu);
    } on ArgumentError catch (f) {
      return _json({'fehler': '${f.message}'}, status: 400);
    }
    return _json(_alsJson(konten.konto(k.id)!, anfrage));
  }

  Response totpZuruecksetzen(Request anfrage, String id) {
    final (k, nein) = _anderes(anfrage, id);
    if (k == null) return nein!;
    konten.totpZuruecksetzen(k.id);
    return _json(_alsJson(konten.konto(k.id)!, anfrage));
  }

  Response entsperren(Request anfrage, String id) {
    final (k, nein) = _anderes(anfrage, id);
    if (k == null) return nein!;
    konten.entsperre(k.id);
    return _json(_alsJson(konten.konto(k.id)!, anfrage));
  }

  /// Entfernt das Konto; seine Bibliothek wird beiseitegelegt, nicht
  /// gelöscht (siehe [Bibliotheken.legeBeiseite]).
  Future<Response> entfernen(Request anfrage, String id) async {
    final (k, nein) = _anderes(anfrage, id);
    if (k == null) return nein!;
    konten.entferne(k.id);
    final beiseite = await bibliotheken.legeBeiseite(k.id);
    protokoll(
      'Konto „${k.name}“ entfernt von „${kontoVon(anfrage).name}“'
      '${beiseite == null ? '' : ' – Bibliothek liegt in ${beiseite.path}'}',
    );
    return _json({'entfernt': true, 'bibliothekBeiseite': beiseite != null});
  }

  /// `{passwort?, name?, code?}` – das eigene Konto löschen, aus der App
  /// heraus (Apples Richtlinie 5.1.1(v), #507). Das Konto ist sofort weg,
  /// die Bibliothek liegt noch [Bibliotheken.geloeschtFrist] beiseite und
  /// wird dann endgültig gelöscht. Der letzte Verwalter darf das nicht:
  /// sonst verwaltete niemand mehr den Server.
  Future<Response> selbstLoeschen(Request anfrage) async {
    final ich = kontoVon(anfrage);
    final k = await _koerper(anfrage);
    String? text(String feld) =>
        k?[feld] is String ? k![feld]! as String : null;
    if (ich.verwalter &&
        !konten.alle().any((a) => a.verwalter && a.id != ich.id)) {
      return _json({
        'fehler':
            'Das ist der letzte Verwalter. Erst ein anderes Konto zum '
            'Verwalter machen.',
        'code': 'letzter_verwalter',
      }, status: 409);
    }
    final b = await konten.bestaetigeInhaber(
      ich.id,
      passwort: text('passwort'),
      name: text('name'),
      code: text('code'),
      geraet: geraetVon(anfrage).id,
      adresse: absender.von(anfrage),
    );
    if (antwortAufBestaetigung(b, {
          'fehler': 'Passwort oder Code stimmt nicht',
          'code': 'bestaetigung',
        })
        case final nein?) {
      return nein;
    }
    konten.entferne(ich.id);
    final beiseite = await bibliotheken.legeBeiseite(
      ich.id,
      selbstGeloescht: true,
    );
    protokoll(
      'Konto „${ich.name}“ hat sich selbst gelöscht'
      '${beiseite == null ? '' : ' – Bibliothek liegt bis zur endgültigen Löschung nach ${Bibliotheken.geloeschtFrist.inDays} Tagen in ${beiseite.path}'}',
    );
    return _json({
      'geloescht': true,
      'bibliothekTage': Bibliotheken.geloeschtFrist.inDays,
    });
  }

  static Future<Map<String, Object?>?> _koerper(Request anfrage) async {
    try {
      final j = jsonDecode(await anfrage.readAsString());
      return j is Map ? j.cast<String, Object?>() : null;
    } on FormatException {
      return null;
    }
  }
}
