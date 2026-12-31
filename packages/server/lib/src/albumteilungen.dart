import 'dart:convert';
import 'dart:math';

import 'konten/serverdatenbank.dart';

/// Ein Album, das ein Konto mit einem anderen teilt (#105).
class Albumteilung {
  const Albumteilung({
    required this.id,
    required this.besitzer,
    required this.album,
    required this.empfaenger,
    required this.beitragen,
    required this.angelegt,
    this.mitOrt = false,
    this.freiAb,
    this.gruppe,
  });

  final String id;

  /// Das Konto, dem das Album gehört; es liegt in seiner Bibliothek.
  final String besitzer;
  final String album;
  final String empfaenger;

  /// Ob der Empfänger eigene Aufnahmen hineinlegen darf. Sonst sieht er
  /// das Album nur.
  final bool beitragen;
  final DateTime angelegt;

  /// Ob der Empfänger den Ort bekommt (#463): die Originale, wie sie
  /// sind, und den Ort in den Zeilen. Sonst Bilder und Zeilen ohne Ort
  /// (siehe `jpegOhneOrt`); Vorgabe, auch für ältere Teilungen.
  final bool mitOrt;

  /// Eine Zeitkapsel (#612): Erst ab diesem Zeitpunkt sieht der Empfänger
  /// das Album – zum 18. Geburtstag, zur Hochzeit. Bis dahin weiss er nur,
  /// dass es da ist und wann es aufgeht. `null`: sofort.
  final DateTime? freiAb;

  /// Über welche Familiengruppe des Besitzers das Konto das Album hat
  /// (#724) – `null`, wenn er es ihm selbst gegeben hat. Die Rechte kommen
  /// dann aus der Gruppe ([Familiengruppen]).
  final String? gruppe;

  /// Ob die Kapsel zur Zeit [jetzt] noch zu ist.
  bool verschlossen(DateTime jetzt) =>
      freiAb != null && jetzt.isBefore(freiAb!);
}

/// Für [Albumteilungen.teile]: den Öffnungstag lassen, wie er ist.
const freiAbUnveraendert = Object();

/// Ein Kommentar in einem geteilten Album (#297) – zum Album selbst
/// ([aufnahme] leer) oder zu einer Aufnahme darin.
class Albumkommentar {
  const Albumkommentar({
    required this.id,
    required this.aufnahme,
    required this.von,
    required this.name,
    required this.text,
    required this.angelegt,
  });

  final String id;
  final String? aufnahme;

  /// Das Konto, das ihn schrieb – `null`, wenn es das Konto nicht mehr
  /// gibt. [name] bleibt stehen.
  final String? von;
  final String name;
  final String text;
  final DateTime angelegt;
}

/// Ein Konto lässt ein anderes seine Bibliothek sehen (#293) – ganz oder,
/// seit #299, nur ab einem Tag und nur mit bestimmten Personen.
class Partnerfreigabe {
  const Partnerfreigabe({
    required this.besitzer,
    required this.partner,
    required this.ab,
    required this.personen,
    required this.inZeitleiste,
    required this.angelegt,
    this.mitOrt = false,
    this.nachlass = false,
    this.gruppe,
  });

  final String besitzer;
  final String partner;

  /// Nur, was an oder nach diesem Tag aufgenommen ist; `null`: alles.
  final DateTime? ab;

  /// Nur Fotos, auf denen mindestens eine dieser Personen ist; `null`:
  /// alle Fotos.
  final List<String>? personen;

  /// Der Partner will die Fotos in seiner eigenen Zeitleiste sehen.
  final bool inZeitleiste;
  final DateTime angelegt;

  /// Ob der Partner den Ort bekommt (#463), wie bei [Albumteilung.mitOrt].
  /// Gilt der Zugang als Nachlasskontakt, zeigt die Freigabe alles, auch
  /// den Ort.
  final bool mitOrt;

  /// Ob der Zugang als Nachlasskontakt gilt (#300). Dann zeigt die
  /// Freigabe alles – auch den Ort in Privatzonen (#542).
  final bool nachlass;

  /// Über welche Familiengruppe der Partner die Bibliothek sieht (#724),
  /// wie bei [Albumteilung.gruppe].
  final String? gruppe;

  bool get eingeschraenkt => ab != null || personen != null;
}

/// Wer welches Album mit wem teilt, in server.sqlite.
///
/// **Warum hier und nicht in der Bibliothek.** Eine Bibliothek gehört
/// genau einem Konto und weiss nichts von anderen (siehe
/// [Serverdatenbank]). Was zwischen zwei Konten gilt, steht deshalb neben
/// den Konten; die Bibliothek des Besitzers bleibt, wie sie ist, und lässt
/// sich ohne fremde Kennungen sichern und weitergeben.
///
/// **Gelöschte Alben.** Die Bibliothek meldet nicht, wenn ein Album geht.
/// Wer nachsieht, findet die Teilung ohne Album und räumt sie weg (siehe
/// `Teilungsapi`). Gelöschte Konten nimmt die Datenbank selbst mit.
class Albumteilungen {
  Albumteilungen(this._sdb, {DateTime Function()? uhr})
    : _uhr = uhr ?? DateTime.now;

  final Serverdatenbank _sdb;
  final DateTime Function() _uhr;

  /// Mit höchstens so vielen Konten lässt sich ein Album teilen.
  static const hoechstensEmpfaenger = 100;

  static final _zufall = Random.secure();

  static String _kennung() => List<int>.generate(
    16,
    (_) => _zufall.nextInt(256),
  ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  Albumteilung _aus(Map<String, Object?> z) => Albumteilung(
    id: z['id']! as String,
    besitzer: z['besitzer']! as String,
    album: z['album']! as String,
    empfaenger: z['empfaenger']! as String,
    beitragen: z['beitragen'] == 1,
    angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt']! as int),
    mitOrt: z['mit_ort'] == 1,
    freiAb: switch (z['frei_ab']) {
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      _ => null,
    },
    gruppe: z['gruppe'] as String?,
  );

  /// Teilt [album] von [besitzer] mit [empfaenger] – oder ändert, ob er
  /// beitragen darf, wenn es schon geteilt ist. [mitOrt]: ob er den Ort
  /// bekommt; `null` lässt es, wie es ist (neu: ohne Ort). [freiAb]: ab
  /// wann der Empfänger es sieht (#612) – ein [DateTime], `null` für
  /// sofort, oder [freiAbUnveraendert].
  ///
  /// Hatte [empfaenger] das Album über eine Familiengruppe (#724), gilt es
  /// danach für ihn allein: Es bleibt, auch wenn er die Gruppe verlässt.
  /// Der Weg über die Schnittstelle tut das nur auf ausdrücklichen Wunsch
  /// (`Teilungsapi.teile`).
  Albumteilung teile({
    required String besitzer,
    required String album,
    required String empfaenger,
    required bool beitragen,
    bool? mitOrt,
    Object? freiAb = freiAbUnveraendert,
  }) {
    if (besitzer == empfaenger) {
      throw ArgumentError('mit sich selbst teilen');
    }
    final da = vonAlbum(besitzer, album);
    final schon = da.where((t) => t.empfaenger == empfaenger).firstOrNull;
    if (schon == null && da.length >= hoechstensEmpfaenger) {
      throw StateError('zu viele Empfänger');
    }
    final ab = freiAb is DateTime
        ? freiAb.toUtc().millisecondsSinceEpoch
        : null;
    _sdb.db.execute(
      'INSERT INTO albumteilungen (id, besitzer, album, empfaenger, '
      'beitragen, angelegt, mit_ort, frei_ab) VALUES (?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT (besitzer, album, empfaenger) '
      'DO UPDATE SET beitragen = excluded.beitragen, gruppe = NULL'
      '${mitOrt == null ? '' : ', mit_ort = excluded.mit_ort'}'
      '${identical(freiAb, freiAbUnveraendert) ? '' : ', frei_ab = excluded.frei_ab'}',
      [
        _kennung(),
        besitzer,
        album,
        empfaenger,
        beitragen ? 1 : 0,
        _uhr().millisecondsSinceEpoch,
        (mitOrt ?? false) ? 1 : 0,
        ab,
      ],
    );
    return vonAlbum(
      besitzer,
      album,
    ).firstWhere((t) => t.empfaenger == empfaenger);
  }

  /// Mit wem [besitzer] sein [album] teilt, in der Reihenfolge des Teilens.
  List<Albumteilung> vonAlbum(String besitzer, String album) => [
    for (final z in _sdb.db.select(
      'SELECT * FROM albumteilungen WHERE besitzer = ? AND album = ? '
      'ORDER BY angelegt, id',
      [besitzer, album],
    ))
      _aus(z),
  ];

  /// Alle Teilungen von [besitzer] – für die Albenliste, die zeigt, was
  /// geteilt ist.
  List<Albumteilung> vonBesitzer(String besitzer) => [
    for (final z in _sdb.db.select(
      'SELECT * FROM albumteilungen WHERE besitzer = ? ORDER BY angelegt, id',
      [besitzer],
    ))
      _aus(z),
  ];

  /// Was mit [empfaenger] geteilt ist, das zuletzt geteilte zuerst.
  List<Albumteilung> mitKonto(String empfaenger) => [
    for (final z in _sdb.db.select(
      'SELECT * FROM albumteilungen WHERE empfaenger = ? '
      'ORDER BY angelegt DESC, id',
      [empfaenger],
    ))
      _aus(z),
  ];

  /// Die Teilung [id], wenn [konto] sie sehen darf – als Besitzer oder
  /// als Empfänger.
  Albumteilung? eine(String id, String konto) {
    final z = _sdb.db.select(
      'SELECT * FROM albumteilungen WHERE id = ? '
      'AND (empfaenger = ? OR besitzer = ?)',
      [id, konto, konto],
    );
    return z.isEmpty ? null : _aus(z.first);
  }

  /// Hebt die Teilung [id] auf – der Besitzer oder der Empfänger, der
  /// das Album nicht mehr sehen will. `false`, wenn es sie nicht gibt.
  bool entferne(String id, String konto) {
    _sdb.db.execute(
      'DELETE FROM albumteilungen WHERE id = ? '
      'AND (empfaenger = ? OR besitzer = ?)',
      [id, konto, konto],
    );
    return _sdb.db.updatedRows > 0;
  }

  /// Alle Teilungen eines Albums, das es nicht mehr gibt – samt seinen
  /// Kommentaren und „Gefällt mir“ (#297), der Regel, die es füllte
  /// (#298), den Teilungen mit Familiengruppen (#724) und dem, was das
  /// Neue von der Familie über das Album wusste (#721).
  void entferneAlbum(String besitzer, String album) {
    _sdb.db.execute(
      'DELETE FROM gruppenteilungen WHERE album = ? AND gruppe IN '
      '(SELECT id FROM familiengruppen WHERE besitzer = ?)',
      [album, besitzer],
    );
    _sdb.db.execute(
      'DELETE FROM neuigkeiten_gesehen WHERE konto = ? AND ort = ?',
      [besitzer, 'album:$album'],
    );
    for (final tabelle in const [
      'albumteilungen',
      'albumkommentare',
      'albumgefaellt',
      'albumregeln',
      'albumregel_aufgenommen',
      'albumeingang',
    ]) {
      _sdb.db.execute('DELETE FROM $tabelle WHERE besitzer = ? AND album = ?', [
        besitzer,
        album,
      ]);
    }
  }

  // --- Was andere beigetragen haben ----------------------------------------

  /// Vermerkt, dass [von] die Aufnahme [aufnahme] in die Bibliothek von
  /// [besitzer] gelegt hat. [name] ist der Name des Kontos zu dem Zeitpunkt
  /// – er bleibt stehen, auch wenn das Konto später geht.
  void vermerkeBeitrag({
    required String besitzer,
    required String aufnahme,
    required String von,
    required String name,
    required String album,
  }) => _sdb.db.execute(
    'INSERT OR IGNORE INTO kontobeitraege (besitzer, aufnahme, von, name, '
    'angelegt, album, gesehen) VALUES (?, ?, ?, ?, ?, ?, 0)',
    [besitzer, aufnahme, von, name, _uhr().millisecondsSinceEpoch, album],
  );

  /// Was andere in die Alben von [besitzer] gelegt haben und er noch nicht
  /// gesehen hat (#295), je Album: Aufnahmen, wer, und wann zuletzt.
  List<
    ({String album, List<String> aufnahmen, List<String> von, DateTime zuletzt})
  >
  neueBeitraege(String besitzer) {
    final je =
        <String, ({List<String> aufnahmen, Set<String> von, int zuletzt})>{};
    for (final z in _sdb.db.select(
      'SELECT album, aufnahme, name, angelegt FROM kontobeitraege '
      'WHERE besitzer = ? AND gesehen = 0 AND album IS NOT NULL '
      'ORDER BY angelegt',
      [besitzer],
    )) {
      final album = z['album']! as String;
      final e = je.putIfAbsent(
        album,
        () => (aufnahmen: <String>[], von: <String>{}, zuletzt: 0),
      );
      e.aufnahmen.add(z['aufnahme']! as String);
      e.von.add(z['name']! as String);
      je[album] = (
        aufnahmen: e.aufnahmen,
        von: e.von,
        zuletzt: z['angelegt']! as int,
      );
    }
    return [
      for (final MapEntry(:key, :value) in je.entries)
        (
          album: key,
          aufnahmen: value.aufnahmen,
          von: value.von.toList(),
          zuletzt: DateTime.fromMillisecondsSinceEpoch(value.zuletzt),
        ),
    ]..sort((a, b) => b.zuletzt.compareTo(a.zuletzt));
  }

  /// [besitzer] hat [album] angesehen: Was darin neu war, ist es nicht mehr.
  void beitraegeGesehen(String besitzer, String album) => _sdb.db.execute(
    'UPDATE kontobeitraege SET gesehen = 1 '
    'WHERE besitzer = ? AND album = ? AND gesehen = 0',
    [besitzer, album],
  );

  /// [besitzer] hat [aufnahmen] endgültig gelöscht (#296): Was andere dazu
  /// beigetragen haben, braucht keinen Hinweis mehr.
  ///
  /// Kommentare und „Gefällt mir“ zu ihnen gehen ebenso (#297), was
  /// eine Albumregel über sie wusste (#298) und seit wann sie in einem
  /// geteilten Album lagen (#721).
  void vergissBeitraege(String besitzer, List<String> aufnahmen) {
    for (var i = 0; i < aufnahmen.length; i += 500) {
      final teil = aufnahmen.sublist(i, min(i + 500, aufnahmen.length));
      for (final tabelle in const [
        'kontobeitraege',
        'albumkommentare',
        'albumgefaellt',
        'albumregel_aufgenommen',
        'albumeingang',
      ]) {
        _sdb.db.execute(
          'DELETE FROM $tabelle WHERE besitzer = ? AND aufnahme IN '
          '(${List.filled(teil.length, '?').join(', ')})',
          [besitzer, ...teil],
        );
      }
    }
  }

  /// Wer welche der [aufnahmen] von [besitzer] beigetragen hat: Kennung →
  /// Konto (`null`, wenn es das Konto nicht mehr gibt) und Name. Was der
  /// Besitzer selbst hat, fehlt.
  Map<String, ({String? konto, String name})> beitragende(
    String besitzer,
    Iterable<String> aufnahmen,
  ) {
    final ids = aufnahmen.toList();
    final ergebnis = <String, ({String? konto, String name})>{};
    for (var i = 0; i < ids.length; i += 500) {
      final teil = ids.sublist(i, min(i + 500, ids.length));
      final platz = List.filled(teil.length, '?').join(', ');
      for (final z in _sdb.db.select(
        'SELECT aufnahme, von, name FROM kontobeitraege '
        'WHERE besitzer = ? AND aufnahme IN ($platz)',
        [besitzer, ...teil],
      )) {
        ergebnis[z['aufnahme']! as String] = (
          konto: z['von'] as String?,
          name: z['name']! as String,
        );
      }
    }
    return ergebnis;
  }

  // --- Kommentare und „Gefällt mir“ (#297) ----------------------------------

  /// So lang darf ein Kommentar sein (in Zeichen).
  static const kommentarHoechstens = 2000;

  /// So viele Kommentare nimmt ein Album höchstens an.
  static const kommentareJeAlbum = 5000;

  Albumkommentar _kommentarAus(Map<String, Object?> z) => Albumkommentar(
    id: z['id']! as String,
    aufnahme: z['aufnahme'] as String?,
    von: z['von'] as String?,
    name: z['name']! as String,
    text: z['text']! as String,
    angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt']! as int),
  );

  /// [von] (mit seinem [name] zu diesem Zeitpunkt) schreibt [text] zu
  /// [album] von [besitzer] – mit [aufnahme] zu diesem Foto.
  Albumkommentar kommentiere({
    required String besitzer,
    required String album,
    String? aufnahme,
    required String von,
    required String name,
    required String text,
  }) {
    final rein = text.trim();
    if (rein.isEmpty || rein.length > kommentarHoechstens) {
      throw ArgumentError('Kommentar leer oder zu lang');
    }
    final n =
        _sdb.db.select(
              'SELECT count(*) AS n FROM albumkommentare '
              'WHERE besitzer = ? AND album = ?',
              [besitzer, album],
            ).single['n']
            as int;
    if (n >= kommentareJeAlbum) throw StateError('zu viele Kommentare');
    final id = _kennung();
    _sdb.db.execute(
      'INSERT INTO albumkommentare (id, besitzer, album, aufnahme, von, '
      'name, text, angelegt) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [
        id,
        besitzer,
        album,
        aufnahme,
        von,
        name,
        rein,
        _uhr().millisecondsSinceEpoch,
      ],
    );
    return kommentare(besitzer, album).firstWhere((k) => k.id == id);
  }

  /// Die Kommentare in [album], der älteste zuerst.
  List<Albumkommentar> kommentare(String besitzer, String album) => [
    for (final z in _sdb.db.select(
      'SELECT * FROM albumkommentare WHERE besitzer = ? AND album = ? '
      'ORDER BY angelegt, id',
      [besitzer, album],
    ))
      _kommentarAus(z),
  ];

  /// Nimmt den Kommentar [id] aus [album] – [konto] den eigenen, der
  /// Besitzer des Albums jeden. `false`, wenn es ihn nicht gibt oder
  /// [konto] nicht darf.
  bool entferneKommentar(
    String id, {
    required String besitzer,
    required String album,
    required String konto,
  }) {
    _sdb.db.execute(
      'DELETE FROM albumkommentare WHERE id = ? AND besitzer = ? '
      'AND album = ? AND (von = ? OR besitzer = ?)',
      [id, besitzer, album, konto, konto],
    );
    return _sdb.db.updatedRows > 0;
  }

  /// [von] findet [aufnahme] in [album] gut – oder nicht mehr ([an]).
  void gefaellt(
    String besitzer,
    String album,
    String aufnahme,
    String von, {
    required bool an,
  }) => an
      ? _sdb.db.execute(
          'INSERT OR IGNORE INTO albumgefaellt (besitzer, album, aufnahme, '
          'von, angelegt) VALUES (?, ?, ?, ?, ?)',
          [besitzer, album, aufnahme, von, _uhr().millisecondsSinceEpoch],
        )
      : _sdb.db.execute(
          'DELETE FROM albumgefaellt WHERE besitzer = ? AND album = ? '
          'AND aufnahme = ? AND von = ?',
          [besitzer, album, aufnahme, von],
        );

  /// Wem welche Aufnahme in [album] gefällt: Aufnahme → Konten, in der
  /// Reihenfolge, in der sie es sagten.
  Map<String, List<String>> gefaelltIn(String besitzer, String album) {
    final je = <String, List<String>>{};
    for (final z in _sdb.db.select(
      // Bei gleicher Millisekunde entscheidet, wer zuerst eingetragen wurde;
      // sonst war die Reihenfolge zweier gleichzeitiger „Gefällt mir“ Zufall.
      'SELECT aufnahme, von FROM albumgefaellt WHERE besitzer = ? '
      'AND album = ? ORDER BY angelegt, rowid',
      [besitzer, album],
    )) {
      (je[z['aufnahme']! as String] ??= []).add(z['von']! as String);
    }
    return je;
  }

  // --- Partnerfreigabe (#293) -----------------------------------------------

  /// [besitzer] lässt [partner] seine ganze Bibliothek sehen. [mitOrt]:
  /// ob der Partner den Ort bekommt; `null` lässt es, wie es ist (neu: ohne
  /// Ort). Sah er sie über eine Familiengruppe (#724), gilt die Freigabe
  /// danach für ihn allein – wie bei [teile].
  void partnerSetzen(String besitzer, String partner, {bool? mitOrt}) {
    if (besitzer == partner) throw ArgumentError('mit sich selbst teilen');
    _sdb.db.execute(
      'INSERT INTO partnerfreigaben (besitzer, partner, angelegt, mit_ort) '
      'VALUES (?, ?, ?, ?) ON CONFLICT (besitzer, partner) DO UPDATE SET '
      // Von Hand freigegeben: bleibt, auch wenn ein Nachlasszugang geht.
      'nachlass = 0, gruppe = NULL'
      '${mitOrt == null ? '' : ', mit_ort = excluded.mit_ort'}',
      [
        besitzer,
        partner,
        _uhr().millisecondsSinceEpoch,
        (mitOrt ?? false) ? 1 : 0,
      ],
    );
  }

  /// Hebt die Freigabe auf – der Besitzer, oder der Partner, der die
  /// Bibliothek nicht mehr sehen will. Ein Zugang als Nachlasskontakt
  /// (#300) geht mit; verlangt werden kann er danach wieder.
  void partnerEntfernen(String besitzer, String partner) {
    _sdb.db.execute(
      'DELETE FROM partnerfreigaben WHERE besitzer = ? AND partner = ?',
      [besitzer, partner],
    );
    nachlasszugangZurueck(besitzer, partner);
  }

  /// Ein freigegebener oder verlangter Zugang von [partner] als
  /// Nachlasskontakt (#300) endet; verlangt werden kann er wieder.
  void nachlasszugangZurueck(String besitzer, String partner) =>
      _sdb.db.execute(
        'UPDATE nachlass SET freigegeben = NULL, angefordert = NULL '
        'WHERE besitzer = ? AND kontakt = ?',
        [besitzer, partner],
      );

  /// Wen [besitzer] seine Bibliothek sehen lässt.
  List<String> partnerVon(String besitzer) => [
    for (final z in _sdb.db.select(
      'SELECT partner FROM partnerfreigaben WHERE besitzer = ? '
      'ORDER BY angelegt',
      [besitzer],
    ))
      z['partner']! as String,
  ];

  /// Wer [partner] seine Bibliothek sehen lässt.
  List<String> partnerMit(String partner) => [
    for (final z in _sdb.db.select(
      'SELECT besitzer FROM partnerfreigaben WHERE partner = ? '
      'ORDER BY angelegt',
      [partner],
    ))
      z['besitzer']! as String,
  ];

  bool istPartner(String besitzer, String partner) => _sdb.db.select(
    'SELECT 1 FROM partnerfreigaben WHERE besitzer = ? AND partner = ?',
    [besitzer, partner],
  ).isNotEmpty;

  /// Gilt für eine Freigabe der Zugang als Nachlasskontakt (#300), zeigt
  /// sie alles – die Einschränkung bleibt gespeichert und gilt wieder,
  /// wenn der Zugang geht.
  static const _mitNachlass =
      'SELECT p.*, EXISTS (SELECT 1 FROM nachlass n WHERE '
      'n.besitzer = p.besitzer AND n.kontakt = p.partner AND '
      'n.freigegeben IS NOT NULL) AS nachlass_frei FROM partnerfreigaben p';

  Partnerfreigabe _freigabeAus(Map<String, Object?> z) => Partnerfreigabe(
    besitzer: z['besitzer']! as String,
    partner: z['partner']! as String,
    ab: switch (z['ab']) {
      final int ms when z['nachlass_frei'] != 1 =>
        DateTime.fromMillisecondsSinceEpoch(ms),
      _ => null,
    },
    personen: switch (z['personen']) {
      final String j when z['nachlass_frei'] != 1 => [
        for (final p in jsonDecode(j) as List) '$p',
      ],
      _ => null,
    },
    inZeitleiste: z['in_zeitleiste'] == 1,
    angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt']! as int),
    mitOrt: z['mit_ort'] == 1 || z['nachlass_frei'] == 1,
    nachlass: z['nachlass_frei'] == 1,
    gruppe: z['gruppe'] as String?,
  );

  /// Die Freigabe von [besitzer] für [partner], wenn es sie gibt.
  Partnerfreigabe? partnerfreigabe(String besitzer, String partner) {
    final z = _sdb.db.select(
      '$_mitNachlass WHERE p.besitzer = ? AND p.partner = ?',
      [besitzer, partner],
    );
    return z.isEmpty ? null : _freigabeAus(z.first);
  }

  /// Was [besitzer] freigibt, in der Reihenfolge des Freigebens.
  List<Partnerfreigabe> freigabenVon(String besitzer) => [
    for (final z in _sdb.db.select(
      'SELECT * FROM partnerfreigaben WHERE besitzer = ? ORDER BY angelegt',
      [besitzer],
    ))
      _freigabeAus(z),
  ];

  /// Was [partner] sehen darf, in der Reihenfolge des Freigebens.
  List<Partnerfreigabe> freigabenMit(String partner) => [
    for (final z in _sdb.db.select(
      '$_mitNachlass WHERE p.partner = ? ORDER BY p.angelegt',
      [partner],
    ))
      _freigabeAus(z),
  ];

  /// So viele Personen nimmt eine Einschränkung höchstens.
  static const hoechstensPersonen = 20;

  /// [besitzer] lässt [partner] nur noch sehen, was ab [ab] aufgenommen
  /// ist und auf dem mindestens eine der [personen] ist (#299). `null`
  /// hebt die jeweilige Einschränkung auf; eine leere Liste ebenso.
  void partnerEinschraenken(
    String besitzer,
    String partner, {
    DateTime? ab,
    List<String>? personen,
  }) {
    final rein = personen?.toSet().toList();
    if (rein != null && rein.length > hoechstensPersonen) {
      throw ArgumentError('höchstens $hoechstensPersonen Personen');
    }
    _sdb.db.execute(
      'UPDATE partnerfreigaben SET ab = ?, personen = ? '
      'WHERE besitzer = ? AND partner = ?',
      [
        ab?.millisecondsSinceEpoch,
        rein == null || rein.isEmpty ? null : jsonEncode(rein),
        besitzer,
        partner,
      ],
    );
  }

  /// [partner] will die Fotos von [besitzer] in seiner Zeitleiste sehen
  /// – oder nicht mehr. `false`, wenn es die Freigabe nicht gibt.
  bool partnerInZeitleiste(
    String besitzer,
    String partner, {
    required bool an,
  }) {
    _sdb.db.execute(
      'UPDATE partnerfreigaben SET in_zeitleiste = ? '
      'WHERE besitzer = ? AND partner = ?',
      [an ? 1 : 0, besitzer, partner],
    );
    return _sdb.db.updatedRows > 0;
  }
}
