// #761: Fotos aus dem Archiv direkt in anderen Apps auswählen (Android,
// GET_CONTENT/PICK). Die Auswahl fragt nur den Server, gibt Fotos als JPEG
// und Videos als MP4 ohne Ort, Originale aus einer Privatzone ohne Ort
// bzw. gar nicht, fragt bei heiklen Fotos und gilt hinter der App-Sperre.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/eigene_orte.dart';
import 'package:photo_vault_mobil/abgabe/abgabe.dart';
import 'package:photo_vault_mobil/abgabe/anfrage.dart';
import 'package:photo_vault_mobil/abgabe/archiv.dart';
import 'package:photo_vault_mobil/abgabe/holen.dart';
import 'package:photo_vault_mobil/abgabe/seite.dart';
import 'package:photo_vault_mobil/app_sperre.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';

final t = lookupAppTexte(const Locale('de'));

/// Zuhause – die Privatzone – und weit weg.
const _zuhause = (breite: 54.3, laenge: 10.1);
const _weg = (breite: 47.4, laenge: 11.0);

final _zonen = Privatzonen([
  EigenerOrtData(
    id: 'heim',
    name: 'Zuhause',
    breite: _zuhause.breite,
    laenge: _zuhause.laenge,
    radiusM: 300,
    privatzone: true,
    zuhause: true,
    angelegtAm: DateTime(2026),
  ),
]);

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
final _heic = Uint8List.fromList([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70]);
final _film = Uint8List.fromList(List.filled(32, 7));

Map<String, Object?> _zeile(
  String id,
  String name, {
  bool video = false,
  ({double breite, double laenge})? ort,
  String? konto,
}) => {
  'id': id,
  'art': video ? 'video' : 'bild',
  'name': name,
  'stand': 's-$id',
  'miniatur': true,
  if (video) 'dauer': 12.0,
  if (ort != null) 'ort': {'breite': ort.breite, 'laenge': ort.laenge},
  'konto': ?konto,
};

/// Ein Server zum Schein mit Zeitleiste, Favoriten, Alben, Suche, Prüfung
/// auf heikle Fotos und den Dateien. Schreibt jede Anfrage mit.
class _Server {
  _Server();

  final anfragen = <http.Request>[];
  var offline = false;
  List<Map<String, Object?>> zeitleiste = [
    _zeile('a', 'IMG_0001.HEIC', ort: _zuhause),
    _zeile('b', 'IMG_0002.MOV', video: true),
    _zeile('c', 'IMG_0003.JPG', ort: _weg),
  ];

  /// Was `api/v1/heikel` als heikel nennt.
  List<String> heikel = const [];

  /// Wie oft `abspielbar?pruefen=1` noch „entsteht gerade“ sagt.
  var wandelt = 2;

  /// Kennungen, deren Dateien scheitern.
  Set<String> kaputt = const {};

  List<String> get pfade => [
    for (final r in anfragen)
      '${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''}',
  ];

  http.Response _json(Object? j, [int status = 200]) => http.Response(
    jsonEncode(j),
    status,
    headers: {'content-type': 'application/json'},
  );

  late final client = MockClient((r) async {
    anfragen.add(r);
    if (offline) throw const SocketException('kein Netz');
    final pfad = r.url.path;
    final q = r.url.queryParameters;
    if (pfad == '/api/v1/aufnahmen') {
      return _json({
        'aufnahmen': q['favoriten'] == '1' ? [zeitleiste.first] : zeitleiste,
        'weiter': null,
      });
    }
    if (pfad == '/api/v1/alben') {
      return _json({
        'alben': [
          {'id': 'urlaub', 'name': 'Urlaub', 'anzahl': 2, 'titelbild': 'c'},
          {'id': 'leer', 'name': 'Leer', 'anzahl': 0},
        ],
      });
    }
    if (pfad == '/api/v1/alben/urlaub') {
      return _json({
        'album': {'id': 'urlaub', 'name': 'Urlaub'},
        'aufnahmen': [zeitleiste[2], zeitleiste[0]],
      });
    }
    if (pfad == '/api/v1/suche') {
      if (q['modus'] == 'inhalt') return _json({'fehler': 'kein Modell'}, 404);
      return _json({
        'kennungen': ['c', 'a', 'b'],
        'aufnahmen': [zeitleiste[2]],
      });
    }
    if (pfad == '/api/v1/aufnahmen/liste') {
      final ids = ((jsonDecode(r.body) as Map)['ids'] as List).cast<String>();
      return _json({
        // Absichtlich nicht in der Reihenfolge der Kennungen.
        'aufnahmen': [
          for (final z in zeitleiste.reversed)
            if (ids.contains(z['id'])) z,
        ],
      });
    }
    if (pfad == '/api/v1/heikel') {
      return _json({
        'geprueft': true,
        'aufnahmen': [
          for (final z in zeitleiste)
            if (heikel.contains(z['id'])) z,
        ],
      });
    }
    if (pfad == '/api/v1/befehle') return _json({});
    final m = RegExp(r'^/api/v1/aufnahmen/([^/]+)/([a-z]+)$').firstMatch(pfad);
    if (m == null) return http.Response('', 404);
    final id = m[1]!;
    if (kaputt.contains(id)) return http.Response('', 500);
    return switch (m[2]) {
      'jpeg' => http.Response.bytes(_jpeg, 200),
      'ohneort' => http.Response.bytes(_jpeg, 200),
      'original' => http.Response.bytes(id == 'b' ? _film : _heic, 200),
      'abspielbar' when q['pruefen'] != null =>
        wandelt-- > 0 ? _json({'bereit': false}, 202) : _json({'bereit': true}),
      'abspielbar' => http.Response.bytes(_film, 200),
      _ => http.Response('', 404),
    };
  });

  Serververbindung verbindung() => Serververbindung(
    Uri.parse('https://fotos.example/'),
    't',
    client: client,
  );
}

class _Kanal implements Abgabekanal {
  final fertige = <List<Abgabedatei>>[];
  var abgebrochen = 0;

  @override
  Future<Abgabeanfrage> anfrage() async => const Abgabeanfrage();

  @override
  Future<void> fertig(List<Abgabedatei> dateien) async => fertige.add(dateien);

  @override
  Future<void> abbrechen() async => abgebrochen++;
}

Abgabezeile _z(
  String id,
  String name, {
  bool video = false,
  ({double breite, double laenge})? ort,
}) => Abgabezeile.aus(_zeile(id, name, video: video, ort: ort))!;

void main() {
  group('Was die aufrufende App will', () {
    test('ohne Angabe oder */* alles, mit Original', () {
      for (final arten in [
        <String>[],
        ['*/*'],
      ]) {
        final a = Abgabeanfrage.ausArten(arten);
        expect((a.bilder, a.videos, a.originalErlaubt), (true, true, true));
      }
    });

    test('image/* nur Fotos, video/* nur Videos – jeweils mit Original', () {
      final b = Abgabeanfrage.ausArten(['image/*']);
      expect((b.bilder, b.videos, b.originalErlaubt), (true, false, true));
      final v = Abgabeanfrage.ausArten(['video/*']);
      expect((v.bilder, v.videos, v.originalErlaubt), (false, true, true));
    });

    test('PICK mit der Adresse der Mediathek', () {
      final a = Abgabeanfrage.ausArten(['vnd.android.cursor.dir/image']);
      expect((a.bilder, a.videos, a.originalErlaubt), (true, false, true));
    });

    test('nur einzelne Arten: kein Original, sonst käme ein HEIC', () {
      final a = Abgabeanfrage.ausArten(['image/jpeg', 'image/png']);
      expect((a.bilder, a.videos, a.originalErlaubt), (true, false, false));
    });

    test('nur PDF: nichts Passendes', () {
      expect(
        Abgabeanfrage.ausArten(['application/pdf']).nichtsPassendes,
        isTrue,
      );
    });

    test('mehrere und der Name der App kommen mit', () {
      final a = Abgabeanfrage.ausArten(
        ['image/*'],
        mehrere: true,
        aufrufer: 'Messenger',
      );
      expect((a.mehrere, a.aufrufer), (true, 'Messenger'));
    });
  });

  group('Fassung', () {
    Abgabefassung f(
      Abgabezeile z, {
      bool original = false,
      Privatzonen? zonen,
    }) => abgabefassung(z, original: original, zonen: zonen);

    test('ohne Ort: Fotos als JPEG, Videos als MP4', () {
      expect(f(_z('a', 'x.heic', ort: _zuhause)), Abgabefassung.jpeg);
      expect(f(_z('b', 'x.mov', video: true)), Abgabefassung.mp4);
    });

    test('Original ausserhalb einer Zone und ohne Ort: wie aufgenommen', () {
      expect(
        f(_z('c', 'x.jpg', ort: _weg), original: true, zonen: _zonen),
        Abgabefassung.original,
      );
      expect(
        f(_z('b', 'x.mov', video: true), original: true, zonen: null),
        Abgabefassung.original,
      );
    });

    test('Original aus einer Zone: Foto ohne Ort, Video gar nicht', () {
      expect(
        f(_z('a', 'x.heic', ort: _zuhause), original: true, zonen: _zonen),
        Abgabefassung.originalOhneOrt,
      );
      expect(
        f(
          _z('v', 'x.mov', video: true, ort: _zuhause),
          original: true,
          zonen: _zonen,
        ),
        Abgabefassung.auslassen,
      );
    });

    test('Zonen unbekannt: jedes mit Ort wie aus einer Zone', () {
      expect(
        f(_z('c', 'x.jpg', ort: _weg), original: true, zonen: null),
        Abgabefassung.originalOhneOrt,
      );
    });
  });

  group('Privatzonen aus der Kopie', () {
    late Directory ordner;
    setUp(() => ordner = Directory.systemTemp.createTempSync('pv_abgabe_'));
    tearDown(() => ordner.deleteSync(recursive: true));

    test('nur die Zonen, nur gelesen', () async {
      final db = await AppDatabase.open(ordner);
      await db.speichereEigenenOrt(
        EigeneOrteCompanion.insert(
          id: 'heim',
          name: 'Zuhause',
          breite: _zuhause.breite,
          laenge: _zuhause.laenge,
          radiusM: 300,
          privatzone: const Value(true),
          angelegtAm: DateTime(2026),
        ),
      );
      await db.speichereEigenenOrt(
        EigeneOrteCompanion.insert(
          id: 'kita',
          name: 'Kita',
          breite: _weg.breite,
          laenge: _weg.laenge,
          radiusM: 300,
          angelegtAm: DateTime(2026),
        ),
      );
      await db.close();
      final zonen = await privatzonenAusKopie(ordner);
      expect([for (final z in zonen!.zonen) z.id], ['heim']);
      expect(zonen.enthaelt(_zuhause.breite, _zuhause.laenge), isTrue);
      expect(zonen.enthaelt(_weg.breite, _weg.laenge), isFalse);
    });

    test('ohne oder mit kaputter Kopie: unbekannt', () async {
      expect(await privatzonenAusKopie(ordner), isNull);
      File('${ordner.path}/library.sqlite').writeAsStringSync('kaputt');
      expect(await privatzonenAusKopie(ordner), isNull);
    });
  });

  group('Archiv', () {
    test('Zeitleiste ohne Fotos von Partnern, nur gefragte Arten', () async {
      final s = _Server()
        ..zeitleiste = [
          _zeile('a', 'a.jpg'),
          _zeile('p', 'p.jpg', konto: 'partner'),
          _zeile('b', 'b.mov', video: true),
        ];
      final nurFotos = Archiv(
        s.verbindung(),
        Abgabeanfrage.ausArten(['image/*']),
      );
      final seite = await nurFotos.zuletzt();
      expect([for (final z in seite.zeilen) z.id], ['a']);
      final alle = Archiv(s.verbindung(), const Abgabeanfrage());
      expect([for (final z in (await alle.zuletzt()).zeilen) z.id], ['a', 'b']);
      expect([for (final z in (await alle.favoriten()).zeilen) z.id], ['a']);
      expect(s.pfade.last, contains('favoriten=1'));
    });

    test('Alben ohne leere, ein Album in seiner Reihenfolge', () async {
      final s = _Server();
      final a = Archiv(s.verbindung(), const Abgabeanfrage());
      final alben = await a.alben();
      expect([for (final x in alben) x.id], ['urlaub']);
      expect(alben.single.titelbild, 'c');
      expect(
        [for (final z in (await a.album('urlaub')).zeilen) z.id],
        ['c', 'a'],
      );
    });

    test('Suche: ohne Modell im Text, weiter in der Reihenfolge der '
        'Kennungen', () async {
      final s = _Server();
      final a = Archiv(s.verbindung(), const Abgabeanfrage());
      final r = await a.suche('Strand', inhalt: true);
      expect(r.inhaltGeht, isFalse);
      expect([for (final z in r.seite.zeilen) z.id], ['c']);
      expect(r.seite.weiter, '1');
      final mehr = await a.suchtreffer(r.kennungen, r.seite.weiter!);
      expect([for (final z in mehr.zeilen) z.id], ['a', 'b']);
      expect(mehr.weiter, isNull);
    });

    test('nur Fotos: die Suche filtert schon am Server', () async {
      final s = _Server();
      final a = Archiv(s.verbindung(), Abgabeanfrage.ausArten(['image/*']));
      await a.suche('Strand', inhalt: false);
      expect(s.anfragen.last.url.queryParameters['art'], 'bild');
    });
  });

  group('Holen', () {
    late Directory ordner;
    setUp(() => ordner = Directory.systemTemp.createTempSync('pv_abgabe_'));
    tearDown(() => ordner.deleteSync(recursive: true));

    Abgabeholer holer(_Server s) => Abgabeholer(
      s.verbindung(),
      ordner: ordner,
      takt: const Duration(milliseconds: 1),
    );

    test('ohne Ort: JPEG mit 4096 px und MP4 nach dem Umwandeln', () async {
      final s = _Server();
      final staende = <Ladestand>[];
      final r = await holer(s).hole(
        [
          _z('a', 'IMG_0001.HEIC', ort: _zuhause),
          _z('b', 'IMG_0002.MOV', video: true),
        ],
        original: false,
        zonen: _zonen,
        stand: staende.add,
      );
      expect(r.gescheitert, 0);
      expect(
        [for (final d in r.dateien) d.name],
        ['IMG_0001.jpg', 'IMG_0002.mp4'],
      );
      expect([for (final d in r.dateien) d.art], ['image/jpeg', 'video/mp4']);
      expect(File(r.dateien.first.pfad).readAsBytesSync(), _jpeg);
      expect(p(r.dateien.first.pfad, ordner), isTrue);
      expect(s.pfade, contains('GET /api/v1/aufnahmen/a/jpeg?kante=4096'));
      expect(
        s.pfade,
        isNot(contains(startsWith('GET /api/v1/aufnahmen/a/original'))),
      );
      expect(
        s.pfade.where(
          (x) => x == 'GET /api/v1/aufnahmen/b/abspielbar?pruefen=1',
        ),
        hasLength(3),
      );
      expect(staende.any((x) => x.wandelt && x.nr == 2), isTrue);
    });

    test('Original: aus der Zone ohne Ort (HEIC kommt als JPEG), sonst wie '
        'aufgenommen, ein Video aus der Zone bleibt liegen', () async {
      final s = _Server();
      final r = await holer(s).hole(
        [
          _z('a', 'IMG_0001.HEIC', ort: _zuhause),
          _z('c', 'IMG_0003.HEIC', ort: _weg),
          _z('v', 'IMG_0004.MOV', video: true, ort: _zuhause),
          _z('b', 'IMG_0002.MOV', video: true),
        ],
        original: true,
        zonen: _zonen,
      );
      expect(r.ausgelassen, 1);
      expect(
        [for (final d in r.dateien) (d.name, d.art)],
        [
          ('IMG_0001.jpg', 'image/jpeg'),
          ('IMG_0003.HEIC', 'image/heic'),
          ('IMG_0002.MOV', 'video/quicktime'),
        ],
      );
      expect(s.pfade, contains('GET /api/v1/aufnahmen/a/ohneort'));
      expect(s.pfade, contains('GET /api/v1/aufnahmen/c/original'));
      expect(s.pfade.where((x) => x.contains('/v/')), isEmpty);
    });

    test('gleiche Namen bleiben getrennt', () async {
      final r = await holer(_Server()).hole(
        [_z('a', 'bild.jpg'), _z('c', 'bild.jpg')],
        original: false,
        zonen: null,
      );
      expect({for (final d in r.dateien) d.pfad}, hasLength(2));
      expect({for (final d in r.dateien) d.name}, {'bild.jpg'});
    });

    test(
      'was nicht kommt, fehlt nur selbst – ohne Netz mit dem Grund',
      () async {
        final s = _Server()..kaputt = {'a'};
        final r = await holer(s).hole(
          [_z('a', 'a.jpg'), _z('c', 'c.jpg')],
          original: false,
          zonen: null,
        );
        expect((r.dateien.length, r.gescheitert), (1, 1));
        final ohne = _Server()..offline = true;
        final r2 = await holer(
          ohne,
        ).hole([_z('a', 'a.jpg')], original: false, zonen: null);
        expect(r2.dateien, isEmpty);
        expect(r2.fehler, isA<KeineVerbindung>());
      },
    );

    test('abgebrochen: nichts mehr geholt', () async {
      final s = _Server();
      final r = await holer(s).hole(
        [_z('a', 'a.jpg')],
        original: false,
        zonen: null,
        abgebrochen: () => true,
      );
      expect(r.abgebrochen, isTrue);
      expect(s.anfragen, isEmpty);
    });
  });

  group('Aufräumen', () {
    late Directory wurzel;
    setUp(() {
      wurzel = Directory.systemTemp.createTempSync('pv_abgabe_wurzel_');
      abgabeWurzelFuerTests = wurzel;
    });
    tearDown(() {
      abgabeWurzelFuerTests = null;
      if (wurzel.existsSync()) wurzel.deleteSync(recursive: true);
    });

    test('nach einem Tag, beim Abmelden alles', () async {
      final a = await neuerAbgabeordner();
      File('${a.path}/0/bild.jpg')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(10, 1));
      // Frisch: bleibt – die App, die gefragt hat, liest womöglich später.
      expect(await raeumeAbgabenAuf(aelterAls: const Duration(days: 1)), 0);
      expect(a.existsSync(), isTrue);
      expect(
        await raeumeAbgabenAuf(
          aelterAls: const Duration(days: 1),
          jetzt: DateTime.now().add(const Duration(days: 2)),
        ),
        10,
      );
      expect(a.existsSync(), isFalse);
      final b = await neuerAbgabeordner();
      expect(await raeumeAbgabenAuf(), 0);
      expect(b.existsSync(), isFalse);
    });

    test('ohne Ordner: nichts zu tun', () async {
      wurzel.deleteSync(recursive: true);
      expect(await raeumeAbgabenAuf(), 0);
    });
  });

  group('Oberfläche', () {
    late Directory ordner;
    late _Server server;
    late _Kanal kanal;

    Future<Abgabezustand> zeige(
      WidgetTester tester, {
      Abgabeanfrage anfrage = const Abgabeanfrage(),
      AppSperre? sperre,
      void Function(_Server s)? vorher,
    }) async {
      ordner = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('pv_abgabe_ui_'),
      ))!;
      addTearDown(() => ordner.deleteSync(recursive: true));
      server = _Server();
      vorher?.call(server);
      kanal = _Kanal();
      var n = 0;
      final z = Abgabezustand(
        archiv: Archiv(server.verbindung(), anfrage),
        kanal: kanal,
        ladeverbindung: server.verbindung,
        zonen: () async => _zonen,
        neuerOrdner: () async =>
            Directory('${ordner.path}/${n++}')..createSync(),
        takt: const Duration(milliseconds: 1),
      );
      await tester.pumpWidget(
        AbgabeApp(
          kanal: kanal,
          anfrage: anfrage,
          zustand: z,
          sperre: sperre,
          sprache: 'de',
        ),
      );
      await tester.pumpAndSettle();
      return z;
    }

    /// Lässt echte Ein- und Ausgabe laufen, bis [da] gilt.
    Future<void> bis(WidgetTester tester, bool Function() da) async {
      for (var i = 0; i < 300 && !da(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(da(), isTrue);
    }

    Finder kachel(String name) => find.bySemanticsLabel(RegExp(name));

    testWidgets('ein Tipp gibt das Foto ohne Ort als JPEG zurück', (
      tester,
    ) async {
      await zeige(tester);
      // Die Vorgabe ist „Ohne Ort“, und sie sagt, was das heisst.
      expect(find.text(t.abgabeOhneOrtHinweis), findsOneWidget);
      await tester.tap(kachel('IMG_0001.HEIC'));
      await bis(tester, () => kanal.fertige.isNotEmpty);
      final d = kanal.fertige.single.single;
      expect((d.name, d.art), ('IMG_0001.jpg', 'image/jpeg'));
      expect(File(d.pfad).readAsBytesSync(), _jpeg);
      // Vorher gefragt, ob es heikel ist.
      final heikel = server.anfragen.firstWhere(
        (r) => r.url.path == '/api/v1/heikel',
      );
      expect(jsonDecode(heikel.body), {
        'ids': ['a'],
      });
      expect(server.pfade, isNot(contains(contains('/original'))));
    });

    testWidgets('mehrere: auswählen, Original wählen, übergeben', (
      tester,
    ) async {
      await zeige(tester, anfrage: const Abgabeanfrage(mehrere: true));
      await tester.tap(kachel('IMG_0001.HEIC'));
      await tester.pump();
      await tester.tap(kachel('IMG_0002.MOV'));
      await tester.pump();
      // Ein Tipp wählt nur aus.
      expect(kanal.fertige, isEmpty);
      await tester.tap(find.text(t.teilenOriginal));
      await tester.pumpAndSettle();
      expect(find.text(t.abgabeOriginalHinweis), findsOneWidget);
      await tester.tap(find.text(t.abgabeUebergeben(2)));
      await bis(tester, () => kanal.fertige.isNotEmpty);
      expect(
        [for (final d in kanal.fertige.single) d.name],
        // Das HEIC von zuhause ohne Ort als JPEG, das Video ohne Ort wie
        // aufgenommen.
        ['IMG_0001.jpg', 'IMG_0002.MOV'],
      );
      expect(server.pfade, contains('GET /api/v1/aufnahmen/a/ohneort'));
      expect(server.pfade, contains('GET /api/v1/aufnahmen/b/original'));
    });

    testWidgets('ohne Netz eine klare Meldung, danach erneut', (tester) async {
      await zeige(tester, vorher: (s) => s.offline = true);
      expect(find.text(t.abgabeOhneNetz), findsOneWidget);
      server.offline = false;
      await tester.tap(find.text(t.abgabeErneut));
      await tester.pumpAndSettle();
      expect(find.text(t.abgabeOhneNetz), findsNothing);
      expect(kachel('IMG_0001.HEIC'), findsOneWidget);
    });

    testWidgets('kommt nichts, bleibt die Auswahl offen und sagt warum', (
      tester,
    ) async {
      await zeige(tester);
      server.offline = true;
      await tester.tap(kachel('IMG_0003.JPG'));
      await bis(
        tester,
        () => find.text(t.abgabeOhneNetz).evaluate().isNotEmpty,
      );
      expect(kanal.fertige, isEmpty);
    });

    testWidgets('heikle Fotos: Hinweis, „Weglassen“ nimmt sie heraus', (
      tester,
    ) async {
      await zeige(
        tester,
        anfrage: const Abgabeanfrage(mehrere: true),
        vorher: (s) => s.heikel = ['c'],
      );
      await tester.tap(kachel('IMG_0001.HEIC'));
      await tester.tap(kachel('IMG_0003.JPG'));
      await tester.pump();
      await tester.tap(find.text(t.abgabeUebergeben(2)));
      await bis(
        tester,
        () => find.text(t.abgabeHeikelText(1)).evaluate().isNotEmpty,
      );
      await tester.tap(find.text(t.heikelWeglassen));
      await bis(tester, () => kanal.fertige.isNotEmpty);
      expect([for (final d in kanal.fertige.single) d.name], ['IMG_0001.jpg']);
    });

    testWidgets('nur einzelne Formate: kein Original zur Wahl', (tester) async {
      await zeige(tester, anfrage: Abgabeanfrage.ausArten(['image/jpeg']));
      expect(find.text(t.teilenOriginal), findsNothing);
      expect(find.text(t.abgabeNurOhneOrt), findsOneWidget);
      // Videos fragt die App nicht.
      expect(kachel('IMG_0002.MOV'), findsNothing);
    });

    testWidgets('Alben und Suche', (tester) async {
      await zeige(tester);
      await tester.tap(find.text(t.navAlben));
      await tester.pumpAndSettle();
      expect(find.text('Leer'), findsNothing);
      await tester.tap(find.text('Urlaub'));
      await tester.pumpAndSettle();
      expect(kachel('IMG_0003.JPG'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.navSuche));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Strand');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      // Ohne Modell im Text gesucht – und das gesagt.
      expect(find.text(t.sucheKeinModell), findsOneWidget);
      expect(kachel('IMG_0003.JPG'), findsOneWidget);
    });

    testWidgets('die App-Sperre gilt auch hier; Zurück geht zur App, die '
        'gefragt hat', (tester) async {
      final sperre = AppSperre(
        an: true,
        pruefe: (_) async => false,
        verfuegbar: () async => true,
        laufzeit: () async => 0,
        abdecken: (_) async {},
        teileZustand: (_) async {},
        beiSperre: () async {},
        android: true,
      );
      await zeige(tester, sperre: sperre);
      expect(find.text(t.appSperreGesperrt), findsOneWidget);
      // Nichts dahinter ist zu sehen oder anzutippen.
      expect(kachel('IMG_0001.HEIC'), findsNothing);
      final zurueck = AbgabeZurueck(kanal: kanal, sperre: sperre);
      expect(await zurueck.didPopRoute(), isTrue);
      await tester.pump();
      expect(kanal.abgebrochen, 1);
    });

    testWidgets('nicht angemeldet: ein Satz statt der Auswahl', (tester) async {
      final k = _Kanal();
      await tester.pumpWidget(
        AbgabeApp(
          kanal: k,
          anfrage: const Abgabeanfrage(),
          zustand: null,
          sprache: 'de',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.abgabeNichtAngemeldet), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      expect(k.abgebrochen, 1);
    });
  });

  group('Android', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    String block(String anfang, String ende) {
      final i = manifest.indexOf(anfang);
      expect(i, greaterThanOrEqualTo(0), reason: anfang);
      return manifest.substring(i, manifest.indexOf(ende, i));
    }

    test('GET_CONTENT und PICK für Fotos und Videos', () {
      final a = block('android:name=".Abgabe"', '</activity>');
      for (final s in [
        'android.intent.action.GET_CONTENT',
        'android.intent.action.PICK',
        'android.intent.category.OPENABLE',
        'android.intent.category.DEFAULT',
        'android:mimeType="image/*"',
        'android:mimeType="video/*"',
        'android:mimeType="vnd.android.cursor.dir/image"',
        'android:exported="true"',
      ]) {
        expect(a, contains(s));
      }
    });

    test('der FileProvider gibt nur den Ordner der Auswahl heraus', () {
      final p = block('android:name=".Abgabedatei"', '</provider>');
      expect(p, contains(r'android:authorities="${applicationId}.abgabe"'));
      expect(p, contains('android:exported="false"'));
      expect(p, contains('@xml/abgabe_pfade'));
      final pfade = File(
        'android/app/src/main/res/xml/abgabe_pfade.xml',
      ).readAsStringSync();
      expect(
        pfade,
        contains('<cache-path name="abgabe" path="$abgabeOrdnername/" />'),
      );
      final kt = File(
        'android/app/src/main/kotlin/de/dasevo/photovault/Abgabe.kt',
      ).readAsStringSync();
      expect(kt, contains(r'"$packageName.abgabe"'));
    });

    test('der Einstieg in Dart heisst wie in der Activity', () {
      final kt = File(
        'android/app/src/main/kotlin/de/dasevo/photovault/Abgabe.kt',
      ).readAsStringSync();
      final name = RegExp(
        r'getDartEntrypointFunctionName\(\) = "(\w+)"',
      ).firstMatch(kt)![1];
      final main = File('lib/main.dart').readAsStringSync();
      expect(main, contains("@pragma('vm:entry-point')\nFuture<void> $name()"));
    });
  });
}

/// Ob [pfad] unter [ordner] liegt.
bool p(String pfad, Directory ordner) => pfad.startsWith(ordner.path);
