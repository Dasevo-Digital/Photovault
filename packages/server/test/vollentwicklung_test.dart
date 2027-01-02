import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/objektivprofil.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:photo_vault_server/src/fassungen_aufraeumen.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// „JPEG – volle Grösse“ eines entwickelten Fotos, aus dem Original
/// gerechnet (#793).
///
/// Bis 3.91 bekamen Browser und Handy dafür die gespeicherte Entwicklung
/// mit höchstens 4096 Punkten. Die Originale hier sind klein und
/// künstlich: 5000 Punkte breit (mehr als die gespeicherte Fassung), aber
/// nur wenige hoch.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late _Wandler wandler;
  late _Zwischenbilder zwischen;
  late Handler api;
  late String token;
  late Bibliothek b;

  /// Die Breite der Originale: mehr als die 4096 der gespeicherten Fassung.
  const breite = 5000, hoehe = 6;

  Handler baue({
    Duration frist = const Duration(minutes: 1),
    int hoechstensPunkte = 120 * 1000 * 1000,
    Future<Objektivprofil?> Function(AssetData, File)? objektivprofil,
  }) => baueApi(
    konten: konten,
    bibliotheken: bibliotheken,
    vollentwicklungen: Vollentwicklungen(
      helfer: 2,
      frist: frist,
      hoechstensPunkte: hoechstensPunkte,
      zwischenbild: zwischen.wandle,
      objektivprofil: objektivprofil,
    ),
  );

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_vollentwicklung_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 5)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    wandler = _Wandler();
    zwischen = _Zwischenbilder();
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      bildwerkzeuge: wandler,
      ruhe: const Duration(hours: 1),
    );
    api = baue();
    final konto = await konten.legeAn('konto', 'ein langes passwort');
    token = konten.meldeAn(konto.id, 'Telefon', 'x').token;
    b = (await bibliotheken.fuer(konto.id)).bibliothek;
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  Future<Response> jpeg(String id, [String abfrage = '']) async => api(
    Request(
      'GET',
      Uri.parse('http://server/api/v1/aufnahmen/$id/jpeg$abfrage'),
      headers: {'authorization': 'Bearer $token'},
    ),
  );

  Future<Uint8List> inhalt(Response r) async =>
      Uint8List.fromList(await r.read().expand((x) => x).toList());

  Future<Map<String, Object?>> json(Response r) async =>
      jsonDecode(await r.readAsString()) as Map<String, Object?>;

  /// Ein graues Original als PNG (ohne Verluste, damit sich die Helligkeit
  /// nachrechnen lässt) samt gespeicherter Entwicklung und Einstellungen.
  Future<String> entwickelt(
    String id, {
    String endung = 'png',
    List<int>? bytes,
    int w = breite,
    int h = hoehe,
    double belichtung = 1,
    String? farbtabelle,
    bool einstellungen = true,
  }) async {
    final relativ = 'originals/$id.$endung';
    final datei = b.pfade.absolute(relativ);
    await datei.parent.create(recursive: true);
    final grau = img.Image(width: w, height: h)
      ..clear(img.ColorRgb8(64, 64, 64));
    await datei.writeAsBytes(bytes ?? img.encodePng(grau));
    final gespeichert = 'developed/$id.jpg';
    await b.pfade.absolute(gespeichert).parent.create(recursive: true);
    await b.pfade.absolute(gespeichert).writeAsBytes([1, 2, 3]);
    await b.db
        .into(b.db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            originalFileName: 'IMG_$id.$endung',
            relativePath: relativ,
            checksum: 'c_$id',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026, 10, 1),
            importedAt: DateTime(2026, 10, 1),
            widthPx: Value(w),
            heightPx: Value(h),
            developedRelativePath: Value(gespeichert),
          ),
        );
    if (einstellungen) {
      await b.db
          .into(b.db.developSettings)
          .insert(
            DevelopSettingsCompanion.insert(
              assetId: id,
              exposure: Value(belichtung),
              lutPath: Value(farbtabelle),
              updatedAt: DateTime(2026, 10, 2),
            ),
          );
    }
    return id;
  }

  Future<void> maske(String id, String relativ, {double belichtung = -1}) => b
      .db
      .into(b.db.developMasks)
      .insert(
        DevelopMasksCompanion.insert(
          assetId: id,
          maskRelativePath: relativ,
          label: 'Himmel',
          exposure: Value(belichtung),
          createdAt: DateTime(2026, 10, 2),
        ),
      );

  List<File> abgelegt() {
    final d = Vollentwicklungen.ordnerIn(b.ordner);
    if (!d.existsSync()) return const [];
    return d.listSync().whereType<File>().toList();
  }

  /// Fragt nach, bis die Rechnung durch ist, und gibt die letzte Antwort.
  Future<Map<String, Object?>> warte(String id) async {
    for (var i = 0; i < 600; i++) {
      final r = await jpeg(id, '?entwicklung=voll&pruefen=1');
      final d = await json(r);
      if (r.statusCode == 200) return d;
      expect(r.statusCode, 202);
      expect(d['bereit'], isFalse);
      expect(d['fortschritt'], inInclusiveRange(0, 1));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    fail('die Rechnung wurde nicht fertig');
  }

  test('der Server sagt, dass er es kann', () async {
    final r = await api(
      Request('GET', Uri.parse('http://server/api/v1/zustand')),
    );
    final funktionen = (await json(r))['funktionen']! as Map;
    expect(funktionen['entwicklungVoll'], 1);
  });

  test(
    'volle Grösse aus dem Original, mit den Reglern, einmal gerechnet',
    () async {
      await entwickelt('a');

      final erst = await jpeg('a', '?entwicklung=voll&pruefen=1');
      expect(erst.statusCode, 202, reason: 'angestossen, noch nicht fertig');
      expect(erst.headers['cache-control'], 'no-store');
      expect(await warte('a'), {'bereit': true, 'entwicklung': 'original'});

      final r = await jpeg('a', '?entwicklung=voll');
      expect(r.statusCode, 200);
      expect(r.headers['x-pv-entwicklung'], 'original');
      expect(r.headers['x-pv-entwicklung-grund'], isNull);
      expect(r.headers['content-disposition'], contains('IMG_a.jpg'));
      final bild = img.decodeJpg(await inhalt(r))!;
      expect((bild.width, bild.height), (breite, hoehe));
      // Eine Blende heller: 64 (sRGB) wird zu gut 88.
      final mitte = bild.getPixel(breite ~/ 2, hoehe ~/ 2);
      expect(mitte.r, inInclusiveRange(86, 90));
      expect(
        wandler.versuche,
        0,
        reason: 'die gespeicherte Fassung bleibt aus',
      );

      // Noch einmal: dieselbe Datei, nicht neu gerechnet.
      final datei = abgelegt().single;
      final stand = datei.lastModifiedSync();
      expect((await jpeg('a', '?entwicklung=voll')).statusCode, 200);
      expect(abgelegt().single.path, datei.path);
      expect(abgelegt().single.lastModifiedSync(), stand);
    },
  );

  test('ohne Nachfrage wartet die Anfrage auf das Ergebnis', () async {
    await entwickelt('a');
    final r = await jpeg('a', '?entwicklung=voll');
    expect(r.headers['x-pv-entwicklung'], 'original');
    expect(img.decodeJpg(await inhalt(r))!.width, breite);
  });

  test('neue Regler oder ein neues Original rechnen neu; die alte Datei '
      'geht', () async {
    await entwickelt('a');
    await warte('a');
    final erste = abgelegt().single;

    await (b.db.update(b.db.developSettings)
          ..where((t) => t.assetId.equals('a')))
        .write(const DevelopSettingsCompanion(exposure: Value(-1)));
    expect((await warte('a'))['entwicklung'], 'original');
    final zweite = abgelegt().single;
    expect(zweite.path, isNot(erste.path));
    final dunkel = img.decodeJpg(
      await inhalt(await jpeg('a', '?entwicklung=voll')),
    )!;
    expect(dunkel.getPixel(10, 2).r, lessThan(64));

    // Nur der Zeitpunkt der Einstellungen ändert sich (Neu-Rendern): bleibt.
    await (b.db.update(b.db.developSettings)
          ..where((t) => t.assetId.equals('a')))
        .write(DevelopSettingsCompanion(updatedAt: Value(DateTime(2026, 11))));
    expect((await warte('a'))['entwicklung'], 'original');
    expect(abgelegt().single.path, zweite.path);

    await b.pfade
        .absolute('originals/a.png')
        .setLastModified(DateTime.now().add(const Duration(minutes: 1)));
    expect((await warte('a'))['entwicklung'], 'original');
    expect(abgelegt().single.path, isNot(zweite.path));
  });

  test('ältere Apps ohne die Angabe bekommen wie bisher die gespeicherte '
      'Fassung', () async {
    await entwickelt('a');
    final r = await jpeg('a');
    expect(r.statusCode, 200);
    expect(r.headers['x-pv-entwicklung'], isNull);
    expect(img.decodeJpg(await inhalt(r))!.width, 40, reason: 'gewandelt');
    expect(wandler.versuche, 1);
    expect(abgelegt(), isEmpty);

    // Eine kleinere Grösse auch mit der Angabe: Dafür reicht die
    // gespeicherte.
    final klein = await jpeg('a', '?kante=2048&entwicklung=voll&pruefen=1');
    expect(klein.statusCode, 200);
    expect(klein.headers['content-type'], 'image/jpeg');
    expect(abgelegt(), isEmpty);
  });

  test(
    'nichts aus dem Original: unentwickelt, restauriert oder klein genug',
    () async {
      // Die gespeicherte Fassung ist schon so gross wie das Original.
      await entwickelt('k', w: 3000);
      expect(await warte('k'), {'bereit': true});
      final r = await jpeg('k', '?entwicklung=voll');
      expect(r.headers['x-pv-entwicklung'], isNull);
      expect(abgelegt(), isEmpty);

      await entwickelt('r');
      await (b.db.update(b.db.assets)..where((t) => t.id.equals('r'))).write(
        const AssetsCompanion(restoredRelativePath: Value('restored/r.jpg')),
      );
      expect(await warte('r'), {'bereit': true});
    },
  );

  group('fällt auf die gespeicherte Fassung zurück und sagt warum', () {
    Future<void> gespeichert(String id, String grund) async {
      expect(await warte(id), {
        'bereit': true,
        'entwicklung': 'gespeichert',
        'grund': grund,
      });
      final r = await jpeg(id, '?entwicklung=voll');
      expect(r.statusCode, 200);
      expect(r.headers['x-pv-entwicklung'], 'gespeichert');
      expect(r.headers['x-pv-entwicklung-grund'], grund);
      expect(img.decodeJpg(await inhalt(r))!.width, 40, reason: 'gewandelt');
    }

    test('eine Maske fehlt', () async {
      await entwickelt('m');
      await maske('m', 'masks/m/fehlt.png');
      await gespeichert('m', Vollentwicklungen.maskeFehlt);
      // Ein zweites Mal wird nicht neu versucht.
      expect(
        (await json(await jpeg('m', '?entwicklung=voll&pruefen=1')))['grund'],
        Vollentwicklungen.maskeFehlt,
      );
    });

    test('die Farbtabelle fehlt', () async {
      await entwickelt('l', farbtabelle: 'luts/film.cube');
      await gespeichert('l', Vollentwicklungen.farbtabelleFehlt);
    });

    test('das Original fehlt', () async {
      await entwickelt('o');
      await b.pfade.absolute('originals/o.png').delete();
      await gespeichert('o', Vollentwicklungen.originalFehlt);
    });

    test('das Original ist nicht lesbar', () async {
      await entwickelt('x', bytes: List.filled(500, 7));
      await gespeichert('x', Vollentwicklungen.nichtLesbar);
    });

    test('ein RAW, das sich nicht wandeln lässt', () async {
      await entwickelt('d', endung: 'dng', bytes: List.filled(500, 7));
      zwischen.liefert = false;
      await gespeichert('d', Vollentwicklungen.nichtLesbar);
    });

    test('nicht aus den Reglern (etwa darktable)', () async {
      await entwickelt('t', belichtung: 0);
      await gespeichert('t', Vollentwicklungen.fremd);
      await entwickelt('u', einstellungen: false);
      await gespeichert('u', Vollentwicklungen.fremd);
    });

    test('zu gross', () async {
      api = baue(hoechstensPunkte: breite * hoehe - 1);
      await entwickelt('g');
      await gespeichert('g', Vollentwicklungen.zuGross);
    });

    test('die Zeit ist um', () async {
      api = baue(frist: Duration.zero);
      await entwickelt('z');
      await gespeichert('z', Vollentwicklungen.zeit);
    });
  });

  test('eine Maske wirkt nur, wo sie weiss ist', () async {
    await entwickelt('m', belichtung: 0.5);
    // Links weiss, rechts schwarz.
    final m = img.Image(width: breite, height: hoehe, numChannels: 1);
    for (var y = 0; y < hoehe; y++) {
      for (var x = 0; x < breite; x++) {
        m.setPixelR(x, y, x < breite ~/ 2 ? 255 : 0);
      }
    }
    final datei = b.pfade.absolute('masks/m/himmel.png');
    await datei.parent.create(recursive: true);
    await datei.writeAsBytes(img.encodePng(m));
    await maske('m', 'masks/m/himmel.png', belichtung: -1.5);

    expect((await warte('m'))['entwicklung'], 'original');
    final bild = img.decodeJpg(
      await inhalt(await jpeg('m', '?entwicklung=voll')),
    )!;
    final links = bild.getPixel(100, 3).r, rechts = bild.getPixel(4900, 3).r;
    expect(links, lessThan(64), reason: 'Maske: eine Blende dunkler');
    expect(rechts, greaterThan(64), reason: 'nur die halbe Blende heller');
  });

  test(
    'ein RAW geht durch den Wandler, mit dessen Objektivkorrektur',
    () async {
      await entwickelt('d', endung: 'dng', bytes: List.filled(500, 7));
      expect((await warte('d'))['entwicklung'], 'original');
      expect(zwischen.auftraege, [(name: 'd.dng', objektivkorrektur: true)]);
      final bild = img.decodeJpg(
        await inhalt(await jpeg('d', '?entwicklung=voll')),
      )!;
      expect(bild.width, breite);
    },
  );

  group('Objektivprofil (#792)', () {
    // Das Objektiv verlor am Rand 40 % des Lichts; die Korrektur hellt
    // dort auf.
    const profil = Objektivprofil(randabdunklung: [-0.4, 0, 0]);
    late List<String> gefragt;
    Objektivprofil? liefert;

    setUp(() {
      gefragt = [];
      liefert = profil;
      api = baue(
        objektivprofil: (a, original) async {
          gefragt.add(a.id);
          return liefert;
        },
      );
    });

    Future<void> regler(String id, DevelopSettingsCompanion werte) =>
        (b.db.update(
          b.db.developSettings,
        )..where((t) => t.assetId.equals(id))).write(werte);

    Future<(int, int)> randUndMitte(String id) async {
      expect((await warte(id))['entwicklung'], 'original');
      final bild = img.decodeJpg(
        await inhalt(await jpeg(id, '?entwicklung=voll')),
      )!;
      return (
        bild.getPixel(0, 3).r.toInt(),
        bild.getPixel(breite ~/ 2, 3).r.toInt(),
      );
    }

    test(
      'ein RAW wird am Rand aufgehellt; ohne Profil neu gerechnet',
      () async {
        await entwickelt('r', endung: 'dng', bytes: List.filled(500, 7));
        final (rand, mitte) = await randUndMitte('r');
        expect(rand, greaterThan(mitte + 10));
        expect(gefragt, contains('r'));
        final erste = abgelegt().single.path;

        // Ein anderes Profil (hier: keins) steht im Schlüssel.
        liefert = null;
        final (rand2, mitte2) = await randUndMitte('r');
        expect(abgelegt().single.path, isNot(erste));
        expect((rand2 - mitte2).abs(), lessThanOrEqualTo(2));
      },
    );

    test('ausgeschaltete Korrektur fragt nicht nach dem Profil; die '
        'Handregler wirken trotzdem', () async {
      await entwickelt('h', endung: 'dng', bytes: List.filled(500, 7));
      await regler(
        'h',
        const DevelopSettingsCompanion(
          lensCorrectionEnabled: Value(false),
          lensVignetting: Value(-1),
        ),
      );
      final (rand, mitte) = await randUndMitte('h');
      expect(gefragt, isEmpty);
      expect(rand, lessThan(mitte - 10));
    });

    test('neutrale Regler bleiben „fremd“, auch wenn ein Profil passt – '
        'nicht aber mit einem Handregler des Objektivs', () async {
      await entwickelt(
        't',
        endung: 'dng',
        bytes: List.filled(500, 7),
        belichtung: 0,
      );
      expect(await warte('t'), {
        'bereit': true,
        'entwicklung': 'gespeichert',
        'grund': Vollentwicklungen.fremd,
      });
      await entwickelt(
        'v',
        endung: 'dng',
        bytes: List.filled(500, 7),
        belichtung: 0,
      );
      await regler(
        'v',
        const DevelopSettingsCompanion(lensDistortion: Value(0.3)),
      );
      expect((await warte('v'))['entwicklung'], 'original');
    });
  });

  test('ein HEIC unter einem Videonamen geht mit der richtigen Endung an den '
      'Wandler', () async {
    await entwickelt('v', endung: 'mov', bytes: List.filled(500, 7));
    await (b.db.update(b.db.assets)..where((t) => t.id.equals('v'))).write(
      const AssetsCompanion(dateiformat: Value('heic')),
    );
    expect((await warte('v'))['entwicklung'], 'original');
    expect(zwischen.auftraege.single.name, 'quelle.heic');
  });

  test('der Browser fragt nach, zeigt den Fortschritt und sagt, warum es '
      'die gespeicherte Fassung wurde – in beiden Sprachen', () {
    final app = File('web/app.js').readAsStringSync();
    final texte = File('web/texte.js').readAsStringSync();
    expect(app, contains('?entwicklung=voll'));
    expect(app, contains("'&pruefen=1'"));
    expect(app, contains('g.kante === 0 ? ladeEntwickeltVoll(fotos)'));
    // Ein eigener Name: `ladeVoll` lädt im Betrachter die volle Auflösung,
    // und in einem Skript ohne Module überschriebe die zweite Funktion
    // dieses Namens die erste.
    for (final name in ['ladeEntwickeltVoll', 'entwickeltUrl', 'ladeEine']) {
      expect(
        RegExp('(function|const) $name\\b').allMatches(app),
        hasLength(1),
        reason: name,
      );
    }
    expect(RegExp(r'function ladeVoll\(').allMatches(app), hasLength(1));
    final beginn = app.indexOf('async function ladeEntwickeltVoll(fotos)');
    expect(beginn, isNot(-1));
    final rumpf = app.substring(beginn, app.indexOf('\n}\n', beginn));
    expect(rumpf, contains('d.fortschritt'));
    final gruende = RegExp(
      r'const GESPEICHERT_WEIL = \{([^}]*)\}',
    ).firstMatch(app)?[1];
    expect(gruende, isNotNull);
    final eintraege = {
      for (final m in RegExp(r"(\w+): '([^']+)'").allMatches(gruende!))
        m[1]!: m[2]!,
    };
    // Jeder Grund des Servers ausser dem allgemeinen Fehler.
    expect(
      eintraege.keys,
      unorderedEquals([
        Vollentwicklungen.maskeFehlt,
        Vollentwicklungen.farbtabelleFehlt,
        Vollentwicklungen.originalFehlt,
        Vollentwicklungen.nichtLesbar,
        Vollentwicklungen.zuGross,
        Vollentwicklungen.zeit,
        Vollentwicklungen.fremd,
      ]),
    );
    final woerter = [
      for (final m in RegExp(r"t\('([^']+)'").allMatches(rumpf)) m[1]!,
      ...eintraege.values,
      'Entwickelte Fotos rechnet der Server dafür aus dem Original – bei '
          'grossen Fotos kann das eine Weile dauern.',
    ];
    expect(woerter, hasLength(greaterThan(10)));
    for (final text in woerter) {
      expect(app, contains(text));
      expect(texte, contains("'$text':"), reason: 'Englisch für „$text“');
    }
  });

  test('das Aufräumen nimmt die Entwicklungen gelöschter und nicht mehr '
      'entwickelter Aufnahmen mit', () async {
    await entwickelt('a');
    await entwickelt('c');
    await warte('a');
    await warte('c');
    expect(abgelegt(), hasLength(2));

    expect(await raeumeFassungenAuf(b), 0);
    expect(abgelegt(), hasLength(2));

    await (b.db.update(b.db.assets)..where((t) => t.id.equals('c'))).write(
      const AssetsCompanion(developedRelativePath: Value(null)),
    );
    expect(await raeumeFassungenAuf(b), 1);
    expect(p.basename(abgelegt().single.path), startsWith('a-q90-'));

    await (b.db.delete(b.db.assets)..where((t) => t.id.equals('a'))).go();
    expect(await raeumeFassungenAuf(b), 1);
    expect(abgelegt(), isEmpty);
  });
}

/// Die gespeicherte Fassung, wie die Werkzeuge sie wandeln: 40 Punkte
/// breit, damit man sie erkennt.
class _Wandler extends KeineBildwerkzeuge {
  var versuche = 0;

  @override
  Future<Uint8List?> convertToJpegBytes(
    File file, {
    int? maxDimension = 2048,
    double quality = 0.9,
    bool objektivkorrektur = true,
  }) async {
    versuche++;
    return Uint8List.fromList(img.encodeJpg(img.Image(width: 40, height: 30)));
  }
}

/// Statt dcraw_emu und heif-dec: ein graues PNG in der Grösse der
/// Originale.
class _Zwischenbilder {
  final auftraege = <({String name, bool objektivkorrektur})>[];
  var liefert = true;

  Future<Uint8List?> wandle(
    File datei, {
    required bool objektivkorrektur,
  }) async {
    auftraege.add((
      name: p.basename(datei.path),
      objektivkorrektur: objektivkorrektur,
    ));
    if (!liefert) return null;
    final grau = img.Image(width: 5000, height: 6)
      ..clear(img.ColorRgb8(64, 64, 64));
    return img.encodePng(grau);
  }
}
