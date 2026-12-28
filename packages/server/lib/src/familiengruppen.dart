import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

import 'albumteilungen.dart';
import 'konten/serverdatenbank.dart';

/// Eine Gruppe von Konten, die ein Besitzer anlegt (#724) – „Familie“,
/// „Großeltern“. Er teilt Alben und seine Bibliothek mit der Gruppe statt
/// mit jedem Konto einzeln.
class Familiengruppe {
  const Familiengruppe({
    required this.id,
    required this.besitzer,
    required this.name,
    required this.mitglieder,
    required this.alben,
    required this.partner,
    required this.partnerMitOrt,
    required this.angelegt,
  });

  final String id;
  final String besitzer;
  final String name;

  /// Die Konten darin, in der Reihenfolge des Aufnehmens.
  final List<String> mitglieder;

  /// Welche Alben der Besitzer mit der Gruppe teilt.
  final List<Gruppenteilung> alben;

  /// Ob die Gruppe die ganze Bibliothek sieht (Partnerfreigabe, #293), und
  /// ob mit Ort (#463).
  final bool partner;
  final bool partnerMitOrt;
  final DateTime angelegt;
}

/// Ein Album, das der Besitzer mit einer Gruppe teilt – mit den Rechten,
/// die jedes Mitglied bekommt.
class Gruppenteilung {
  const Gruppenteilung({
    required this.gruppe,
    required this.album,
    required this.beitragen,
    required this.mitOrt,
    required this.freiAb,
    required this.angelegt,
  });

  final String gruppe;
  final String album;

  /// „Beitragen“ gilt je Gruppe: Jedes Mitglied darf Fotos hineinlegen.
  final bool beitragen;
  final bool mitOrt;

  /// Eine Zeitkapsel (#612) für die ganze Gruppe; `null`: sofort.
  final DateTime? freiAb;
  final DateTime angelegt;
}

/// Die Familiengruppen in server.sqlite (#724).
///
/// **Eine Zeile je Mitglied.** Teilt der Besitzer ein Album mit einer
/// Gruppe, bekommt jedes Mitglied seine eigene Zeile in
/// `albumteilungen` – mit `gruppe` als Verweis. So bleibt jede
/// Zugriffsprüfung ([Albumteilungen.eine], `Teilungsapi._geteilt`),
/// wie sie ist: Wer eine Zeile hat, sieht das Album, sonst nicht. Für die
/// Bibliothek (Partnerfreigabe) gilt dasselbe mit `partnerfreigaben`.
///
/// **Beitreten und austreten.** Kommt ein Konto in die Gruppe, bekommt es
/// sofort die Zeilen ihrer Alben; geht es, gehen sie mit. Hat es dasselbe
/// Album über eine zweite Gruppe, bleibt die Zeile und zeigt auf diese.
/// Gehört ein Konto mehreren Gruppen mit demselben Album an, gilt das
/// Weitere ihrer Rechte: beitragen, wenn eine es erlaubt; mit Ort, wenn
/// eine ihn gibt; die früheste Zeitkapsel.
///
/// **Was das Konto selbst hat, bleibt.** Eine Teilung ohne Gruppe (der
/// Besitzer gab sie dem Konto selbst) fasst keine Gruppe an. Verlässt ein
/// Empfänger ein Album, das er über eine Gruppe hatte, kommt es erst
/// wieder, wenn der Besitzer es der Gruppe neu gibt oder ihn neu aufnimmt.
class Familiengruppen {
  Familiengruppen(this._sdb, {DateTime Function()? uhr})
    : _uhr = uhr ?? DateTime.now;

  final Serverdatenbank _sdb;
  final DateTime Function() _uhr;

  /// So viele Gruppen hat ein Konto höchstens.
  static const hoechstensGruppen = 50;

  /// So viele Konten nimmt eine Gruppe höchstens – wie ein Album
  /// ([Albumteilungen.hoechstensEmpfaenger]).
  static const hoechstensMitglieder = Albumteilungen.hoechstensEmpfaenger;

  /// So lang darf ein Name sein (in Zeichen).
  static const nameHoechstens = 60;

  Database get _db => _sdb.db;

  static final _zufall = Random.secure();

  static String _kennung() => List<int>.generate(
    16,
    (_) => _zufall.nextInt(256),
  ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  /// [name] bereinigt, oder `null`, wenn er leer, zu lang oder kein Text
  /// ist.
  static String? gueltigerName(Object? name) {
    if (name is! String) return null;
    final rein = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (rein.isEmpty || rein.length > nameHoechstens) return null;
    if (RegExp(r'[\x00-\x1f\x7f]').hasMatch(rein)) return null;
    return rein;
  }

  /// Führt [arbeit] in einer Transaktion aus – oder in der, die schon
  /// läuft.
  T _inEinem<T>(T Function() arbeit) {
    if (!_db.autocommit) return arbeit();
    _db.execute('BEGIN IMMEDIATE');
    try {
      final r = arbeit();
      _db.execute('COMMIT');
      return r;
    } on Object {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  // --- Lesen ----------------------------------------------------------------

  List<String> _mitglieder(String gruppe) => [
    for (final z in _db.select(
      'SELECT konto FROM familiengruppen_mitglieder WHERE gruppe = ? '
      'ORDER BY angelegt, konto',
      [gruppe],
    ))
      z['konto']! as String,
  ];

  Gruppenteilung _teilungAus(Map<String, Object?> z) => Gruppenteilung(
    gruppe: z['gruppe']! as String,
    album: z['album']! as String,
    beitragen: z['beitragen'] == 1,
    mitOrt: z['mit_ort'] == 1,
    freiAb: switch (z['frei_ab']) {
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      _ => null,
    },
    angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt']! as int),
  );

  List<Gruppenteilung> _alben(String gruppe) => [
    for (final z in _db.select(
      'SELECT * FROM gruppenteilungen WHERE gruppe = ? ORDER BY angelegt, album',
      [gruppe],
    ))
      _teilungAus(z),
  ];

  Familiengruppe _aus(Map<String, Object?> z) {
    final id = z['id']! as String;
    return Familiengruppe(
      id: id,
      besitzer: z['besitzer']! as String,
      name: z['name']! as String,
      mitglieder: _mitglieder(id),
      alben: _alben(id),
      partner: z['partner'] == 1,
      partnerMitOrt: z['partner_mit_ort'] == 1,
      angelegt: DateTime.fromMillisecondsSinceEpoch(z['angelegt']! as int),
    );
  }

  /// Die Gruppen von [besitzer], nach Namen. Gruppen anderer Konten sieht
  /// niemand – auch kein Mitglied.
  List<Familiengruppe> vonBesitzer(String besitzer) => [
    for (final z in _db.select(
      'SELECT * FROM familiengruppen WHERE besitzer = ? '
      'ORDER BY name COLLATE NOCASE, id',
      [besitzer],
    ))
      _aus(z),
  ];

  /// Die Gruppe [id], wenn sie [besitzer] gehört.
  Familiengruppe? eine(String besitzer, String id) {
    final z = _db.select(
      'SELECT * FROM familiengruppen WHERE id = ? AND besitzer = ?',
      [id, besitzer],
    );
    return z.isEmpty ? null : _aus(z.first);
  }

  /// Die Namen der Gruppen [ids] von [besitzer], für die Listen der
  /// Teilungen.
  Map<String, String> namen(String besitzer, Iterable<String> ids) {
    final liste = ids.toSet().toList();
    if (liste.isEmpty) return const {};
    return {
      for (final z in _db.select(
        'SELECT id, name FROM familiengruppen WHERE besitzer = ? AND id IN '
        '(${List.filled(liste.length, '?').join(', ')})',
        [besitzer, ...liste],
      ))
        z['id']! as String: z['name']! as String,
    };
  }

  /// Mit welchen Gruppen [besitzer] [album] teilt.
  List<Gruppenteilung> mitAlbum(String besitzer, String album) => [
    for (final z in _db.select(
      'SELECT gt.* FROM gruppenteilungen gt JOIN familiengruppen g '
      'ON g.id = gt.gruppe WHERE g.besitzer = ? AND gt.album = ? '
      'ORDER BY gt.angelegt, gt.gruppe',
      [besitzer, album],
    ))
      _teilungAus(z),
  ];

  // --- Verwalten (nur der Besitzer) ----------------------------------------

  /// Legt eine Gruppe [name] von [besitzer] an, wahlweise gleich mit
  /// [mitglieder]. Die Konten prüft der Aufrufer (es gibt sie, und keines
  /// ist [besitzer]). Wirft [ArgumentError] bei einem ungültigen Namen und
  /// [StateError], wenn es den Namen schon gibt oder zu viele Gruppen
  /// wären.
  Familiengruppe lege(
    String besitzer,
    String name, {
    Iterable<String> mitglieder = const [],
  }) {
    final rein = gueltigerName(name);
    if (rein == null) throw ArgumentError('Name leer oder zu lang');
    final neu = mitglieder.toSet().toList();
    if (neu.contains(besitzer)) throw ArgumentError('sich selbst aufnehmen');
    if (neu.length > hoechstensMitglieder) {
      throw StateError('zu viele Mitglieder');
    }
    return _inEinem(() {
      final n =
          _db.select(
                'SELECT count(*) AS n FROM familiengruppen WHERE besitzer = ?',
                [besitzer],
              ).single['n']
              as int;
      if (n >= hoechstensGruppen) throw StateError('zu viele Gruppen');
      _pruefeNameFrei(besitzer, rein);
      final id = _kennung();
      final jetzt = _uhr().millisecondsSinceEpoch;
      _db.execute(
        'INSERT INTO familiengruppen (id, besitzer, name, angelegt) '
        'VALUES (?, ?, ?, ?)',
        [id, besitzer, rein, jetzt],
      );
      for (final k in neu) {
        _db.execute(
          'INSERT INTO familiengruppen_mitglieder (gruppe, konto, angelegt) '
          'VALUES (?, ?, ?)',
          [id, k, jetzt],
        );
      }
      return eine(besitzer, id)!;
    });
  }

  /// Die Meldung, wenn es den Namen schon gibt – ohne den Namen, damit
  /// Browser und Apps sie erkennen und in ihrer Sprache sagen.
  static const nameVergeben = 'Eine Gruppe mit diesem Namen gibt es schon.';

  void _pruefeNameFrei(String besitzer, String name, {String? ausser}) {
    if (_db.select(
      'SELECT 1 FROM familiengruppen WHERE besitzer = ? '
      'AND name = ? COLLATE NOCASE AND id IS NOT ?',
      [besitzer, name, ausser],
    ).isNotEmpty) {
      throw StateError(nameVergeben);
    }
  }

  /// Benennt die Gruppe [id] um. `false`, wenn sie [besitzer] nicht
  /// gehört; Fehler wie bei [lege].
  bool benenne(String besitzer, String id, String name) {
    final rein = gueltigerName(name);
    if (rein == null) throw ArgumentError('Name leer oder zu lang');
    return _inEinem(() {
      if (eine(besitzer, id) == null) return false;
      _pruefeNameFrei(besitzer, rein, ausser: id);
      _db.execute(
        'UPDATE familiengruppen SET name = ? WHERE id = ? AND besitzer = ?',
        [rein, id, besitzer],
      );
      return true;
    });
  }

  /// Löscht die Gruppe [id]: Ihre Mitglieder verlieren, was sie über sie
  /// hatten – ausser sie haben es über eine andere Gruppe oder selbst.
  bool loesche(String besitzer, String id) => _inEinem(() {
    final g = eine(besitzer, id);
    if (g == null) return false;
    _db.execute('DELETE FROM gruppenteilungen WHERE gruppe = ?', [id]);
    _db.execute('UPDATE familiengruppen SET partner = 0 WHERE id = ?', [id]);
    _db.execute('DELETE FROM familiengruppen_mitglieder WHERE gruppe = ?', [
      id,
    ]);
    for (final k in g.mitglieder) {
      for (final t in g.alben) {
        gleicheAlbumAb(besitzer, t.album, k, einfuegen: false);
      }
      if (g.partner) gleichePartnerAb(besitzer, k, einfuegen: false);
    }
    // Was jetzt noch auf die Gruppe zeigt, nimmt die Datenbank mit.
    _db.execute('DELETE FROM familiengruppen WHERE id = ?', [id]);
    return true;
  });

  /// Nimmt [konto] in die Gruppe [id] auf: Es bekommt gleich alles, was
  /// die Gruppe hat. `false`, wenn die Gruppe [besitzer] nicht gehört.
  bool nimmAuf(String besitzer, String id, String konto) {
    if (konto == besitzer) throw ArgumentError('sich selbst aufnehmen');
    return _inEinem(() {
      final g = eine(besitzer, id);
      if (g == null) return false;
      if (g.mitglieder.contains(konto)) return true;
      if (g.mitglieder.length >= hoechstensMitglieder) {
        throw StateError('zu viele Mitglieder');
      }
      _db.execute(
        'INSERT INTO familiengruppen_mitglieder (gruppe, konto, angelegt) '
        'VALUES (?, ?, ?)',
        [id, konto, _uhr().millisecondsSinceEpoch],
      );
      for (final t in g.alben) {
        gleicheAlbumAb(besitzer, t.album, konto, einfuegen: true);
      }
      if (g.partner) gleichePartnerAb(besitzer, konto, einfuegen: true);
      return true;
    });
  }

  /// Nimmt [konto] aus der Gruppe [id]: Was es über sie sah, sieht es
  /// nicht mehr. `false`, wenn die Gruppe [besitzer] nicht gehört oder
  /// das Konto nicht darin ist.
  bool entferneMitglied(String besitzer, String id, String konto) =>
      _inEinem(() {
        final g = eine(besitzer, id);
        if (g == null || !g.mitglieder.contains(konto)) return false;
        _db.execute(
          'DELETE FROM familiengruppen_mitglieder WHERE gruppe = ? '
          'AND konto = ?',
          [id, konto],
        );
        for (final t in g.alben) {
          gleicheAlbumAb(besitzer, t.album, konto, einfuegen: false);
        }
        if (g.partner) gleichePartnerAb(besitzer, konto, einfuegen: false);
        return true;
      });

  /// Teilt [album] mit der Gruppe [id] – oder ändert die Rechte, wenn es
  /// schon geteilt ist. [freiAb] wie bei [Albumteilungen.teile]. Das Album
  /// prüft der Aufrufer. `false`, wenn die Gruppe [besitzer] nicht gehört.
  bool teileAlbum(
    String besitzer,
    String id,
    String album, {
    required bool beitragen,
    required bool mitOrt,
    Object? freiAb = freiAbUnveraendert,
  }) => _inEinem(() {
    final g = eine(besitzer, id);
    if (g == null) return false;
    final neu = !g.alben.any((t) => t.album == album);
    final ab = freiAb is DateTime
        ? freiAb.toUtc().millisecondsSinceEpoch
        : null;
    _db.execute(
      'INSERT INTO gruppenteilungen (gruppe, album, beitragen, mit_ort, '
      'frei_ab, angelegt) VALUES (?, ?, ?, ?, ?, ?) '
      'ON CONFLICT (gruppe, album) DO UPDATE SET '
      'beitragen = excluded.beitragen, mit_ort = excluded.mit_ort'
      '${identical(freiAb, freiAbUnveraendert) ? '' : ', frei_ab = excluded.frei_ab'}',
      [
        id,
        album,
        beitragen ? 1 : 0,
        mitOrt ? 1 : 0,
        ab,
        _uhr().millisecondsSinceEpoch,
      ],
    );
    // Neu geteilt bekommt es jedes Mitglied; geändert gilt es für die, die
    // es noch haben – wer das Album verlassen hat, bleibt draussen.
    for (final k in g.mitglieder) {
      gleicheAlbumAb(besitzer, album, k, einfuegen: neu);
    }
    return true;
  });

  /// Hört auf, [album] mit der Gruppe [id] zu teilen. `false`, wenn die
  /// Gruppe [besitzer] nicht gehört oder das Album nicht mit ihr geteilt
  /// ist.
  bool albumNichtMehr(String besitzer, String id, String album) => _inEinem(() {
    final g = eine(besitzer, id);
    if (g == null) return false;
    _db.execute('DELETE FROM gruppenteilungen WHERE gruppe = ? AND album = ?', [
      id,
      album,
    ]);
    if (_db.updatedRows == 0) return false;
    for (final k in g.mitglieder) {
      gleicheAlbumAb(besitzer, album, k, einfuegen: false);
    }
    return true;
  });

  /// Lässt die Gruppe [id] die ganze Bibliothek sehen ([an]) oder nicht
  /// mehr; [mitOrt] wie bei [Albumteilungen.partnerSetzen]. `false`, wenn
  /// die Gruppe [besitzer] nicht gehört.
  bool partner(String besitzer, String id, {required bool an, bool? mitOrt}) =>
      _inEinem(() {
        final g = eine(besitzer, id);
        if (g == null) return false;
        _db.execute(
          'UPDATE familiengruppen SET partner = ?, partner_mit_ort = ? '
          'WHERE id = ?',
          [an ? 1 : 0, (mitOrt ?? (an && g.partnerMitOrt)) ? 1 : 0, id],
        );
        final neu = an && !g.partner;
        for (final k in g.mitglieder) {
          gleichePartnerAb(besitzer, k, einfuegen: neu);
        }
        return true;
      });

  // --- Die Zeilen je Mitglied ----------------------------------------------

  /// Ob [konto] [album] von [besitzer] über eine Gruppe haben soll.
  bool deckt(String besitzer, String album, String konto) => _db.select(
    'SELECT 1 FROM gruppenteilungen gt '
    'JOIN familiengruppen g ON g.id = gt.gruppe '
    'JOIN familiengruppen_mitglieder m ON m.gruppe = gt.gruppe '
    'WHERE g.besitzer = ? AND gt.album = ? AND m.konto = ? LIMIT 1',
    [besitzer, album, konto],
  ).isNotEmpty;

  /// Bringt die Zeile von [konto] für [album] von [besitzer] in Einklang
  /// mit den Gruppen: die weitesten Rechte aller Gruppen, die es abdecken;
  /// keine Zeile mehr, wenn keine es tut. Eine Teilung ohne Gruppe bleibt,
  /// wie sie ist. Mit [einfuegen] legt es eine fehlende Zeile an – sonst
  /// ändert es nur eine, die es gibt.
  ///
  /// Mit [eigeneAufheben] zählt eine Teilung ohne Gruppe nicht mehr – der
  /// Besitzer hebt sie auf. Deckt eine Gruppe das Album ab, bleibt die
  /// Zeile mit Kennung und Tag und gilt fortan über sie: Für das Konto ist
  /// es dann nicht neu geteilt, und was dazu gemerkt ist, bleibt.
  void gleicheAlbumAb(
    String besitzer,
    String album,
    String konto, {
    required bool einfuegen,
    bool eigeneAufheben = false,
  }) {
    final quellen = _db.select(
      'SELECT gt.gruppe, gt.beitragen, gt.mit_ort, gt.frei_ab '
      'FROM gruppenteilungen gt '
      'JOIN familiengruppen g ON g.id = gt.gruppe '
      'JOIN familiengruppen_mitglieder m ON m.gruppe = gt.gruppe '
      'WHERE g.besitzer = ? AND gt.album = ? AND m.konto = ? '
      'ORDER BY gt.angelegt, gt.gruppe',
      [besitzer, album, konto],
    );
    final da = _db.select(
      'SELECT id, gruppe FROM albumteilungen WHERE besitzer = ? '
      'AND album = ? AND empfaenger = ?',
      [besitzer, album, konto],
    );
    if (da.isNotEmpty && da.first['gruppe'] == null && !eigeneAufheben) {
      return;
    }
    if (quellen.isEmpty) {
      if (da.isNotEmpty) {
        _db.execute('DELETE FROM albumteilungen WHERE id = ?', [
          da.first['id'],
        ]);
      }
      return;
    }
    final beitragen = quellen.any((q) => q['beitragen'] == 1);
    final mitOrt = quellen.any((q) => q['mit_ort'] == 1);
    final kapseln = [for (final q in quellen) q['frei_ab'] as int?];
    final freiAb = kapseln.contains(null)
        ? null
        : kapseln.whereType<int>().reduce(min);
    final gruppe = quellen.first['gruppe']! as String;
    if (da.isNotEmpty) {
      _db.execute(
        'UPDATE albumteilungen SET beitragen = ?, mit_ort = ?, frei_ab = ?, '
        'gruppe = ? WHERE id = ?',
        [beitragen ? 1 : 0, mitOrt ? 1 : 0, freiAb, gruppe, da.first['id']],
      );
    } else if (einfuegen) {
      _db.execute(
        'INSERT INTO albumteilungen (id, besitzer, album, empfaenger, '
        'beitragen, angelegt, mit_ort, frei_ab, gruppe) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          _kennung(),
          besitzer,
          album,
          konto,
          beitragen ? 1 : 0,
          _uhr().millisecondsSinceEpoch,
          mitOrt ? 1 : 0,
          freiAb,
          gruppe,
        ],
      );
    }
  }

  /// Ob [konto] die Bibliothek von [besitzer] über eine Gruppe sehen soll.
  bool decktPartner(String besitzer, String konto) => _db.select(
    'SELECT 1 FROM familiengruppen g JOIN familiengruppen_mitglieder m '
    'ON m.gruppe = g.id WHERE g.besitzer = ? AND m.konto = ? '
    'AND g.partner = 1 LIMIT 1',
    [besitzer, konto],
  ).isNotEmpty;

  /// Wie [gleicheAlbumAb], für die Partnerfreigabe. Ein freigegebener
  /// Nachlasszugang (#300) braucht die Zeile: Sie bleibt dann als seine.
  ///
  /// Eine Zeile, die nur der Nachlasszugang anlegte, ist keine eigene
  /// Freigabe: Sieht das Konto die Bibliothek auch über eine Gruppe, gilt
  /// sie fortan über diese – sonst nähme das Zurücknehmen des Kontakts
  /// (`Nachlasskontakte.entferne`) sie mit, obwohl die Gruppe sie gibt.
  void gleichePartnerAb(
    String besitzer,
    String konto, {
    required bool einfuegen,
    bool eigeneAufheben = false,
  }) {
    final quellen = _db.select(
      'SELECT g.id, g.partner_mit_ort FROM familiengruppen g '
      'JOIN familiengruppen_mitglieder m ON m.gruppe = g.id '
      'WHERE g.besitzer = ? AND m.konto = ? AND g.partner = 1 '
      'ORDER BY g.angelegt, g.id',
      [besitzer, konto],
    );
    final da = _db.select(
      'SELECT gruppe, nachlass FROM partnerfreigaben WHERE besitzer = ? '
      'AND partner = ?',
      [besitzer, konto],
    );
    final eigene =
        da.isNotEmpty &&
        da.first['gruppe'] == null &&
        da.first['nachlass'] != 1;
    if (eigene && !eigeneAufheben) return;
    if (quellen.isEmpty) {
      if (da.isEmpty) return;
      final nachlass = _db.select(
        'SELECT 1 FROM nachlass WHERE besitzer = ? AND kontakt = ? '
        'AND freigegeben IS NOT NULL',
        [besitzer, konto],
      ).isNotEmpty;
      _db.execute(
        nachlass
            ? 'UPDATE partnerfreigaben SET gruppe = NULL, nachlass = 1 '
                  'WHERE besitzer = ? AND partner = ?'
            : 'DELETE FROM partnerfreigaben WHERE besitzer = ? AND partner = ?',
        [besitzer, konto],
      );
      return;
    }
    final mitOrt = quellen.any((q) => q['partner_mit_ort'] == 1);
    final gruppe = quellen.first['id']! as String;
    if (da.isNotEmpty) {
      // Was eine eigene Freigabe einschränkte, gilt für die Gruppe nicht;
      // ob der Partner die Fotos in seiner Zeitleiste will und seit wann
      // er sie sieht, bleibt.
      _db.execute(
        'UPDATE partnerfreigaben SET mit_ort = ?, gruppe = ?, nachlass = 0'
        '${da.first['gruppe'] == null ? ', ab = NULL, personen = NULL' : ''} '
        'WHERE besitzer = ? AND partner = ?',
        [mitOrt ? 1 : 0, gruppe, besitzer, konto],
      );
    } else if (einfuegen) {
      _db.execute(
        'INSERT INTO partnerfreigaben (besitzer, partner, angelegt, mit_ort, '
        'gruppe) VALUES (?, ?, ?, ?, ?)',
        [
          besitzer,
          konto,
          _uhr().millisecondsSinceEpoch,
          mitOrt ? 1 : 0,
          gruppe,
        ],
      );
    }
  }
}
