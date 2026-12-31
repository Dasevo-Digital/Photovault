import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kern/protokoll.dart';

import 'gesundheit.dart';
import 'meldeziel.dart';

/// Schickt Benachrichtigungen an ein [Meldeziel] – entprellt: Dasselbe
/// Ereignis ([melde] mit demselben Schlüssel) geht höchstens einmal je
/// `ruhe`, und insgesamt höchstens [jeStunde] in einer Stunde. Eine Platte,
/// die um die Grenze pendelt, oder Fehlversuche gegen viele Konten fluten
/// sonst das Telefon des Verwalters.
///
/// Scheitert das Verschicken, steht es im Protokoll, und das Ereignis gilt
/// nicht als gemeldet: Beim nächsten Anlass geht es wieder.
class Melder {
  Melder(
    this.ziel, {
    http.Client? netz,
    DateTime Function()? uhr,
    this.jeStunde = 30,
  }) : _netz = netz ?? http.Client(),
       _uhr = uhr ?? DateTime.now;

  final Meldeziel ziel;
  final http.Client _netz;
  final DateTime Function() _uhr;
  final int jeStunde;

  final _zuletzt = <String, DateTime>{};
  final _gesendet = <DateTime>[];

  /// Meldet [titel] und [text] unter [schluessel], wenn er seit [ruhe]
  /// nicht gemeldet wurde. `true`, wenn die Meldung hinausging.
  Future<bool> melde(
    String schluessel, {
    required String titel,
    required String text,
    Gesundheitsstufe stufe = Gesundheitsstufe.warnung,
    Duration ruhe = const Duration(hours: 6),
  }) async {
    final jetzt = _uhr();
    final vorher = _zuletzt[schluessel];
    if (vorher != null && jetzt.difference(vorher) < ruhe) return false;
    _gesendet.removeWhere(
      (t) => jetzt.difference(t) >= const Duration(hours: 1),
    );
    if (_gesendet.length >= jeStunde) {
      protokoll('Benachrichtigung zurückgehalten (zu viele): $titel');
      return false;
    }
    // Vorab eintragen: Zwei gleichzeitige Anlässe sollen nicht beide gehen.
    _zuletzt[schluessel] = jetzt;
    _gesendet.add(jetzt);
    try {
      final antwort = await _schicke(
        schluessel,
        titel,
        text,
        stufe,
      ).timeout(const Duration(seconds: 20));
      if (antwort.statusCode >= 300) {
        throw StateError('Antwort ${antwort.statusCode}');
      }
      return true;
    } catch (e) {
      if (identical(_zuletzt[schluessel], jetzt)) _zuletzt.remove(schluessel);
      _gesendet.remove(jetzt);
      protokoll('Benachrichtigung nicht verschickt ($titel): $e');
      return false;
    }
  }

  /// Vergisst [schluessel]: Der Anlass ist vorbei, ein neuer wird sofort
  /// gemeldet.
  void vergiss(String schluessel) => _zuletzt.remove(schluessel);

  Future<http.Response> _schicke(
    String schluessel,
    String titel,
    String text,
    Gesundheitsstufe stufe,
  ) {
    final token = ziel.token;
    switch (ziel.art) {
      case Meldeart.ntfy:
        // Titel und Priorität als Parameter: In Kopfzeilen ginge nur ASCII.
        return _netz.post(
          ziel.adresse.replace(
            queryParameters: {
              ...ziel.adresse.queryParameters,
              'title': titel,
              'priority': switch (stufe) {
                Gesundheitsstufe.fehler => 'high',
                Gesundheitsstufe.warnung => 'default',
                Gesundheitsstufe.ok => 'low',
              },
              'tags': switch (stufe) {
                Gesundheitsstufe.fehler => 'rotating_light',
                Gesundheitsstufe.warnung => 'warning',
                Gesundheitsstufe.ok => 'white_check_mark',
              },
            },
          ),
          headers: {
            'content-type': 'text/plain; charset=utf-8',
            if (token != null) 'authorization': 'Bearer $token',
          },
          body: utf8.encode(text),
        );
      case Meldeart.gotify:
        return _netz.post(
          ziel.adresse,
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'x-gotify-key': ?token,
          },
          body: jsonEncode({
            'title': titel,
            'message': text,
            'priority': switch (stufe) {
              Gesundheitsstufe.fehler => 8,
              Gesundheitsstufe.warnung => 5,
              Gesundheitsstufe.ok => 2,
            },
          }),
        );
      case Meldeart.webhook:
        return _netz.post(
          ziel.adresse,
          headers: {
            'content-type': 'application/json; charset=utf-8',
            if (token != null) 'authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'quelle': 'photo-vault-server',
            'ereignis': schluessel,
            'stufe': stufe.name,
            'titel': titel,
            'text': text,
            'zeit': _uhr().toUtc().toIso8601String(),
          }),
        );
    }
  }

  void schliesse() => _netz.close();
}

/// Sieht regelmässig nach, wie es dem Server geht ([Gesundheit]), und
/// meldet, wenn ein Bereich schlechter wird: Speicher knapp oder voll, die
/// Datenbank nicht beschreibbar, eine Sicherung gescheitert oder überfällig,
/// eine Bibliothek nicht zu öffnen. Bleibt es schlecht, kommt die Meldung
/// alle [erinnerung] wieder; wird es wieder gut, einmal eine Entwarnung.
///
/// Telefone, die nicht mehr sichern (#760), meldet sie anders: genau
/// einmal je Gerät und Ausfall (siehe [_geraete]).
class Gesundheitsmeldungen {
  Gesundheitsmeldungen(
    this.gesundheit,
    this.melder, {
    this.takt = const Duration(minutes: 5),
    this.erinnerung = const Duration(hours: 24),
  });

  final Gesundheit gesundheit;
  final Melder melder;
  final Duration takt;
  final Duration erinnerung;

  static const _bereiche = [
    'speicher',
    'datenbank',
    'sicherung',
    'aussensicherung',
    'bibliotheken',
    'umzuege',
    'kontingente',
  ];

  final _gemeldet = <String, Gesundheitsstufe>{};
  Timer? _wecker;

  void starte() {
    unawaited(_pruefeSicher());
    _wecker = Timer.periodic(takt, (_) => _pruefeSicher());
  }

  void beende() => _wecker?.cancel();

  Future<void> _pruefeSicher() async {
    try {
      await pruefe();
    } catch (e) {
      protokoll('Gesundheit nicht geprüft: $e');
    }
  }

  Future<void> pruefe() async {
    final g = await gesundheit.pruefe();
    final bereiche = g['bereiche']! as Map<String, Object?>;
    for (final name in _bereiche) {
      final b = bereiche[name]! as Map<String, Object?>;
      final stufe = Gesundheitsstufe.values.byName('${b['stufe']}');
      final vorher = _gemeldet[name];
      if (stufe == Gesundheitsstufe.ok) {
        if (vorher != null && vorher != Gesundheitsstufe.ok) {
          for (final s in Gesundheitsstufe.values) {
            melder.vergiss('$name.${s.name}');
          }
          final ok = await melder.melde(
            '$name.ok',
            titel: 'Photo Vault: ${_namen[name]} wieder in Ordnung',
            text: _text(name, b),
            stufe: Gesundheitsstufe.ok,
            ruhe: Duration.zero,
          );
          if (ok) _gemeldet.remove(name);
        }
        continue;
      }
      // Je Stufe ein eigener Schlüssel: Wird aus knapp voll, geht das
      // sofort, nicht erst nach der Ruhe.
      final ok = await melder.melde(
        '$name.${stufe.name}',
        titel:
            'Photo Vault: ${_namen[name]} – '
            '${stufe == Gesundheitsstufe.fehler ? 'Fehler' : 'Warnung'}',
        text: _text(name, b),
        stufe: stufe,
        ruhe: erinnerung,
      );
      if (ok || vorher == stufe) _gemeldet[name] = stufe;
    }
    await _geraete(
      bereiche['geraete'] as Map<String, Object?>?,
      DateTime.tryParse('${g['zeit']}') ?? DateTime.now(),
    );
  }

  /// Je Telefon, das nicht mehr sichert (#760), eine Meldung – nicht wie
  /// die Bereiche oben einmal am Tag wieder und ohne Entwarnung: Ein
  /// Telefon, das liegen bleibt, soll den Verwalter nicht jeden Tag
  /// erinnern, und eines, das danach ausfällt, nicht hinter dem ersten
  /// warten. Wer gemeldet ist, steht in der Serverdatenbank
  /// ([Kontodienst.merkeSicherungGewarnt]) und übersteht so einen
  /// Neustart; ein Lauf ohne Fehler beendet den Ausfall, der nächste wird
  /// wieder gemeldet. Ging die Meldung nicht hinaus, versucht es die
  /// nächste Runde.
  Future<void> _geraete(Map<String, Object?>? b, DateTime jetzt) async {
    final liste = (b?['ueberfaellig'] as List?) ?? const [];
    for (final g in liste.whereType<Map>()) {
      if (g['gewarnt'] != null) continue;
      final id = '${g['id']}';
      final ok = await melder.melde(
        'geraete.$id',
        titel: 'Photo Vault: ein Telefon sichert nicht mehr',
        text: geraetText(g, jetzt),
        // Nur gegen zwei Runden zugleich; danach steht es in der Datenbank.
        ruhe: const Duration(hours: 1),
      );
      if (ok) gesundheit.konten.merkeSicherungGewarnt(id);
    }
  }

  /// Was ein Telefon zuletzt als Fehler meldete (#760) – die Kennwörter
  /// der Handy-App (`Laufabbruch` und `keineAufnahmen`).
  static const _sicherungsfehler = {
    'serverVoll': 'Speicher des Servers voll',
    'kontingentVoll': 'Speichergrenze des Kontos erreicht',
    'serverWeg': 'Server nicht erreichbar',
    'keineAufnahmen':
        'keine Aufnahmen gefunden – darf die App auf die Fotos zugreifen?',
  };

  /// Der Text der Meldung über ein Telefon [g] (ein Eintrag aus
  /// `geraete.ueberfaellig` der [Gesundheit]).
  static String geraetText(Map<Object?, Object?> g, DateTime jetzt) {
    final gesichert = DateTime.tryParse('${g['gesichert']}');
    final seit = gesichert ?? DateTime.tryParse('${g['angelegt']}');
    final tage = seit == null ? null : jetzt.difference(seit).inDays;
    final fehler = g['fehler'];
    final gemeldet = '${g['gemeldet'] ?? ''}';
    return [
      '„${g['name']}“ von „${g['konto']}“ hat ',
      if (gesichert != null)
        'seit $tage Tagen nicht gesichert (zuletzt '
            '${'${g['gesichert']}'.substring(0, 10)})'
      else
        'seit der Anmeldung${tage == null ? '' : ' vor $tage Tagen'} nie '
            'gesichert',
      if (g['offen'] case final int offen when offen > 0)
        ', $offen Aufnahmen sind nicht auf dem Server',
      '. ',
      if (fehler is String)
        'Letzter Lauf'
            '${gemeldet.length >= 10 ? ' am ${gemeldet.substring(0, 10)}' : ''}: '
            '${_sicherungsfehler[fehler] ?? fehler}.'
      else
        'Seitdem meldete es keinen Lauf – ist die App gelöscht oder '
            'abgemeldet, oder startet das Telefon sie nicht mehr im '
            'Hintergrund?',
    ].join();
  }

  static const _namen = {
    'speicher': 'Speicher',
    'datenbank': 'Serverdatenbank',
    'sicherung': 'Sicherung',
    'aussensicherung': 'Sicherung ausser Haus',
    'bibliotheken': 'Bibliotheken',
    'umzuege': 'Umzüge',
    'kontingente': 'Speichergrenzen',
  };

  static String _gb(Object? bytes) => bytes is int
      ? '${(bytes / 1000 / 1000 / 1000).toStringAsFixed(1)} GB'
      : '?';

  /// Wie die Weboberfläche Grenzen zeigt und setzt (#698): 1 GB sind
  /// 1024³ Bytes.
  static String _gib(Object? bytes) =>
      bytes is int ? '${(bytes / 1073741824).toStringAsFixed(1)} GB' : '?';

  static String _text(String name, Map<String, Object?> b) {
    final stufe = '${b['stufe']}';
    if (stufe == 'ok') {
      return switch (name) {
        'speicher' => 'Frei: ${_gb(b['frei'])}.',
        _ => 'Wieder in Ordnung.',
      };
    }
    switch (name) {
      case 'speicher':
        return stufe == 'fehler'
            ? 'Speicher voll: ${_gb(b['frei'])} frei. Neue Uploads werden '
                  'abgewiesen.'
            : 'Speicher knapp: ${_gb(b['frei'])} frei von '
                  '${_gb(b['gesamt'])}.';
      case 'datenbank':
        return '${b['fehler'] ?? 'Die Serverdatenbank nimmt kein Schreiben an.'}';
      case 'sicherung':
      case 'aussensicherung':
        final zustand = '${b['zustand']}';
        final letzter = b['letzterErfolg'];
        return switch (zustand) {
          'veraltet' => 'Überfällig: letzter Erfolg ${letzter ?? 'noch nie'}.',
          'zielFehlt' =>
            'Am Sicherungsziel fehlt die Kennmarke – ist es eingehängt?',
          'nichtEingerichtet' => 'Ziel gesetzt, aber noch nicht eingerichtet.',
          _ =>
            'Gescheitert: ${b['fehler'] ?? zustand}. Letzter Erfolg: '
                '${letzter ?? 'noch nie'}.',
        };
      case 'bibliotheken':
        final fehler = (b['fehler'] as List?) ?? const [];
        return [
          for (final f in fehler.whereType<Map>())
            'Bibliothek von „${f['konto']}“ lässt sich nicht öffnen: '
                '${f['fehler']}',
        ].join('\n');
      case 'umzuege':
        final reste = (b['reste'] as List?) ?? const [];
        return [
          for (final r in reste.whereType<Map>())
            if (r['liegt'] == true)
              'Ein abgebrochener Umzug von „${r['konto']}“ belegt '
                  '${_gb(r['bytes'])}${r['zuletzt'] == null ? '' : ', zuletzt geändert ${'${r['zuletzt']}'.substring(0, 10)}'}. '
                  'Verwerfen: Weboberfläche → Verwaltung.',
        ].join('\n');
      case 'kontingente':
        final knapp = (b['knapp'] as List?) ?? const [];
        return [
          for (final k in knapp.whereType<Map>())
            '„${k['konto']}“ belegt ${_gib(k['belegt'])} von '
                '${_gib(k['grenze'])}'
                '${k['anteil'] is num ? ' (${((k['anteil'] as num) * 100).round()} %)' : ''}'
                '${k['voll'] == true ? ' – neue Uploads werden abgelehnt' : ''}. '
                'Grenze ändern: Weboberfläche → Verwaltung.',
        ].join('\n');
    }
    return stufe;
  }
}
