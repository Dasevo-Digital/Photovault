import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault/services/library_location.dart';
import 'package:photo_vault/services/platform/folder_access.dart';

/// Ein Wechsel zwischen Bibliotheken darf ausschliesslich einen Zeiger
/// umbiegen. Verwechselt er sich mit dem Verschieben, werden Gigabyte an
/// Fotos bewegt – dieser Unterschied ist der Kern der Funktion und wird
/// hier per Prüfsumme über die beteiligten Ordner festgehalten.
void main() {
  late Directory tempRoot;
  late Directory anker;

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('pv_liborte_');
    anker = Directory(p.join(tempRoot.path, 'anker'))
      ..createSync(recursive: true);
    LibraryLocation.nutzeFuerTests(anker: anker, zugriff: const _TestZugriff());
  });

  tearDown(() {
    LibraryLocation.zuruecksetzenFuerTests();
    tempRoot.deleteSync(recursive: true);
  });

  /// Prüfsumme über alle Dateien eines Ordners – Namen UND Inhalte, damit
  /// auch ein Verschieben innerhalb des Ordners auffiele.
  String fingerabdruck(Directory dir) {
    if (!dir.existsSync()) return 'FEHLT';
    final teile = <String>[];
    for (final e in dir.listSync(
      recursive: true,
    )..sort((a, b) => a.path.compareTo(b.path))) {
      if (e is File) {
        teile.add(
          '${p.relative(e.path, from: dir.path)}:${sha256.convert(e.readAsBytesSync())}',
        );
      }
    }
    return teile.join('|');
  }

  /// Legt einen Ordner an, der wie eine Bibliothek aussieht.
  Directory bibliothek(String name, String inhalt) {
    final dir = Directory(p.join(tempRoot.path, name))
      ..createSync(recursive: true);
    File(p.join(dir.path, 'library.sqlite')).writeAsStringSync('DB $inhalt');
    final originals = Directory(p.join(dir.path, 'library', 'originals'))
      ..createSync(recursive: true);
    File(p.join(originals.path, 'foto.jpg')).writeAsStringSync('Foto $inhalt');
    return dir;
  }

  test('ohne Konfiguration ist der Standardordner aktiv', () async {
    final root = await LibraryLocation.currentRoot();
    expect(p.equals(root.path, anker.path), isTrue);

    final liste = await LibraryLocation.bekannte();
    expect(liste, hasLength(1));
    expect(liste.single.istAktiv, isTrue);
    expect(liste.single.erreichbar, isTrue);
  });

  test('WECHSELN bewegt keine einzige Datei', () async {
    final a = bibliothek('bibliothek_a', 'A');
    final b = bibliothek('bibliothek_b', 'B');
    final vorherA = fingerabdruck(a);
    final vorherB = fingerabdruck(b);

    await LibraryLocation.fuegeHinzu(PickedFolder(a.path, ''), name: 'A');
    await LibraryLocation.fuegeHinzu(PickedFolder(b.path, ''), name: 'B');
    await LibraryLocation.wechsleZu(
      Bibliothekseintrag(path: a.path, token: '', name: 'A'),
    );
    expect(
      p.equals((await LibraryLocation.currentRoot()).path, a.path),
      isTrue,
    );

    await LibraryLocation.wechsleZu(
      Bibliothekseintrag(path: b.path, token: '', name: 'B'),
    );
    expect(
      p.equals((await LibraryLocation.currentRoot()).path, b.path),
      isTrue,
    );

    expect(
      fingerabdruck(a),
      vorherA,
      reason: 'die abgewählte Bibliothek muss unangetastet bleiben',
    );
    expect(
      fingerabdruck(b),
      vorherB,
      reason: 'die gewählte Bibliothek darf nichts dazubekommen',
    );
  });

  // GRU-104: location.json hält auch die Liste und bleibt nach dem
  // Zurückwechseln liegen. „Zurücksetzen“ stand dann bei aktiver
  // Standardbibliothek da und verlangte einen Neustart für nichts.
  test('zurückzusetzen gibt es nur, wenn die aktive Bibliothek woanders '
      'liegt', () async {
    expect(await LibraryLocation.isCustom, isFalse);
    final a = bibliothek('bibliothek_a', 'A');
    final eintrag = await LibraryLocation.fuegeHinzu(
      PickedFolder(a.path, ''),
      name: 'A',
    );
    expect(
      await LibraryLocation.isCustom,
      isFalse,
      reason: 'nur hinzugefügt, der Standard ist weiter aktiv',
    );
    await LibraryLocation.wechsleZu(eintrag);
    expect(await LibraryLocation.isCustom, isTrue);
    await LibraryLocation.wechsleZu(
      (await LibraryLocation.bekannte())
          .firstWhere((b) => b.istStandard)
          .eintrag,
    );
    await LibraryLocation.entferneAusListe(a.path);
    expect(File(p.join(anker.path, 'location.json')).existsSync(), isTrue);
    expect(await LibraryLocation.isCustom, isFalse);
  });

  test('VERSCHIEBEN bewegt weiterhin – die Gegenprobe', () async {
    File(p.join(anker.path, 'library.sqlite')).writeAsStringSync('DB Standard');
    final original =
        File(p.join(anker.path, 'library', 'originals', 'gross.jpg'))
          ..createSync(recursive: true)
          ..writeAsBytesSync(List<int>.filled(2 * 1024 * 1024, 17));
    final ziel = Directory(p.join(tempRoot.path, 'neuer_ort'))..createSync();
    final fortschritte = <BibliotheksVerschiebefortschritt>[];

    await LibraryLocation.applyRoot(
      PickedFolder(ziel.path, ''),
      onProgress: fortschritte.add,
    );

    expect(
      File(p.join(ziel.path, 'library.sqlite')).existsSync(),
      isTrue,
      reason: 'applyRoot muss die Daten wirklich verschieben',
    );
    expect(
      File(p.join(anker.path, 'library.sqlite')).existsSync(),
      isFalse,
      reason: 'und am alten Ort nichts zurücklassen',
    );
    expect(
      p.equals((await LibraryLocation.currentRoot()).path, ziel.path),
      isTrue,
    );
    expect(original.existsSync(), isFalse);
    expect(
      fortschritte.length,
      greaterThan(2),
      reason: 'auch während einer großen Datei muss sich die Anzeige bewegen',
    );
    expect(fortschritte.first.kopierteBytes, 0);
    expect(fortschritte.last.kopierteBytes, fortschritte.last.gesamtBytes);
    expect(fortschritte.last.kopierteDateien, fortschritte.last.gesamtDateien);
    for (var i = 1; i < fortschritte.length; i++) {
      expect(
        fortschritte[i].kopierteBytes,
        greaterThanOrEqualTo(fortschritte[i - 1].kopierteBytes),
      );
    }
  });

  test('das alte Einzelformat wird weiterhin verstanden', () async {
    final alt = bibliothek('alte_bibliothek', 'Alt');
    File(
      p.join(anker.path, 'location.json'),
    ).writeAsStringSync(jsonEncode({'path': alt.path, 'token': 'xyz'}));

    expect(
      p.equals((await LibraryLocation.currentRoot()).path, alt.path),
      isTrue,
      reason: 'eine vorhandene Konfiguration darf nicht ins Leere laufen',
    );

    final liste = await LibraryLocation.bekannte();
    expect(liste.map((e) => e.eintrag.path), contains(alt.path));
    expect(
      liste.firstWhere((e) => p.equals(e.eintrag.path, alt.path)).istAktiv,
      isTrue,
    );
  });

  test('aus der Liste entfernen löscht keine Daten', () async {
    final a = bibliothek('zum_entfernen', 'A');
    final vorher = fingerabdruck(a);
    await LibraryLocation.fuegeHinzu(PickedFolder(a.path, ''), name: 'A');

    expect(await LibraryLocation.entferneAusListe(a.path), isTrue);

    expect(
      (await LibraryLocation.bekannte()).map((e) => e.eintrag.path),
      isNot(contains(a.path)),
    );
    expect(fingerabdruck(a), vorher, reason: 'die Fotos bleiben, wo sie sind');
    expect(a.existsSync(), isTrue);
  });

  test(
    'der Standardordner lässt sich nicht entfernen und sagt das auch',
    () async {
      // Er wird von bekannte() erzeugt und steht nicht in der gespeicherten
      // Liste – ein Entfernen wäre folgenlos. Die erste Fassung bot dafür
      // trotzdem einen Knopf an, der stillschweigend nichts tat.
      final liste = await LibraryLocation.bekannte();
      final standard = liste.single;
      expect(standard.istStandard, isTrue);
      expect(standard.entfernbar, isFalse);

      expect(
        await LibraryLocation.entferneAusListe(standard.eintrag.path),
        isFalse,
        reason: 'die Oberfläche muss erfahren, dass nichts geschah',
      );
      expect((await LibraryLocation.bekannte()), hasLength(1));
    },
  );

  test('ein hinzugefügter Eintrag ist entfernbar und meldet Erfolg', () async {
    final a = bibliothek('entfernbar', 'A');
    await LibraryLocation.fuegeHinzu(PickedFolder(a.path, ''), name: 'A');

    final eintrag = (await LibraryLocation.bekannte()).firstWhere(
      (e) => p.equals(e.eintrag.path, a.path),
    );
    expect(eintrag.istStandard, isFalse);
    expect(eintrag.entfernbar, isTrue);

    expect(await LibraryLocation.entferneAusListe(a.path), isTrue);
    expect(
      await LibraryLocation.entferneAusListe(a.path),
      isFalse,
      reason: 'ein zweites Mal gibt es nichts mehr zu entfernen',
    );
  });

  test(
    'die aktive Bibliothek lässt sich nicht aus der Liste entfernen',
    () async {
      final a = bibliothek('aktiv', 'A');
      await LibraryLocation.fuegeHinzu(PickedFolder(a.path, ''), name: 'A');
      await LibraryLocation.wechsleZu(
        Bibliothekseintrag(path: a.path, token: '', name: 'A'),
      );

      await LibraryLocation.entferneAusListe(a.path);

      expect(
        (await LibraryLocation.bekannte()).map((e) => e.eintrag.path),
        contains(a.path),
        reason:
            'sonst zeigte der aktive Zeiger auf einen Eintrag, den es nicht mehr gibt',
      );
    },
  );

  test('ein unerreichbarer Ort wird gemeldet, nicht geworfen', () async {
    final weg = Directory(p.join(tempRoot.path, 'externe_platte'))
      ..createSync();
    await LibraryLocation.fuegeHinzu(
      PickedFolder(weg.path, ''),
      name: 'Extern',
    );
    weg.deleteSync();

    final liste = await LibraryLocation.bekannte();
    final eintrag = liste.firstWhere((e) => p.equals(e.eintrag.path, weg.path));
    expect(eintrag.erreichbar, isFalse);
  });

  test(
    'ein unerreichbarer aktiver Ort fällt auf den Standard zurück',
    () async {
      final weg = Directory(p.join(tempRoot.path, 'verschwunden'))
        ..createSync();
      await LibraryLocation.fuegeHinzu(PickedFolder(weg.path, ''), name: 'Weg');
      await LibraryLocation.wechsleZu(
        Bibliothekseintrag(path: weg.path, token: '', name: 'Weg'),
      );
      weg.deleteSync();

      final root = await LibraryLocation.currentRoot();
      expect(
        p.equals(root.path, anker.path),
        isTrue,
        reason: 'die App muss starten können, auch wenn die Platte fehlt',
      );
    },
  );

  test('der Rückfall wird gemeldet, damit der Start nachfragen kann', () async {
    // Bisher fiel die App still auf den Standardordner zurück und zeigte
    // eine andere Bibliothek. Unter macOS trifft das nach dem Wechsel der
    // Kennung jede externe Bibliothek: Ihre Freigabe gilt nicht mehr.
    final weg = Directory(p.join(tempRoot.path, 'platte'))..createSync();
    await LibraryLocation.fuegeHinzu(
      PickedFolder(weg.path, 'alt'),
      name: 'Fotos',
    );
    await LibraryLocation.wechsleZu(
      Bibliothekseintrag(path: weg.path, token: 'alt', name: 'Fotos'),
    );
    weg.deleteSync();

    final befund = await LibraryLocation.wurzelMitBefund();
    expect(p.equals(befund.wurzel.path, anker.path), isTrue);
    expect(befund.unerreichbar?.name, 'Fotos');

    // Neu freigegeben: derselbe Pfad, neues Token, der Name bleibt.
    weg.createSync();
    final neu = await LibraryLocation.fuegeHinzu(
      PickedFolder(weg.path, 'neu'),
      name: 'Fotos',
    );
    await LibraryLocation.wechsleZu(neu);
    final danach = await LibraryLocation.wurzelMitBefund();
    expect(danach.unerreichbar, isNull);
    expect(p.equals(danach.wurzel.path, weg.path), isTrue);
    final liste = await LibraryLocation.bekannte();
    expect(
      liste.where((e) => p.equals(e.eintrag.path, weg.path)),
      hasLength(1),
      reason: 'die Freigabe ersetzt den Eintrag, statt einen zweiten anzulegen',
    );
  });

  test('ohne Konfiguration gibt es keinen Befund', () async {
    final befund = await LibraryLocation.wurzelMitBefund();
    expect(befund.unerreichbar, isNull);
  });
  group('Verschieben (#311)', () {
    late Directory wurzel;
    late Directory ort;

    setUp(() {
      wurzel = Directory.systemTemp.createTempSync('pv_verschieben_');
      ort = Directory(p.join(wurzel.path, 'alt'))..createSync();
      File(p.join(ort.path, 'library.sqlite')).writeAsStringSync('db');
      File(p.join(ort.path, 'library', 'originals', 'a.jpg'))
        ..createSync(recursive: true)
        ..writeAsStringSync('foto');
    });
    tearDown(() => wurzel.deleteSync(recursive: true));

    test('der angezeigte Ordner selbst taugt nicht als Ziel', () async {
      expect(
        await LibraryLocation.verschiebehindernis(
          ort,
          Directory(p.join(ort.path, 'library')),
        ),
        Verschiebehindernis.inDerBibliothek,
      );
    });

    test('auch keiner tiefer in der Bibliothek', () async {
      expect(
        await LibraryLocation.verschiebehindernis(
          ort,
          Directory(p.join(ort.path, 'library', 'originals')),
        ),
        Verschiebehindernis.inDerBibliothek,
      );
    });

    test('ein Ordner mit Bibliothek wird nicht überschrieben', () async {
      final andere = Directory(p.join(wurzel.path, 'andere'))..createSync();
      File(p.join(andere.path, 'library.sqlite')).writeAsStringSync('fremd');
      expect(
        await LibraryLocation.verschiebehindernis(ort, andere),
        Verschiebehindernis.belegt,
      );
    });

    test('ein leerer Ordner neben der Bibliothek taugt', () async {
      final neu = Directory(p.join(ort.path, 'neu'))..createSync();
      expect(await LibraryLocation.verschiebehindernis(ort, neu), isNull);
    });

    test('verschieben nimmt die Verbindung zum Server mit', () async {
      File(p.join(ort.path, 'verbindung.json')).writeAsStringSync('{}');
      // Und den Familienkalender ohne Server (#763).
      File(p.join(ort.path, 'kalender.json')).writeAsStringSync('{}');
      // Und die Kopie vor dem Umstufen (#789).
      File(p.join(ort.path, 'library.vor-108.sqlite')).writeAsStringSync('x');
      final neu = Directory(p.join(wurzel.path, 'neu'))..createSync();
      await LibraryLocation.verschiebe(ort, neu);
      expect(
        File(p.join(neu.path, 'library.vor-108.sqlite')).existsSync(),
        isTrue,
      );
      expect(
        File(p.join(ort.path, 'library.vor-108.sqlite')).existsSync(),
        isFalse,
      );
      expect(File(p.join(neu.path, 'verbindung.json')).existsSync(), isTrue);
      expect(File(p.join(ort.path, 'verbindung.json')).existsSync(), isFalse);
      expect(File(p.join(neu.path, 'kalender.json')).existsSync(), isTrue);
      expect(File(p.join(ort.path, 'kalender.json')).existsSync(), isFalse);
      expect(
        File(
          p.join(neu.path, 'library', 'originals', 'a.jpg'),
        ).readAsStringSync(),
        'foto',
      );
      expect(Directory(p.join(ort.path, 'library')).existsSync(), isFalse);
    });

    // Bis hierher blieb alles bis zum Fehler Kopierte im Ziel, zuerst die
    // ganze library.sqlite: Jeder neue Versuch scheiterte mit „belegt“
    // (#433).
    test('scheitert das Kopieren, bleibt im Ziel nichts liegen', () async {
      for (final name in ['b.jpg', 'c.jpg']) {
        File(p.join(ort.path, 'library', 'originals', '2026', name))
          ..createSync(recursive: true)
          ..writeAsStringSync(name);
      }
      final neu = Directory(p.join(wurzel.path, 'neu'))..createSync();
      // Wo eine der Dateien hin soll, steht schon ein Ordner: Das Kopieren
      // scheitert dort, nachdem library.sqlite angekommen ist.
      final hindernis = Directory(
        p.join(neu.path, 'library', 'originals', '2026', 'c.jpg'),
      )..createSync(recursive: true);

      // Mit dem gewählten Ordner statt der Datei tief in der Ablage (#490).
      await expectLater(
        LibraryLocation.verschiebe(ort, neu),
        throwsA(
          isA<BibliotheksVerschiebefehler>()
              .having((f) => f.ziel, 'ziel', neu.path)
              .having((f) => f.problem, 'problem', Verschiebeproblem.kopie),
        ),
      );

      expect(File(p.join(neu.path, 'library.sqlite')).existsSync(), isFalse);
      expect(
        neu.listSync(recursive: true).whereType<File>(),
        isEmpty,
        reason: 'das Ziel muss für einen neuen Versuch frei sein',
      );
      expect(hindernis.existsSync(), isTrue, reason: 'nicht von uns');
      // Die Bibliothek selbst ist unberührt.
      expect(File(p.join(ort.path, 'library.sqlite')).readAsStringSync(), 'db');
      expect(
        File(p.join(ort.path, 'library', 'originals', 'a.jpg')).existsSync(),
        isTrue,
      );
    });

    // GRU-196/GRU-197: Im Ziel liegt ein schreibgeschützter Ordner
    // „library“. Gemeldet wurde „PathAccessException: Cannot open file,
    // path = '…/library/.standortkennung' …“ (#490).
    test(
      'fehlt im Ziel der Schreibzugriff, nennt der Fehler den Ordner',
      () async {
        File(
          p.join(ort.path, 'library', '.standortkennung'),
        ).writeAsStringSync('k');
        final neu = Directory(p.join(wurzel.path, 'neu'))..createSync();
        final gesperrt = Directory(p.join(neu.path, 'library'))..createSync();
        expect(
          (await Process.run('chmod', ['555', gesperrt.path])).exitCode,
          0,
        );
        addTearDown(() => Process.run('chmod', ['755', gesperrt.path]));

        await expectLater(
          LibraryLocation.verschiebe(ort, neu),
          throwsA(
            isA<BibliotheksVerschiebefehler>()
                .having((f) => f.ziel, 'ziel', neu.path)
                .having((f) => f.problem, 'problem', Verschiebeproblem.zugriff),
          ),
        );
        expect(File(p.join(neu.path, 'library.sqlite')).existsSync(), isFalse);
        expect(
          File(p.join(ort.path, 'library.sqlite')).readAsStringSync(),
          'db',
        );
      },
      skip: Platform.isWindows ? 'chmod gibt es dort nicht' : false,
    );
  });
}

/// Ersetzt den Sandbox-Zugriff: Ein Ordner gilt als erreichbar, wenn es ihn
/// gibt. Genau das prüft unter macOS sonst das Security-Scoped-Bookmark.
class _TestZugriff implements FolderAccess {
  const _TestZugriff();

  @override
  Future<PickedFolder?> pickFolder({String? message}) async => null;
  @override
  Future<String?> gibOrdnerFrei(String ordner, {String? message}) async => null;

  @override
  Future<String?> resolveRoot({String? path, String? token}) async {
    if (path == null) return null;
    return Directory(path).existsSync() ? path : null;
  }

  @override
  bool get usesAccessToken => false;
}
