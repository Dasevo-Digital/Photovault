import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import 'model_catalog.dart';
import 'objektivprofil.dart';

/// Die Objektivdatenbank von Lensfun (#792): Kameras, Objektive und ihre
/// Kalibrierungen aus den XML-Dateien von `lensfun/lensfun` (`data/db`),
/// als ladbares Paket im Modellkatalog ([ModelCatalog.objektivprofile]).
/// Die Daten stehen unter CC BY-SA 3.0.
///
/// Reines Dart ohne Flutter: Der Rechner sucht hier sein Profil, und ein
/// Renderweg ohne Grafikkarte (der Server, #793) findet es auf demselben
/// Weg – [suche] für die Zuordnung, [Objektivprofil] für die Formeln.
///
/// **Was wie bei Lensfun ist.** Kamera über Hersteller und Modell, mit den
/// Schreibweisen, die Kameras in EXIF schreiben („NIKON CORPORATION“,
/// „OM Digital Solutions“). Das Objektiv über den Namen aus EXIF, Wort für
/// Wort in derselben Reihenfolge wie im Namen der Datenbank, an einer
/// passenden Fassung (auch über Adapter, `<compat>`), mit einer
/// Kalibrierung, deren Sensor nicht grösser ist als der der Kamera.
/// Zwischen den Brennweiten wird interpoliert wie in Lensfun (Hermite-
/// Spline über die nächsten Stützwerte), die Randabdunklung zusätzlich über
/// Blende und Entfernung (inverse Distanzgewichtung).
class LensfunDatenbank {
  LensfunDatenbank._(this.kameras, this.objektive, this._kompatibel)
    : _fassungen = _kompatibel.keys.toSet() {
    for (final k in kameras) {
      for (final s in k._schluessel) {
        _kameraIndex.putIfAbsent(s, () => k);
      }
    }
  }

  final List<LensfunKamera> kameras;
  final List<LensfunObjektiv> objektive;

  /// Fassung → Fassungen, deren Objektive sich (über Adapter) ansetzen
  /// lassen.
  final Map<String, List<String>> _kompatibel;

  /// Die Fassungen, die die Datenbank als Wechselfassung beschreibt. Eine
  /// Kamera mit einer anderen trägt ein festes Objektiv (Kompaktkamera).
  final Set<String> _fassungen;

  final _kameraIndex = <String, LensfunKamera>{};

  /// Liest die Inhalte der XML-Dateien. Einträge ohne Pflichtangaben werden
  /// übersprungen, eine unlesbare Datei als Ganzes.
  factory LensfunDatenbank.ausXml(Iterable<String> texte) {
    final kameras = <LensfunKamera>[];
    final objektive = <LensfunObjektiv>[];
    final kompatibel = <String, List<String>>{};
    for (final text in texte) {
      final XmlDocument dok;
      try {
        dok = XmlDocument.parse(text);
      } on XmlException {
        continue;
      }
      final wurzel = dok.rootElement;
      if (wurzel.localName != 'lensdatabase') continue;
      for (final e in wurzel.childElements) {
        switch (e.localName) {
          case 'mount':
            final name = _text(e, 'name');
            if (name == null) break;
            (kompatibel[name] ??= []).addAll([
              for (final c in e.findElements('compat'))
                if (c.innerText.trim().isNotEmpty) c.innerText.trim(),
            ]);
          case 'camera':
            final k = LensfunKamera._aus(e);
            if (k != null) kameras.add(k);
          case 'lens':
            final o = LensfunObjektiv._aus(e);
            if (o != null) objektive.add(o);
        }
      }
    }
    return LensfunDatenbank._(kameras, objektive, kompatibel);
  }

  /// Die Dateien des Katalogeintrags aus [ordner], oder `null`, wenn eine
  /// fehlt. Dauert bei 5 MB XML einen Moment – der Aufrufer legt das in
  /// ein Isolat.
  static LensfunDatenbank? ausOrdner(String ordner) {
    final texte = <String>[];
    for (final f in ModelCatalog.objektivprofile.files) {
      final datei = File(p.join(ordner, f.fileName));
      if (!datei.existsSync()) return null;
      texte.add(datei.readAsStringSync());
    }
    return LensfunDatenbank.ausXml(texte);
  }

  /// Die Kamera zu den EXIF-Angaben [hersteller] und [modell].
  LensfunKamera? findeKamera(String? hersteller, String? modell) {
    if (hersteller == null || modell == null) return null;
    final familie = _familie(hersteller);
    if (familie.isEmpty) return null;
    for (final s in _modellschluessel(familie, modell)) {
      final k = _kameraIndex['$familie|$s'];
      if (k != null) return k;
    }
    return null;
  }

  /// Die Objektive, die zur [kamera] und zum Namen [objektivname] aus EXIF
  /// passen, das beste zuerst.
  ///
  /// Ohne brauchbaren Namen, oder wenn kein Name passt, und bei einer
  /// Kamera mit festem Objektiv: das Objektiv ihrer Fassung.
  List<LensfunTreffer> findeObjektive(
    LensfunKamera kamera,
    String? objektivname,
  ) {
    final muster = _woerter(_bereinige(objektivname ?? ''));
    final treffer = <LensfunTreffer>[];
    if (muster.isNotEmpty) {
      for (final o in objektive) {
        if (!o.hatDaten) continue;
        final fassung = _fassungspunkte(kamera, o);
        if (fassung == 0) continue;
        final crop = _croppunkte(kamera, o);
        if (crop == null) continue;
        final name = _namenspunkte(muster, o._woerter);
        if (name == 0) continue;
        // Nennt EXIF keinen Hersteller („24.0-70.0 mm f/2.8“ aus einer
        // Nikon), ist das Objektiv des Kameraherstellers wahrscheinlicher
        // als ein gleich benanntes von Tamron – auch wenn dessen Name
        // kürzer ist. Nennt EXIF einen, passt das fremde gar nicht erst.
        treffer.add(
          LensfunTreffer._(
            o,
            name + fassung + crop,
            eigen: _familie(o.hersteller) == _familie(kamera.hersteller),
          ),
        );
      }
    }
    if (treffer.isEmpty && !_fassungen.contains(kamera.fassung)) {
      // Festes Objektiv: Die Fassung gehört allein dieser Kamera (oder
      // ihrer Baureihe), der Name in EXIF hilft dort selten.
      for (final o in objektive) {
        if (!o.hatDaten || !o.fassungen.contains(kamera.fassung)) continue;
        final crop = _croppunkte(kamera, o);
        if (crop == null) continue;
        treffer.add(LensfunTreffer._(o, 10 + crop));
      }
    }
    // Erst die Objektive des Kameraherstellers (siehe oben), dann nach
    // Punkten; stabil, bei Gleichstand das zuerst genannte.
    final sortiert = [for (var i = 0; i < treffer.length; i++) (i, treffer[i])]
      ..sort((a, b) {
        if (a.$2.eigen != b.$2.eigen) return a.$2.eigen ? -1 : 1;
        final c = b.$2.punkte.compareTo(a.$2.punkte);
        return c != 0 ? c : a.$1.compareTo(b.$1);
      });
    return [for (final t in sortiert) t.$2];
  }

  /// Das Profil für eine Aufnahme: Kamera, Objektiv und die für diese
  /// Brennweite, Blende und Entfernung ausgewerteten Beiwerte.
  ///
  /// [entfernung] in Metern; ohne Angabe gilt unendlich (1000 m, wie bei
  /// darktable), weil EXIF sie selten trägt.
  Objektivsuche suche({
    required String? hersteller,
    required String? modell,
    required String? objektiv,
    required double? brennweite,
    required double? blende,
    double? entfernung,
  }) {
    if (hersteller == null || modell == null) {
      return const Objektivsuche._(Profilgrund.keineAngaben);
    }
    final kamera = findeKamera(hersteller, modell);
    if (kamera == null) {
      return const Objektivsuche._(Profilgrund.kameraUnbekannt);
    }
    final kandidaten = findeObjektive(kamera, objektiv);
    if (kandidaten.isEmpty) {
      return Objektivsuche._(Profilgrund.objektivUnbekannt, kamera: kamera);
    }
    final o = kandidaten.first.objektiv;
    // Dasselbe Objektiv steht oft mehrmals da, kalibriert an verschiedenen
    // Sensoren, und nicht jede Kalibrierung hat alle drei Teile (das Canon
    // EF 24-105 an APS-C nur die Verzeichnung, am Vollformat auch
    // Farbquerfehler und Randabdunklung). Jeder Teil kommt aus der
    // bestpassenden Kalibrierung, die ihn hat – auch eine vom grösseren
    // Sensor gilt, nur in dessen Einheiten.
    final gleiche = [
      for (final t in kandidaten)
        if (t.objektiv.hersteller == o.hersteller &&
            t.objektiv.modell == o.modell)
          t.objektiv,
    ];
    LensfunObjektiv? mit(bool Function(LensfunObjektiv) hat) {
      for (final g in gleiche) {
        if (hat(g)) return g;
      }
      return null;
    }

    final profil = LensfunObjektiv.profilAus(
      kamera: kamera,
      verzeichnung: mit((g) => g.verzeichnung.isNotEmpty),
      farbquerfehler: mit((g) => g.farbquerfehler.isNotEmpty),
      randabdunklung: mit((g) => g.randabdunklung.isNotEmpty),
      brennweite: brennweite,
      blende: blende,
      entfernung: entfernung,
    );
    if (profil == null || !profil.hatProfil) {
      return Objektivsuche._(
        Profilgrund.keineBrennweite,
        kamera: kamera,
        objektiv: o,
      );
    }
    return Objektivsuche._(
      Profilgrund.gefunden,
      kamera: kamera,
      objektiv: o,
      profil: profil,
    );
  }

  int _fassungspunkte(LensfunKamera k, LensfunObjektiv o) {
    if (o.fassungen.contains(k.fassung)) return 10;
    for (final c in _kompatibel[k.fassung] ?? const <String>[]) {
      if (o.fassungen.contains(c)) return 9;
    }
    return 0;
  }

  /// Eine Kalibrierung an einem grösseren Sensor taugt für die Kamera,
  /// eine an einem kleineren nicht: Dort fehlen ihr die Ecken. Je näher
  /// die Cropfaktoren beieinander liegen, desto besser (bis 10 Punkte).
  /// `null`, wenn die Kalibrierung nicht passt.
  static int? _croppunkte(LensfunKamera k, LensfunObjektiv o) {
    if (k.cropfaktor < o.cropfaktor * 0.96) return null;
    final q = k.cropfaktor / o.cropfaktor;
    if (q < 1.01) return 10;
    return (10 - 20 * math.log(q)).clamp(0, 10).round();
  }

  /// Wie gut der Name aus EXIF ([muster]) zum Namen in der Datenbank passt:
  /// 0, wenn nicht jedes Wort des Musters darin vorkommt, in derselben
  /// Reihenfolge; sonst mehr, je weniger Wörter der Name zusätzlich hat
  /// (bis 100) – die Rechnung von `lfFuzzyStrCmp` in Lensfun.
  static int _namenspunkte(List<String> muster, List<String> name) {
    var i = 0;
    for (final w in muster) {
      while (i < name.length && name[i] != w) {
        i++;
      }
      if (i >= name.length) return 0;
      i++;
    }
    return (200 * muster.length) ~/ (muster.length + name.length);
  }
}

/// Eine Kamera der Datenbank.
class LensfunKamera {
  const LensfunKamera({
    required this.hersteller,
    required this.modell,
    required this.fassung,
    required this.cropfaktor,
    this.herstellerNamen = const [],
    this.modellNamen = const [],
  });

  /// Wie die Kamera in EXIF heisst (das `<maker>`/`<model>` ohne Sprache).
  final String hersteller;
  final String modell;

  /// Alle Schreibweisen, auch die übersetzten.
  final List<String> herstellerNamen;
  final List<String> modellNamen;
  final String fassung;
  final double cropfaktor;

  static LensfunKamera? _aus(XmlElement e) {
    final hersteller = _ohneSprache(e, 'maker');
    final modell = _ohneSprache(e, 'model');
    final fassung = _text(e, 'mount');
    final crop = double.tryParse(_text(e, 'cropfactor') ?? '');
    if (hersteller == null ||
        modell == null ||
        fassung == null ||
        crop == null ||
        crop <= 0) {
      return null;
    }
    return LensfunKamera(
      hersteller: hersteller,
      modell: modell,
      fassung: fassung,
      cropfaktor: crop,
      herstellerNamen: _alle(e, 'maker'),
      modellNamen: _alle(e, 'model'),
    );
  }

  Iterable<String> get _schluessel sync* {
    for (final h in {hersteller, ...herstellerNamen}) {
      final familie = _familie(h);
      if (familie.isEmpty) continue;
      for (final m in {modell, ...modellNamen}) {
        for (final s in _modellschluessel(familie, m)) {
          yield '$familie|$s';
        }
      }
    }
  }

  @override
  String toString() => '$hersteller $modell';
}

/// Ein Objektiv der Datenbank mit seinen Kalibrierungen – an genau einem
/// Sensor ([cropfaktor], [seitenverhaeltnis]).
class LensfunObjektiv {
  const LensfunObjektiv({
    required this.hersteller,
    required this.modell,
    required this.fassungen,
    required this.cropfaktor,
    this.seitenverhaeltnis = 1.5,
    this.modellNamen = const [],
    this.brennweiteMin,
    this.brennweiteMax,
    this.verzeichnung = const [],
    this.farbquerfehler = const [],
    this.randabdunklung = const [],
  });

  final String hersteller;
  final String modell;
  final List<String> modellNamen;
  final List<String> fassungen;
  final double cropfaktor;

  /// Lange durch kurze Seite des Sensors der Kalibrierung; ohne Angabe 3:2
  /// wie in Lensfun.
  final double seitenverhaeltnis;

  /// Der Brennweitenbereich, aus `<focal>`, sonst aus dem Namen, sonst aus
  /// den Kalibrierungen.
  final double? brennweiteMin;
  final double? brennweiteMax;

  final List<LensfunVerzeichnung> verzeichnung;
  final List<LensfunFarbquerfehler> farbquerfehler;
  final List<LensfunRandabdunklung> randabdunklung;

  bool get hatDaten =>
      verzeichnung.isNotEmpty ||
      farbquerfehler.isNotEmpty ||
      randabdunklung.isNotEmpty;

  List<String> get _woerter => _woerterVon(modell);

  /// Ein Festbrennweiten-Objektiv: Die Brennweite aus EXIF spielt dann
  /// keine Rolle (manuelle Objektive melden oft gar keine).
  bool get istFestbrennweite {
    final min = brennweiteMin, max = brennweiteMax;
    return min != null && max != null && (max - min).abs() < 1e-6;
  }

  static LensfunObjektiv? _aus(XmlElement e) {
    final hersteller = _ohneSprache(e, 'maker');
    final modell = _ohneSprache(e, 'model');
    final crop = double.tryParse(_text(e, 'cropfactor') ?? '');
    final fassungen = [
      for (final m in e.findElements('mount'))
        if (m.innerText.trim().isNotEmpty) m.innerText.trim(),
    ];
    if (hersteller == null ||
        modell == null ||
        crop == null ||
        crop <= 0 ||
        fassungen.isEmpty) {
      return null;
    }
    final verzeichnung = <LensfunVerzeichnung>[];
    final farben = <LensfunFarbquerfehler>[];
    final rand = <LensfunRandabdunklung>[];
    for (final k in e.findElements('calibration')) {
      for (final c in k.childElements) {
        final f = _zahl(c, 'focal');
        if (f == null) continue;
        final modellname = c.getAttribute('model');
        switch (c.localName) {
          case 'distortion':
            final m = switch (modellname) {
              'poly3' => Verzeichnungsmodell.poly3,
              'poly5' => Verzeichnungsmodell.poly5,
              'ptlens' => Verzeichnungsmodell.ptlens,
              _ => null,
            };
            if (m == null) break;
            final namen = switch (m) {
              Verzeichnungsmodell.poly3 => ['k1'],
              Verzeichnungsmodell.poly5 => ['k1', 'k2'],
              Verzeichnungsmodell.ptlens => ['a', 'b', 'c'],
            };
            verzeichnung.add(
              LensfunVerzeichnung(m, f, [
                for (final n in namen) _zahl(c, n) ?? 0,
              ]),
            );
          case 'tca':
            final m = switch (modellname) {
              'linear' => Farbquerfehlermodell.linear,
              'poly3' => Farbquerfehlermodell.poly3,
              _ => null,
            };
            if (m == null) break;
            farben.add(
              LensfunFarbquerfehler(
                m,
                f,
                m == Farbquerfehlermodell.linear
                    ? [_zahl(c, 'kr') ?? 1, _zahl(c, 'kb') ?? 1]
                    : [
                        _zahl(c, 'vr') ?? 1,
                        _zahl(c, 'vb') ?? 1,
                        _zahl(c, 'cr') ?? 0,
                        _zahl(c, 'cb') ?? 0,
                        _zahl(c, 'br') ?? 0,
                        _zahl(c, 'bb') ?? 0,
                      ],
              ),
            );
          case 'vignetting':
            if (modellname != 'pa') break;
            final blende = _zahl(c, 'aperture');
            final entfernung = _zahl(c, 'distance');
            if (blende == null || blende <= 0) break;
            rand.add(
              LensfunRandabdunklung(
                f,
                blende,
                entfernung == null || entfernung <= 0 ? 1000 : entfernung,
                [_zahl(c, 'k1') ?? 0, _zahl(c, 'k2') ?? 0, _zahl(c, 'k3') ?? 0],
              ),
            );
        }
      }
    }
    var (min, max) =
        _brennweitenAus(e) ?? _brennweitenAusName(modell) ?? (null, null);
    if (min == null || max == null) {
      final alle = [
        for (final v in verzeichnung) v.brennweite,
        for (final v in farben) v.brennweite,
        for (final v in rand) v.brennweite,
      ];
      if (alle.isNotEmpty) {
        min = alle.reduce(math.min);
        max = alle.reduce(math.max);
      }
    }
    return LensfunObjektiv(
      hersteller: hersteller,
      modell: modell,
      modellNamen: _alle(e, 'model'),
      fassungen: fassungen,
      cropfaktor: crop,
      seitenverhaeltnis: _seitenverhaeltnis(_text(e, 'aspect-ratio')),
      brennweiteMin: min,
      brennweiteMax: max,
      verzeichnung: verzeichnung,
      farbquerfehler: farben,
      randabdunklung: rand,
    );
  }

  /// Die Beiwerte für eine Aufnahme mit [kamera], ausgewertet bei
  /// [brennweite], [blende] und [entfernung]. `null`, wenn sich keine
  /// Brennweite bestimmen lässt (ein Zoom ohne Angabe in EXIF).
  Objektivprofil? profil({
    required LensfunKamera kamera,
    required double? brennweite,
    required double? blende,
    double? entfernung,
  }) => profilAus(
    kamera: kamera,
    verzeichnung: this,
    farbquerfehler: this,
    randabdunklung: this,
    brennweite: brennweite,
    blende: blende,
    entfernung: entfernung,
  );

  /// Wie [profil], mit jedem Teil aus einer eigenen Kalibrierung desselben
  /// Objektivs (siehe [LensfunDatenbank.suche]).
  static Objektivprofil? profilAus({
    required LensfunKamera kamera,
    required LensfunObjektiv? verzeichnung,
    required LensfunObjektiv? farbquerfehler,
    required LensfunObjektiv? randabdunklung,
    required double? brennweite,
    required double? blende,
    double? entfernung,
  }) {
    double? brennweiteFuer(LensfunObjektiv o) {
      var f = brennweite;
      if (o.istFestbrennweite && (f == null || f <= 0)) f = o.brennweiteMin;
      return (f == null || f <= 0) ? null : f;
    }

    final fv = verzeichnung == null ? null : brennweiteFuer(verzeichnung);
    final ft = farbquerfehler == null ? null : brennweiteFuer(farbquerfehler);
    final fr = randabdunklung == null ? null : brennweiteFuer(randabdunklung);
    if (fv == null && ft == null && fr == null) return null;
    final v = fv == null ? null : verzeichnung!.verzeichnungBei(fv);
    final t = ft == null ? null : farbquerfehler!.farbquerfehlerBei(ft);
    final r = (fr == null || blende == null || blende <= 0)
        ? null
        : randabdunklung!.randabdunklungBei(fr, blende, entfernung ?? 1000);
    return Objektivprofil(
      verzeichnung: v ?? Objektivprofil.neutraleVerzeichnung,
      rot: t?.rot ?? Objektivprofil.neutralerFarbquerfehler,
      blau: t?.blau ?? Objektivprofil.neutralerFarbquerfehler,
      randabdunklung: r ?? Objektivprofil.neutraleRandabdunklung,
      verzeichnungsmass: verzeichnung?._kurzeSeiten(kamera) ?? 1,
      farbquerfehlermass: farbquerfehler?._kurzeSeiten(kamera) ?? 1,
      randabdunklungsmass: randabdunklung?._diagonalen(kamera) ?? 1,
    );
  }

  /// Halbe Diagonalen einer Aufnahme mit [kamera] in halbe kurze Seiten
  /// des Sensors dieser Kalibrierung – über Millimeter auf dem Sensor: Die
  /// Diagonale ist 43,27 mm durch den Cropfaktor, die kurze Seite die
  /// Diagonale durch √(1 + Seitenverhältnis²).
  double _kurzeSeiten(LensfunKamera kamera) =>
      _diagonalen(kamera) *
      math.sqrt(1 + seitenverhaeltnis * seitenverhaeltnis);

  /// Halbe Diagonalen einer Aufnahme mit [kamera] in halbe Diagonalen des
  /// Sensors dieser Kalibrierung.
  double _diagonalen(LensfunKamera kamera) => cropfaktor / kamera.cropfaktor;

  /// Das Polynom der Verzeichnung bei [f] (siehe
  /// [Objektivprofil.verzeichnung]), oder `null` ohne Kalibrierung.
  ///
  /// Wie `lfLens::InterpolateDistortion`: nur das Modell der ersten
  /// Kalibrierung, bei gleicher Brennweite diese, sonst Hermite zwischen
  /// den nächsten Stützwerten darunter und darüber, ausserhalb des Bereichs
  /// der nächste.
  List<double>? verzeichnungBei(double f) {
    if (verzeichnung.isEmpty) return null;
    final modell = verzeichnung.first.modell;
    final werte = _interpoliere([
      for (final v in verzeichnung)
        if (v.modell == modell) (v.brennweite, v.werte),
    ], f);
    return switch (modell) {
      Verzeichnungsmodell.poly3 => [1 - werte[0], 0, werte[0], 0, 0],
      Verzeichnungsmodell.poly5 => [1, 0, werte[0], 0, werte[1]],
      Verzeichnungsmodell.ptlens => [
        1 - werte[0] - werte[1] - werte[2],
        werte[2],
        werte[1],
        werte[0],
        0,
      ],
    };
  }

  /// Der Farbquerfehler bei [f] als `v + c·x + b·x²` je für Rot und Blau.
  ({List<double> rot, List<double> blau})? farbquerfehlerBei(double f) {
    if (farbquerfehler.isEmpty) return null;
    final modell = farbquerfehler.first.modell;
    final w = _interpoliere([
      for (final t in farbquerfehler)
        if (t.modell == modell) (t.brennweite, t.werte),
    ], f);
    return switch (modell) {
      Farbquerfehlermodell.linear => (rot: [w[0], 0, 0], blau: [w[1], 0, 0]),
      Farbquerfehlermodell.poly3 => (
        rot: [w[0], w[2], w[4]],
        blau: [w[1], w[3], w[5]],
      ),
    };
  }

  /// Die Beiwerte k1..k3 der Randabdunklung bei [f], [blende] und
  /// [entfernung] (Meter), oder `null`, wenn keine Kalibrierung nahe genug
  /// liegt.
  ///
  /// Wie `lfLens::InterpolateVignetting`: inverse Distanzgewichtung mit
  /// der Potenz 3,5 über alle Kalibrierungen; der Abstand misst die
  /// Brennweite im Bereich des Objektivs (0..1), die Blende als 4/N und
  /// die Entfernung als 0,1/d. Liegt die nächste weiter als 1 weg, gibt es
  /// keine Korrektur. Bei einer Festbrennweite zählt die Brennweite nicht:
  /// EXIF meldet sie dort oft ungenau oder gar nicht.
  List<double>? randabdunklungBei(double f, double blende, double entfernung) {
    if (randabdunklung.isEmpty) return null;
    final min = brennweiteMin ?? f, max = brennweiteMax ?? f;
    final bereich = max - min;
    double abstand(LensfunRandabdunklung c) {
      var df = 0.0;
      if (!istFestbrennweite) {
        df = bereich > 0 ? (f - c.brennweite) / bereich : f - c.brennweite;
      }
      final da = 4 / blende - 4 / c.blende;
      final dd = 0.1 / entfernung - 0.1 / c.entfernung;
      return math.sqrt(df * df + da * da + dd * dd);
    }

    var gesamt = 0.0;
    final summe = [0.0, 0.0, 0.0];
    var naechster = double.infinity;
    for (final c in randabdunklung) {
      final d = abstand(c);
      if (d < 0.0001) return List.of(c.k);
      naechster = math.min(naechster, d);
      final gewicht = 1 / math.pow(d, 3.5);
      for (var i = 0; i < 3; i++) {
        summe[i] += gewicht * c.k[i];
      }
      gesamt += gewicht;
    }
    if (naechster > 1 || gesamt <= 0) return null;
    return [for (final s in summe) s / gesamt];
  }

  @override
  String toString() => modell;
}

enum Verzeichnungsmodell { poly3, poly5, ptlens }

enum Farbquerfehlermodell { linear, poly3 }

/// Eine Kalibrierung der Verzeichnung: poly3 `[k1]`, poly5 `[k1, k2]`,
/// ptlens `[a, b, c]`.
class LensfunVerzeichnung {
  const LensfunVerzeichnung(this.modell, this.brennweite, this.werte);
  final Verzeichnungsmodell modell;
  final double brennweite;
  final List<double> werte;
}

/// Eine Kalibrierung des Farbquerfehlers: linear `[kr, kb]`, poly3
/// `[vr, vb, cr, cb, br, bb]`.
class LensfunFarbquerfehler {
  const LensfunFarbquerfehler(this.modell, this.brennweite, this.werte);
  final Farbquerfehlermodell modell;
  final double brennweite;
  final List<double> werte;
}

/// Eine Kalibrierung der Randabdunklung (Modell pa).
class LensfunRandabdunklung {
  const LensfunRandabdunklung(
    this.brennweite,
    this.blende,
    this.entfernung,
    this.k,
  );
  final double brennweite;
  final double blende;
  final double entfernung;
  final List<double> k;
}

/// Ein passendes Objektiv mit seinen Punkten (höher ist besser).
class LensfunTreffer {
  const LensfunTreffer._(this.objektiv, this.punkte, {this.eigen = false});
  final LensfunObjektiv objektiv;
  final int punkte;

  /// Vom Hersteller der Kamera – geht bei gleichem Namen vor.
  final bool eigen;
}

/// Warum es ein Profil gibt oder keins – der Satz dazu entsteht erst in
/// der Oberfläche.
enum Profilgrund {
  gefunden,

  /// Die Objektivprofile sind nicht geladen (Einstellungen → KI-Modelle).
  keineDatenbank,

  /// EXIF nennt Hersteller oder Modell der Kamera nicht.
  keineAngaben,

  /// Die Kamera steht nicht in der Datenbank – ohne sie fehlen Fassung und
  /// Cropfaktor.
  kameraUnbekannt,

  /// Kein Objektiv passt zu Namen, Fassung und Sensor.
  objektivUnbekannt,

  /// Das Objektiv ist bekannt, aber für diese Aufnahme fehlt die
  /// Brennweite (ein Zoom ohne Angabe in EXIF).
  keineBrennweite,
}

/// Das Ergebnis von [LensfunDatenbank.suche].
class Objektivsuche {
  const Objektivsuche._(this.grund, {this.kamera, this.objektiv, this.profil});

  /// Keine Datenbank geladen.
  static const ohneDatenbank = Objektivsuche._(Profilgrund.keineDatenbank);

  final Profilgrund grund;
  final LensfunKamera? kamera;
  final LensfunObjektiv? objektiv;

  /// Die Beiwerte für genau diese Aufnahme, ohne Handregler.
  final Objektivprofil? profil;

  bool get gefunden => grund == Profilgrund.gefunden && profil != null;
}

// ---------------------------------------------------------------------------
// Namen und Wörter

String? _text(XmlElement e, String name) {
  final k = e.getElement(name);
  final t = k?.innerText.trim();
  return (t == null || t.isEmpty) ? null : t;
}

String? _ohneSprache(XmlElement e, String name) {
  for (final k in e.findElements(name)) {
    if (k.getAttribute('lang') == null) {
      final t = k.innerText.trim();
      if (t.isNotEmpty) return t;
    }
  }
  return null;
}

List<String> _alle(XmlElement e, String name) => [
  for (final k in e.findElements(name))
    if (k.innerText.trim().isNotEmpty) k.innerText.trim(),
];

double? _zahl(XmlElement e, String attribut) {
  final t = e.getAttribute(attribut);
  return t == null ? null : double.tryParse(t.trim());
}

double _seitenverhaeltnis(String? text) {
  if (text == null) return 1.5;
  final teile = text.split(':');
  double? wert;
  if (teile.length == 2) {
    final a = double.tryParse(teile[0].trim());
    final b = double.tryParse(teile[1].trim());
    if (a != null && b != null && a > 0 && b > 0) wert = a / b;
  } else {
    wert = double.tryParse(text.trim());
  }
  if (wert == null || wert <= 0) return 1.5;
  return wert >= 1 ? wert : 1 / wert;
}

(double, double)? _brennweitenAus(XmlElement e) {
  final f = e.getElement('focal');
  if (f == null) return null;
  final wert = _zahl(f, 'value');
  if (wert != null) return (wert, wert);
  final min = _zahl(f, 'min'), max = _zahl(f, 'max');
  if (min == null) return null;
  return (min, max ?? min);
}

/// „24-105mm“, „50mm“, „1:1.4/35“ aus dem Namen – wie
/// `lfLens::GuessParameters`, nur für die Brennweite.
(double, double)? _brennweitenAusName(String name) {
  final mm = RegExp(
    r'(\d+(?:\.\d+)?)\s*(?:-\s*(\d+(?:\.\d+)?))?\s*mm',
    caseSensitive: false,
  ).firstMatch(name);
  if (mm != null) {
    final a = double.parse(mm.group(1)!);
    final b = mm.group(2) == null ? a : double.parse(mm.group(2)!);
    return (math.min(a, b), math.max(a, b));
  }
  final leica = RegExp(r'1:\d+(?:\.\d+)?/(\d+)').firstMatch(name);
  if (leica != null) {
    final a = double.parse(leica.group(1)!);
    return (a, a);
  }
  return null;
}

/// Der Hersteller als Familie: das erste Wort, klein, mit den Namen, unter
/// denen dieselben Kameras in EXIF oder in der Datenbank auch stehen
/// („OM Digital Solutions“ baut die Olympus-Reihe weiter, Ricoh die von
/// Pentax, Konica Minolta die von Minolta).
String _familie(String hersteller) {
  final erstes =
      RegExp(
        r'\p{L}+',
        unicode: true,
      ).firstMatch(hersteller.toLowerCase())?.group(0) ??
      '';
  return _herstellerAlias[erstes] ?? erstes;
}

const _herstellerAlias = {
  'om': 'olympus',
  'asahi': 'pentax',
  'ricoh': 'pentax',
  'konica': 'minolta',
  'eastman': 'kodak',
  'fuji': 'fujifilm',
  'carl': 'zeiss',
};

/// Die Vornamen, die ein Kameramodell vor sich tragen kann: der Name der
/// Familie und ihre anderen Namen.
Iterable<String> _vornamen(String familie) sync* {
  yield familie;
  for (final e in _herstellerAlias.entries) {
    if (e.value == familie) yield e.key;
  }
}

/// Das Modell in Kleinbuchstaben ohne Zeichen zwischen den Teilen, einmal
/// so und einmal ohne den Herstellernamen davor: „NIKON D750“ und „Nikon
/// D750“ werden zu `d750`, „E-M1MarkII“ und „E-M1 Mark II“ zu `em1markii`.
List<String> _modellschluessel(String familie, String modell) {
  final roh = modell.toLowerCase().replaceAll(
    RegExp(r'[^\p{L}\p{N}]', unicode: true),
    '',
  );
  if (roh.isEmpty) return const [];
  final schluessel = [roh];
  for (final v in _vornamen(familie)) {
    if (roh.length > v.length && roh.startsWith(v)) {
      schluessel.add(roh.substring(v.length));
    }
  }
  return schluessel;
}

/// Sigma schreibt hinter den Namen die Reihe und ihr Jahr („| Art 019“);
/// in der Datenbank steht nur die Reihe. Leere Angaben wie „----“ oder
/// „0.0 mm f/0.0“ zählen nicht als Name.
String _bereinige(String name) {
  var n = name.replaceAllMapped(
    RegExp(r'\|\s*(Art|Contemporary|Sports)\s+\d{3}\b', caseSensitive: false),
    (m) => ' ${m.group(1)}',
  );
  n = n.trim();
  if (RegExp(r'^[\s\-0.mMfF/]*$').hasMatch(n)) return '';
  final klein = n.toLowerCase();
  if (klein == 'unknown' || klein.startsWith('unknown ')) return '';
  return n;
}

List<String> _woerter(String s) => _woerterVon(s);

/// Die Wörter eines Namens wie bei `lfFuzzyStrCmp`: Zahlen (mit Punkt) und
/// Buchstabenfolgen, klein; alles andere trennt nur. Zahlen ohne
/// überflüssige Nullen, damit „24.0-70.0 mm“ aus einer Nikon zu „24-70mm“
/// der Datenbank passt.
List<String> _woerterVon(String s) {
  final woerter = <String>[];
  for (final m in RegExp(
    r'\d+(?:[.,]\d+)?|\p{L}+',
    unicode: true,
  ).allMatches(s.toLowerCase())) {
    var w = m.group(0)!;
    if (w.codeUnitAt(0) >= 0x30 && w.codeUnitAt(0) <= 0x39) {
      final z = double.tryParse(w.replaceAll(',', '.'));
      if (z != null) {
        w = z == z.roundToDouble()
            ? z.toInt().toString()
            : z.toString().replaceFirst(RegExp(r'0+$'), '');
      }
    }
    woerter.add(w);
  }
  return woerter;
}

/// Wie `_lf_interpolate` in Lensfun: kubische Hermite-Kurve zwischen [y1]
/// und [y2]; die Tangenten aus den Nachbarn [y0] und [y3], fehlt einer,
/// die Sehne.
double hermite(double? y0, double y1, double y2, double? y3, double t) {
  final tg1 = y0 == null ? y2 - y1 : (y2 - y0) * 0.5;
  final tg2 = y3 == null ? y2 - y1 : (y3 - y1) * 0.5;
  final t2 = t * t, t3 = t2 * t;
  return (2 * t3 - 3 * t2 + 1) * y1 +
      (t3 - 2 * t2 + t) * tg1 +
      (-2 * t3 + 3 * t2) * y2 +
      (t3 - t2) * tg2;
}

/// Die Werte bei [f] aus Stützwerten (Brennweite, Werte): genau getroffen
/// dieser, sonst Hermite zwischen den nächsten darunter und darüber (mit
/// deren Nachbarn als Tangenten), ausserhalb der nächste.
List<double> _interpoliere(List<(double, List<double>)> stuetzen, double f) {
  // Je Brennweite ein Stützwert, der erste gewinnt, aufsteigend.
  final nach = <double, List<double>>{};
  for (final (b, w) in stuetzen) {
    nach.putIfAbsent(b, () => w);
  }
  final b = nach.keys.toList()..sort();
  if (nach.containsKey(f)) return List.of(nach[f]!);
  if (f <= b.first) return List.of(nach[b.first]!);
  if (f >= b.last) return List.of(nach[b.last]!);
  var i = 0;
  while (b[i + 1] < f) {
    i++;
  }
  final w0 = i > 0 ? nach[b[i - 1]] : null;
  final w1 = nach[b[i]]!, w2 = nach[b[i + 1]]!;
  final w3 = i + 2 < b.length ? nach[b[i + 2]] : null;
  final t = (f - b[i]) / (b[i + 1] - b[i]);
  return [
    for (var k = 0; k < w1.length; k++)
      hermite(w0?[k], w1[k], w2[k], w3?[k], t),
  ];
}
