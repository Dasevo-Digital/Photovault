import 'dart:math';

import 'konten/serverdatenbank.dart';

/// Neues von der Familie (#721): bis wann ein Konto welchen Ort gesehen
/// hat, und seit wann eine Aufnahme in einem geteilten Album liegt – in
/// server.sqlite neben den Teilungen.
///
/// Ein Ort ist `geteilt:<Teilung>` (ein Album, das ein anderes Konto mit
/// diesem teilt), `partner:<Konto>` (eine ganze Bibliothek), `album:<Album>`
/// (ein eigenes Album, in dem andere etwas tun) oder `*`: der Stand für
/// alles, was keinen eigenen hat.
class Neuigkeiten {
  Neuigkeiten(this._sdb, {DateTime Function()? uhr})
    : _uhr = uhr ?? DateTime.now;

  final Serverdatenbank _sdb;
  final DateTime Function() _uhr;

  /// So viele Orte nimmt ein Aufruf von [gesehen] höchstens.
  static const hoechstensOrte = 200;

  /// Der Ort für alles ohne eigenen Stand.
  static const alles = '*';

  /// Die Zeile in `albumeingang`, die sagt, wann das Album zuletzt
  /// angesehen wurde.
  static const _zuletzt = '';

  int get _jetzt => _uhr().millisecondsSinceEpoch;

  T _inEinem<T>(T Function() schritt) {
    final eigene = _sdb.db.autocommit;
    if (eigene) _sdb.db.execute('BEGIN IMMEDIATE');
    try {
      final r = schritt();
      if (eigene) _sdb.db.execute('COMMIT');
      return r;
    } on Object {
      if (eigene) _sdb.db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Die Stände von [konto]: Ort → bis (Millisekunden).
  Map<String, int> staende(String konto) => {
    for (final z in _sdb.db.select(
      'SELECT ort, bis FROM neuigkeiten_gesehen WHERE konto = ?',
      [konto],
    ))
      z['ort']! as String: z['bis']! as int,
  };

  /// Bis wann [konto] [ort] gesehen hat, aus [staende] – ohne eigenen
  /// Stand der für alles, sonst nie (0).
  static int stand(Map<String, int> staende, String ort) =>
      staende[ort] ?? staende[alles] ?? 0;

  /// [konto] hat [orte] jetzt gesehen – ein geteiltes Album bis zu dem
  /// Blick, den [beobachte] gerade darauf warf ([bis]): Was danach kam,
  /// liegt sicher dahinter, auch wenn die Uhr inzwischen weiterlief.
  void gesehen(
    String konto,
    Iterable<String> orte, {
    Map<String, int> bis = const {},
  }) {
    final jetzt = _jetzt;
    _inEinem(() {
      for (final ort in orte) {
        _sdb.db.execute(
          'INSERT INTO neuigkeiten_gesehen (konto, ort, bis) VALUES (?, ?, ?) '
          'ON CONFLICT (konto, ort) DO UPDATE SET bis = excluded.bis',
          [konto, ort, bis[ort] ?? jetzt],
        );
      }
    });
  }

  /// [konto] hat alles gesehen: Die einzelnen Stände gehen, es bleibt der
  /// für alles – bis [bis], dem frühesten Blick in ein geteiltes Album
  /// (siehe [gesehen]), sonst bis jetzt.
  void allesGesehen(String konto, {int? bis}) => _inEinem(() {
    _sdb.db.execute('DELETE FROM neuigkeiten_gesehen WHERE konto = ?', [konto]);
    _sdb.db.execute(
      'INSERT INTO neuigkeiten_gesehen (konto, ort, bis) VALUES (?, ?, ?)',
      [konto, alles, bis ?? _jetzt],
    );
  });

  /// Vergisst die Stände von [konto] zu Orten, die es nicht mehr gibt:
  /// alles mit einem der [vorsilben], das nicht in [noch] steht.
  void raeumeAuf(String konto, List<String> vorsilben, Set<String> noch) {
    for (final ort in staende(konto).keys) {
      if (vorsilben.any(ort.startsWith) && !noch.contains(ort)) {
        _sdb.db.execute(
          'DELETE FROM neuigkeiten_gesehen WHERE konto = ? AND ort = ?',
          [konto, ort],
        );
      }
    }
  }

  /// Hält fest, was gerade in [album] von [besitzer] liegt – [jetzt]:
  /// Kennung → Importzeit in Millisekunden.
  ///
  /// Beim ersten Mal ist eine Aufnahme seit ihrem Import darin (eher
  /// kann sie nicht hineingekommen sein). Danach kam, was neu ist, nach
  /// dem letzten Blick: seit ihrem Import, frühestens kurz nach dem
  /// letzten Blick. Wer einen Ort als gesehen markiert, schaut vorher
  /// hierher und nimmt die Zeit dieses Blicks als seinen Stand – so liegt
  /// alles, was später kommt, dahinter. Was nicht mehr darin liegt, geht.
  ///
  /// Gibt die Zeit des Blicks zurück; sie steigt von Blick zu Blick, auch
  /// wenn zwei in dieselbe Millisekunde fallen.
  int beobachte(String besitzer, String album, Map<String, int> jetzt) {
    return _inEinem(() {
      final bekannt = <String, int>{
        for (final z in _sdb.db.select(
          'SELECT aufnahme, seit FROM albumeingang '
          'WHERE besitzer = ? AND album = ?',
          [besitzer, album],
        ))
          z['aufnahme']! as String: z['seit']! as int,
      };
      final zuletzt = bekannt.remove(_zuletzt);
      final blick = zuletzt == null ? _jetzt : max(_jetzt, zuletzt + 1);
      final rein = _sdb.db.prepare(
        'INSERT OR IGNORE INTO albumeingang (besitzer, album, aufnahme, seit) '
        'VALUES (?, ?, ?, ?)',
      );
      try {
        for (final MapEntry(key: id, value: importiert) in jetzt.entries) {
          if (bekannt.containsKey(id) || id == _zuletzt) continue;
          final seit = zuletzt == null
              ? min(importiert, blick)
              : importiert.clamp(zuletzt + 1, blick);
          rein.execute([besitzer, album, id, seit]);
        }
      } finally {
        rein.close();
      }
      final weg = [
        for (final id in bekannt.keys)
          if (!jetzt.containsKey(id)) id,
      ];
      for (var i = 0; i < weg.length; i += 500) {
        final teil = weg.sublist(i, min(i + 500, weg.length));
        _sdb.db.execute(
          'DELETE FROM albumeingang WHERE besitzer = ? AND album = ? '
          'AND aufnahme IN (${List.filled(teil.length, '?').join(', ')})',
          [besitzer, album, ...teil],
        );
      }
      _sdb.db.execute(
        'INSERT INTO albumeingang (besitzer, album, aufnahme, seit) '
        'VALUES (?, ?, ?, ?) ON CONFLICT (besitzer, album, aufnahme) '
        'DO UPDATE SET seit = excluded.seit',
        [besitzer, album, _zuletzt, blick],
      );
      return blick;
    });
  }

  /// Was seit [nach] in [album] von [besitzer] kam: Kennung → seit.
  Map<String, int> eingang(
    String besitzer,
    String album, {
    required int nach,
  }) => {
    for (final z in _sdb.db.select(
      'SELECT aufnahme, seit FROM albumeingang WHERE besitzer = ? '
      "AND album = ? AND aufnahme != '' AND seit > ?",
      [besitzer, album, nach],
    ))
      z['aufnahme']! as String: z['seit']! as int,
  };

  /// „Gefällt mir“ in [album] von [besitzer] seit [nach], nicht von [ausser]:
  /// Aufnahme, Konto und wann.
  List<({String aufnahme, String von, int angelegt})> gefaelltSeit(
    String besitzer,
    String album, {
    required int nach,
    required String ausser,
  }) => [
    for (final z in _sdb.db.select(
      'SELECT aufnahme, von, angelegt FROM albumgefaellt WHERE besitzer = ? '
      'AND album = ? AND angelegt > ? AND von != ? ORDER BY angelegt',
      [besitzer, album, nach, ausser],
    ))
      (
        aufnahme: z['aufnahme']! as String,
        von: z['von']! as String,
        angelegt: z['angelegt']! as int,
      ),
  ];

  /// Was in den eigenen Alben von [besitzer] seit [nach] von anderen kam –
  /// Beiträge, Kommentare und „Gefällt mir“, je mit Album und Zeit.
  ({
    List<({String album, String aufnahme, String name, int angelegt})>
    beitraege,
    List<
      ({String album, String? aufnahme, String name, String text, int angelegt})
    >
    kommentare,
    List<({String album, String aufnahme, String von, int angelegt})> gefaellt,
  })
  inEigenen(String besitzer, {required int nach}) => (
    beitraege: [
      for (final z in _sdb.db.select(
        'SELECT album, aufnahme, name, angelegt FROM kontobeitraege '
        'WHERE besitzer = ? AND album IS NOT NULL AND angelegt > ? '
        'AND (von IS NULL OR von != besitzer) ORDER BY angelegt',
        [besitzer, nach],
      ))
        (
          album: z['album']! as String,
          aufnahme: z['aufnahme']! as String,
          name: z['name']! as String,
          angelegt: z['angelegt']! as int,
        ),
    ],
    kommentare: [
      for (final z in _sdb.db.select(
        'SELECT album, aufnahme, name, text, angelegt FROM albumkommentare '
        'WHERE besitzer = ? AND angelegt > ? '
        'AND (von IS NULL OR von != besitzer) ORDER BY angelegt',
        [besitzer, nach],
      ))
        (
          album: z['album']! as String,
          aufnahme: z['aufnahme'] as String?,
          name: z['name']! as String,
          text: z['text']! as String,
          angelegt: z['angelegt']! as int,
        ),
    ],
    gefaellt: [
      for (final z in _sdb.db.select(
        'SELECT album, aufnahme, von, angelegt FROM albumgefaellt '
        'WHERE besitzer = ? AND angelegt > ? AND von != besitzer '
        'ORDER BY angelegt',
        [besitzer, nach],
      ))
        (
          album: z['album']! as String,
          aufnahme: z['aufnahme']! as String,
          von: z['von']! as String,
          angelegt: z['angelegt']! as int,
        ),
    ],
  );

  /// Kommentare in [album] von [besitzer] seit [nach], nicht von [ausser].
  List<({String? aufnahme, String name, String text, int angelegt})>
  kommentareSeit(
    String besitzer,
    String album, {
    required int nach,
    required String ausser,
  }) => [
    for (final z in _sdb.db.select(
      'SELECT aufnahme, name, text, angelegt FROM albumkommentare '
      'WHERE besitzer = ? AND album = ? AND angelegt > ? '
      'AND (von IS NULL OR von != ?) ORDER BY angelegt',
      [besitzer, album, nach, ausser],
    ))
      (
        aufnahme: z['aufnahme'] as String?,
        name: z['name']! as String,
        text: z['text']! as String,
        angelegt: z['angelegt']! as int,
      ),
  ];
}
