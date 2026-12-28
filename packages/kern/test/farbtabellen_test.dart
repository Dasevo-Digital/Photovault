import 'dart:convert';
import 'dart:io';

import 'package:kern/services/cube_lut.dart';
import 'package:kern/services/entwicklungswerte.dart';
import 'package:kern/services/farbtabellen.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// **Farbtabellen in einer Bibliothek, die mehrere Geräte teilen (#739).**
///
/// Eine gewählte `.cube`-Datei blieb auf dem Rechner, der sie gewählt
/// hatte; unter Windows stand ihr Pfad mit `\` in der Datenbank, und zwei
/// Tabellen gleichen Namens überschrieben einander.
void main() {
  const tabelle =
      'LUT_3D_SIZE 2\n'
      '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n';
  const andere =
      'TITLE "anders"\nLUT_3D_SIZE 2\n'
      '1 1 1\n0 1 1\n1 0 1\n0 0 1\n1 1 0\n0 1 0\n1 0 0\n0 0 0\n';

  late Directory wurzel;
  late StoragePaths paths;
  late List<String> abgelegt;

  setUp(() async {
    wurzel = await Directory.systemTemp.createTemp('pv_farbtabellen_');
    paths = await StoragePaths.forTesting(Directory(p.join(wurzel.path, 'l')));
    abgelegt = [];
    paths.ablege = (pfad) async => abgelegt.add(pfad);
  });

  tearDown(() => wurzel.delete(recursive: true));

  Future<File> quelle(String name, String inhalt) async {
    final f = File(p.join(wurzel.path, 'download', name));
    await f.parent.create(recursive: true);
    await f.writeAsString(inhalt);
    return f;
  }

  group('Der Pfad', () {
    test('steht mit / in der Datenbank, auf jedem System', () {
      expect(paths.lutRelativePath('Film.cube'), 'luts/Film.cube');
    });

    test('ein Pfad von einem Windows-Rechner wird umgestellt', () {
      // So entstand er bis 3.89 unter Windows.
      final alt = p.windows.join('luts', 'Film.cube');
      expect(alt, r'luts\Film.cube');
      expect(farbtabellenpfad(alt), 'luts/Film.cube');
      expect(farbtabellenpfad('luts/Film.cube'), 'luts/Film.cube');
      expect(farbtabellenpfad(null), isNull);
    });

    test('der Name in der Oberfläche kommt ohne Prüfsumme', () {
      expect(farbtabellenname('luts/Film-0123456789abcdef.cube'), 'Film');
      expect(farbtabellenname(r'luts\Film-0123456789abcdef.cube'), 'Film');
      // Eine Tabelle von vor 3.90 heisst, wie sie hiess.
      expect(farbtabellenname('luts/Film-2.cube'), 'Film-2');
    });
  });

  group('Der Dateiname', () {
    test('ein anderer Inhalt bekommt einen anderen Namen', () {
      final a = farbtabellenDateiname('Film.cube', utf8.encode(tabelle));
      final b = farbtabellenDateiname('Film.cube', utf8.encode(andere));
      final c = farbtabellenDateiname('film.cube', utf8.encode(andere));
      expect(a, isNot(b));
      expect(a.toLowerCase(), isNot(c.toLowerCase()));
      expect(a, matches(RegExp(r'^Film-[0-9a-f]{16}\.cube$')));
    });

    test('derselbe Inhalt behält seinen Namen', () {
      expect(
        farbtabellenDateiname('Film.cube', utf8.encode(tabelle)),
        farbtabellenDateiname('Film.cube', utf8.encode(tabelle)),
      );
    });

    test(
      'was unter Windows nicht in einem Namen stehen darf, wird ersetzt',
      () {
        // Ohne / und \\: Die trennen unter Windows schon den Pfad.
        final name = farbtabellenDateiname(
          'a*b?c"d<e>f|g\x01h.cube',
          utf8.encode(tabelle),
        );
        expect(name, startsWith('a_b_c_d_e_f_g_h-'));
        // Ein Name mit Punkt vorn wäre versteckt, und der Server nimmt ihn
        // nicht.
        expect(
          farbtabellenDateiname('.versteckt.cube', utf8.encode(tabelle)),
          startsWith('versteckt-'),
        );
        expect(
          farbtabellenDateiname(' .cube', utf8.encode(tabelle)),
          startsWith('lut-'),
        );
      },
    );
  });

  group('Das Übernehmen', () {
    test('kopiert in die Bibliothek und legt die Datei zum Server', () async {
      final r = await farbtabelleUebernehmen(
        paths,
        await quelle('Film.cube', tabelle),
      );
      expect(r.pfad, startsWith('luts/Film-'));
      expect(r.pfad, isNot(contains(r'\')));
      expect(r.tabelle.size, 2);
      expect(await paths.absolute(r.pfad).readAsString(), tabelle);
      expect(abgelegt, [r.pfad]);
    });

    test('zwei Tabellen gleichen Namens bleiben beide erhalten', () async {
      final erste = await farbtabelleUebernehmen(
        paths,
        await quelle('Film.cube', tabelle),
      );
      final zweite = await farbtabelleUebernehmen(
        paths,
        await quelle('Film.cube', andere),
      );
      expect(zweite.pfad, isNot(erste.pfad));
      expect(await paths.absolute(erste.pfad).readAsString(), tabelle);
      expect(await paths.absolute(zweite.pfad).readAsString(), andere);
    });

    test('nimmt der Server sie nicht, sagt es das', () async {
      paths.ablege = (_) async => throw const SocketException('weg');
      await expectLater(
        farbtabelleUebernehmen(paths, await quelle('Film.cube', tabelle)),
        throwsA(isA<FarbtabelleNichtAbgelegt>()),
      );
    });

    test('eine unbrauchbare Datei kommt gar nicht erst hinein', () async {
      await expectLater(
        farbtabelleUebernehmen(
          paths,
          await quelle('Kurve.cube', 'LUT_1D_SIZE 2\n0 0 0\n1 1 1\n'),
        ),
        throwsA(isA<CubeAusnahme>()),
      );
      expect(paths.lutsDir.listSync(), isEmpty);
      expect(abgelegt, isEmpty);
    });
  });

  group('Das Ablegen einer vorhandenen Tabelle', () {
    Future<void> liegt(StoragePaths x, String pfad, String inhalt) async {
      final f = x.absolute(pfad);
      await f.parent.create(recursive: true);
      await f.writeAsString(inhalt);
    }

    test('eine mit eindeutigem Namen geht, wie sie ist', () async {
      final r = await farbtabelleUebernehmen(
        paths,
        await quelle('Film.cube', tabelle),
      );
      abgelegt.clear();
      expect(farbtabelleMitAltemNamen(r.pfad), isFalse);
      expect(await farbtabelleAblegen(paths, r.pfad), r.pfad);
      expect(abgelegt, [r.pfad]);
    });

    test('eine mit altem Namen bekommt vorher ihren eindeutigen', () async {
      await liegt(paths, 'luts/Film.cube', tabelle);
      expect(farbtabelleMitAltemNamen('luts/Film.cube'), isTrue);
      expect(farbtabelleMitAltemNamen(r'luts\Film.cube'), isTrue);
      final neu = await farbtabelleAblegen(paths, r'luts\Film.cube');
      expect(
        neu,
        paths.lutRelativePath(
          farbtabellenDateiname('Film.cube', utf8.encode(tabelle)),
        ),
      );
      expect(abgelegt, [neu], reason: 'nie unter dem alten Namen');
      expect(await paths.absolute(neu).readAsString(), tabelle);
      // Die alte bleibt für alles, was noch auf sie zeigt.
      expect(await paths.absolute('luts/Film.cube').exists(), isTrue);
      expect(farbtabellenname(neu), 'Film');
    });

    test('zwei Rechner mit gleichem Namen und anderem Inhalt überschreiben '
        'einander nicht mehr', () async {
      // Zwei Rechner mit 3.89, beide mit einer eigenen „Film.cube“.
      final zweiter =
          await StoragePaths.forTesting(
              Directory(p.join(wurzel.path, 'zweiter')),
            )
            ..ablege = (pfad) async => abgelegt.add(pfad);
      await liegt(paths, 'luts/Film.cube', tabelle);
      await liegt(zweiter, 'luts/Film.cube', andere);
      final a = await farbtabelleAblegen(paths, 'luts/Film.cube');
      final b = await farbtabelleAblegen(zweiter, 'luts/Film.cube');
      expect(a, isNot(b));
      expect(abgelegt, [a, b]);
    });

    test('fehlt sie oder nimmt der Server sie nicht, wirft es', () async {
      await expectLater(
        farbtabelleAblegen(paths, 'luts/Fehlt.cube'),
        throwsA(anything),
      );
      expect(abgelegt, isEmpty);
      await liegt(paths, 'luts/Film.cube', tabelle);
      paths.ablege = (_) async => throw const SocketException('weg');
      await expectLater(
        farbtabelleAblegen(paths, 'luts/Film.cube'),
        throwsA(isA<SocketException>()),
      );
    });
  });

  group('Das Laden', () {
    test('findet die Datei unter einem Pfad mit \\', () async {
      final r = await farbtabelleUebernehmen(
        paths,
        await quelle('Film.cube', tabelle),
      );
      final windows = r.pfad.replaceAll('/', r'\');
      expect(await ladeFarbtabelle(paths, windows), isNotNull);
    });

    test('holt sie verbunden vom Server, wenn sie hier fehlt', () async {
      final geholt = <String>[];
      paths.beschaffe = (pfad) async {
        geholt.add(pfad);
        final ziel = paths.absolute(pfad);
        await ziel.parent.create(recursive: true);
        await ziel.writeAsString(tabelle);
      };
      final lut = await ladeFarbtabelle(
        paths,
        r'luts\Film-0123456789abcdef.cube',
      );
      expect(lut, isNotNull);
      expect(geholt, ['luts/Film-0123456789abcdef.cube']);
    });

    test('ohne Datei geht es ohne Tabelle weiter', () async {
      expect(await ladeFarbtabelle(paths, 'luts/fehlt.cube'), isNull);
    });
  });
}
