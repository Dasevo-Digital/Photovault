import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kern/db/umstufungskopie.dart';
import 'package:kern/protokoll.dart';

import 'bibliotheken.dart';
import 'konten/kontodienst.dart';
import 'ordnermass.dart';

/// Der Code in der Antwort 507, wenn ein Konto seine Grenze erreicht hat
/// (#698) – zum Unterschied von einem vollen Server. Ältere Apps halten
/// bei jedem 507 an; neuere nennen damit den Grund.
const kontingentVollCode = 'pv_kontingent_voll';

/// Was die Bibliothek eines Kontos auf dem Server belegt (#698), getrennt
/// nach Art. Die Summe ([gesamt]) ist die Grösse des Kontoordners
/// `bibliotheken/<Konto>` zur Zeit der Messung – ohne die Kopien der
/// Bibliothek vor einem Umstufen des Schemas (#789): Die legt der Server
/// selbst an, nicht das Konto, und sie verschwinden von allein.
class Belegung {
  const Belegung({
    this.originale = 0,
    this.fassungen = 0,
    this.papierkorb = 0,
    this.sonstiges = 0,
    this.dateien = 0,
    required this.gemessen,
  });

  /// Die Originale, ohne die im Papierkorb.
  final int originale;

  /// Was aus den Originalen errechnet ist und sich wieder errechnen liesse:
  /// Miniaturen, Vorschauen, entwickelte, gekürzte und gewandelte
  /// Fassungen.
  final int fassungen;

  /// Originale von Aufnahmen im Papierkorb – sie zählen mit, bis er
  /// geleert ist.
  final int papierkorb;

  /// Der Rest: die Datenbank, Fotos in der Fotokammer, Beiträge von
  /// Gästen, die noch warten.
  final int sonstiges;

  final int dateien;
  final DateTime gemessen;

  int get gesamt => originale + fassungen + papierkorb + sonstiges;

  /// Unter `library/` – die Fassungen, die der Katalog kennt
  /// (`StoragePaths`).
  static const _fassungenInBibliothek = {
    'thumbnails',
    'previews',
    'developed',
    'restored',
    'trimmed',
    'geteilt',
    'masks',
    'faces',
    'tiere',
  };

  /// Neben `library/` – was nur der Server errechnet.
  /// Die Datenbank im Kontoordner; neben ihr liegen die Kopien vor dem
  /// Umstufen ([Umstufungskopie]).
  static final _datenbank = File('library.sqlite');

  ///
  /// Dazu die JPEGs zum Herunterladen (`jpeg/`, #594) – sie zählten bis
  /// 3.91 als „Sonstiges“ – und die Entwicklungen aus dem Original
  /// (`entwicklung/`, #793).
  static const _fassungenDesServers = {
    'vollbild',
    'abspielbar',
    'ohneort',
    'geteilt',
    'jpeg',
    'entwicklung',
  };

  /// Misst den Kontoordner [ordner]. [imPapierkorb] sind die Pfade der
  /// Originale im Papierkorb, relativ zur Bibliothek (`relative_path`,
  /// etwa `originals/2026/…`): Der Papierkorb verschiebt keine Dateien, er
  /// merkt sie nur vor.
  static Future<Belegung> messe(
    Directory ordner, {
    Set<String> imPapierkorb = const {},
    DateTime? jetzt,
  }) async {
    var originale = 0, fassungen = 0, papierkorb = 0, sonstiges = 0;
    final mass = await vermesse(
      ordner,
      jeDatei: (relativ, bytes) {
        final teile = relativ.split('/');
        if (teile.length == 1 &&
            Umstufungskopie.istKopie(_datenbank, relativ)) {
          return;
        }
        if (teile.length > 2 && teile.first == 'library') {
          final innen = relativ.substring('library/'.length);
          if (teile[1] == 'trash' || imPapierkorb.contains(innen)) {
            papierkorb += bytes;
          } else if (teile[1] == 'originals') {
            originale += bytes;
          } else if (_fassungenInBibliothek.contains(teile[1])) {
            fassungen += bytes;
          } else {
            sonstiges += bytes;
          }
        } else if (teile.length > 1 &&
            _fassungenDesServers.contains(teile.first)) {
          fassungen += bytes;
        } else {
          sonstiges += bytes;
        }
      },
    );
    return Belegung(
      originale: originale,
      fassungen: fassungen,
      papierkorb: papierkorb,
      sonstiges: sonstiges,
      dateien: mass.dateien,
      gemessen: jetzt ?? DateTime.now(),
    );
  }
}

/// Die [Belegung] eines Kontos, dazu was seit der Messung angekommen ist,
/// und seine Grenze.
class Kontostand {
  const Kontostand(this.belegung, {this.seither = 0, this.grenze});

  final Belegung belegung;

  /// Bytes, die seit der Messung angenommen wurden – geschätzt aus der
  /// angekündigten Länge der Uploads.
  final int seither;

  /// Bytes; `null` ohne Grenze.
  final int? grenze;

  int get belegt => belegung.gesamt + seither;

  /// Anteil an der Grenze, `null` ohne.
  double? get anteil => switch (grenze) {
    final g? => g <= 0 ? 1 : belegt / g,
    null => null,
  };

  /// Ab [Belegungen.warnAb] der Grenze.
  bool get knapp => (anteil ?? 0) >= Belegungen.warnAb && !voll;
  bool get voll => grenze != null && belegt >= grenze!;

  /// Wie bei `api/v1/speicher`: `ausreichend`, `knapp` oder `voll`.
  String get stufe => voll
      ? 'voll'
      : knapp
      ? 'knapp'
      : 'ausreichend';

  Map<String, Object?> alsJson() => {
    'originale': belegung.originale,
    'fassungen': belegung.fassungen,
    'papierkorb': belegung.papierkorb,
    'sonstiges': belegung.sonstiges,
    'gesamt': belegung.gesamt,
    'dateien': belegung.dateien,
    'gemessen': belegung.gemessen.toUtc().toIso8601String(),
    'belegt': belegt,
    'grenze': ?grenze,
    if (anteil case final a?) 'anteil': (a * 1000).round() / 1000,
    'stufe': stufe,
  };
}

/// Misst, was jedes Konto belegt, und hält es eine [frist] lang vor
/// (#698). Bis 3.89 wusste niemand, wer wie viel Platz braucht – der
/// Verwalter sah nur den freien Platz des ganzen Servers.
///
/// **Die Grenze.** Hat ein Konto eine ([Konto.kontingent]), nimmt der
/// Server darüber keine Uploads mehr an ([passt]); was gerade gleichzeitig
/// ankommt, kann sie um diese Dateien überschreiten. Was seit der Messung
/// angenommen wurde, zählt [wachse] mit, bis die nächste Messung es
/// sieht. Uploads, die angekündigt, aber noch nicht importiert sind,
/// liegen im Eingang neben der Bibliothek; die Messung zählt sie mit ihrer
/// angekündigten Länge dazu ([_offen]), sonst fielen sie bei jeder neuen
/// Messung aus der Grenze heraus. Vor einem Nein wird neu gemessen, wenn
/// die Messung älter als
/// [vorDemNein] ist – so gibt ein geleerter Papierkorb den Platz gleich
/// frei.
class Belegungen {
  Belegungen(
    this.bibliotheken, {
    required this.grenzeVon,
    this.frist = const Duration(hours: 1),
    DateTime Function()? uhr,
  }) : _uhr = uhr ?? DateTime.now;

  final Bibliotheken bibliotheken;

  /// Die Grenze eines Kontos in Bytes; `null`, wenn es keine hat.
  final int? Function(String kontoId) grenzeVon;

  final Duration frist;
  final DateTime Function() _uhr;

  /// Ab diesem Anteil an der Grenze wird gewarnt.
  static const warnAb = 0.9;

  /// So alt darf eine Messung sein, bevor ihretwegen ein Upload abgelehnt
  /// wird.
  static const vorDemNein = Duration(minutes: 1);

  final _gemessen = <String, Belegung>{};
  final _seither = <String, int>{};
  final _reserviert = <String, int>{};
  final _laeuft = <String, Future<Belegung>>{};

  /// Der Stand von [kontoId]; gemessen wird, wenn die letzte Messung älter
  /// als [frist] (sonst [Belegungen.frist]) ist. Läuft gerade eine,
  /// dieselbe.
  Future<Kontostand> stand(String kontoId, {Duration? frist}) async {
    final g = _gemessen[kontoId];
    final belegung =
        g != null && _uhr().difference(g.gemessen) < (frist ?? this.frist)
        ? g
        // Mit Blockkörper: Ein Pfeil gäbe die Messung selbst zurück, und
        // whenComplete wartete auf sich.
        : await (_laeuft[kontoId] ??= _messe(kontoId).whenComplete(() {
            _laeuft.remove(kontoId);
          }));
    return Kontostand(
      belegung,
      seither: _seither[kontoId] ?? 0,
      grenze: grenzeVon(kontoId),
    );
  }

  Future<Belegung> _messe(String kontoId) async {
    final vorher = _seither[kontoId] ?? 0;
    final offen = await _offen(kontoId);
    final ordner = bibliotheken.kontoordner(kontoId);
    var imPapierkorb = const <String>{};
    if (await ordner.exists()) {
      try {
        final db = (await bibliotheken.fuer(kontoId)).bibliothek.db;
        imPapierkorb = {
          for (final z
              in await db
                  .customSelect(
                    'SELECT relative_path FROM assets WHERE is_trashed = 1',
                  )
                  .get())
            '${z.data['relative_path']}'.replaceAll(r'\', '/'),
        };
      } catch (e) {
        // Dann zählt der Papierkorb bei den Originalen; die Summe stimmt.
        protokoll('Papierkorb von $kontoId für die Belegung nicht gelesen: $e');
      }
    }
    var b = await Belegung.messe(
      ordner,
      imPapierkorb: imPapierkorb,
      jetzt: _uhr(),
    );
    // Ein laufender Umzug liegt neben dem Kontoordner und gehört zum Konto
    // (#719): Sonst fiele, was er schon hochgeladen hat, bei jeder neuen
    // Messung aus der Grenze heraus.
    final umzug = bibliotheken.umzugsordner(kontoId);
    if (await umzug.exists()) {
      final u = await vermesse(umzug);
      b = Belegung(
        originale: b.originale,
        fassungen: b.fassungen,
        papierkorb: b.papierkorb,
        sonstiges: b.sonstiges + u.bytes,
        dateien: b.dateien + u.dateien,
        gemessen: b.gemessen,
      );
    }
    _gemessen[kontoId] = b;
    // Was während der Messung ankam, sieht sie vielleicht nicht; was noch
    // hochlädt, sieht sie gar nicht.
    final rest = (_seither[kontoId] ?? 0) - vorher + offen;
    if (rest > 0) {
      _seither[kontoId] = rest;
    } else {
      _seither.remove(kontoId);
    }
    return b;
  }

  /// Die angekündigte Länge aller Uploads von [kontoId], die noch kein
  /// Ergebnis haben – im Eingang des Kontos und eines Umzugs (#698, #719).
  /// Was abgeschlossen ist, steht schon in der Bibliothek bzw. im
  /// Zwischenordner des Umzugs und wird dort gemessen.
  Future<int> _offen(String kontoId) async {
    var summe = 0;
    for (final ordner in [
      bibliotheken.kontoeingang(kontoId),
      bibliotheken.umzugseingang(kontoId),
    ]) {
      try {
        if (!await ordner.exists()) continue;
        await for (final e in ordner.list(followLinks: false)) {
          if (e is! File || !e.path.endsWith('.json')) continue;
          try {
            final a = jsonDecode(await e.readAsString());
            if (a is Map && a['ergebnis'] == null && a['laenge'] is int) {
              summe += a['laenge'] as int;
            }
          } on Object {
            // Gerade geschrieben, aufgeräumt oder kaputt: zählt nicht.
          }
        }
      } on FileSystemException catch (e) {
        protokoll('Eingang von $kontoId für die Belegung nicht gelesen: $e');
      }
    }
    return summe;
  }

  /// Reserviert [bytes] für einen Upload von [kontoId], wenn sie mit allem,
  /// was belegt und von laufenden Uploads reserviert ist, unter die Grenze
  /// passen; `null`, wenn nicht. Ohne Grenze passt es immer.
  ///
  /// Bis #754 wurde nur geprüft und erst nach dem Upload gezählt: Zwei
  /// gleichzeitige Uploads sahen einander nicht und kamen zusammen über die
  /// Grenze. Zwischen der letzten Prüfung und dem Reservieren wartet hier
  /// nichts. Die [Reservierung] endet mit [Reservierung.angenommen] oder
  /// [Reservierung.freigeben] – Letzteres in einem `finally`.
  Future<Reservierung?> reserviere(String kontoId, int bytes) async {
    final b = bytes > 0 ? bytes : 0;
    final grenze = grenzeVon(kontoId);
    if (grenze != null) {
      bool passt(Kontostand s) =>
          s.belegt + (_reserviert[kontoId] ?? 0) + b <= grenze;
      var s = await stand(kontoId);
      if (!passt(s) && _uhr().difference(s.belegung.gemessen) >= vorDemNein) {
        s = await stand(kontoId, frist: Duration.zero);
      }
      if (!passt(s)) return null;
    }
    _reserviert[kontoId] = (_reserviert[kontoId] ?? 0) + b;
    return Reservierung._(this, kontoId, b);
  }

  /// Was laufende Uploads von [kontoId] gerade reserviert haben.
  int reserviert(String kontoId) => _reserviert[kontoId] ?? 0;

  void _gibFrei(String kontoId, int bytes) {
    final rest = (_reserviert[kontoId] ?? 0) - bytes;
    if (rest > 0) {
      _reserviert[kontoId] = rest;
    } else {
      _reserviert.remove(kontoId);
    }
  }

  /// [bytes] sind für [kontoId] angenommen worden.
  void wachse(String kontoId, int bytes) {
    if (bytes <= 0) return;
    _seither[kontoId] = (_seither[kontoId] ?? 0) + bytes;
  }

  /// Die Messung von [kontoId] gilt nicht mehr – etwa nach dem Leeren des
  /// Papierkorbs.
  void vergiss(String kontoId) {
    _gemessen.remove(kontoId);
    _seither.remove(kontoId);
  }
}

/// Platz, den ein laufender Upload unter der Grenze seines Kontos schon
/// belegt (#754); siehe [Belegungen.reserviere].
class Reservierung {
  Reservierung._(this._belegungen, this.kontoId, this.bytes);

  final Belegungen _belegungen;
  final String kontoId;
  final int bytes;
  var _offen = true;

  /// Der Upload ist angenommen und zählt jetzt als belegt – mit
  /// [tatsaechlich] Bytes, wenn das mehr oder weniger als die reservierten
  /// sind. Danach ohne Wirkung.
  void angenommen([int? tatsaechlich]) {
    if (!_offen) return;
    freigeben();
    _belegungen.wachse(kontoId, tatsaechlich ?? bytes);
  }

  /// Der Upload kam nicht an; sein Platz ist wieder frei. Danach ohne
  /// Wirkung, auch nach [angenommen].
  void freigeben() {
    if (!_offen) return;
    _offen = false;
    _belegungen._gibFrei(kontoId, bytes);
  }
}

/// Die [Belegungen] von [bibliotheken] – beim ersten Mal angelegt, mit den
/// Grenzen aus [konten].
Belegungen belegungenVon(Bibliotheken bibliotheken, Kontodienst konten) =>
    bibliotheken.belegungen ??= Belegungen(
      bibliotheken,
      grenzeVon: (id) => konten.konto(id)?.kontingent,
    );

/// Die Antwort, wenn ein Konto seine Grenze erreicht hat – 507 wie bei
/// vollem Speicher, aber mit [kontingentVollCode].
Map<String, Object?> kontingentVoll({bool fremd = false}) => {
  'fehler': fremd
      ? 'Das Konto, dem das Album gehört, hat seine Speichergrenze erreicht.'
      : 'Dieses Konto hat seine Speichergrenze erreicht. Platz schafft das '
            'Leeren des Papierkorbs, oder der Verwalter hebt die Grenze an.',
  'code': kontingentVollCode,
};
