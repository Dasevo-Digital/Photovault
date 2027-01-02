import 'dart:math' as math;

import 'package:kern/services/lensfun_datenbank.dart';
import 'package:kern/services/model_catalog.dart';
import 'package:kern/services/objektivprofil.dart';
import 'package:test/test.dart';

/// Lensfun-Datenbank (#792): Lesen, Zuordnen aus EXIF und Interpolation.
///
/// Das Beispiel ist selbst geschrieben, im Format von Lensfun, aber mit
/// erfundenen Zahlen: Geprüft wird die Rechnung, nicht die Messung.
void main() {
  const kameras = '''<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE lensdatabase SYSTEM "lensfun-database.dtd">
<lensdatabase version="2">
    <mount>
        <name>Canon EF</name>
        <compat>M42</compat>
    </mount>
    <mount>
        <name>Canon RF</name>
        <compat>Canon EF-S</compat>
        <compat>Canon EF</compat>
    </mount>
    <mount>
        <name>Nikon F AF</name>
    </mount>
    <camera>
        <maker>Canon</maker>
        <model>Canon EOS 5D Mark III</model>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
    </camera>
    <camera>
        <maker>Canon</maker>
        <model>Canon EOS 7D</model>
        <mount>Canon EF</mount>
        <cropfactor>1.62</cropfactor>
    </camera>
    <camera>
        <maker>Canon</maker>
        <model>Canon EOS R5</model>
        <mount>Canon RF</mount>
        <cropfactor>1</cropfactor>
    </camera>
    <camera>
        <maker>Nikon Corporation</maker>
        <maker lang="en">Nikon</maker>
        <model>Nikon D750</model>
        <mount>Nikon F AF</mount>
        <cropfactor>1</cropfactor>
    </camera>
    <camera>
        <maker>OM Digital Solutions</maker>
        <model>OM-1</model>
        <mount>Micro 4/3 System</mount>
        <cropfactor>2</cropfactor>
    </camera>
    <camera>
        <maker>Canon</maker>
        <model>Canon PowerShot G9</model>
        <model lang="en">PowerShot G9</model>
        <mount>canonG9</mount>
        <cropfactor>4.8</cropfactor>
    </camera>
</lensdatabase>
''';

  const objektive = '''<?xml version="1.0" encoding="utf-8"?>
<lensdatabase version="2">
    <lens>
        <maker>Canon</maker>
        <model>Canon EF 24-105mm f/4L IS USM</model>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
        <calibration>
            <distortion model="ptlens" focal="24" a="0.02" b="-0.05" c="0"/>
            <distortion model="ptlens" focal="50" a="0" b="0.004" c="0"/>
            <distortion model="ptlens" focal="70" a="0" b="0.008" c="0"/>
            <distortion model="ptlens" focal="105" a="0" b="0.01" c="0"/>
            <tca model="poly3" focal="24" vr="1.001" vb="1.0002" br="-0.00003" bb="-0.00008"/>
            <tca model="poly3" focal="105" vr="0.999" vb="0.9998"/>
            <vignetting model="pa" focal="24" aperture="4" distance="1000" k1="-0.5" k2="-0.2" k3="-0.1"/>
            <vignetting model="pa" focal="24" aperture="8" distance="1000" k1="-0.3" k2="0.1" k3="-0.05"/>
            <vignetting model="pa" focal="105" aperture="4" distance="1000" k1="-0.2" k2="0" k3="0"/>
        </calibration>
    </lens>
    <lens>
        <maker>Canon</maker>
        <model>Canon EF 24-105mm f/4L IS USM</model>
        <mount>Canon EF</mount>
        <cropfactor>1.611</cropfactor>
        <calibration>
            <distortion model="ptlens" focal="24" a="0.006" b="-0.02" c="0"/>
        </calibration>
    </lens>
    <lens>
        <maker>Canon</maker>
        <model>Canon EF-S 18-55mm f/3.5-5.6 IS</model>
        <mount>Canon EF-S</mount>
        <cropfactor>1.611</cropfactor>
        <calibration>
            <distortion model="poly3" focal="18" k1="-0.03"/>
        </calibration>
    </lens>
    <lens>
        <maker>Nikon</maker>
        <model>Nikon AF-S Nikkor 24-70mm f/2.8G ED</model>
        <mount>Nikon F AF</mount>
        <cropfactor>1</cropfactor>
        <calibration>
            <distortion model="poly5" focal="24" k1="-0.04" k2="0.01"/>
        </calibration>
    </lens>
    <lens>
        <maker>Tamron</maker>
        <model>Tamron 24-70mm f/2.8 Di</model>
        <mount>Nikon F AF</mount>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
        <calibration>
            <distortion model="poly3" focal="24" k1="-0.02"/>
        </calibration>
    </lens>
    <lens>
        <maker>Olympus</maker>
        <model>Olympus M.Zuiko Digital ED 12-40mm f/2.8 Pro</model>
        <mount>Micro 4/3 System</mount>
        <cropfactor>2</cropfactor>
        <aspect-ratio>4:3</aspect-ratio>
        <calibration>
            <distortion model="poly3" focal="12" k1="-0.02"/>
            <tca model="linear" focal="12" kr="1.0004" kb="0.9997"/>
        </calibration>
    </lens>
    <lens>
        <maker>Samyang</maker>
        <model>Samyang 35mm f/1.4 AS UMC</model>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
        <calibration>
            <vignetting model="pa" focal="35" aperture="1.4" distance="10" k1="-0.8" k2="0.2" k3="0"/>
            <vignetting model="pa" focal="35" aperture="2.8" distance="10" k1="-0.4" k2="0.1" k3="0"/>
        </calibration>
    </lens>
    <lens>
        <maker>Canon</maker>
        <model>Canon PowerShot G9 &amp; compatibles</model>
        <model lang="en">fixed lens</model>
        <mount>canonG9</mount>
        <cropfactor>4.8</cropfactor>
        <calibration>
            <distortion model="poly3" focal="7.4" k1="-0.05"/>
            <distortion model="poly3" focal="44.4" k1="0.01"/>
        </calibration>
    </lens>
    <lens>
        <maker>Generic</maker>
        <model>Leeres Objektiv 50mm f/2</model>
        <mount>Canon EF</mount>
        <cropfactor>1</cropfactor>
    </lens>
</lensdatabase>
''';

  late LensfunDatenbank db;
  setUp(() => db = LensfunDatenbank.ausXml([kameras, objektive]));

  LensfunObjektiv objektiv(String modell, double crop) => db.objektive
      .firstWhere((o) => o.modell == modell && o.cropfaktor == crop);

  group('Lesen', () {
    test('Kameras, Objektive und Kalibrierungen', () {
      expect(db.kameras, hasLength(6));
      // Das Objektiv ohne Kalibrierung zählt mit, wird aber nie gewählt.
      expect(db.objektive, hasLength(9));
      final ef = objektiv('Canon EF 24-105mm f/4L IS USM', 1);
      expect(ef.verzeichnung, hasLength(4));
      expect(ef.verzeichnung.first.modell, Verzeichnungsmodell.ptlens);
      expect(ef.verzeichnung.first.werte, [0.02, -0.05, 0]);
      expect(ef.farbquerfehler, hasLength(2));
      expect(ef.randabdunklung, hasLength(3));
      expect((ef.brennweiteMin, ef.brennweiteMax), (24, 105));
      expect(ef.seitenverhaeltnis, 1.5);
      final oly = db.objektive.firstWhere((o) => o.modell.contains('12-40'));
      expect(oly.seitenverhaeltnis, closeTo(4 / 3, 1e-12));
      final g9 = db.objektive.firstWhere((o) => o.modell.contains('G9'));
      // &amp; ist ein Zeichen, und der Name ohne Sprache gilt.
      expect(g9.modell, 'Canon PowerShot G9 & compatibles');
    });

    test('eine kaputte Datei fällt aus, der Rest bleibt', () {
      final d = LensfunDatenbank.ausXml([kameras, '<lensdatabase><lens>']);
      expect(d.kameras, hasLength(6));
      expect(d.objektive, isEmpty);
    });

    test('der Katalog nennt jede Datei mit Commit, Prüfsumme und Grösse', () {
      final e = ModelCatalog.objektivprofile;
      expect(ModelCatalog.all, contains(e));
      expect(e.files, hasLength(56));
      for (final f in e.files) {
        expect(f.fileName, startsWith('lensfun_'));
        expect(f.fileName, endsWith('.xml'));
        expect(
          f.url,
          'https://raw.githubusercontent.com/lensfun/lensfun/'
          '${ModelCatalog.lensfunStand}/data/db/'
          '${f.fileName.substring('lensfun_'.length)}',
        );
        expect(f.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        expect(f.bytes, greaterThan(0));
      }
      final summe = e.files.fold<int>(0, (s, f) => s + f.bytes);
      expect(summe, 5241242);
    });
  });

  group('Kamera', () {
    test('Hersteller und Modell in den Schreibweisen aus EXIF', () {
      expect(
        db.findeKamera('NIKON CORPORATION', 'NIKON D750')?.modell,
        'Nikon D750',
      );
      expect(db.findeKamera('Nikon', 'Nikon D750')?.modell, 'Nikon D750');
      expect(db.findeKamera('Nikon', 'D750')?.modell, 'Nikon D750');
      expect(
        db.findeKamera('Canon', 'Canon EOS 5D Mark III')?.modell,
        'Canon EOS 5D Mark III',
      );
      expect(
        db.findeKamera('Canon', 'Canon EOS 5D MarkIII')?.modell,
        'Canon EOS 5D Mark III',
      );
      // Olympus heisst heute OM Digital Solutions; EXIF und Werkzeuge
      // schreiben beides.
      expect(db.findeKamera('OLYMPUS CORPORATION', 'OM-1')?.modell, 'OM-1');
      expect(db.findeKamera('OM Digital Solutions', 'OM 1')?.modell, 'OM-1');
      expect(
        db.findeKamera('Canon', 'PowerShot G9')?.modell,
        'Canon PowerShot G9',
      );
    });

    test('ähnliche Modelle werden nicht verwechselt', () {
      expect(db.findeKamera('Canon', 'Canon EOS 5D'), isNull);
      expect(db.findeKamera('Canon', 'Canon EOS R'), isNull);
      expect(db.findeKamera('Sony', 'Canon EOS R5'), isNull);
      expect(db.findeKamera(null, 'Canon EOS R5'), isNull);
    });
  });

  group('Objektiv', () {
    LensfunObjektiv? erstes(String h, String m, String? o) {
      final k = db.findeKamera(h, m)!;
      final t = db.findeObjektive(k, o);
      return t.isEmpty ? null : t.first.objektiv;
    }

    test('Name aus EXIF, Wort für Wort in der Reihenfolge', () {
      final o = erstes(
        'Canon',
        'Canon EOS 5D Mark III',
        'EF24-105mm f/4L IS USM',
      );
      expect(o?.modell, 'Canon EF 24-105mm f/4L IS USM');
      expect(o?.cropfaktor, 1);
      expect(
        erstes('Canon', 'Canon EOS 5D Mark III', 'EF 24-105mm f/4L II'),
        isNull,
      );
      expect(
        erstes('Canon', 'Canon EOS 5D Mark III', 'USM IS 24-105mm'),
        isNull,
      );
    });

    test('an APS-C die Kalibrierung mit dem nächsten Cropfaktor', () {
      final o = erstes('Canon', 'Canon EOS 7D', 'EF24-105mm f/4L IS USM');
      expect(o?.cropfaktor, 1.611);
    });

    test('ein Objektiv für den kleineren Sensor taugt nicht am grösseren', () {
      expect(
        erstes('Canon', 'Canon EOS 5D Mark III', 'EF-S18-55mm f/3.5-5.6 IS'),
        isNull,
      );
      expect(
        erstes('Canon', 'Canon EOS 7D', 'EF-S18-55mm f/3.5-5.6 IS'),
        isNull,
        reason: 'EF-S passt nicht an die Fassung EF der Datenbank',
      );
    });

    test('über Adapter: EF an der R5', () {
      final o = erstes('Canon', 'Canon EOS R5', 'EF24-105mm f/4L IS USM');
      expect(o?.modell, 'Canon EF 24-105mm f/4L IS USM');
    });

    test('Nikon ohne Hersteller im Namen: lieber das Nikkor', () {
      final o = erstes('NIKON CORPORATION', 'NIKON D750', '24.0-70.0 mm f/2.8');
      expect(o?.hersteller, 'Nikon');
      final t = erstes('NIKON CORPORATION', 'NIKON D750', 'Tamron 24-70mm');
      expect(t?.hersteller, 'Tamron');
    });

    test('Kompaktkamera: das Objektiv ihrer Fassung, auch ohne Namen', () {
      expect(
        erstes('Canon', 'Canon PowerShot G9', null)?.modell,
        'Canon PowerShot G9 & compatibles',
      );
      expect(
        erstes('Canon', 'Canon PowerShot G9', '7.4-44.4 mm')?.modell,
        'Canon PowerShot G9 & compatibles',
      );
      // Eine Wechselkamera ohne Namen bleibt ohne Objektiv.
      expect(erstes('Canon', 'Canon EOS 5D Mark III', null), isNull);
      expect(erstes('Canon', 'Canon EOS 5D Mark III', '----'), isNull);
    });
  });

  group('Interpolation', () {
    test('Hermite: an den Enden die Stützwerte, mit Sehne linear', () {
      expect(hermite(null, 2, 4, null, 0), 2);
      expect(hermite(null, 2, 4, null, 1), 4);
      expect(hermite(null, 2, 4, null, 0.5), 3);
      // Mit Nachbarn: Tangenten (y2 − y0)/2 = 1 und (y3 − y1)/2 = 3.
      // h(0,5) = 0,5·1 + 0,125·1 + 0,5·2 − 0,125·3 = 1,25
      expect(hermite(0, 1, 2, 7, 0.5), closeTo(1.25, 1e-12));
    });

    test('Verzeichnung: genau, dazwischen und ausserhalb', () {
      final ef = objektiv('Canon EF 24-105mm f/4L IS USM', 1);
      // ptlens a, b, c → v0 = 1 − a − b − c, v1 = c, v2 = b, v3 = a.
      expect(ef.verzeichnungBei(24), [1.03, 0, -0.05, 0.02, 0]);
      expect(ef.verzeichnungBei(10), ef.verzeichnungBei(24));
      expect(ef.verzeichnungBei(200), ef.verzeichnungBei(105));
      // Zwischen 50 und 70 mit den Nachbarn 24 und 105 als Tangenten.
      final t = (60 - 50) / (70 - 50);
      final b = hermite(-0.05, 0.004, 0.008, 0.01, t);
      final a = hermite(0.02, 0, 0, 0, t);
      final v = ef.verzeichnungBei(60)!;
      expect(v[2], closeTo(b, 1e-12));
      expect(v[3], closeTo(a, 1e-12));
      expect(v[0], closeTo(1 - a - b, 1e-12));
    });

    test('poly3 und poly5 als Polynom', () {
      final g9 = db.objektive.firstWhere((o) => o.modell.contains('G9'));
      expect(g9.verzeichnungBei(7.4), [1.05, 0, -0.05, 0, 0]);
      final nikkor = db.objektive.firstWhere((o) => o.hersteller == 'Nikon');
      expect(nikkor.verzeichnungBei(24), [1, 0, -0.04, 0, 0.01]);
    });

    test('Farbquerfehler poly3 und linear', () {
      final ef = objektiv('Canon EF 24-105mm f/4L IS USM', 1);
      final t = ef.farbquerfehlerBei(24)!;
      expect(t.rot, [1.001, 0, -0.00003]);
      expect(t.blau, [1.0002, 0, -0.00008]);
      final oly = db.objektive.firstWhere((o) => o.modell.contains('12-40'));
      final l = oly.farbquerfehlerBei(12)!;
      expect(l.rot, [1.0004, 0, 0]);
      expect(l.blau, [0.9997, 0, 0]);
    });

    test('Randabdunklung: genau getroffen, gewichtet, zu weit weg', () {
      final ef = objektiv('Canon EF 24-105mm f/4L IS USM', 1);
      expect(ef.randabdunklungBei(24, 4, 1000), [-0.5, -0.2, -0.1]);
      // f/5,6 bei 24 mm: zwischen f/4 und f/8, je nach Abstand gewichtet.
      // Abstände 4/5,6 − 4/4 bzw. 4/5,6 − 4/8 auf der Blendenachse, die
      // Kalibrierung bei 105 mm liegt eine ganze Brennweitenspanne weg.
      final d4 = (4 / 5.6 - 1).abs(), d8 = (4 / 5.6 - 0.5).abs();
      final d105 = math.sqrt(1 + d4 * d4);
      final w = [1 / math.pow(d4, 3.5), 1 / math.pow(d8, 3.5)];
      final w105 = 1 / math.pow(d105, 3.5);
      final summe = w[0] + w[1] + w105;
      final k1 = (w[0] * -0.5 + w[1] * -0.3 + w105 * -0.2) / summe;
      expect(ef.randabdunklungBei(24, 5.6, 1000)![0], closeTo(k1, 1e-12));
      // Die Samyang ist nur bei 10 m kalibriert; bei 1000 m liegt die
      // Entfernungsachse 0,01 − 0,0001 weg, das zählt kaum.
      final sam = db.objektive.firstWhere((o) => o.hersteller == 'Samyang');
      expect(sam.randabdunklungBei(35, 1.4, 1000)![0], closeTo(-0.8, 0.01));
      // Blende 22: 4/22 liegt von 4/2,8 und 4/1,4 weiter als 1 weg.
      expect(sam.randabdunklungBei(35, 22, 10), isNull);
    });

    test('Festbrennweite: die Brennweite aus EXIF zählt nicht', () {
      final sam = db.objektive.firstWhere((o) => o.hersteller == 'Samyang');
      expect(sam.istFestbrennweite, isTrue);
      expect(sam.randabdunklungBei(50, 1.4, 10), [-0.8, 0.2, 0]);
    });
  });

  group('Suche', () {
    test('ein ganzes Profil mit Massen in halben Diagonalen', () {
      final s = db.suche(
        hersteller: 'Canon',
        modell: 'Canon EOS 5D Mark III',
        objektiv: 'EF24-105mm f/4L IS USM',
        brennweite: 24,
        blende: 4,
      );
      expect(s.grund, Profilgrund.gefunden);
      final p = s.profil!;
      expect(p.verzeichnung, [1.03, 0, -0.05, 0.02, 0]);
      expect(p.randabdunklung, [-0.5, -0.2, -0.1]);
      // Gleicher Sensor, 3:2: eine halbe Diagonale sind √(1 + 1,5²) halbe
      // kurze Seiten.
      expect(p.verzeichnungsmass, closeTo(math.sqrt(3.25), 1e-12));
      expect(p.farbquerfehlermass, closeTo(math.sqrt(3.25), 1e-12));
      expect(p.randabdunklungsmass, 1);
    });

    test('jeder Teil aus der bestpassenden Kalibrierung, die ihn hat', () {
      final s = db.suche(
        hersteller: 'Canon',
        modell: 'Canon EOS 7D',
        objektiv: 'EF24-105mm f/4L IS USM',
        brennweite: 24,
        blende: 4,
      );
      final p = s.profil!;
      // Verzeichnung von der APS-C-Kalibrierung …
      expect(p.verzeichnung, [1.014, 0, -0.02, 0.006, 0]);
      expect(
        p.verzeichnungsmass,
        closeTo(1.611 / 1.62 * math.sqrt(3.25), 1e-12),
      );
      // … Farbquerfehler und Randabdunklung vom Vollformat, dessen Mitte
      // die kleinere Kamera sieht.
      expect(p.rot.first, 1.001);
      expect(p.farbquerfehlermass, closeTo(1 / 1.62 * math.sqrt(3.25), 1e-12));
      expect(p.randabdunklungsmass, closeTo(1 / 1.62, 1e-12));
    });

    test('Micro Four Thirds: 4:3 in den Massen', () {
      final p = db
          .suche(
            hersteller: 'OM Digital Solutions',
            modell: 'OM-1',
            objektiv: 'OLYMPUS M.12-40mm F2.8',
            brennweite: 12,
            blende: 2.8,
          )
          .profil!;
      expect(p.verzeichnungsmass, closeTo(math.sqrt(1 + 16 / 9), 1e-12));
    });

    test('die Gründe, wenn es kein Profil gibt', () {
      Profilgrund grund(String? h, String? m, String? o, double? f) => db
          .suche(
            hersteller: h,
            modell: m,
            objektiv: o,
            brennweite: f,
            blende: 4,
          )
          .grund;
      expect(
        grund(null, null, 'EF24-105mm f/4L IS USM', 24),
        Profilgrund.keineAngaben,
      );
      expect(
        grund('Sony', 'ILCE-7M3', 'FE 24-70mm F2.8 GM', 24),
        Profilgrund.kameraUnbekannt,
      );
      expect(
        grund('Canon', 'Canon EOS 5D Mark III', 'EF 100mm f/2.8', 100),
        Profilgrund.objektivUnbekannt,
      );
      expect(
        grund('Canon', 'Canon EOS 5D Mark III', 'EF24-105mm f/4L IS USM', null),
        Profilgrund.keineBrennweite,
      );
      // Ohne Blende fehlt nur die Randabdunklung.
      final s = db.suche(
        hersteller: 'Canon',
        modell: 'Canon EOS 5D Mark III',
        objektiv: 'EF24-105mm f/4L IS USM',
        brennweite: 24,
        blende: null,
      );
      expect(s.gefunden, isTrue);
      expect(s.profil!.hatRandabdunklung, isFalse);
      expect(s.profil!.hatVerzeichnung, isTrue);
    });

    test('das Profil rechnet, was im Namen der Kalibrierung steht', () {
      final p = db
          .suche(
            hersteller: 'Canon',
            modell: 'Canon EOS 5D Mark III',
            objektiv: 'EF24-105mm f/4L IS USM',
            brennweite: 24,
            blende: 4,
          )
          .profil!;
      // Am Rand der langen Kante (eine halbe kurze Seite, in halben
      // Diagonalen 1/√3,25) steht ptlens bei R_u = 1: genau 1.
      expect(p.faktor(1 / math.sqrt(3.25)), closeTo(1, 1e-12));
      // In der Ecke R_u = √3,25.
      final r = math.sqrt(3.25);
      expect(
        p.faktor(1),
        closeTo(0.02 * r * r * r - 0.05 * r * r + 1.03, 1e-12),
      );
      expect(p.durchlass(1), closeTo(1 - 0.5 - 0.2 - 0.1, 1e-12));
    });
  });

  test('ein Profil ist ein Objektivprofil wie jedes andere', () {
    final p = objektiv('Canon EF 24-105mm f/4L IS USM', 1).profil(
      kamera: db.findeKamera('Canon', 'Canon EOS 5D Mark III')!,
      brennweite: 105,
      blende: 4,
    )!;
    expect(p, isA<Objektivprofil>());
    expect(p.hatProfil, isTrue);
    expect(p.ohneVerzeichnung().hatVerzeichnung, isFalse);
    expect(p.ohneVerzeichnung().hatRandabdunklung, isTrue);
    expect(p.ohneProfil().hatProfil, isFalse);
  });
}
