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
///
/// `albumeingang` kennt neben den geteilten Alben auch jede Bibliothek, die
/// ihr Besitzer einem Partner zeigt – unter dem Album [bibliothek] (#747).
class Neuigkeiten {
  Neuigkeiten(this._sdb, {DateTime Function()? uhr})
    : _uhr = uhr ?? DateTime.now {
    _start = _jetzt;
  }

  final Serverdatenbank _sdb;
  final DateTime Function() _uhr;

  /// Seit wann dieser Dienst läuft – siehe [_geprueft].
  late final int _start;

  /// Was dieser Server über ein geteiltes Album weiss, ohne es
  /// aufzuschreiben: wann er zuletzt sah, dass darin genau liegt, was
  /// `albumeingang` kennt, und an welcher Marke er das erkannte (siehe
  /// [unveraendert]). So braucht ein Blick auf ein Album, in dem sich
  /// nichts tat, weder seine Fotos noch eine Schreibsperre.
  ///
  /// Nach einem Neustart ist das fort. Was dann neu im Album auftaucht,
  /// kam frühestens mit [_start] – vorher hätte ein Blick es gesehen und
  /// aufgeschrieben.
  final _geprueft = <(String, String), ({int? marke, int zeit})>{};

  /// So viele Orte nimmt ein Aufruf von [gesehen] höchstens.
  static const hoechstensOrte = 200;

  /// Der Ort für alles ohne eigenen Stand.
  static const alles = '*';

  /// Das „Album“ in `albumeingang`, das die ganze Bibliothek seines
  /// Besitzers meint – für die Partner, die sie sehen (#747).
  ///
  /// Nach der Importzeit allein fehlte, was spät beim Server ankommt: Ein
  /// Gerät, das lange nicht abglich, bringt Fotos mit alter Importzeit mit,
  /// und die lagen vor dem Gesehen-Stand des Partners. Ein Album mit
  /// leerer Kennung legt keine App an.
  static const bibliothek = '';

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

  /// [konto] hat [orte] gesehen – bis [stand], dem Stand der Abfrage, die
  /// ihm die Orte zeigte (siehe `Neuigkeitenapi.liste`). Ohne ihn: ein
  /// geteiltes Album bis zu dem Blick, den [beobachte] gerade darauf warf
  /// ([bis]) – was danach kam, liegt sicher dahinter –, alles andere bis
  /// jetzt. Ein Stand geht nie zurück: Was ein anderes Gerät schon als
  /// gesehen markierte, bleibt es.
  void gesehen(
    String konto,
    Iterable<String> orte, {
    Map<String, int> bis = const {},
    int? stand,
  }) {
    final jetzt = _jetzt;
    _inEinem(() {
      final vorher = staende(konto);
      for (final ort in orte) {
        final neu = stand == null ? bis[ort] ?? jetzt : min(stand, jetzt);
        _sdb.db.execute(
          'INSERT INTO neuigkeiten_gesehen (konto, ort, bis) VALUES (?, ?, ?) '
          'ON CONFLICT (konto, ort) DO UPDATE SET bis = excluded.bis',
          [konto, ort, max(neu, Neuigkeiten.stand(vorher, ort))],
        );
      }
    });
  }

  /// [konto] hat alles gesehen, was ihm die Abfrage mit [stand] zeigte
  /// (siehe [gesehen]): Der Stand für alles rückt bis dahin vor, und die
  /// Stände einzelner Orte, die er damit überholt, gehen. Wer einen Ort
  /// danach noch ansah, behält ihn.
  ///
  /// Ohne [stand] (eine App von vorher) gehen alle einzelnen Stände, und
  /// der für alles gilt bis [bis], dem frühesten Blick in ein geteiltes
  /// Album, sonst bis jetzt.
  void allesGesehen(String konto, {int? bis, int? stand}) => _inEinem(() {
    if (stand == null) {
      _sdb.db.execute('DELETE FROM neuigkeiten_gesehen WHERE konto = ?', [
        konto,
      ]);
      _sdb.db.execute(
        'INSERT INTO neuigkeiten_gesehen (konto, ort, bis) VALUES (?, ?, ?)',
        [konto, alles, bis ?? _jetzt],
      );
      return;
    }
    final neu = max(min(stand, _jetzt), staende(konto)[alles] ?? 0);
    _sdb.db.execute(
      'DELETE FROM neuigkeiten_gesehen WHERE konto = ? AND bis <= ?',
      [konto, neu],
    );
    _sdb.db.execute(
      'INSERT INTO neuigkeiten_gesehen (konto, ort, bis) VALUES (?, ?, ?) '
      'ON CONFLICT (konto, ort) DO UPDATE SET bis = excluded.bis',
      [konto, alles, neu],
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

  /// Ein kurzer Blick auf [album] von [besitzer]: Ist seine [marke] (die
  /// jüngste Änderung an seinen Fotos, siehe `Neuigkeitenapi`) dieselbe
  /// wie beim letzten Blick, liegt darin, was damals lag. Dann gilt der
  /// Blick, ohne etwas zu lesen oder zu schreiben, und seine Zeit kommt
  /// zurück – sonst `null`, und es braucht [beobachte].
  int? unveraendert(String besitzer, String album, int marke) {
    final schluessel = (besitzer, album);
    final g = _geprueft[schluessel];
    if (g == null || g.marke != marke) return null;
    final blick = max(_jetzt, g.zeit);
    _geprueft[schluessel] = (marke: marke, zeit: blick);
    return blick;
  }

  /// Wonach in [album] von [besitzer] neu ist, was noch nicht in
  /// `albumeingang` steht: der letzte Blick, den die Datenbank oder dieser
  /// Server kennt. `null`, wenn noch nie jemand hinsah.
  int? _untergrenze(String besitzer, String album, int? zuletzt) =>
      zuletzt == null
      ? null
      : max(zuletzt, _geprueft[(besitzer, album)]?.zeit ?? _start);

  /// Der letzte Blick auf [album], der gilt – für einen Blick, der nicht
  /// schreiben konnte (siehe `Neuigkeitenapi`): Was danach kam, kennt
  /// niemand. Hat noch nie jemand hingesehen, ist alles darin alt, und es
  /// gilt jetzt.
  int letzterBlick(String besitzer, String album) {
    final z = _sdb.db.select(
      'SELECT seit FROM albumeingang WHERE besitzer = ? AND album = ? '
      'AND aufnahme = ?',
      [besitzer, album, _zuletzt],
    );
    return _untergrenze(
          besitzer,
          album,
          z.isEmpty ? null : z.first['seit']! as int,
        ) ??
        _jetzt;
  }

  /// Hält fest, was gerade in [album] von [besitzer] liegt – [jetzt]:
  /// Kennung → Importzeit in Millisekunden. [marke] wie bei [unveraendert].
  ///
  /// Beim ersten Mal ist eine Aufnahme seit ihrem Import darin (eher
  /// kann sie nicht hineingekommen sein). Danach kam, was neu ist, nach
  /// dem letzten Blick: seit ihrem Import, frühestens kurz nach dem
  /// letzten Blick (siehe [_geprueft]). Der Stand, den `GET` dem Konto
  /// mitgibt, liegt vor jedem Blick dieser Abfrage – so liegt alles, was
  /// später kommt, dahinter. Was nicht mehr darin liegt, geht.
  ///
  /// Geschrieben wird nur beim ersten Mal und wenn sich etwas änderte.
  /// Gibt die Zeit des Blicks zurück; sie steigt von Blick zu Blick, auch
  /// wenn zwei in dieselbe Millisekunde fallen.
  int beobachte(
    String besitzer,
    String album,
    Map<String, int> jetzt, {
    int? marke,
  }) {
    final schluessel = (besitzer, album);
    final bekannt = <String, int>{
      for (final z in _sdb.db.select(
        'SELECT aufnahme, seit FROM albumeingang '
        'WHERE besitzer = ? AND album = ?',
        [besitzer, album],
      ))
        z['aufnahme']! as String: z['seit']! as int,
    };
    final zuletzt = bekannt.remove(_zuletzt);
    final unten = _untergrenze(besitzer, album, zuletzt);
    final blick = unten == null ? _jetzt : max(_jetzt, unten + 1);
    final neu = <String, int>{
      for (final MapEntry(key: id, value: importiert) in jetzt.entries)
        if (!bekannt.containsKey(id) && id != _zuletzt)
          id: unten == null
              ? min(importiert, blick)
              : importiert.clamp(unten + 1, blick),
    };
    final weg = [
      for (final id in bekannt.keys)
        if (!jetzt.containsKey(id)) id,
    ];
    if (zuletzt != null && neu.isEmpty && weg.isEmpty) {
      _geprueft[schluessel] = (marke: marke, zeit: blick);
      return blick;
    }
    _inEinem(() {
      final rein = _sdb.db.prepare(
        'INSERT OR IGNORE INTO albumeingang (besitzer, album, aufnahme, seit) '
        'VALUES (?, ?, ?, ?)',
      );
      try {
        for (final MapEntry(key: id, value: seit) in neu.entries) {
          rein.execute([besitzer, album, id, seit]);
        }
      } finally {
        rein.close();
      }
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
    });
    _geprueft[schluessel] = (marke: marke, zeit: blick);
    return blick;
  }

  /// Die geteilten Alben und die einem Partner gezeigten Bibliotheken
  /// ([bibliothek]), auf die noch nie jemand sah: Besitzer und Album.
  /// Ihr erster Blick nimmt alles darin als alt (siehe [beobachte]) – er
  /// soll fallen, bevor jemand etwas hineinlegt (siehe
  /// `Neuigkeitenapi.beobachteUngesehene`).
  List<(String, String)> ungesehen() => [
    for (final z in _sdb.db.select(
      'SELECT besitzer, album FROM ('
      'SELECT DISTINCT besitzer, album FROM albumteilungen '
      'UNION SELECT DISTINCT besitzer, ? FROM partnerfreigaben) t '
      'WHERE NOT EXISTS (SELECT 1 FROM albumeingang e WHERE '
      'e.besitzer = t.besitzer AND e.album = t.album AND e.aufnahme = ?) '
      'ORDER BY t.besitzer, t.album',
      [bibliothek, _zuletzt],
    ))
      (z['besitzer']! as String, z['album']! as String),
  ];

  /// Vergisst den Eingang der Bibliotheken, die keinem Partner mehr gezeigt
  /// werden ([bibliothek]).
  void vergissBibliothekenOhnePartner() => _sdb.db.execute(
    'DELETE FROM albumeingang WHERE album = ? AND besitzer NOT IN '
    '(SELECT besitzer FROM partnerfreigaben)',
    [bibliothek],
  );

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
