import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';
import 'package:photo_vault_mobil/lokal/geraetefoto.dart';
import 'package:photo_vault_mobil/lokal/ungesichert.dart';
import 'package:photo_vault_mobil/sicherung/freigabe.dart';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:kern/abgleich/papierkorb.dart';
import 'package:kern/abgleich/tus.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/lauf.dart';
import 'package:photo_vault_mobil/sicherung/serien.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';
import 'package:photo_vault_mobil/sicherung/telefonloeschung.dart';
import 'package:sqlite3/sqlite3.dart';

import 'hilfen/testserver.dart';

/// Eine Kamerarolle aus Dateien – was `photo_manager` am Telefon liefert,
/// ohne Telefon.
class _Rolle implements Kamerarolle {
  final eintraege_ = <Rolleneintrag>[];
  var aufgeraeumt = 0;

  /// Läuft, wenn der Lauf die Dateien eines Eintrags anfordert.
  void Function(String id)? beimBereitstellen;

  /// Die Zeitlupen, deren aufgehobene Fassung der Lauf freigab (#768).
  final freigegeben = <String>[];

  /// Die Zeitlupen, deren Clip die Rolle laden musste – unter iOS mit
  /// „iPhone-Speicher optimieren“ ein Download aus iCloud (#780).
  final clipGeladen = <String>[];

  void foto(String id, File datei, {DateTime? geaendert}) =>
      eintraege_.insert(0, _eintrag(id, [('bild', datei)], geaendert));

  /// Ein in der Fotos-App bearbeitetes Foto: Original und Bearbeitung,
  /// wie [PhotoManagerRolle] sie liefert (#271).
  ///
  /// Mit [kennzeichen] wie unter iOS seit #772: Die Rolle nennt das
  /// Kennzeichen der Bearbeitung, auch ohne die Dateien zu laden.
  void bearbeitetesFoto(
    String id,
    File original,
    File bearbeitung, {
    DateTime? geaendert,
    String? kennzeichen,
  }) {
    eintraege_.removeWhere((x) => x.id == id);
    eintraege_.insert(
      0,
      _eintrag(
        id,
        [('bild', original), ('bearbeitet', bearbeitung)],
        geaendert,
        kennzeichen: kennzeichen,
      ),
    );
  }

  /// Das Original von [id] liegt nur in iCloud, auf dem Telefon eine
  /// Vorschau (#730) – `lokal` sagt nein.
  void nurInIcloud(String id) {
    final i = eintraege_.indexWhere((x) => x.id == id);
    final alt = eintraege_[i];
    eintraege_[i] = Rolleneintrag(
      id: id,
      geaendert: alt.geaendert,
      aufgenommen: alt.aufgenommen,
      video: alt.video,
      dateien: alt.dateien,
      lokal: () async => false,
    );
  }

  /// Eine Zeitlupe vom iPhone (#750), wie [PhotoManagerRolle] sie liefert:
  /// der Clip und, ist ihr [kennzeichen] neu, die Fassung, die Fotos
  /// abspielt – bei jedem Rendern mit anderen Bytes ([fassung]). Ohne
  /// [fassung] wie bis 3.90: nur der Clip. [scheitert]: Die Fassung lässt
  /// sich nicht holen. [gewoehnlich]: ein in Fotos bearbeitetes Video, keine
  /// Zeitlupe (#779).
  void zeitlupe(
    String id,
    File clip, {
    File Function()? fassung,
    String kennzeichen = 'zeitlupe:ohne',
    bool scheitert = false,
    DateTime? geaendert,
    bool? amTelefon,
    bool gewoehnlich = false,
  }) {
    eintraege_.removeWhere((x) => x.id == id);
    eintraege_.insert(
      0,
      Rolleneintrag(
        id: id,
        geaendert: geaendert ?? DateTime(2025, 6, 1),
        aufgenommen: DateTime(2025, 6, 1, 12),
        video: true,
        zeitlupe: !gewoehnlich,
        kennzeichen: () async => kennzeichen,
        bearbeitetAmTelefon: amTelefon == null ? null : () async => amTelefon,
        dateien: (b) async {
          beimBereitstellen?.call(id);
          // Nur die Fassung (#780): wie PhotoManagerRolle ohne den Clip.
          if (!b.nurFassung) clipGeladen.add(id);
          final dateien = [
            if (!b.nurFassung)
              Rollendatei(
                teil: 'video',
                name: p.basename(clip.path),
                datei: clip,
              ),
          ];
          if (!b.videofassungen) {
            // Ein Server bis 3.90: Die Rolle holt sie gar nicht.
          } else if (!(await b.vorDerFassung?.call(
                b.nurFassung ? null : clip,
              ) ??
              true)) {
            // Der Server braucht keine (#765).
          } else if (scheitert) {
            b.videofassungGescheitert = true;
          } else if (fassung != null) {
            b.videofassung = kennzeichen;
            if (b.bekannteVideofassung != kennzeichen) {
              b.nachErledigt(() async => freigegeben.add(id));
              dateien.add(
                Rollendatei(
                  teil: 'bearbeitet',
                  name:
                      '${p.basenameWithoutExtension(clip.path)}_bearbeitet.mov',
                  datei: fassung(),
                ),
              );
            }
          }
          return dateien;
        },
      ),
    );
  }

  /// In Fotos zurückgesetzt (#779): keine Bearbeitung mehr, ein neuer
  /// Änderungsstand, nur noch das Original – ein Foto oder ein gewöhnliches
  /// Video.
  void zurueckgesetzt(
    String id,
    File original, {
    bool video = false,
    DateTime? geaendert,
  }) {
    eintraege_.removeWhere((x) => x.id == id);
    eintraege_.insert(
      0,
      Rolleneintrag(
        id: id,
        geaendert: geaendert ?? DateTime(2025, 9),
        aufgenommen: DateTime(2025, 6, 1, 12),
        video: video,
        kennzeichen: () async => null,
        bearbeitetAmTelefon: () async => false,
        dateien: (b) async {
          beimBereitstellen?.call(id);
          return [
            Rollendatei(
              teil: video ? 'video' : 'bild',
              name: p.basename(original.path),
              datei: original,
            ),
          ];
        },
      ),
    );
  }

  void livePhoto(String id, File bild, File film) => eintraege_.insert(
    0,
    _eintrag(id, [('bild', bild), ('video', film)], null),
  );

  void fehlt(String id) => eintraege_.insert(
    0,
    Rolleneintrag(
      id: id,
      geaendert: DateTime(2025),
      aufgenommen: DateTime(2025),
      video: false,
      dateien: (_) async => null,
    ),
  );

  /// Ein Bild einer Serie (#314).
  void zusatz(
    String id,
    File datei, {
    String? serie,
    bool titel = false,
    bool auswahl = false,
  }) => eintraege_.insert(
    0,
    Rolleneintrag(
      id: id,
      geaendert: DateTime(2025, 6, 1),
      aufgenommen: DateTime(2025, 6, 1, 12),
      video: false,
      dateien: (_) async => [
        Rollendatei(teil: 'bild', name: p.basename(datei.path), datei: datei),
      ],
      serie: serie,
      serientitel: titel,
      serienauswahl: auswahl,
    ),
  );

  /// Neuer Änderungsstand. [amTelefon]: was die Rolle zu einer Bearbeitung
  /// sagt (`hasAdjustments` unter iOS); `null`, wenn sie es nicht weiss.
  void bearbeite(String id, {bool? amTelefon}) {
    final i = eintraege_.indexWhere((x) => x.id == id);
    final alt = eintraege_[i];
    eintraege_[i] = Rolleneintrag(
      id: id,
      geaendert: alt.geaendert.add(const Duration(minutes: 1)),
      aufgenommen: alt.aufgenommen,
      video: alt.video,
      dateien: alt.dateien,
      bearbeitetAmTelefon: amTelefon == null ? null : () async => amTelefon,
      kennzeichen: alt.kennzeichen,
      zeitlupe: alt.zeitlupe,
    );
  }

  Rolleneintrag _eintrag(
    String id,
    List<(String, File)> teile,
    DateTime? geaendert, {
    String? kennzeichen,
  }) => Rolleneintrag(
    id: id,
    geaendert: geaendert ?? DateTime(2025, 6, 1),
    aufgenommen: DateTime(2025, 6, 1, 12),
    video: false,
    kennzeichen: kennzeichen == null ? null : () async => kennzeichen,
    dateien: (b) async {
      beimBereitstellen?.call(id);
      b.kennzeichen = kennzeichen;
      return [
        for (final (teil, datei) in teile)
          Rollendatei(teil: teil, name: p.basename(datei.path), datei: datei),
      ];
    },
  );

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async => [
    ...eintraege_,
  ];

  @override
  Future<void> aufraeumen() async => aufgeraeumt++;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => [
    for (final id in ids)
      if (eintraege_.any((x) => x.id == id)) id,
  ];

  @override
  Future<int> loesche(List<String> ids) async {
    final vorher = eintraege_.length;
    eintraege_.removeWhere((x) => ids.contains(x.id));
    return vorher - eintraege_.length;
  }
}

/// Ein Server bis 3.90: kennt keine Bearbeitung eines Videos (#750) und
/// sagt das in `/api/v1/zustand` – oder, mit [funktion], ein Server ohne
/// eine andere Fähigkeit.
class _OhneVideobearbeitung extends http.BaseClient {
  _OhneVideobearbeitung([this.funktion = 'videobearbeitung']);

  final String funktion;
  final _innen = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest anfrage) async {
    final antwort = await _innen.send(anfrage);
    if (!anfrage.url.path.endsWith('api/v1/zustand')) return antwort;
    final z = jsonDecode(await antwort.stream.bytesToString()) as Map;
    (z['funktionen'] as Map).remove(funktion);
    final bytes = utf8.encode(jsonEncode(z));
    return http.StreamedResponse(
      Stream.value(bytes),
      antwort.statusCode,
      contentLength: bytes.length,
      request: anfrage,
      headers: {
        for (final MapEntry(:key, :value) in antwort.headers.entries)
          if (key != 'content-length') key: value,
      },
    );
  }

  @override
  void close() => _innen.close();
}

void main() {
  late Testserver server;
  late Serververbindung telefon;
  late Directory ordner;

  setUpAll(() async {
    server = await Testserver.starte('pv_sicherung_');
    telefon = await server.verbinde('Telefon');
  });

  tearDownAll(() async {
    telefon.schliesse();
    await server.beende();
  });

  late Sicherungsstand stand;
  late _Rolle rolle;

  setUp(() {
    ordner = Directory(
      p.join(
        server.ordner.path,
        'telefon-${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    stand = Sicherungsstand.oeffne(ordner)
      ..einstellungen = const Sicherungseinstellungen(an: true);
    rolle = _Rolle();
  });

  tearDown(() => stand.schliesse());

  File zufall(String name, int laenge, int saat) {
    final r = Random(saat);
    return File(p.join(server.ordner.path, 'rolle', name))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(laenge, (_) => r.nextInt(256)));
  }

  Sicherungslauf lauf({
    String wer = 'app',
    int stueck = 32 * 1024 * 1024,
    int gruppeBytes = 256 * 1024 * 1024,
  }) => Sicherungslauf(
    rolle: rolle,
    verbindung: telefon,
    stand: stand,
    wer: wer,
    stueck: stueck,
    gruppeBytes: gruppeBytes,
  );

  Future<List<Map>> aufServer() async =>
      ((await telefon.hole('api/v1/aufnahmen'))['aufnahmen']! as List)
          .cast<Map>();

  /// Der Testserver ist für alle Tests derselbe.
  Future<List<Map>> eigene(String vorsatz) async => [
    for (final a in await aufServer())
      if ('${a['name']}'.startsWith(vorsatz)) a,
  ];

  test('kennt das Foto des Telefons zu einer Aufnahme (#330)', () {
    final zeit = DateTime(2026, 3, 4, 5);
    stand
      ..erledige('p1', zeit, ausgang: 'hochgeladen', aufnahme: 'a1')
      ..erledige('p2', zeit, ausgang: 'vorhanden', aufnahme: 'a2')
      ..erledige('p3', zeit, ausgang: 'abgelehnt', aufnahme: 'a3');
    final g = stand.gesichertAls('a1');
    expect(g?.lokal, 'p1');
    expect(g?.geaendert, zeit.millisecondsSinceEpoch);
    expect(stand.gesichertAls('a2')?.lokal, 'p2');
    expect(stand.gesichertAls('a3'), isNull, reason: 'nicht gesichert');
    expect(stand.gesichertAls('fehlt'), isNull);
  });

  test('der erste Lauf lädt alles hoch, der zweite nichts', () async {
    rolle
      ..foto('a', server.jpeg('IMG_0101.JPG', 10))
      ..foto('b', server.jpeg('IMG_0102.JPG', 20))
      ..livePhoto(
        'c',
        server.jpeg('IMG_0103.JPG', 30),
        zufall('IMG_0103.MOV', 4096, 1),
      );
    final erster = await lauf().laufe();
    expect(erster.gesamt, 3);
    expect(erster.hochgeladen, 3);
    expect(erster.offen, 0);
    expect(erster.vollstaendig, isTrue);

    final namen = {for (final z in await aufServer()) z['name']: z['id']};
    expect(namen.keys, containsAll(['IMG_0101.JPG', 'IMG_0102.JPG']));
    final live = await telefon.hole(
      'api/v1/aufnahmen/${namen['IMG_0103.JPG']}',
    );
    expect(live['linkedAssetId'], isNotNull, reason: 'Bild und Film ein Paar');

    final zweiter = await lauf().laufe();
    expect(zweiter.hochgeladen + zweiter.vorhanden, 0);
    expect(zweiter.offen, 0);
    expect(stand.letzterLauf!.gesamt, 3);
  });

  test('was der Server schon hat, geht nicht noch einmal hoch', () async {
    final datei = server.jpeg('IMG_0201.JPG', 77);
    final rechner = await server.verbinde('Rechner');
    final vom = await Testserver.hochladen(rechner, datei);
    rechner.schliesse();
    rolle.foto('d', datei);

    final r = await lauf().laufe();
    expect(r.vorhanden, 1);
    expect(r.hochgeladen, 0);
    expect(stand.bekannt().erledigt.keys, ['d']);

    // Bearbeitet: noch einmal prüfen – das Original ist dasselbe.
    rolle.bearbeite('d');
    final nachher = await lauf().laufe();
    expect(nachher.vorhanden, 1);
    expect(nachher.hochgeladen, 0);
    expect(vom['pv-ausgang'], 'imported');
  });

  test('nur der Änderungsstand neu, ohne Bearbeitung: nichts bereitstellen '
      '(#595)', () async {
    rolle.foto('ios', server.jpeg('IMG_0251.JPG', 251));
    await lauf().laufe();
    final angefragt = <String>[];
    rolle.beimBereitstellen = angefragt.add;

    // Favorit oder Analyse der Fotos-App: neuer Stand, keine Bearbeitung.
    rolle.bearbeite('ios', amTelefon: false);
    final r = await lauf().laufe();
    expect(angefragt, isEmpty);
    expect(r.hochgeladen + r.vorhanden, 0);
    expect(r.offen, 0);
    final neu = (await rolle.eintraege(
      videos: true,
    )).firstWhere((x) => x.id == 'ios').geaendert;
    expect(stand.bekannt().erledigt['ios'], neu.millisecondsSinceEpoch);

    // Wirklich bearbeitet: wie bisher neu ansehen.
    rolle.bearbeite('ios', amTelefon: true);
    final b = await lauf().laufe();
    expect(angefragt, ['ios']);
    expect(b.vorhanden, 1);
  });

  test(
    'ein Format, das der Server nicht kennt: abgelehnt, ohne ein Byte',
    () async {
      // Der Server ist für alle Tests derselbe – gezählt wird, was dazukommt.
      final vorher = (await aufServer()).length;
      rolle.foto('p', zufall('IMG_0401.xyz', 1000, 3));
      final r = await lauf().laufe();
      expect(r.fehlgeschlagen, 1);
      expect(r.hochgeladen, 0);
      expect(stand.bekannt().abgelehnt.keys, ['p']);
      expect(stand.abgelehnteGruende['p'], contains('.xyz'));
      // Beim nächsten Lauf wird nicht einmal mehr gefragt …
      expect((await lauf().laufe()).fehlgeschlagen, 1);
      // … und „Erneut versuchen“ kostet nur die eine Anfrage, kein Hochladen.
      stand.vergissFehler();
      expect((await lauf().laufe()).fehlgeschlagen, 1);
      expect(await aufServer(), hasLength(vorher));
    },
  );

  test(
    'was noch nicht gesichert ist: Neues und seither Bearbeitetes',
    () async {
      rolle.foto('g1', server.jpeg('IMG_0601.JPG', 61));
      rolle.foto('g2', server.jpeg('IMG_0602.JPG', 62));
      await lauf().laufe();
      final alle = await rolle.eintraege(videos: true);
      expect(nochNichtGesichert(alle, stand.bekannt().erledigt), isEmpty);
      rolle.bearbeite('g1');
      rolle.foto('g3', server.jpeg('IMG_0603.JPG', 63));
      final danach = nochNichtGesichert(
        await rolle.eintraege(videos: true),
        stand.bekannt().erledigt,
      );
      expect(danach.map((a) => a.id), unorderedEquals(['g1', 'g3']));
      expect(danach.first.entity, isNull);
    },
  );

  test(
    'Speicher freigeben: nur Unverändertes, das am Server noch da ist',
    () async {
      rolle.foto('f1', server.jpeg('IMG_0501.JPG', 51));
      rolle.foto('f2', server.jpeg('IMG_0502.JPG', 52));
      rolle.foto('offen', zufall('IMG_0503.xyz', 100, 9));
      await lauf().laufe();
      final amServer = {for (final a in await aufServer()) a['name']: a['id']};
      // Die Kopie der Bibliothek auf dem Telefon, wie der Abgleich sie füllt.
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      for (final name in ['IMG_0501.JPG', 'IMG_0502.JPG']) {
        await db.insertAsset(
          AssetsCompanion.insert(
            id: amServer[name]! as String,
            originalFileName: name,
            relativePath: 'originals/$name',
            checksum: 'pruef-$name',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025),
            importedAt: DateTime(2026),
          ),
        );
      }
      final f = Speicherfreigabe(
        stand: stand,
        rolle: rolle,
        db: db,
        verbindung: telefon,
      );
      expect(await f.kandidaten(), unorderedEquals(['f1', 'f2']));

      // Seit der Sicherung bearbeitet: bleibt.
      rolle.bearbeite('f1');
      expect(await f.kandidaten(), ['f2']);
      // Am Server im Papierkorb: bleibt ebenfalls.
      await db.moveToTrash([amServer['IMG_0502.JPG']! as String]);
      expect(await f.kandidaten(), isEmpty);
      await db.restoreFromTrash([amServer['IMG_0502.JPG']! as String]);

      expect(await f.gib(await f.kandidaten()), 1);
      expect(
        (await rolle.eintraege(videos: true)).map((x) => x.id),
        isNot(contains('f2')),
      );
      expect(await f.kandidaten(), isEmpty);
    },
  );

  test(
    'Speicher freigeben: am Server gelöscht, die Kopie weiss es noch nicht – '
    'bleibt auf dem Telefon (#425)',
    () async {
      rolle.foto('v1', server.jpeg('FREI_01.JPG', 220));
      rolle.foto('v2', server.jpeg('FREI_02.JPG', 230));
      rolle.foto('v3', server.jpeg('FREI_03.JPG', 240));
      await lauf().laufe();
      final amServer = {for (final a in await aufServer()) a['name']: a['id']};
      String id(String name) => amServer[name]! as String;
      // Eigene Farben, weit weg von denen der anderen Tests (nahe Farben
      // ergeben dasselbe JPEG): Der Server ist für alle derselbe, und was
      // hier gelöscht wird, fehlte sonst den anderen.
      // Die Kopie hat zuletzt vor dem Löschen abgeglichen: Sie führt alle
      // drei als vorhanden, nicht im Papierkorb.
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      for (final name in ['FREI_01.JPG', 'FREI_02.JPG', 'FREI_03.JPG']) {
        await db.insertAsset(
          AssetsCompanion.insert(
            id: id(name),
            originalFileName: name,
            relativePath: 'originals/$name',
            checksum: 'pruef-$name',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025),
            importedAt: DateTime(2026),
          ),
        );
      }
      // Am Rechner: eine in den Papierkorb und endgültig gelöscht, eine
      // nur in den Papierkorb.
      await telefon.schicke(
        'api/v1/befehle',
        InDenPapierkorb([id('FREI_01.JPG'), id('FREI_02.JPG')]).alsJson(),
      );
      await leereServerpapierkorb(telefon, ids: [id('FREI_01.JPG')]);

      final f = Speicherfreigabe(
        stand: stand,
        rolle: rolle,
        db: db,
        verbindung: telefon,
      );
      expect(await f.kandidaten(), ['v3']);

      // Ohne Antwort des Servers geht gar nichts.
      final weg = Serververbindung(Uri.parse('http://localhost:1/'), 'pv1_x');
      addTearDown(weg.schliesse);
      final ohne = Speicherfreigabe(
        stand: stand,
        rolle: rolle,
        db: db,
        verbindung: weg,
      );
      await expectLater(ohne.kandidaten(), throwsA(isA<KeineVerbindung>()));
    },
  );

  test(
    'Speicher freigeben: Grösse, Favorit und die gemerkte Wahl (#697)',
    () async {
      rolle.foto('g697a', server.jpeg('FREI_697A.JPG', 86));
      rolle.foto('g697b', server.jpeg('FREI_697B.JPG', 245));
      await lauf().laufe();
      final amServer = {for (final a in await aufServer()) a['name']: a['id']};
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      Future<void> aufnahme(
        String id,
        String name, {
        String type = 'IMAGE',
        int bytes = 0,
        bool favorit = false,
        String? partner,
      }) => db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: name,
          relativePath: 'originals/$name',
          checksum: 'pruef-$name',
          type: type,
          fileCreatedAt: DateTime(2025),
          importedAt: DateTime(2026),
          fileSizeBytes: Value(bytes),
          isFavorite: Value(favorit),
          linkedAssetId: Value(partner),
        ),
      );
      // Ein Live Photo, in Photo Vault ein Favorit: Bild und Video zählen.
      await aufnahme(
        amServer['FREI_697A.JPG']! as String,
        'FREI_697A.JPG',
        bytes: 3000,
        favorit: true,
        partner: 'film697',
      );
      await aufnahme('film697', 'FREI_697A.MOV', type: 'VIDEO', bytes: 5000);
      await aufnahme(
        amServer['FREI_697B.JPG']! as String,
        'FREI_697B.JPG',
        bytes: 700,
      );
      final f = Speicherfreigabe(
        stand: stand,
        rolle: rolle,
        db: db,
        verbindung: telefon,
      );
      final k = {for (final x in await f.kandidatenMitAngaben()) x.lokal: x};
      expect(k.keys, unorderedEquals(['g697a', 'g697b']));
      expect(k['g697a']!.bytes, 8000);
      expect(k['g697a']!.favorit, isTrue);
      expect(k['g697b']!.bytes, 700);
      expect(k['g697b']!.favorit, isFalse);
      expect(k['g697b']!.aufgenommen, DateTime(2025, 6, 1, 12));

      // Vor dem ersten Mal: alles, wie bisher.
      expect(f.wahl.alter, Freigabealter.alle);
      expect(f.wahl.art, Freigabeart.beides);
      f.merke(
        const Freigabewahl(
          alter: Freigabealter.jahr1,
          art: Freigabeart.videos,
          favoritenBehalten: true,
          albenBehalten: {'album-1'},
        ),
      );
      final w = f.wahl;
      expect(w.alter, Freigabealter.jahr1);
      expect(w.art, Freigabeart.videos);
      expect(w.favoritenBehalten, isTrue);
      expect(w.albenBehalten, {'album-1'});
    },
  );

  Future<AppDatabase> kopieMit(Iterable<Map> aufnahmen) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    for (final a in aufnahmen) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: a['id']! as String,
          originalFileName: a['name']! as String,
          relativePath: 'originals/${a['name']}',
          checksum: 'pruef-${a['name']}',
          type: 'IMAGE',
          fileCreatedAt: DateTime(2025),
          importedAt: DateTime(2026),
        ),
      );
    }
    return db;
  }

  test('Speicher freigeben: liegt das Original nur in iCloud, steht es dabei '
      '(#730)', () async {
    rolle
      ..foto('g730a', server.jpeg('FREI_730A.JPG', 87))
      ..foto('g730b', server.jpeg('FREI_730B.JPG', 246));
    await lauf().laufe();
    rolle.nurInIcloud('g730b');
    final db = await kopieMit(await eigene('FREI_730'));
    final f = Speicherfreigabe(
      stand: stand,
      rolle: rolle,
      db: db,
      verbindung: telefon,
    );
    final k = {for (final x in await f.kandidatenMitAngaben()) x.lokal: x};
    // Beide dürfen gehen, aber nur eines gibt Platz frei.
    expect(k.keys, unorderedEquals(['g730a', 'g730b']));
    expect(k['g730a']!.aufDemGeraet, isTrue);
    expect(k['g730b']!.aufDemGeraet, isFalse);
  });

  test(
    'Serie: alle Bilder gesichert, gestapelt, nichts davon zum Löschen (#314)',
    () async {
      rolle
        ..zusatz('s1', server.jpeg('BURST_01.JPG', 71), serie: 'B', titel: true)
        ..zusatz('s2', server.jpeg('BURST_02.JPG', 72), serie: 'B')
        ..zusatz('s3', server.jpeg('BURST_03.JPG', 73), serie: 'B')
        ..foto('f1', server.jpeg('BURST_04.JPG', 74));
      final bericht = await lauf().laufe();
      expect(bericht.hochgeladen, 4);

      final amServer = await eigene('BURST_0');
      final zuName = {for (final a in amServer) a['name']: a['id'] as String};
      final alle = await rolle.eintraege(videos: true);

      // In der Zeitleiste steht von der Serie nur das Titelbild.
      expect(alle.where((e) => e.eigenesBild).map((e) => e.id).toSet(), {
        's1',
        'f1',
      });

      // Kennt die Kopie noch nicht alle Bilder, wartet der Stapel.
      final teilweise = await kopieMit(
        amServer.where((a) => a['name'] != 'BURST_03.JPG'),
      );
      expect(await Serienstapel(stand: stand, db: teilweise).bilde(alle), 0);

      final db = await kopieMit(amServer);
      final stapel = Serienstapel(stand: stand, db: db);
      expect(await stapel.bilde(alle), 1);
      Future<AssetData> zeile(String name) => (db.select(
        db.assets,
      )..where((t) => t.id.equals(zuName[name]!))).getSingle();
      final titel = await zeile('BURST_01.JPG');
      expect(titel.isStackCover, isTrue);
      expect(titel.stackSize, 3);
      expect((await zeile('BURST_02.JPG')).stackId, titel.stackId);
      expect((await zeile('BURST_04.JPG')).stackId, isNull);

      // Einmal je Serie: Wer sie auflöst, behält das.
      await db.unstackAssets(titel.stackId!);
      expect(await stapel.bilde(alle), 0);

      // Speicher freigeben: nur das Foto ausserhalb der Serie.
      final f = Speicherfreigabe(
        stand: stand,
        rolle: rolle,
        db: db,
        verbindung: telefon,
      );
      expect(await f.kandidaten(), ['f1']);
    },
  );

  test('Serie: ein Stapel von Hand bleibt, wie er ist (#314)', () async {
    rolle
      ..zusatz('h1', server.jpeg('BURST_11.JPG', 75), serie: 'C', titel: true)
      ..zusatz('h2', server.jpeg('BURST_12.JPG', 76), serie: 'C');
    await lauf().laufe();
    final amServer = await eigene('BURST_1');
    final db = await kopieMit(amServer);
    await db.createStack('von-hand', [
      for (final a in amServer) a['id']! as String,
    ], amServer.first['id']! as String);
    final stapel = Serienstapel(stand: stand, db: db);
    expect(await stapel.bilde(await rolle.eintraege(videos: true)), 0);
    expect(stand.gestapelteSerien(), {'C'});
  });

  Future<AssetData> zeileIn(AppDatabase db, List<Map> amServer, String name) =>
      (db.select(db.assets)..where(
            (t) => t.id.equals(
              amServer.firstWhere((a) => a['name'] == name)['id']! as String,
            ),
          ))
          .getSingle();

  test('Serie: von Hand aufgelöst, auch nach neuer Anmeldung nicht wieder '
      '(#364)', () async {
    rolle
      ..zusatz('a1', server.jpeg('BURST_21.JPG', 91), serie: 'D', titel: true)
      ..zusatz('a2', server.jpeg('BURST_22.JPG', 97), serie: 'D');
    await lauf().laufe();
    final amServer = await eigene('BURST_2');
    final db = await kopieMit(amServer);
    final alle = await rolle.eintraege(videos: true);
    expect(await Serienstapel(stand: stand, db: db).bilde(alle), 1);
    final s = (await zeileIn(db, amServer, 'BURST_21.JPG')).stackId!;
    await db.fuehreAus(SerieAufloesen(s));

    // Neu angemeldet: Der Stand der Sicherung beginnt leer, der Server sagt,
    // was er schon hat.
    final neu = Sicherungsstand.oeffne(Directory('${ordner.path}-neu'));
    addTearDown(neu.schliesse);
    for (final (lokal, name, titel) in [
      ('a1', 'BURST_21.JPG', true),
      ('a2', 'BURST_22.JPG', false),
    ]) {
      neu.erledige(
        lokal,
        DateTime(2025, 6, 1),
        ausgang: 'vorhanden',
        aufnahme: amServer.firstWhere((a) => a['name'] == name)['id'] as String,
        serie: 'D',
        serientitel: titel,
      );
    }
    expect(await Serienstapel(stand: neu, db: db).bilde(alle), 0);
    expect((await zeileIn(db, amServer, 'BURST_22.JPG')).stackId, isNull);
  });

  test('Serie: am Telefon gelichtet, die gesicherten kommen trotzdem in den '
      'Stapel (#364)', () async {
    rolle
      ..zusatz('b1', server.jpeg('BURST_31.JPG', 103), serie: 'E', titel: true)
      ..zusatz('b2', server.jpeg('BURST_32.JPG', 109), serie: 'E')
      ..zusatz('b3', server.jpeg('BURST_33.JPG', 115), serie: 'E');
    await lauf().laufe();
    rolle.eintraege_.removeWhere((e) => e.id == 'b2' || e.id == 'b3');
    final amServer = await eigene('BURST_3');
    final db = await kopieMit(amServer);
    final stapel = Serienstapel(stand: stand, db: db);
    expect(await stapel.bilde(await rolle.eintraege(videos: true)), 1);
    final titel = await zeileIn(db, amServer, 'BURST_31.JPG');
    expect(titel.isStackCover, isTrue);
    expect(titel.stackSize, 3);
  });

  test('Serie: ausgewählte Bilder bleiben eigene Fotos (#364)', () async {
    rolle
      ..zusatz('c1', server.jpeg('BURST_41.JPG', 121), serie: 'F', titel: true)
      ..zusatz('c2', server.jpeg('BURST_42.JPG', 127), serie: 'F')
      ..zusatz(
        'c3',
        server.jpeg('BURST_43.JPG', 133),
        serie: 'F',
        auswahl: true,
      );
    await lauf().laufe();
    final alle = await rolle.eintraege(videos: true);
    expect(alle.where((e) => e.eigenesBild).map((e) => e.id).toSet(), {
      'c1',
      'c3',
    });
    final amServer = await eigene('BURST_4');
    final db = await kopieMit(amServer);
    expect(await Serienstapel(stand: stand, db: db).bilde(alle), 1);
    expect((await zeileIn(db, amServer, 'BURST_42.JPG')).stackId, isNotNull);
    expect((await zeileIn(db, amServer, 'BURST_43.JPG')).stackId, isNull);
  });

  test(
    'Serie: was am Server im Papierkorb liegt, kommt nicht dazu (#364)',
    () async {
      rolle
        ..zusatz(
          'd1',
          server.jpeg('BURST_51.JPG', 139),
          serie: 'G',
          titel: true,
        )
        ..zusatz('d2', server.jpeg('BURST_52.JPG', 145), serie: 'G')
        ..zusatz('d3', server.jpeg('BURST_53.JPG', 151), serie: 'G');
      await lauf().laufe();
      final amServer = await eigene('BURST_5');
      final db = await kopieMit(amServer);
      await db.moveToTrash([
        amServer.firstWhere((a) => a['name'] == 'BURST_51.JPG')['id']!
            as String,
      ]);
      final stapel = Serienstapel(stand: stand, db: db);
      expect(await stapel.bilde(await rolle.eintraege(videos: true)), 1);
      expect((await zeileIn(db, amServer, 'BURST_51.JPG')).stackId, isNull);
      final zwei = await zeileIn(db, amServer, 'BURST_52.JPG');
      expect(zwei.stackId, isNotNull);
      expect(
        (await zeileIn(db, amServer, 'BURST_53.JPG')).stackId,
        zwei.stackId,
      );
    },
  );

  test(
    'auch vom Telefon löschen: was dazu gehört, und was im Papierkorb liegt (#205)',
    () async {
      rolle.foto('t1', server.jpeg('IMG_0601.JPG', 61));
      rolle.foto('t2', server.jpeg('IMG_0602.JPG', 62));
      rolle.foto('t3', server.jpeg('IMG_0603.JPG', 63));
      await lauf().laufe();
      final amServer = {for (final a in await aufServer()) a['name']: a['id']};
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      // t3 hat der Abgleich noch nicht gebracht.
      for (final name in ['IMG_0601.JPG', 'IMG_0602.JPG']) {
        await db.insertAsset(
          AssetsCompanion.insert(
            id: amServer[name]! as String,
            originalFileName: name,
            relativePath: 'originals/$name',
            checksum: 'pruef-$name',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2025),
            importedAt: DateTime(2026),
          ),
        );
      }
      final l = Telefonloeschung(stand: stand, rolle: rolle, db: db);
      final eins = amServer['IMG_0601.JPG']! as String;
      expect(await l.zu([eins]), ['t1']);
      expect(await l.zu(['gibt-es-nicht']), isEmpty);

      // Auf einem anderen Gerät gelöscht: liegt im Papierkorb der Kopie.
      expect(await l.ausDemPapierkorb(), isEmpty);
      await db.moveToTrash([eins]);
      expect(await l.ausDemPapierkorb(), ['t1']);

      // Was ganz fehlt, kann auch nur noch nicht abgeglichen sein: bleibt.
      expect(await l.loesche(await l.ausDemPapierkorb()), 1);
      expect(
        (await rolle.eintraege(videos: true)).map((x) => x.id),
        unorderedEquals(['t2', 't3']),
      );
      expect(await l.ausDemPapierkorb(), isEmpty, reason: 'schon weg');
      expect(await l.zu([eins]), isEmpty);
    },
  );

  test(
    'abgebrochen geht es beim nächsten Lauf an derselben Stelle weiter',
    () async {
      final film = zufall('VID_0301.MOV', 600 * 1024, 2);
      rolle.foto('e', film);
      var angekommen = 0;
      final erster = await lauf(stueck: 100 * 1024).laufe(
        abbrechen: () => angekommen >= 300 * 1024,
        meldung: (f) => angekommen = f.bytes ?? angekommen,
      );
      expect(erster.vollstaendig, isFalse);
      expect(erster.offen, 1);

      final stellen = <int>[];
      final zweiter = await lauf(stueck: 100 * 1024).laufe(
        meldung: (f) {
          if (f.bytes != null) stellen.add(f.bytes!);
        },
      );
      expect(stellen.first, 400 * 1024, reason: 'drei Stücke waren schon da');
      expect(zweiter.hochgeladen, 1);
      expect(zweiter.vollstaendig, isTrue);
    },
  );

  test('ein Fehler der Plattform trifft nur dieses Foto (#311)', () async {
    // So meldet photo_manager ein Original, das sich nicht holen lässt.
    rolle.eintraege_.add(
      Rolleneintrag(
        id: 'kaputt',
        geaendert: DateTime(2025),
        aufgenommen: DateTime(2025),
        video: false,
        dateien: (_) async =>
            throw PlatformException(code: 'pm', message: 'iCloud'),
      ),
    );
    rolle.foto('heil', server.jpeg('IMG_HEIL.JPG', 11));
    final b = await lauf().laufe();
    expect(b.hochgeladen, 1);
    expect(b.fehlgeschlagen, 1);
    expect(stand.fehler.keys, ['kaputt']);
  });

  test('nie zwei Läufe zugleich', () async {
    rolle.foto('f', server.jpeg('IMG_0401.JPG', 140));
    expect(stand.sperre('hintergrund'), isTrue);
    await expectLater(lauf().laufe(), throwsA(isA<Gesperrt>()));
    stand.gibFrei('hintergrund');
    expect((await lauf().laufe()).hochgeladen, 1);
  });

  test('wer die Sperre verliert, hört auf und räumt nichts weg', () async {
    rolle
      ..foto('m1', server.jpeg('IMG_0411.JPG', 141))
      ..foto('m2', server.jpeg('IMG_0412.JPG', 142))
      ..foto('m3', server.jpeg('IMG_0413.JPG', 143));
    // Während der Lauf bereitstellt, läuft seine Sperre ab und der Lauf im
    // Hintergrund nimmt sie – so, wie es eine lange Gruppe erlaubte.
    rolle.beimBereitstellen = (_) {
      stand.gibFrei('app');
      stand.sperre('hintergrund');
      rolle.beimBereitstellen = null;
    };
    final r = await lauf().laufe();
    expect(r.hochgeladen, 0);
    expect(r.fehlgeschlagen, 0, reason: 'kein Fehlschlag zählt zur Pause');
    expect(stand.fehler, isEmpty);
    expect(
      rolle.aufgeraeumt,
      0,
      reason: 'die Dateien im Zwischenspeicher braucht jetzt der andere',
    );
    expect(stand.sperre('app'), isFalse, reason: 'die Sperre bleibt drüben');

    stand.gibFrei('hintergrund');
    expect((await lauf().laufe()).hochgeladen, 3);
  });

  test('fehlt eine Datei, weil der andere übernahm, zählt das nicht', () async {
    final datei = server.jpeg('IMG_0421.JPG', 144);
    rolle.foto('n1', datei);
    // Angehalten, übernommen, Zwischenspeicher geleert: Beim Weiterlaufen
    // ist die Datei weg und die Sperre beim anderen.
    rolle.beimBereitstellen = (_) {
      stand.gibFrei('app');
      stand.sperre('hintergrund');
      datei.deleteSync();
    };
    final r = await lauf().laufe();
    expect(r.fehlgeschlagen, 0);
    expect(stand.fehler, isEmpty);
  });

  test(
    'ein Fehler trifft nur seinen Eintrag; Abgelehntes bleibt liegen',
    () async {
      rolle
        ..fehlt('g')
        ..foto('h', server.jpeg('IMG_0501.JPG', 160))
        ..foto('i', zufall('notiz.txt', 100, 3));
      final r = await lauf().laufe();
      expect(r.hochgeladen, 1);
      expect(r.fehlgeschlagen, 2);
      expect(stand.fehler.keys, ['g']);
      expect(stand.anzahlAbgelehnt, 1);

      // Abgelehntes geht nicht noch einmal hoch; der fehlende Eintrag wird
      // erneut versucht, bis er nach drei Fehlschlägen pausiert.
      for (var i = 0; i < 2; i++) {
        final n = await lauf().laufe();
        expect(n.hochgeladen, 0);
        expect(n.fehlgeschlagen, 2);
      }
      expect(stand.bekannt().pausiert, {'g'});

      stand.vergissFehler();
      expect(stand.bekannt().pausiert, isEmpty);
      expect(stand.anzahlAbgelehnt, 0);
    },
  );

  test('eine Gruppe belegt höchstens so viel Platz wie erlaubt', () async {
    rolle
      ..foto('j', server.jpeg('IMG_0601.JPG', 180))
      ..foto('k', server.jpeg('IMG_0602.JPG', 190))
      ..foto('l', server.jpeg('IMG_0603.JPG', 200));
    final r = await lauf(gruppeBytes: 1).laufe();
    expect(r.hochgeladen, 3);
    expect(rolle.aufgeraeumt, 3, reason: 'nach jedem Eintrag aufgeräumt');
  });

  group('in der Fotos-App bearbeitete Fotos (#271)', () {
    Future<List<int>> original(String id) async {
      final ziel = File(
        p.join(
          ordner.path,
          'geholt-$id-${DateTime.now().microsecondsSinceEpoch}',
        ),
      );
      await telefon.ladeHerunter('api/v1/aufnahmen/$id/original', ziel);
      return ziel.readAsBytesSync();
    }

    Future<Map> zeile(String name) async =>
        (await aufServer()).singleWhere((z) => z['name'] == name);

    test(
      'die Bearbeitung liegt über dem Original, auch beim zweiten Mal',
      () async {
        final roh = server.jpeg('IMG_0701.JPG', 40);
        rolle.foto('g', roh);
        await lauf().laufe();
        final id = (await zeile('IMG_0701.JPG'))['id'] as String;
        expect(await original(id), roh.readAsBytesSync());

        // In der Fotos-App bearbeitet: Das Original bleibt, die Bearbeitung
        // kommt dazu.
        final erste = server.jpeg('IMG_0701_bearbeitet.jpg', 90);
        rolle.bearbeitetesFoto('g', roh, erste, geaendert: DateTime(2025, 7));
        final r = await lauf().laufe();
        expect(r.hochgeladen, 1);
        final nachher = await zeile('IMG_0701.JPG');
        expect(nachher['id'], id, reason: 'dieselbe Aufnahme, mit allem daran');
        expect(await original(id), erste.readAsBytesSync());
        final serie = nachher['serie'] as Map;
        expect(serie['id'], startsWith('variante:'));
        expect(serie['groesse'], 2, reason: 'das Original liegt dahinter');
        expect(
          (await aufServer()).where((z) => z['name'] == 'IMG_0701.JPG'),
          hasLength(1),
          reason: 'im Raster nur die Bearbeitung',
        );
        expect((await lauf().laufe()).hochgeladen, 0, reason: 'nichts doppelt');

        // Noch einmal bearbeitet: wieder auf die Hauptversion.
        final zweite = server.jpeg('IMG_0701_bearbeitet.jpg', 150);
        rolle.bearbeitetesFoto('g', roh, zweite, geaendert: DateTime(2025, 8));
        await lauf().laufe();
        final zuletzt = await zeile('IMG_0701.JPG');
        expect(zuletzt['id'], id);
        expect(await original(id), zweite.readAsBytesSync());
        expect((zuletzt['serie'] as Map)['groesse'], 3);
      },
    );

    test('ein neuer Änderungsstand mit derselben Bearbeitung lädt nichts '
        '(#772)', () async {
      final roh = server.jpeg('IMG_0772.JPG', 23);
      final erste = server.jpeg('IMG_0772_bearbeitet.jpg', 27);
      rolle.bearbeitetesFoto('k', roh, erste, kennzeichen: 'bearbeitet:aa');
      expect((await lauf().laufe()).hochgeladen, 1);
      expect(stand.kennzeichen('k'), 'bearbeitet:aa');

      // Favorit, Album, Analyse der Fotos-App: neuer Änderungsstand, die
      // Bearbeitung ist dieselbe. Bis dahin kam das Original (unter iOS
      // aus iCloud) und wurde gehasht, nur um festzustellen, dass nichts
      // Neues da ist.
      final angefragt = <String>[];
      rolle
        ..bearbeite('k', amTelefon: true)
        ..beimBereitstellen = angefragt.add;
      final r = await lauf().laufe();
      expect(angefragt, isEmpty);
      expect(r.offen, 0);
      expect(r.hochgeladen + r.vorhanden, 0);
      expect(stand.kennzeichen('k'), 'bearbeitet:aa');
      await lauf().laufe();
      expect(angefragt, isEmpty, reason: 'der neue Stand ist vermerkt');

      // Wirklich neu bearbeitet: anderes Kennzeichen, die neue Bearbeitung
      // geht.
      final zweite = server.jpeg('IMG_0772_bearbeitet.jpg', 37);
      rolle.bearbeitetesFoto(
        'k',
        roh,
        zweite,
        geaendert: DateTime(2025, 8),
        kennzeichen: 'bearbeitet:bb',
      );
      expect((await lauf().laufe()).hochgeladen, 1);
      expect(angefragt, ['k']);
      final id = (await zeile('IMG_0772.JPG'))['id'] as String;
      expect(await original(id), zweite.readAsBytesSync());
      expect(stand.kennzeichen('k'), 'bearbeitet:bb');
    });

    test('ohne gemerktes Kennzeichen wie bisher: neu angesehen, danach '
        'gemerkt (#772)', () async {
      final roh = server.jpeg('IMG_0773.JPG', 43);
      final bearbeitung = server.jpeg('IMG_0773_bearbeitet.jpg', 47);
      // Gesichert, bevor die Rolle Kennzeichen kannte.
      rolle.bearbeitetesFoto('m', roh, bearbeitung);
      await lauf().laufe();
      expect(stand.kennzeichen('m'), isNull);

      rolle.bearbeitetesFoto(
        'm',
        roh,
        bearbeitung,
        geaendert: DateTime(2025, 7),
        kennzeichen: 'bearbeitet:cc',
      );
      final angefragt = <String>[];
      rolle.beimBereitstellen = angefragt.add;
      expect((await lauf().laufe()).hochgeladen, 0);
      expect(angefragt, ['m']);
      expect(stand.kennzeichen('m'), 'bearbeitet:cc');

      rolle.bearbeite('m', amTelefon: true);
      await lauf().laufe();
      expect(angefragt, ['m'], reason: 'beim nächsten Mal nicht mehr');
    });

    test('Original und Bearbeitung im selben Lauf', () async {
      final roh = server.jpeg('IMG_0702.JPG', 60);
      final bearbeitung = server.jpeg('IMG_0702_bearbeitet.jpg', 210);
      rolle.bearbeitetesFoto('h', roh, bearbeitung);
      final r = await lauf().laufe();
      expect(r.hochgeladen, 1);
      final z = await zeile('IMG_0702.JPG');
      expect(await original(z['id'] as String), bearbeitung.readAsBytesSync());
      expect((z['serie'] as Map)['groesse'], 2);
    });

    test('am Rechner bearbeitet: der Betrachter nimmt nicht mehr das Foto '
        'vom Telefon (#437)', () async {
      Future<AssetData> amServer(String id) async => AssetData.fromJson(
        (await telefon.hole('api/v1/aufnahmen/$id')).cast<String, Object?>(),
      );
      final roh = server.jpeg('IMG_0704.JPG', 170);
      final roh2 = server.jpeg('IMG_0705.JPG', 0);
      final bearbeitung = server.jpeg('IMG_0705_bearbeitet.jpg', 250);
      rolle
        ..foto('k', roh)
        ..bearbeitetesFoto('l', roh2, bearbeitung);
      await lauf().laufe();
      final k = (await zeile('IMG_0704.JPG'))['id'] as String;
      final l = (await zeile('IMG_0705.JPG'))['id'] as String;

      // Was das Telefon sicherte, ist, was der Server zeigt – auch eine
      // Bearbeitung aus der Fotos-App.
      for (final id in [k, l]) {
        final a = await amServer(id);
        expect(stand.gesichertAls(id)!.pruefsumme, a.checksum);
        expect(
          Geraetefotos.zeigtDasselbe(a, stand.gesichertAls(id)!.pruefsumme),
          isTrue,
        );
      }

      // Am Rechner zugeschnitten: dieselbe Aufnahme, eine neue Datei (in
      // anderer Grösse, damit sie keinem Foto der anderen Tests gleicht).
      final zuschnitt =
          File(p.join(server.ordner.path, 'eingang', 'IMG_0704.jpg'))
            ..writeAsBytesSync(
              img.encodeJpg(
                img.fill(
                  img.Image(width: 40, height: 30),
                  color: img.ColorRgb8(170, 120, 85),
                ),
              ),
            );
      await TusHochladen(telefon).lade(zuschnitt, 'api/v1/hochladen', {
        'filename': 'IMG_0704.jpg',
        'bearbeitungVon': (await amServer(k)).checksum,
      });
      final nachher = await amServer(k);
      expect(nachher.id, k);
      expect(
        Geraetefotos.zeigtDasselbe(nachher, stand.gesichertAls(k)!.pruefsumme),
        isFalse,
      );
      // Ein Eintrag von vor 0.20 ohne Prüfsumme: Der Variantenstapel
      // verrät die Bearbeitung.
      expect(Geraetefotos.zeigtDasselbe(nachher, null), isFalse);
      expect(
        Geraetefotos.zeigtDasselbe(
          await amServer(k).then((a) => a.copyWith(stackId: const Value(null))),
          null,
        ),
        isTrue,
      );
    });

    test(
      'neu eingerichtet: dieselbe Aufnahme mit anderen Metadaten geht '
      'nicht noch einmal hoch, ihre Bearbeitung kommt darüber (#516)',
      () async {
        final roh = server.jpeg('IMG_0716.JPG', 33);
        rolle.foto('n', roh);
        await lauf().laufe();
        final id = (await zeile('IMG_0716.JPG'))['id'] as String;

        // Neu eingerichtet: Die App weiss nichts mehr, und iOS liefert das
        // Original mit anders geschriebenen Metadaten – hier ein
        // Kommentarblock mehr. Dazu eine Bearbeitung aus der Fotos-App.
        stand.schliesse();
        stand = Sicherungsstand.oeffne(Directory('${ordner.path}-neu'))
          ..einstellungen = const Sicherungseinstellungen(an: true);
        final bytes = roh.readAsBytesSync();
        final anders =
            File(p.join(server.ordner.path, 'rolle-neu', 'IMG_0716.JPG'))
              ..createSync(recursive: true)
              ..writeAsBytesSync([
                ...bytes.sublist(0, 2),
                0xFF, 0xFE, 0, 5, 0x69, 0x4F, 0x53, // Kommentar „iOS“
                ...bytes.sublist(2),
              ]);
        final bearbeitung = server.jpeg('IMG_0716_bearbeitet.jpg', 222);
        rolle = _Rolle()..bearbeitetesFoto('n', anders, bearbeitung);
        await lauf().laufe();

        final nachher = await eigene('IMG_0716');
        expect(
          nachher,
          hasLength(1),
          reason: 'kein zweites Foto und keine lose Bearbeitung',
        );
        expect(nachher.single['id'], id);
        expect(await original(id), bearbeitung.readAsBytesSync());
        expect((nachher.single['serie'] as Map)['groesse'], 2);
        expect(stand.gesichertAls(id), isNotNull);
        expect((await lauf().laufe()).hochgeladen, 0, reason: 'nichts doppelt');
      },
    );

    /// Ein Film, wie ihn der Server als Video erkennt (`ftyp`), mit
    /// zufälligem Inhalt.
    File film(String name, int saat) {
      final r = Random(saat);
      return File(
          p.join(
            server.ordner.path,
            'rolle',
            '${DateTime.now().microsecondsSinceEpoch}',
            name,
          ),
        )
        ..createSync(recursive: true)
        ..writeAsBytesSync([
          0, 0, 0, 20, ...'ftypqt  '.codeUnits, //
          ...List.generate(3000, (_) => r.nextInt(256)),
        ]);
    }

    test('eine Zeitlupe: über dem Clip liegt die Fassung, die Fotos '
        'abspielt, und dieselbe nur einmal (#750)', () async {
      final clip = film('IMG_0750.MOV', 750);
      var gerendert = 0;
      File fassung() => film('IMG_0750_bearbeitet.mov', 7500 + gerendert++);
      rolle.zeitlupe('z', clip, fassung: fassung);
      final r = await lauf().laufe();
      expect(r.hochgeladen, 1);
      final z = await zeile('IMG_0750.MOV');
      final id = z['id'] as String;
      expect((z['serie'] as Map)['groesse'], 2, reason: 'der Clip dahinter');
      final oben = await original(id);
      expect(oben, isNot(clip.readAsBytesSync()));
      expect(stand.videofassung('z'), 'zeitlupe:ohne');
      expect(stand.gesichert('z')?.aufnahme, id);
      expect((await lauf().laufe()).hochgeladen, 0, reason: 'nichts doppelt');

      // Favorit oder Analyse der Fotos-App bei einem bearbeiteten Video: Die
      // Fassung ist dieselbe – sie wird nicht noch einmal gerendert und
      // liegt nicht ein zweites Mal da. Seit #772 lädt der Lauf dafür auch
      // den Clip nicht mehr.
      final angefragt = <String>[];
      rolle
        ..bearbeite('z', amTelefon: true)
        ..beimBereitstellen = angefragt.add;
      final neu = await lauf().laufe();
      expect(angefragt, isEmpty, reason: 'gleiches Kennzeichen (#772)');
      rolle.beimBereitstellen = null;
      expect(neu.hochgeladen, 0);
      expect(gerendert, 1);
      expect(((await zeile('IMG_0750.MOV'))['serie'] as Map)['groesse'], 2);
      expect(stand.gesichert('z')?.aufnahme, id, reason: 'nicht der Clip');
      expect(await original(id), oben);

      // In Fotos anders verlangsamt: wieder auf die Hauptversion.
      rolle.zeitlupe(
        'z',
        clip,
        fassung: fassung,
        kennzeichen: 'zeitlupe:ab12',
        geaendert: DateTime(2025, 9),
      );
      expect((await lauf().laufe()).hochgeladen, 1);
      final zuletzt = await zeile('IMG_0750.MOV');
      expect(zuletzt['id'], id);
      expect((zuletzt['serie'] as Map)['groesse'], 3);
      expect(stand.videofassung('z'), 'zeitlupe:ab12');
    });

    test('eine in Fotos zurückgesetzte Zeitlupe bekommt wieder die Fassung '
        'mit der Standardstelle (#773)', () async {
      final clip = film('IMG_7730.MOV', 773);
      var gerendert = 0;
      File fassung() => film('IMG_7730_bearbeitet.mov', 7730 + gerendert++);
      rolle.zeitlupe(
        'r',
        clip,
        fassung: fassung,
        kennzeichen: 'zeitlupe:ef56',
        amTelefon: true,
      );
      expect((await lauf().laufe()).hochgeladen, 1);
      final id = (await zeile('IMG_7730.MOV'))['id'] as String;
      final eigene = await original(id);

      // „Zurücksetzen“ in Fotos: keine Bearbeitung mehr, neuer
      // Änderungsstand – das sah bis dahin aus wie ein Favorit (#595).
      rolle.zeitlupe(
        'r',
        clip,
        fassung: fassung,
        amTelefon: false,
        geaendert: DateTime(2025, 9),
      );
      expect((await lauf().laufe()).hochgeladen, 1);
      expect(gerendert, 2);
      expect(stand.videofassung('r'), 'zeitlupe:ohne');
      final z = await zeile('IMG_7730.MOV');
      expect(z['id'], id);
      expect(await original(id), isNot(eigene), reason: 'die neue oben');
      expect((z['serie'] as Map)['groesse'], 3);

      // Danach ist es wieder nur ein Favorit.
      rolle.bearbeite('r', amTelefon: false);
      expect((await lauf().laufe()).hochgeladen, 0);
      expect(gerendert, 2);
    });

    test(
      'Zeitlupen, die bis 3.90 nur als Clip gingen, kommen nach (#750)',
      () async {
        final clip = film('IMG_0751.MOV', 751);
        rolle.zeitlupe('y', clip);
        expect((await lauf().laufe()).hochgeladen, 1);
        final id = (await zeile('IMG_0751.MOV'))['id'] as String;
        expect(await original(id), clip.readAsBytesSync());

        // Mit 3.91: Der Eintrag ist sicher, doch die Fassung fehlt noch.
        rolle.zeitlupe('y', clip, fassung: () => film('f.mov', 7510));
        final angefragt = <String>[];
        rolle.beimBereitstellen = angefragt.add;
        final r = await lauf().laufe();
        expect(angefragt, ['y']);
        expect(r.hochgeladen, 1, reason: 'nur die Fassung, der Clip war da');
        final z = await zeile('IMG_0751.MOV');
        expect(z['id'], id);
        expect((z['serie'] as Map)['groesse'], 2);
        expect(stand.videofassung('y'), 'zeitlupe:ohne');

        // Danach nicht mehr.
        final danach = await lauf().laufe();
        expect(angefragt, ['y']);
        expect(danach.offen, 0);
      },
    );

    test('ein neu eingerichtetes Telefon rendert eine Zeitlupe, die der '
        'Server schon hat, nicht noch einmal (#769)', () async {
      final clip = film('IMG_0769.MOV', 769);
      var gerendert = 0;
      File fassung() => film('IMG_0769_bearbeitet.mov', 7690 + gerendert++);
      rolle.zeitlupe('n', clip, fassung: fassung, kennzeichen: 'zeitlupe:n7');
      expect((await lauf().laufe()).hochgeladen, 1);
      final z = await zeile('IMG_0769.MOV');
      final id = z['id'] as String;
      expect((z['serie'] as Map)['groesse'], 2);
      final oben = await original(id);

      stand.schliesse();
      stand = Sicherungsstand.oeffne(Directory('${ordner.path}-neu'))
        ..einstellungen = const Sicherungseinstellungen(an: true);
      final r = await lauf().laufe();
      expect(r.hochgeladen, 0);
      expect(gerendert, 1, reason: 'nicht noch einmal gerendert');
      expect(((await zeile('IMG_0769.MOV'))['serie'] as Map)['groesse'], 2);
      expect(await original(id), oben);
      expect(stand.gesichert('n')?.aufnahme, id, reason: 'nicht der Clip');
      expect(stand.videofassung('n'), 'zeitlupe:n7');
      expect((await lauf().laufe()).offen, 0);
    });

    test('eine am Server gelöschte Zeitlupe kommt beim Nachholen nicht '
        'zurück (#765)', () async {
      final alt = Serververbindung(
        server.adresse,
        telefon.token,
        client: _OhneVideobearbeitung(),
      );
      addTearDown(alt.schliesse);
      final clip = film('IMG_0765.MOV', 765);
      rolle.zeitlupe('g', clip, fassung: () => film('f.mov', 7650));
      await Sicherungslauf(
        rolle: rolle,
        verbindung: alt,
        stand: stand,
        wer: 'app',
      ).laufe();
      final id = (await zeile('IMG_0765.MOV'))['id'] as String;
      await telefon.schicke('api/v1/befehle', InDenPapierkorb([id]).alsJson());
      await leereServerpapierkorb(telefon, ids: [id]);

      final r = await lauf().laufe();
      expect(r.hochgeladen, 0);
      expect(await eigene('IMG_0765'), isEmpty, reason: 'nichts ging hoch');
      expect(r.offen, 0);
      // Gefragt mit der Prüfsumme aus dem Stand (#780).
      expect(rolle.clipGeladen, ['g']);
      // Erledigt: Der nächste Lauf fragt nicht noch einmal.
      final angefragt = <String>[];
      rolle.beimBereitstellen = angefragt.add;
      await lauf().laufe();
      expect(angefragt, isEmpty);
    });

    group('Nachholen mit der Prüfsumme des Clips aus dem Stand (#780)', () {
      Sicherungslauf alterServer() {
        final alt = Serververbindung(
          server.adresse,
          telefon.token,
          client: _OhneVideobearbeitung(),
        );
        addTearDown(alt.schliesse);
        return Sicherungslauf(
          rolle: rolle,
          verbindung: alt,
          stand: stand,
          wer: 'app',
        );
      }

      test('es wird nur gerendert, der Clip kommt nicht noch einmal', () async {
        final clip = film('IMG_0780.MOV', 780);
        var gerendert = 0;
        rolle.zeitlupe(
          'q',
          clip,
          fassung: () => film('IMG_0780_bearbeitet.mov', 7800 + gerendert++),
        );
        // Bis 3.90 nur der Clip.
        await alterServer().laufe();
        final id = (await zeile('IMG_0780.MOV'))['id'] as String;
        expect(rolle.clipGeladen, ['q']);
        expect(stand.videofassung('q'), isNull);

        final r = await lauf().laufe();
        expect(rolle.clipGeladen, ['q'], reason: 'kein zweiter Download');
        expect(r.hochgeladen, 1);
        expect(r.fehlgeschlagen, 0);
        expect(gerendert, 1);
        final z = await zeile('IMG_0780.MOV');
        expect(z['id'], id);
        expect((z['serie'] as Map)['groesse'], 2);
        expect(await original(id), isNot(clip.readAsBytesSync()));
        expect(stand.videofassung('q'), 'zeitlupe:ohne');
        expect(stand.gesichert('q')?.aufnahme, id);
        expect((await lauf().laufe()).offen, 0);
        expect(gerendert, 1);
      });

      test('die Vorab-Frage (#769) greift: Liegt die Fassung schon am '
          'Server, wird nichts gerendert und nichts geladen', () async {
        final clip = film('IMG_0781.MOV', 781);
        var gerendert = 0;
        rolle.zeitlupe(
          'p',
          clip,
          fassung: () => film('IMG_0781_bearbeitet.mov', 7810 + gerendert++),
        );
        await alterServer().laufe();
        final erster = stand;

        // Ein zweites Telefon mit derselben Zeitlupe legt die Fassung über
        // den Clip.
        stand = Sicherungsstand.oeffne(Directory('${ordner.path}-zweites'))
          ..einstellungen = const Sicherungseinstellungen(an: true);
        expect((await lauf().laufe()).hochgeladen, 1);
        expect(gerendert, 1);
        stand.schliesse();
        stand = erster;
        final z = await zeile('IMG_0781.MOV');
        final id = z['id'] as String;
        expect((z['serie'] as Map)['groesse'], 2);
        final oben = await original(id);
        rolle.clipGeladen.clear();

        final r = await lauf().laufe();
        expect(r.hochgeladen, 0);
        expect(r.offen, 0);
        expect(rolle.clipGeladen, isEmpty);
        expect(gerendert, 1, reason: 'nicht noch einmal gerendert');
        expect(((await zeile('IMG_0781.MOV'))['serie'] as Map)['groesse'], 2);
        expect(await original(id), oben);
        expect(stand.gesichert('p')?.aufnahme, id, reason: 'nicht der Clip');
        expect(stand.videofassung('p'), 'zeitlupe:ohne');
      });

      test('ohne gespeicherte Prüfsumme wie bisher', () async {
        final clip = film('IMG_0782.MOV', 782);
        rolle.zeitlupe('o', clip, fassung: () => film('f782.mov', 7820));
        await alterServer().laufe();
        final id = (await zeile('IMG_0782.MOV'))['id'] as String;
        // Ein Stand von vor 0.20 kennt die Prüfsumme nicht.
        final damals = stand.bekannt().erledigt['o']!;
        stand.erledige(
          'o',
          DateTime.fromMillisecondsSinceEpoch(damals),
          ausgang: 'hochgeladen',
          aufnahme: id,
        );
        expect(stand.gesichert('o')?.pruefsumme, isNull);

        expect((await lauf().laufe()).hochgeladen, 1);
        expect(rolle.clipGeladen, ['o', 'o'], reason: 'der Clip kam wieder');
        final z = await zeile('IMG_0782.MOV');
        expect(z['id'], id);
        expect((z['serie'] as Map)['groesse'], 2);
        expect(stand.videofassung('o'), 'zeitlupe:ohne');
      });
    });

    group('in Fotos zurückgesetzte Bearbeitung (#779)', () {
      test(
        'das Original wird wieder Hauptversion, ohne dass es kommt',
        () async {
          final roh = server.jpeg('IMG_7791.JPG', 105);
          final bearbeitung = server.jpeg('IMG_7791_bearbeitet.jpg', 111);
          rolle.bearbeitetesFoto(
            'a',
            roh,
            bearbeitung,
            kennzeichen: 'bearbeitet:a1',
          );
          expect((await lauf().laufe()).hochgeladen, 1);
          final id = (await zeile('IMG_7791.JPG'))['id'] as String;
          expect(await original(id), bearbeitung.readAsBytesSync());

          final angefragt = <String>[];
          rolle
            ..zurueckgesetzt('a', roh)
            ..beimBereitstellen = angefragt.add;
          final r = await lauf().laufe();
          expect(angefragt, isEmpty, reason: 'das Original kam nicht');
          expect(r.offen, 0);
          expect(r.hochgeladen + r.vorhanden + r.fehlgeschlagen, 0);
          final oben = (await eigene('IMG_7791')).single;
          expect(oben['id'], isNot(id));
          expect(await original(oben['id'] as String), roh.readAsBytesSync());
          expect(
            (oben['serie'] as Map)['groesse'],
            2,
            reason: 'die Bearbeitung bleibt als Variante',
          );
          expect(stand.gesichert('a')?.aufnahme, oben['id']);
          expect(stand.kennzeichen('a'), isNull);

          // Danach ist es wieder nur ein Favorit.
          rolle.bearbeite('a', amTelefon: false);
          expect((await lauf().laufe()).offen, 0);
          expect(angefragt, isEmpty);
          expect((await eigene('IMG_7791')).single['id'], oben['id']);
        },
      );

      test('ein Server ohne die Fähigkeit: wie bisher nur das Datum', () async {
        final alt = Serververbindung(
          server.adresse,
          telefon.token,
          client: _OhneVideobearbeitung('hauptversion'),
        );
        addTearDown(alt.schliesse);
        final roh = server.jpeg('IMG_7792.JPG', 107);
        final bearbeitung = server.jpeg('IMG_7792_bearbeitet.jpg', 113);
        rolle.bearbeitetesFoto(
          'b',
          roh,
          bearbeitung,
          kennzeichen: 'bearbeitet:b1',
        );
        await lauf().laufe();
        final id = (await zeile('IMG_7792.JPG'))['id'] as String;

        final angefragt = <String>[];
        rolle
          ..zurueckgesetzt('b', roh)
          ..beimBereitstellen = angefragt.add;
        final r = await Sicherungslauf(
          rolle: rolle,
          verbindung: alt,
          stand: stand,
          wer: 'app',
        ).laufe();
        expect(angefragt, isEmpty);
        expect(r.offen, 0);
        expect((await eigene('IMG_7792')).single['id'], id);
        expect(await original(id), bearbeitung.readAsBytesSync());
        expect(
          stand.bekannt().erledigt['b'],
          DateTime(2025, 9).millisecondsSinceEpoch,
        );
        expect(stand.gesichert('b')?.aufnahme, id);
        expect(stand.kennzeichen('b'), 'bearbeitet:b1');
      });

      test(
        'ohne gemerktes Original wird es einmal geladen und gehasht',
        () async {
          final roh = server.jpeg('IMG_7793.JPG', 117);
          final bearbeitung = server.jpeg('IMG_7793_bearbeitet.jpg', 119);
          rolle.bearbeitetesFoto(
            'c',
            roh,
            bearbeitung,
            kennzeichen: 'bearbeitet:c1',
          );
          await lauf().laufe();
          // Gesichert vor #779: Der Stand kennt das Original nicht.
          final g = stand.gesichert('c')!;
          stand.erledige(
            'c',
            DateTime.fromMillisecondsSinceEpoch(stand.bekannt().erledigt['c']!),
            ausgang: 'hochgeladen',
            aufnahme: g.aufnahme,
            pruefsumme: g.pruefsumme,
            kennzeichen: 'bearbeitet:c1',
          );
          expect(stand.original('c'), isNull);

          final angefragt = <String>[];
          rolle
            ..zurueckgesetzt('c', roh)
            ..beimBereitstellen = angefragt.add;
          final r = await lauf().laufe();
          expect(angefragt, ['c']);
          expect(r.hochgeladen, 0, reason: 'das Original lag schon da');
          expect(r.offen, 0);
          final oben = (await eigene('IMG_7793')).single;
          expect(oben['id'], isNot(g.aufnahme));
          expect(await original(oben['id'] as String), roh.readAsBytesSync());
          expect((oben['serie'] as Map)['groesse'], 2);
          expect(stand.gesichert('c')?.aufnahme, oben['id']);
          expect(stand.kennzeichen('c'), isNull);
          expect(stand.original('c'), isNotNull);

          rolle.bearbeite('c', amTelefon: false);
          await lauf().laufe();
          expect(angefragt, ['c'], reason: 'nur einmal');
        },
      );

      test('fehlt das Original am Server, geht es nicht hoch', () async {
        final roh = server.jpeg('IMG_7795.JPG', 125);
        final bearbeitung = server.jpeg('IMG_7795_bearbeitet.jpg', 135);
        rolle.bearbeitetesFoto(
          'e',
          roh,
          bearbeitung,
          kennzeichen: 'bearbeitet:e1',
        );
        await lauf().laufe();
        final id = (await zeile('IMG_7795.JPG'))['id'] as String;
        final g = stand.gesichert('e')!;
        stand.erledige(
          'e',
          DateTime.fromMillisecondsSinceEpoch(stand.bekannt().erledigt['e']!),
          ausgang: 'hochgeladen',
          aufnahme: g.aufnahme,
          pruefsumme: g.pruefsumme,
          kennzeichen: 'bearbeitet:e1',
        );

        // Ein Original, das der Server nicht kennt – wie dort gelöscht.
        final anders = server.jpeg('IMG_7795_anders.JPG', 147);
        final angefragt = <String>[];
        rolle
          ..zurueckgesetzt('e', anders)
          ..beimBereitstellen = angefragt.add;
        final r = await lauf().laufe();
        expect(angefragt, ['e']);
        expect(r.hochgeladen, 0);
        expect(r.offen, 0);
        expect([for (final a in await eigene('IMG_7795')) a['id']], [id]);
        expect(await original(id), bearbeitung.readAsBytesSync());
        expect(stand.gesichert('e')?.aufnahme, id);
        expect(stand.gesichert('e')?.pruefsumme, g.pruefsumme);
        expect(stand.kennzeichen('e'), isNull);
        expect(stand.original('e'), isNotNull);

        rolle.bearbeite('e', amTelefon: false);
        await lauf().laufe();
        expect(angefragt, ['e'], reason: 'nur einmal');
      });

      test(
        'ein gewöhnliches Video: auch das Kennzeichen seiner Fassung geht',
        () async {
          final clip = film('IMG_7794.MOV', 794);
          rolle.zeitlupe(
            'd',
            clip,
            fassung: () => film('IMG_7794_bearbeitet.mov', 7940),
            kennzeichen: 'bearbeitet:d1',
            amTelefon: true,
            gewoehnlich: true,
          );
          expect((await lauf().laufe()).hochgeladen, 1);
          expect(stand.videofassung('d'), 'bearbeitet:d1');
          final id = (await zeile('IMG_7794.MOV'))['id'] as String;
          expect(await original(id), isNot(clip.readAsBytesSync()));

          final angefragt = <String>[];
          rolle
            ..zurueckgesetzt('d', clip, video: true)
            ..beimBereitstellen = angefragt.add;
          expect((await lauf().laufe()).offen, 0);
          expect(angefragt, isEmpty);
          final oben = (await eigene('IMG_7794')).single;
          expect(await original(oben['id'] as String), clip.readAsBytesSync());
          expect((oben['serie'] as Map)['groesse'], 2);
          expect(stand.videofassung('d'), isNull);
          expect(stand.kennzeichen('d'), isNull);
        },
      );
    });

    test('ein Server bis 3.90 bekommt keine Fassung – nach seinem Update '
        'kommt sie nach (#750)', () async {
      final alt = Serververbindung(
        server.adresse,
        telefon.token,
        client: _OhneVideobearbeitung(),
      );
      addTearDown(alt.schliesse);
      final clip = film('IMG_0753.MOV', 753);
      var gerendert = 0;
      rolle.zeitlupe(
        'w',
        clip,
        fassung: () => film('IMG_0753_bearbeitet.mov', 7530 + gerendert++),
      );
      final r = await Sicherungslauf(
        rolle: rolle,
        verbindung: alt,
        stand: stand,
        wer: 'app',
      ).laufe();
      expect(r.hochgeladen, 1);
      expect(gerendert, 0);
      expect(await eigene('IMG_0753'), hasLength(1), reason: 'nur der Clip');
      expect(stand.videofassung('w'), isNull);

      expect((await lauf().laufe()).hochgeladen, 1);
      expect(gerendert, 1);
      final z = await zeile('IMG_0753.MOV');
      expect((z['serie'] as Map)['groesse'], 2);
      expect(stand.videofassung('w'), 'zeitlupe:ohne');
    });

    test('lässt sich die Fassung nicht holen, geht der Clip, und nach drei '
        'Versuchen hört das Nachholen auf (#750)', () async {
      final clip = film('IMG_0752.MOV', 752);
      rolle.zeitlupe('x', clip, scheitert: true);
      final angefragt = <String>[];
      rolle.beimBereitstellen = angefragt.add;
      final r = await lauf().laufe();
      expect(r.hochgeladen, 1);
      expect(r.fehlgeschlagen, 0);
      expect(
        await original((await zeile('IMG_0752.MOV'))['id'] as String),
        clip.readAsBytesSync(),
      );
      await lauf().laufe();
      await lauf().laufe();
      expect(angefragt, ['x', 'x', 'x']);
      await lauf().laufe();
      expect(angefragt, hasLength(3));
      expect(stand.videofassung('x'), isNull);
      expect(stand.zeitlupenOhneFassung, 1);
    });

    test('eine gescheiterte Fassung kommt nach einer Woche und auf Wunsch '
        'wieder dran (#752)', () async {
      addTearDown(() => Sicherungsstand.uhr = DateTime.now);
      final clip = film('IMG_0754.MOV', 754);
      rolle.zeitlupe('v', clip, scheitert: true);
      final angefragt = <String>[];
      rolle.beimBereitstellen = angefragt.add;
      for (var i = 0; i < 4; i++) {
        await lauf().laufe();
      }
      expect(angefragt, hasLength(3));

      // Sechs Tage später noch nicht, nach der Pause einmal.
      final start = DateTime.now();
      Sicherungsstand.uhr = () => start.add(const Duration(days: 6));
      await lauf().laufe();
      expect(angefragt, hasLength(3));
      Sicherungsstand.uhr = () => start.add(const Duration(days: 8));
      await lauf().laufe();
      await lauf().laufe();
      expect(angefragt, hasLength(4));
      expect(stand.zeitlupenOhneFassung, 1);

      // „Erneut versuchen“ auf der Sicherungsseite: sofort, und diesmal
      // klappt es.
      stand.vergissVideofassungFehler();
      expect(stand.zeitlupenOhneFassung, 0);
      rolle.zeitlupe(
        'v',
        clip,
        fassung: () => film('IMG_0754_bearbeitet.mov', 7540),
      );
      expect((await lauf().laufe()).hochgeladen, 1);
      expect(angefragt, hasLength(5));
      expect(stand.videofassung('v'), 'zeitlupe:ohne');
      expect(stand.zeitlupenOhneFassung, 0);
    });

    test('eine gescheiterte Zeitlupe, die es am Telefon nicht mehr gibt, '
        'zählt nach dem nächsten ganzen Lauf nicht mehr (#776)', () async {
      final clip = film('IMG_0776.MOV', 776);
      rolle
        ..zeitlupe('u', clip, scheitert: true)
        ..zeitlupe(
          't',
          film('IMG_0777.MOV', 777),
          fassung: () {
            return film('IMG_0777_bearbeitet.mov', 7770);
          },
        );
      for (var i = 0; i < Sicherungsstand.videofassungVersuche; i++) {
        await lauf().laufe();
      }
      expect(stand.zeitlupenOhneFassung, 1);
      expect(stand.videofassung('t'), 'zeitlupe:ohne');

      // In Fotos gelöscht – beide. Dazu ein neues Foto.
      rolle
        ..eintraege_.removeWhere((x) => x.id == 'u' || x.id == 't')
        ..foto('s', server.jpeg('IMG_0778.JPG', 778));
      // Ein Lauf, der vorher endet, räumt nichts ab.
      final abgebrochen = await lauf().laufe(abbrechen: () => true);
      expect(abgebrochen.vollstaendig, isFalse);
      expect(stand.zeitlupenOhneFassung, 1);
      final r = await lauf().laufe();
      expect(r.vollstaendig, isTrue);
      expect(stand.zeitlupenOhneFassung, 0);
      expect(
        stand.videofassung('t'),
        'zeitlupe:ohne',
        reason: 'was schon ging, bleibt – sonst ginge es noch einmal',
      );
    });

    test('eine kurze Auffrischung holt keine Fassung: Der Clip geht, die '
        'Fassung kommt im nächsten langen Lauf (#768)', () async {
      final clip = film('IMG_0768.MOV', 768);
      var gerendert = 0;
      rolle.zeitlupe(
        'k',
        clip,
        fassung: () => film('IMG_0768_bearbeitet.mov', 7680 + gerendert++),
      );
      Sicherungslauf kurz() => Sicherungslauf(
        rolle: rolle,
        verbindung: telefon,
        stand: stand,
        wer: 'hintergrund',
        nurLokal: true,
      );
      final r = await kurz().laufe();
      expect(r.hochgeladen, 1);
      expect(gerendert, 0);
      expect(
        await original((await zeile('IMG_0768.MOV'))['id'] as String),
        clip.readAsBytesSync(),
      );
      expect(stand.videofassung('k'), isNull);

      // Die nächste kurze holt sie auch nicht nach …
      final angefragt = <String>[];
      rolle.beimBereitstellen = angefragt.add;
      await kurz().laufe();
      expect(angefragt, isEmpty);
      // … die nächste lange schon.
      expect((await lauf().laufe()).hochgeladen, 1);
      expect(gerendert, 1);
      expect(stand.videofassung('k'), 'zeitlupe:ohne');
      expect(rolle.freigegeben, ['k'], reason: 'die Datei kann weg');

      // In Fotos anders verlangsamt: Ohne ihre Fassung als erledigt zu
      // gelten, ginge die neue nie hoch – die kurze lässt sie liegen.
      rolle.zeitlupe(
        'k',
        clip,
        fassung: () => film('IMG_0768_bearbeitet.mov', 7680 + gerendert++),
        kennzeichen: 'zeitlupe:cd34',
        geaendert: DateTime(2025, 9),
      );
      angefragt.clear();
      final nochmal = await kurz().laufe();
      expect(angefragt, isEmpty);
      expect(nochmal.offen, 1);
      expect((await lauf().laufe()).hochgeladen, 1);
      expect(stand.videofassung('k'), 'zeitlupe:cd34');
    });

    test('bricht der Upload einer neu gerenderten Fassung ab, verwirft der '
        'nächste Lauf den alten Ort am Server (#768)', () async {
      final clip = film('IMG_0769.MOV', 769);
      var gerendert = 0;
      // Gross genug für mehrere Stücke; jedes Rendern gibt andere Bytes.
      File fassung() {
        final r = Random(7690 + gerendert++);
        return File(
            p.join(
              server.ordner.path,
              'rolle',
              'f$gerendert',
              'IMG_0769_bearbeitet.mov',
            ),
          )
          ..createSync(recursive: true)
          ..writeAsBytesSync([
            0, 0, 0, 20, ...'ftypqt  '.codeUnits, //
            ...List.generate(300 * 1024, (_) => r.nextInt(256)),
          ]);
      }

      rolle.zeitlupe('o', clip, fassung: fassung);
      var fassungBytes = 0;
      final erster = await lauf(stueck: 100 * 1024).laufe(
        abbrechen: () => fassungBytes >= 100 * 1024,
        meldung: (f) {
          if (f.datei?.contains('_bearbeitet') ?? false) {
            fassungBytes = f.bytes ?? fassungBytes;
          }
        },
      );
      expect(erster.vollstaendig, isFalse);
      final alt = stand.orte('o')['bearbeitet'];
      expect(alt, isNotNull, reason: 'angefangen');
      Future<int> kopf(String ort) async => (await telefon.anfrage(
        'HEAD',
        ort,
        kopf: {'tus-resumable': '1.0.0'},
      )).statusCode;
      expect(await kopf(alt!.ort), 200);

      final zweiter = await lauf(stueck: 100 * 1024).laufe();
      expect(zweiter.hochgeladen, 1);
      expect(gerendert, 2);
      expect(
        await kopf(alt.ort),
        404,
        reason: 'verworfen, nicht liegen lassen',
      );
      expect(stand.orte('o'), isEmpty);
      expect(stand.videofassung('o'), 'zeitlupe:ohne');
    });

    test('ein Stand von vor #752 bekommt die Spalte, und seine gescheiterten '
        'Fassungen kommen gleich wieder dran', () {
      final ordner = Directory.systemTemp.createTempSync('pv_stand_752_');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final alt = sqlite3.open(p.join(ordner.path, Sicherungsstand.dateiname));
      alt
        ..execute(
          'CREATE TABLE videofassung (lokal TEXT PRIMARY KEY, '
          'kennzeichen TEXT, versuche INTEGER NOT NULL DEFAULT 0)',
        )
        ..execute("INSERT INTO videofassung VALUES ('a', NULL, 3)")
        ..execute("INSERT INTO videofassung VALUES ('b', 'zeitlupe:ohne', 0)")
        ..close();
      final s = Sicherungsstand.oeffne(ordner);
      addTearDown(s.schliesse);
      expect(s.videofassungErledigt(), {'b'});
      expect(s.zeitlupenOhneFassung, 1);
    });

    test(
      'ohne bekanntes Original wird die Datei gewöhnlich aufgenommen',
      () async {
        final datei = server.jpeg('IMG_0703_bearbeitet.jpg', 15);
        final kopf = await TusHochladen(telefon).lade(
          datei,
          'api/v1/hochladen',
          {'filename': 'IMG_0703_bearbeitet.jpg', 'bearbeitungVon': 'a' * 64},
        );
        expect(kopf['pv-ausgang'], 'imported');
        expect((await zeile('IMG_0703_bearbeitet.jpg'))['serie'], isNull);
      },
    );
  });
}
