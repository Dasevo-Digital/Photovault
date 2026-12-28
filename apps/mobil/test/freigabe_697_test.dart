// #697: „Speicher freigeben“ mit Auswahl – älter als …, Fotos oder Videos,
// Favoriten und Alben behalten, Vorschau mit Grösse, gemerkte Wahl.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/services/groessentext.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/freigabeblatt.dart';
import 'package:photo_vault_mobil/sicherung/freigabe.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

import 'hilfen/kopie.dart';

class _LeereRolle implements Kamerarolle {
  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async =>
      const [];

  @override
  Future<void> aufraeumen() async {}

  @override
  Future<int> loesche(List<String> ids) async => ids.length;

  @override
  Future<List<String>> vorhanden(List<String> ids) async => ids;
}

const _mb = 1024 * 1024;
final _jetzt = DateTime(2026, 12, 27, 12);

Freigabekandidat _k(
  String id, {
  int tageAlt = 700,
  bool video = false,
  bool favorit = false,
  int bytes = _mb,
  bool aufDemGeraet = true,
}) => Freigabekandidat(
  lokal: id,
  aufnahme: 'pv-$id',
  aufgenommen: _jetzt.subtract(Duration(days: tageAlt)),
  video: video,
  favorit: favorit,
  bytes: bytes,
  aufDemGeraet: aufDemGeraet,
);

var _kandidaten = _vorgabe;

final _vorgabe = [
  _k('foto'),
  _k('video', video: true, bytes: 100 * _mb),
  _k('im-album', bytes: 2 * _mb),
  _k('neu', tageAlt: 5),
  _k('favorit', favorit: true),
];

void main() {
  group('Freigabewahl', () {
    List<String> ids(Freigabewahl w, {Set<String> inAlben = const {}}) => [
      for (final k in w.waehle(_kandidaten, inAlben: inAlben, jetzt: _jetzt))
        k.lokal,
    ];

    test('ohne Wahl alles, wie bisher', () {
      expect(ids(const Freigabewahl()), [
        'foto',
        'video',
        'im-album',
        'neu',
        'favorit',
      ]);
    });

    test('jede Bedingung nimmt nur weg', () {
      expect(
        ids(const Freigabewahl(alter: Freigabealter.tage30)),
        isNot(contains('neu')),
      );
      expect(ids(const Freigabewahl(art: Freigabeart.videos)), ['video']);
      expect(
        ids(const Freigabewahl(art: Freigabeart.fotos)),
        isNot(contains('video')),
      );
      expect(
        ids(const Freigabewahl(favoritenBehalten: true)),
        isNot(contains('favorit')),
      );
      expect(
        ids(const Freigabewahl(), inAlben: {'im-album'}),
        isNot(contains('im-album')),
      );
    });

    test('die Stichtage', () {
      final w = DateTime(2026, 3, 31, 9, 30);
      expect(
        const Freigabewahl(alter: Freigabealter.tage30).stichtag(w),
        w.subtract(const Duration(days: 30)),
      );
      // Drei Monate vor dem 31. März: Ende Dezember, nicht Anfang März.
      expect(
        const Freigabewahl(alter: Freigabealter.monate3).stichtag(w),
        DateTime(2025, 12, 31, 9, 30),
      );
      expect(
        const Freigabewahl(alter: Freigabealter.jahr1).stichtag(w),
        DateTime(2025, 3, 31, 9, 30),
      );
      expect(const Freigabewahl().stichtag(w), isNull);
    });

    test('übersteht das Merken, Unbekanntes wird zur Vorgabe', () {
      const w = Freigabewahl(
        alter: Freigabealter.monate3,
        art: Freigabeart.fotos,
        favoritenBehalten: true,
        albenBehalten: {'a', 'b'},
      );
      final zurueck = Freigabewahl.ausJson(w.alsJson());
      expect(zurueck.alter, w.alter);
      expect(zurueck.art, w.art);
      expect(zurueck.favoritenBehalten, isTrue);
      expect(zurueck.albenBehalten, {'a', 'b'});
      final fremd = Freigabewahl.ausJson({'alter': 'nie', 'art': 7});
      expect(fremd.alter, Freigabealter.alle);
      expect(fremd.art, Freigabeart.beides);
    });
  });

  group('Blatt', () {
    late Directory ordner;
    late Sicherungsstand stand;
    late Speicherfreigabe freigabe;
    late Future<List<Telefonalbum>> Function(List<String>) alben;

    setUp(() {
      ordner = Directory.systemTemp.createTempSync('pv_freigabe_697_');
      stand = Sicherungsstand.oeffne(ordner);
      alben = (ids) async => [
        if (ids.contains('urlaub'))
          const Telefonalbum(
            id: 'urlaub',
            name: 'Urlaub',
            eintraege: {'im-album'},
          ),
      ];
    });

    tearDown(() {
      stand.schliesse();
      ordner.deleteSync(recursive: true);
      _kandidaten = _vorgabe;
    });

    Future<({AppTexte t, List<String>? Function() ergebnis})> oeffne(
      WidgetTester tester,
    ) async {
      final db = testkopie();
      addTearDown(db.close);
      final weg = Serververbindung(Uri.parse('http://localhost:1/'), 'pv1_x');
      addTearDown(weg.schliesse);
      freigabe = Speicherfreigabe(
        stand: stand,
        rolle: _LeereRolle(),
        db: db,
        verbindung: weg,
        telefonalben: (ids) => alben(ids),
        albenliste: () async => [
          (id: 'urlaub', name: 'Urlaub'),
          (id: 'familie', name: 'Familie'),
        ],
      );
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      List<String>? ergebnis;
      var fertig = false;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  ergebnis = await waehleFreigabe(
                    context,
                    freigabe,
                    _kandidaten,
                    jetzt: () => _jetzt,
                  );
                  fertig = true;
                },
                child: const Text('los'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();
      final t = AppTexte.of(tester.element(find.byType(Freigabeblatt)));
      return (t: t, ergebnis: () => fertig ? ergebnis : null);
    }

    testWidgets('die Vorschau folgt der Wahl, gelöscht wird nur sie', (
      tester,
    ) async {
      final (:t, :ergebnis) = await oeffne(tester);
      expect(
        find.text(t.sicherungFreigebenVorschau(5, groessentext(105 * _mb))),
        findsOneWidget,
      );
      await tester.tap(find.text(t.sicherungFreigebenAlter30Tage));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.sicherungFreigebenFavoriten));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Urlaub'));
      await tester.pumpAndSettle();
      expect(
        find.text(t.sicherungFreigebenVorschau(2, groessentext(101 * _mb))),
        findsOneWidget,
      );
      await tester.tap(find.text(t.sicherungFreigebenFotos));
      await tester.pumpAndSettle();
      expect(
        find.text(t.sicherungFreigebenVorschau(1, groessentext(_mb))),
        findsOneWidget,
      );
      await tester.tap(find.text(t.sicherungFreigebenLoeschen));
      await tester.pumpAndSettle();
      expect(ergebnis(), ['foto']);

      // Gemerkt: beim nächsten Mal dieselbe Wahl.
      final w = freigabe.wahl;
      expect(w.alter, Freigabealter.tage30);
      expect(w.art, Freigabeart.fotos);
      expect(w.favoritenBehalten, isTrue);
      expect(w.albenBehalten, {'urlaub'});
    });

    testWidgets('nur Originale auf dem Gerät zählen für die Grösse (#730)', (
      tester,
    ) async {
      // Mit iCloud-Fotos und „Speicher optimieren“ liegt oft nur eine
      // Vorschau auf dem Telefon: Die Vorschau versprach trotzdem die
      // ganze Grösse des Originals.
      _kandidaten = [
        _k('hier', bytes: 3 * _mb),
        _k('icloud-1', bytes: 400 * _mb, aufDemGeraet: false),
        _k('icloud-2', video: true, bytes: 900 * _mb, aufDemGeraet: false),
      ];
      final (:t, :ergebnis) = await oeffne(tester);
      expect(
        find.text(t.sicherungFreigebenVorschau(3, groessentext(3 * _mb))),
        findsOneWidget,
      );
      expect(find.text(t.sicherungFreigebenNurIcloud(2)), findsOneWidget);
      // Gelöscht werden sie trotzdem, wenn sie gewählt sind.
      await tester.tap(find.text(t.sicherungFreigebenFotos));
      await tester.pumpAndSettle();
      expect(find.text(t.sicherungFreigebenNurIcloud(1)), findsOneWidget);
      await tester.tap(find.text(t.sicherungFreigebenLoeschen));
      await tester.pumpAndSettle();
      expect(ergebnis(), ['hier', 'icloud-1']);
    });

    testWidgets('ohne iCloud-Originale kein Hinweis darauf', (tester) async {
      await oeffne(tester);
      expect(find.textContaining('iCloud'), findsNothing);
    });

    testWidgets('Abbrechen löscht nichts und merkt nichts', (tester) async {
      final (:t, :ergebnis) = await oeffne(tester);
      await tester.tap(find.text(t.sicherungFreigebenVideos));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.abbrechen));
      await tester.pumpAndSettle();
      expect(ergebnis(), isNull);
      expect(stand.freigabewahl, isNull);
    });

    testWidgets('lässt sich ein behaltenes Album nicht lesen, geht nichts', (
      tester,
    ) async {
      stand.freigabewahl = const Freigabewahl(
        albenBehalten: {'urlaub'},
      ).alsJson();
      alben = (_) async => throw const FileSystemException('kaputt');
      final (:t, ergebnis: _) = await oeffne(tester);
      final knopf = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, t.sicherungFreigebenLoeschen),
      );
      expect(knopf.onPressed, isNull);
      expect(
        find.textContaining(t.sicherungFreigebenAlbenFehler('').trim()),
        findsOneWidget,
      );
    });
  });
}
