// Der Umzug von früheren Kennungen: com.example.… auf
// de.dasevo.photovault (3.20), am Mac weiter auf de.dasevo.photovault.mac
// (3.71, #509).
//
// An der Kennung hängt auf allen drei Plattformen der Datenordner. Ohne
// diesen Umzug stünde jeder bisherige Nutzer nach dem Update vor einer
// leeren App, während seine Bibliothek unauffindbar daneben liegt.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/library_location.dart';

void main() {
  group('Ableitung des früheren Ordners', () {
    String? frueher(String pfad, String plattform) =>
        LibraryLocation.fruehererSupportordner(pfad, plattform: plattform);

    test('macOS: Container und Ordner darin', () {
      expect(
        frueher(
          '/Users/x/Library/Containers/de.dasevo.photovault/Data/Library/'
              'Application Support/de.dasevo.photovault',
          'macos',
        ),
        '/Users/x/Library/Containers/com.example.photoVault/Data/Library/'
        'Application Support/com.example.photoVault',
      );
    });

    test('macOS: die Testvariante zieht aus der alten Testvariante um', () {
      expect(
        frueher(
          '/Users/x/Library/Containers/de.dasevo.photovault.test/Data/'
              'Library/Application Support/de.dasevo.photovault.test',
          'macos',
        ),
        '/Users/x/Library/Containers/com.example.photoVault.test/Data/'
        'Library/Application Support/com.example.photoVault.test',
      );
    });

    test('macOS: die Mac-Kennung zieht aus de.dasevo.photovault um, '
        'notfalls aus com.example.photoVault (#509)', () {
      expect(
        LibraryLocation.fruehereSupportordner(
          '/Users/x/Library/Containers/de.dasevo.photovault.mac/Data/Library/'
          'Application Support/de.dasevo.photovault.mac',
          plattform: 'macos',
        ),
        [
          '/Users/x/Library/Containers/de.dasevo.photovault/Data/Library/'
              'Application Support/de.dasevo.photovault',
          '/Users/x/Library/Containers/com.example.photoVault/Data/Library/'
              'Application Support/com.example.photoVault',
        ],
      );
      expect(
        LibraryLocation.fruehereSupportordner(
          '/Users/x/Library/Containers/de.dasevo.photovault.mac.test/Data/'
          'Library/Application Support/de.dasevo.photovault.mac.test',
          plattform: 'macos',
        ),
        [
          '/Users/x/Library/Containers/de.dasevo.photovault.test/Data/'
              'Library/Application Support/de.dasevo.photovault.test',
          '/Users/x/Library/Containers/com.example.photoVault.test/Data/'
              'Library/Application Support/com.example.photoVault.test',
        ],
      );
    });

    test('Linux und Windows: nur eine Stufe, die Kette endet dort', () {
      expect(
        LibraryLocation.fruehereSupportordner(
          '/home/x/.var/app/de.dasevo.photovault/data/de.dasevo.photovault',
          plattform: 'linux',
        ),
        [
          '/home/x/.var/app/com.example.PhotoVault/data/'
              'com.example.photo_vault',
        ],
      );
      expect(
        LibraryLocation.fruehereSupportordner(
          r'C:\Users\x\AppData\Roaming\de.dasevo\photovault',
          plattform: 'windows',
        ),
        [r'C:\Users\x\AppData\Roaming\com.example\photo_vault'],
      );
      expect(
        LibraryLocation.fruehereSupportordner(
          '/Users/x/Library/Containers/de.dasevo.photovault.e2e3/Data',
          plattform: 'macos',
        ),
        isEmpty,
      );
    });

    test('Windows: CompanyName und ProductName', () {
      expect(
        frueher(r'C:\Users\x\AppData\Roaming\de.dasevo\photovault', 'windows'),
        r'C:\Users\x\AppData\Roaming\com.example\photo_vault',
      );
    });

    test('Windows: auch im Paketbehälter, und ohne Rücksicht auf Gross- '
        'und Kleinschreibung', () {
      expect(
        frueher(
          r'C:\Users\x\AppData\Local\Packages\PV_abc\LocalCache\Roaming'
              r'\De.Dasevo\PhotoVault',
          'windows',
        ),
        r'C:\Users\x\AppData\Local\Packages\PV_abc\LocalCache\Roaming'
        r'\com.example\photo_vault',
      );
    });

    test('Linux: ausgepackt', () {
      expect(
        frueher('/home/x/.local/share/de.dasevo.photovault', 'linux'),
        '/home/x/.local/share/com.example.photo_vault',
      );
    });

    test('Linux: im Flatpak hiessen Behälter und Programm verschieden', () {
      expect(
        frueher(
          '/home/x/.var/app/de.dasevo.photovault/data/'
              'de.dasevo.photovault',
          'linux',
        ),
        '/home/x/.var/app/com.example.PhotoVault/data/com.example.photo_vault',
      );
    });

    test('ein fremder Pfad ergibt null', () {
      expect(frueher('/home/x/.local/share/irgendwas', 'linux'), isNull);
      expect(
        frueher(r'C:\Users\x\AppData\Roaming\de.dasevo\famio', 'windows'),
        isNull,
      );
      expect(
        frueher(
          '/Users/x/Library/Application Support/de.dasevo.famio',
          'macos',
        ),
        isNull,
      );
    });
  });

  group('Übernahme', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('pv_kennung'));
    tearDown(() => tmp.deleteSync(recursive: true));

    Directory ordner(String name) => Directory(p.join(tmp.path, name));
    Directory mitDaten(String name) {
      final d = ordner(name)..createSync(recursive: true);
      File(p.join(d.path, 'library.sqlite')).writeAsStringSync('db');
      Directory(
        p.join(d.path, 'library', 'originals'),
      ).createSync(recursive: true);
      File(
        p.join(d.path, 'library', 'originals', 'a.jpg'),
      ).writeAsStringSync('bild');
      return d;
    }

    test('die Daten werden umbenannt, nicht kopiert', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');

      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        alt,
      ]);

      expect(gewaehlt.path, neu.path);
      expect(
        File(
          p.join(neu.path, 'library', 'originals', 'a.jpg'),
        ).readAsStringSync(),
        'bild',
      );
      expect(
        alt.existsSync(),
        isFalse,
        reason: 'umbenannt, also keine zweite Kopie',
      );
    });

    test('ein leerer neuer Ordner steht dem Umzug nicht im Weg', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault')..createSync(recursive: true);

      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        alt,
      ]);
      expect(gewaehlt.path, neu.path);
      expect(File(p.join(neu.path, 'library.sqlite')).existsSync(), isTrue);
    });

    test('hat der neue Ort schon Daten, wird nichts angefasst', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = mitDaten('neu/PhotoVault');

      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        alt,
      ]);
      expect(gewaehlt.path, neu.path);
      expect(alt.existsSync(), isTrue);
    });

    test('ohne Umbenennen arbeitet die App am alten Ort weiter', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');

      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        alt,
      ], umbenennen: false);
      expect(gewaehlt.path, alt.path);
      expect(neu.existsSync(), isFalse);
    });

    test(
      'steht im neuen Ordner etwas anderes, bleibt es beim alten Ort',
      () async {
        // Etwa ein angefangener Geodaten-Download: kein Datenbestand, aber
        // auch nichts, was man wegwerfen dürfte.
        final alt = mitDaten('alt/PhotoVault');
        final neu = ordner('neu/PhotoVault');
        Directory(p.join(neu.path, 'geodata')).createSync(recursive: true);

        final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
          alt,
        ]);
        expect(gewaehlt.path, alt.path);
        expect(Directory(p.join(neu.path, 'geodata')).existsSync(), isTrue);
        expect(File(p.join(alt.path, 'library.sqlite')).existsSync(), isTrue);
      },
    );

    test('ohne frühere Daten bleibt es beim neuen Ort', () async {
      final neu = ordner('neu/PhotoVault');
      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        ordner('gibtsnicht'),
      ]);
      expect(gewaehlt.path, neu.path);
    });
  });

  // #510: Den Container einer anders signierten App lässt macOS abfragen,
  // aber nicht öffnen. Nachgestellt mit Dateirechten: Der alte Ordner ist
  // nicht lesbar (000), und dorthin, wo der neue hin soll, darf nicht
  // geschrieben werden (555) – das Umbenennen scheitert also wie in der
  // Sandbox, und `exists()` sieht den alten Ordner trotzdem.
  group('Gesperrte frühere Daten (#510)', () {
    late Directory tmp;
    final gesperrt = <String>[];
    setUp(() => tmp = Directory.systemTemp.createTempSync('pv_sperre'));
    tearDown(() {
      for (final pfad in gesperrt) {
        Process.runSync('chmod', ['755', pfad]);
      }
      gesperrt.clear();
      tmp.deleteSync(recursive: true);
    });

    Directory ordner(String name) => Directory(p.join(tmp.path, name));
    Directory mitDaten(String name) {
      final d = ordner(name)..createSync(recursive: true);
      File(p.join(d.path, 'location.json')).writeAsStringSync('{}');
      File(p.join(d.path, 'library.sqlite')).writeAsStringSync('db');
      return d;
    }

    void sperre(Directory d, String modus) {
      Process.runSync('chmod', [modus, d.path]);
      gesperrt.add(d.path);
    }

    test('wie in der Sandbox: Einträge abfragbar, aber nichts zu öffnen – '
        'kein Weiterarbeiten am alten Ort, sondern die Frage', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neuEltern = ordner('neu')..createSync();
      final neu = Directory(p.join(neuEltern.path, 'PhotoVault'));
      for (final name in ['location.json', 'library.sqlite']) {
        Process.runSync('chmod', ['000', p.join(alt.path, name)]);
      }
      sperre(alt, '111');
      sperre(neuEltern, '555');
      expect(
        File(p.join(alt.path, 'location.json')).existsSync(),
        isTrue,
        reason: 'stat geht weiter',
      );

      await expectLater(
        LibraryLocation.uebernimmFruehereKennung(neu, [alt]),
        throwsA(
          isA<FruehereDatenGesperrt>()
              .having((e) => e.alt.path, 'alt', alt.path)
              .having((e) => e.neu.path, 'neu', neu.path),
        ),
      );
      expect(neu.existsSync(), isFalse, reason: 'nichts angelegt');
    }, skip: Platform.isWindows);

    test('nicht einmal durchsuchbar: ebenfalls die Frage', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neuEltern = ordner('neu')..createSync();
      final neu = Directory(p.join(neuEltern.path, 'PhotoVault'));
      sperre(alt, '000');
      sperre(neuEltern, '555');
      expect(alt.existsSync(), isTrue, reason: 'stat geht weiter');

      await expectLater(
        LibraryLocation.uebernimmFruehereKennung(neu, [alt]),
        throwsA(
          isA<FruehereDatenGesperrt>()
              .having((e) => e.alt.path, 'alt', alt.path)
              .having((e) => e.neu.path, 'neu', neu.path),
        ),
      );
      expect(neu.existsSync(), isFalse, reason: 'nichts angelegt');
    }, skip: Platform.isWindows);

    test(
      'lesbar, aber nicht umbenennbar: weiter am alten Ort wie bisher',
      () async {
        final alt = mitDaten('alt/PhotoVault');
        final neuEltern = ordner('neu')..createSync();
        final neu = Directory(p.join(neuEltern.path, 'PhotoVault'));
        sperre(neuEltern, '555');

        final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
          alt,
        ]);
        expect(gewaehlt.path, alt.path);
      },
      skip: Platform.isWindows,
    );

    test('nach der Freigabe des alten Ordners wird umbenannt', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      final s = FruehereDatenGesperrt(alt, neu);

      expect(
        await LibraryLocation.uebernimmNachFreigabe(s, alt.path),
        Freigabeergebnis.uebernommen,
      );
      expect(alt.existsSync(), isFalse);
      expect(File(p.join(neu.path, 'library.sqlite')).readAsStringSync(), 'db');
    });

    test('ein Ordner darüber gibt den alten mit frei', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      expect(
        await LibraryLocation.uebernimmNachFreigabe(
          FruehereDatenGesperrt(alt, neu),
          alt.parent.path,
        ),
        Freigabeergebnis.uebernommen,
      );
      expect(File(p.join(neu.path, 'location.json')).existsSync(), isTrue);
    });

    test('ein anderer Ordner gibt den alten nicht frei', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      final s = FruehereDatenGesperrt(alt, neu);
      Directory(p.join(alt.path, 'library')).createSync();

      for (final gewaehlt in [
        p.join(alt.path, 'library'),
        ordner('daneben').path,
        '${alt.path}2',
      ]) {
        expect(
          await LibraryLocation.uebernimmNachFreigabe(s, gewaehlt),
          Freigabeergebnis.andererOrdner,
          reason: gewaehlt,
        );
      }
      expect(alt.existsSync(), isTrue);
      expect(neu.existsSync(), isFalse);
    });

    test('Reste ohne Bibliothek im neuen Ordner kommen beiseite', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      Directory(p.join(neu.path, 'geodata')).createSync(recursive: true);

      expect(
        await LibraryLocation.uebernimmNachFreigabe(
          FruehereDatenGesperrt(alt, neu),
          alt.path,
        ),
        Freigabeergebnis.uebernommen,
      );
      expect(File(p.join(neu.path, 'library.sqlite')).existsSync(), isTrue);
      final beiseite = neu.parent
          .listSync()
          .where((e) => p.basename(e.path).startsWith('PhotoVault.vorher-'))
          .toList();
      expect(beiseite, hasLength(1));
      expect(
        Directory(p.join(beiseite.single.path, 'geodata')).existsSync(),
        isTrue,
      );
    });

    test('MSIX ohne Umbenennen: keine Frage, denn die Freigabe führte ins '
        'Paket – es bleibt beim Fehler', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      sperre(alt, '000');
      await expectLater(
        LibraryLocation.uebernimmFruehereKennung(neu, [alt], umbenennen: false),
        throwsA(isA<FileSystemException>()),
      );
    }, skip: Platform.isWindows);

    test('nach dem Umzug zeigen Einträge im alten Datenordner auf den neuen, '
        'externe bleiben', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      final kopie = p.join(alt.path, 'verbunden', 'Familie');
      File(p.join(alt.path, 'location.json')).writeAsStringSync(
        jsonEncode({
          'aktiv': kopie,
          'bibliotheken': [
            {'path': kopie, 'token': null, 'name': 'Familie'},
            {'path': '/Volumes/Platte/Fotos', 'token': 'x', 'name': 'Platte'},
          ],
        }),
      );

      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        alt,
      ]);
      expect(gewaehlt.path, neu.path);
      final json =
          jsonDecode(File(p.join(neu.path, 'location.json')).readAsStringSync())
              as Map<String, dynamic>;
      final erwartet = p.join(neu.path, 'verbunden', 'Familie');
      expect(json['aktiv'], erwartet);
      final liste = json['bibliotheken'] as List;
      expect(liste[0]['path'], erwartet);
      expect(liste[0]['name'], 'Familie');
      expect(liste[1]['path'], '/Volumes/Platte/Fotos');
      expect(liste[1]['token'], 'x');
    });

    test('auch nach der Freigabe und im alten Format {path, token}', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      File(
        p.join(alt.path, 'location.json'),
      ).writeAsStringSync(jsonEncode({'path': alt.path, 'token': null}));

      expect(
        await LibraryLocation.uebernimmNachFreigabe(
          FruehereDatenGesperrt(alt, neu),
          alt.path,
        ),
        Freigabeergebnis.uebernommen,
      );
      final json = jsonDecode(
        File(p.join(neu.path, 'location.json')).readAsStringSync(),
      );
      expect(json['path'], neu.path);
    });

    test('eine unlesbare location.json hält den Umzug nicht auf', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');
      File(p.join(alt.path, 'location.json')).writeAsStringSync('{kaputt');
      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        alt,
      ]);
      expect(gewaehlt.path, neu.path);
      expect(
        File(p.join(neu.path, 'location.json')).readAsStringSync(),
        '{kaputt',
      );
    });

    test('nach dem bewussten Neubeginn fragt der Start nicht wieder, und '
        'die alten Daten bleiben unberührt', () async {
      final alt = mitDaten('alt/PhotoVault');
      final neu = ordner('neu/PhotoVault');

      await LibraryLocation.verzichteAufFruehereDaten(
        FruehereDatenGesperrt(alt, neu),
      );
      final gewaehlt = await LibraryLocation.uebernimmFruehereKennung(neu, [
        alt,
      ]);
      expect(gewaehlt.path, neu.path);
      expect(File(p.join(alt.path, 'library.sqlite')).existsSync(), isTrue);
      expect(File(p.join(neu.path, 'library.sqlite')).existsSync(), isFalse);
    });
  });

  group('Die Tabelle passt zu den Plattformdateien', () {
    // Ändert jemand eine Kennung, ohne die Tabelle nachzuziehen, fände
    // der erste Start die alten Daten nicht. Diese Prüfungen lesen die
    // Kennung dort, wo sie wirklich gesetzt wird.
    test('macOS: beide Bundle-Kennungen haben eine Herkunft, und die '
        'Entitlements erlauben deren Container', () {
      final xcconfig = File(
        'macos/Runner/Configs/AppInfo.xcconfig',
      ).readAsStringSync();
      final kennungen = RegExp(
        r'^PRODUCT_BUNDLE_IDENTIFIER(?:\[[^\]]*\])? = (\S+)',
        multiLine: true,
      ).allMatches(xcconfig).map((m) => m.group(1)!).toSet();
      expect(kennungen, {
        'de.dasevo.photovault.mac',
        'de.dasevo.photovault.mac.test',
      });
      final freigaben = {
        'de.dasevo.photovault.mac': 'macos/Runner/Release.entitlements',
        'de.dasevo.photovault.mac.test':
            'macos/Runner/DebugProfile.entitlements',
      };
      for (final k in kennungen) {
        final frueher = LibraryLocation.fruehereSupportordner(
          '/Users/x/Library/Containers/$k/Data/Library/Application Support/$k',
          plattform: 'macos',
        );
        expect(frueher, hasLength(2), reason: k);
        for (final f in frueher) {
          final alt = RegExp(r'Containers/([^/]+)/').firstMatch(f)!.group(1);
          expect(
            File(freigaben[k]!).readAsStringSync(),
            contains('<string>/Library/Containers/$alt/</string>'),
            reason:
                'ohne die Ausnahme darf die Sandbox den alten Container '
                '$alt nicht lesen',
          );
        }
      }
    });

    test('Linux: GTK- und Flatpak-Kennung', () {
      final cmake = File('linux/CMakeLists.txt').readAsStringSync();
      final gtk = RegExp(
        r'set\(APPLICATION_ID "([^"]+)"\)',
      ).firstMatch(cmake)!.group(1)!;
      final plan = File('packaging/flatpak/$gtk.yml').readAsStringSync();
      final flatpak = RegExp(
        r'^app-id: (\S+)',
        multiLine: true,
      ).firstMatch(plan)!.group(1)!;
      final frueher = LibraryLocation.fruehererSupportordner(
        '/home/x/.var/app/$flatpak/data/$gtk',
        plattform: 'linux',
      )!;
      final alterBehaelter = RegExp(
        r'\.var/app/([^/]+)/',
      ).firstMatch(frueher)!.group(1);
      expect(
        plan,
        contains('--filesystem=~/.var/app/$alterBehaelter\n'),
        reason:
            'ohne die Freigabe ist der alte Behälter im Sandkasten '
            'nicht vorhanden',
      );
    });

    test('Windows: CompanyName und ProductName', () {
      final rc = File('windows/runner/Runner.rc').readAsStringSync();
      String wert(String name) =>
          RegExp('VALUE "$name", "([^"]+)"').firstMatch(rc)!.group(1)!;
      expect(
        LibraryLocation.fruehererSupportordner(
          'C:\\Users\\x\\AppData\\Roaming\\${wert('CompanyName')}'
          '\\${wert('ProductName')}',
          plattform: 'windows',
        ),
        isNotNull,
      );
    });
  });
}
