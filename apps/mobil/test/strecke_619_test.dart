// #619: Befunde zur Streckenaufzeichnung (#611) – Abmelden, Speichern,
// Stillstand, alte Standorte beim Start.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/grenzen.dart';
import 'package:kern/befehle/befehl.dart';
import 'package:photo_vault_mobil/l10n/app_localizations.dart';
import 'package:photo_vault_mobil/seiten/als_jpeg.dart' show teilordnerWurzel;
import 'package:photo_vault_mobil/seiten/strecke.dart';
import 'package:photo_vault_mobil/sitzung.dart';
import 'package:photo_vault_mobil/strecke/streckenaufzeichnung.dart';

import 'hilfen/kopie.dart';

class _Quelle implements Standortquelle {
  final strom = StreamController<Standort>.broadcast();

  @override
  Future<Standorterlaubnis> erlaube() async => Standorterlaubnis.ja;

  @override
  Stream<Standort> folge() => strom.stream;
}

/// Ein Wecker, der nur klingelt, wenn der Test es sagt.
class _Wecker implements Timer {
  _Wecker(this.dauer, this._rufe);

  final Duration dauer;
  final void Function() _rufe;
  var _aktiv = true;

  @override
  bool get isActive => _aktiv;

  @override
  int get tick => 0;

  @override
  void cancel() => _aktiv = false;

  void klingle() {
    if (!_aktiv) return;
    _aktiv = false;
    _rufe();
  }
}

final _t0 = DateTime.utc(2026, 7, 4, 9);

/// Ein Punkt [meterNord] Meter nördlich des Anfangs, [sekunden] nach [_t0].
Standort _p(double meterNord, int sekunden, {double? hoehe = 500}) => (
  zeit: _t0.add(Duration(seconds: sekunden)),
  breite: 47.0 + meterNord / 111195,
  laenge: 11.0,
  hoehe: hoehe,
  genauigkeit: 8,
);

void main() {
  late Directory ordner;
  late File datei;
  late DateTime uhr;
  late List<_Wecker> wecker;

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('pv_strecke_619_');
    datei = File('${ordner.path}/strecke.jsonl');
    uhr = _t0;
    wecker = [];
  });
  tearDown(() {
    if (ordner.existsSync()) ordner.deleteSync(recursive: true);
  });

  Streckenaufzeichnung neu(
    Standortquelle q, {
    Future<File> Function()? dateiVon,
  }) => Streckenaufzeichnung(
    datei: dateiVon ?? () async => datei,
    quelle: q,
    jetzt: () => uhr,
    wecker: (dauer, rufe) => (wecker..add(_Wecker(dauer, rufe))).last,
  );

  /// Der eine Wecker, der gerade läuft.
  _Wecker aktiver() => wecker.where((w) => w.isActive).single;

  group('Speichern (Befund 2)', () {
    test('scheitert das Speichern, bleibt die Strecke liegen', () async {
      final a = neu(_Quelle());
      await a.nimm(_p(0, 0));
      await a.nimm(_p(400, 200));
      await a.nimm(_p(800, 400));

      // Wie die Warteschlange einen zu grossen Befehl ablehnt.
      await expectLater(
        a.beende(
          id: 's1',
          name: 'x',
          jetzt: _t0,
          speichere: (_) async =>
              throw const FormatException('pv_sync_auswahl'),
        ),
        throwsFormatException,
      );
      expect(a.punkte, hasLength(3));
      expect(a.liegtVor, isTrue);
      expect(datei.readAsLinesSync(), hasLength(3));

      // Der zweite Versuch klappt, erst dann ist die Datei weg.
      SpurAnlegen? gespeichert;
      final spur = await a.beende(
        id: 's1',
        name: 'x',
        jetzt: _t0,
        speichere: (s) async => gespeichert = s,
      );
      expect(spur, isNotNull);
      expect(gespeichert, same(spur));
      expect(spur!.punkte, hasLength(3));
      expect(a.punkte, isEmpty);
      expect(datei.existsSync(), isFalse);
    });

    test('ein gescheitertes Schreiben hält nichts auf, und das nächste '
        'holt die fehlenden Punkte nach', () async {
      var voll = false;
      final a = neu(
        _Quelle(),
        dateiVon: () async {
          if (voll) throw const FileSystemException('No space left on device');
          return datei;
        },
      );
      expect(await a.nimm(_p(0, 0)), isTrue);
      voll = true;
      expect(await a.nimm(_p(100, 60)), isTrue, reason: 'im Speicher da');
      expect(a.dateiUnvollstaendig, isTrue);
      expect(await a.nimm(_p(200, 120)), isTrue);
      // Anhalten wartet auf das Schreiben – und wirft nicht.
      await a.pausiere();

      voll = false;
      expect(await a.nimm(_p(300, 180)), isTrue);
      expect(a.dateiUnvollstaendig, isFalse);
      expect(datei.readAsLinesSync(), hasLength(4));
      expect(File('${datei.path}.neu').existsSync(), isFalse);

      // Nach einem Neustart ist alles da.
      final b = neu(_Quelle());
      await b.laden();
      expect(b.punkte.map((p) => p.zeit), a.punkte.map((p) => p.zeit));

      // Auch Verwerfen geht, wenn die Datei nicht zu erreichen ist.
      voll = true;
      await a.verwirf();
      expect(a.punkte, isEmpty);
    });

    test('nach einer halben letzten Zeile geht der nächste Punkt nicht in '
        'ihr verloren', () async {
      final a = neu(_Quelle());
      await a.nimm(_p(0, 0));
      await a.nimm(_p(500, 300));
      datei.writeAsStringSync('[47.1, 11', mode: FileMode.append);

      final b = neu(_Quelle());
      await b.laden();
      expect(await b.nimm(_p(1000, 600)), isTrue);

      final c = neu(_Quelle());
      await c.laden();
      expect(c.punkte, hasLength(3));
      expect(datei.readAsLinesSync(), hasLength(3));
    });

    test('eine sehr lange Strecke geht ausgedünnt unter der Grenze für einen '
        'Befehl', () {
      // 120 000 Punkte, alle 10 m einer, mit vollen Nachkommastellen und
      // einer halbstündigen Rast, in der alle zwei Minuten der Punkt
      // wiederholt wurde.
      final punkte = <Standort>[];
      var zeit = _t0;
      var meter = 0.0;
      for (var i = 0; i < 120000; i++) {
        final rast = i >= 60000 && i < 60015;
        zeit = zeit.add(Duration(seconds: rast ? 120 : 7));
        if (!rast) meter += 10;
        punkte.add((
          zeit: zeit,
          breite: -33.123456789 + meter / 111195,
          laenge: -70.987654321 + i * 1.234567e-9,
          hoehe: 1234.56789 + (i % 97) * 0.0123456789,
          genauigkeit: 5,
        ));
      }
      SpurAnlegen mit(List<Standort> p) =>
          spurAusStrecke(p, id: 's', name: 'lang', jetzt: _t0);
      int bytes(SpurAnlegen s) => utf8.encode(jsonEncode(s.alsJson())).length;

      // Ohne Ausdünnen nähme die Warteschlange den Befehl nicht an.
      final alle = SpurAnlegen(
        id: 's',
        name: 'lang',
        quelle: 'handy',
        laengeKm: 0,
        angelegtAm: _t0,
        punkte: [
          for (final p in punkte)
            (breite: p.breite, laenge: p.laenge, hoehe: p.hoehe, zeit: p.zeit),
        ],
      );
      expect(bytes(alle), greaterThan(Abgleichsgrenzen.befehlBytes));

      final spur = mit(punkte);
      expect(spur.punkte.length, lessThanOrEqualTo(streckeHoechstePunkte));
      expect(bytes(spur), lessThan(Abgleichsgrenzen.befehlBytes ~/ 2));
      expect(spur.punkte.first.zeit, punkte.first.zeit);
      expect(spur.punkte.last.zeit, punkte.last.zeit);
      // Die Länge zählt alle Punkte, nicht nur die verschickten.
      expect(spur.laengeKm, closeTo(1199.85, 0.5));
      // Keine Lücke, über die das Verorten nicht hinwegsieht – auch nicht
      // in der Rast.
      var groesste = Duration.zero;
      for (var i = 1; i < spur.punkte.length; i++) {
        final d = spur.punkte[i].zeit!.difference(spur.punkte[i - 1].zeit!);
        if (d > groesste) groesste = d;
      }
      expect(groesste, lessThanOrEqualTo(const Duration(minutes: 8)));
    });

    test('kurze Strecken bleiben, wie sie sind', () {
      final punkte = [for (var i = 0; i < 500; i++) _p(i * 10.0, i * 7)];
      expect(duenneAus(punkte), same(punkte));
      final wenige = duenneAus(punkte, hoechstens: 100);
      expect(wenige.length, lessThanOrEqualTo(100));
      expect(wenige.first, punkte.first);
      expect(wenige.last, punkte.last);
    });

    testWidgets('Seite: scheitert das Speichern, sagt sie es, und die Knöpfe '
        'gehen wieder', (tester) async {
      final db = testkopie();
      addTearDown(db.close);
      db.umleitung = <T>(Befehl<T> b) async =>
          throw const FormatException('pv_sync_auswahl');
      final sitzung = Sitzung()..db = db;
      final a = neu(_Quelle());
      await tester.runAsync(() async {
        await a.nimm(_p(0, 0));
        await a.nimm(_p(1500, 900));
      });

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppTexte.localizationsDelegates,
          supportedLocales: AppTexte.supportedLocales,
          home: StreckeSeite(sitzung: sitzung, aufzeichnung: a),
        ),
      );
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      await tester.tap(find.text('Beenden und speichern'));
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
        if (find.textContaining('nicht speichern').evaluate().isNotEmpty) {
          break;
        }
      }
      expect(
        find.textContaining('Die Strecke ließ sich nicht speichern'),
        findsOneWidget,
      );
      expect(a.punkte, hasLength(2));
      expect(
        find.text('Angehalten – die Punkte bleiben erhalten'),
        findsOneWidget,
      );
      final knopf = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Beenden und speichern'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(knopf.onPressed, isNotNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Stillstand (Befund 3)', () {
    test(
      'wer steht, bekommt alle zehn Minuten den letzten Punkt wieder',
      () async {
        final q = _Quelle();
        final a = neu(q);
        await a.starte();
        expect(wecker, isEmpty, reason: 'ohne Punkt nichts zu wiederholen');

        q.strom.add(_p(0, 0));
        await pumpEventQueue();
        expect(aktiver().dauer, streckeStilleWecker);

        uhr = _t0.add(const Duration(minutes: 10, seconds: 1));
        aktiver().klingle();
        await pumpEventQueue();
        expect(a.punkte, hasLength(2));
        expect(a.punkte.last.zeit, uhr);
        expect(a.punkte.last.breite, a.punkte.first.breite);

        // Geht die Uhr des Telefons nach, kommt der Punkt trotzdem nach dem
        // letzten.
        uhr = _t0.add(const Duration(minutes: 15));
        aktiver().klingle();
        await pumpEventQueue();
        expect(a.punkte, hasLength(3));
        expect(
          a.punkte.last.zeit,
          _t0.add(const Duration(minutes: 20, seconds: 1)),
        );

        // Ein echter Punkt stellt den Wecker neu.
        final vorher = aktiver();
        q.strom.add(_p(100, 1300));
        await pumpEventQueue();
        expect(vorher.isActive, isFalse);
        expect(aktiver(), isNot(same(vorher)));

        await a.pausiere();
        expect(wecker.where((w) => w.isActive), isEmpty);
        expect(datei.readAsLinesSync(), hasLength(4));
      },
    );

    test('nach dem Fortsetzen wiederholt sie keinen Punkt von vor der '
        'Pause', () async {
      final q = _Quelle();
      final a = neu(q);
      await a.starte();
      q.strom.add(_p(0, 0));
      await pumpEventQueue();
      await a.pausiere();

      uhr = _t0.add(const Duration(hours: 1));
      await a.starte();
      expect(wecker.where((w) => w.isActive), isEmpty);
      q.strom.add(_p(5000, 3601));
      await pumpEventQueue();
      expect(aktiver().isActive, isTrue);

      // Fällt die Ortung aus, ist Stille kein Stillstand.
      q.strom.addError(StateError('Ortung aus'));
      await pumpEventQueue();
      expect(a.fehler, isNotNull);
      expect(wecker.where((w) => w.isActive), isEmpty);
      await a.verwirf();
    });

    test('verwerfen hält den Wecker an', () async {
      final q = _Quelle();
      final a = neu(q);
      await a.starte();
      q.strom.add(_p(0, 0));
      await pumpEventQueue();
      final w = aktiver();
      await a.verwirf();
      expect(w.isActive, isFalse);
      w.klingle();
      await pumpEventQueue();
      expect(a.punkte, isEmpty);
      expect(datei.existsSync(), isFalse);
    });
  });

  group('Alter Standort beim Start (Befund 4)', () {
    test('ein zwischengespeicherter Standort von vor dem Start zählt '
        'nicht', () async {
      final q = _Quelle();
      final a = neu(q);
      uhr = _t0.add(const Duration(hours: 1));
      await a.starte();
      // iOS meldet zuerst den letzten bekannten Ort, eine Stunde alt.
      q.strom.add(_p(20000, 0));
      // Ein paar Sekunden vor dem Start gemessen: frisch genug.
      q.strom.add(_p(0, 3600 - 10));
      q.strom.add(_p(100, 3600 + 30));
      await pumpEventQueue();
      expect(a.punkte, hasLength(2));
      expect(a.punkte.first.zeit, _t0.add(const Duration(seconds: 3590)));
      expect(a.laengeKm, closeTo(0.1, 0.002));

      // Beim Fortsetzen gilt die neue Startzeit.
      await a.pausiere();
      uhr = _t0.add(const Duration(hours: 3));
      await a.starte();
      expect(await a.nimm(_p(5000, 2 * 3600)), isFalse);
      expect(await a.nimm(_p(5000, 3 * 3600 + 5)), isTrue);
      await a.verwirf();
    });
  });

  group('Abmelden (Befund 1)', () {
    test('beendet die laufende Aufzeichnung und wirft sie weg', () async {
      final bibliothek = Directory('${ordner.path}/bibliothek')..createSync();
      datei = File('${bibliothek.path}/strecke.jsonl');
      teilordnerWurzel = Directory('${ordner.path}/temp')..createSync();
      addTearDown(() => teilordnerWurzel = null);

      final q = _Quelle();
      final a = neu(q);
      laufendeStrecke = a;
      addTearDown(() => laufendeStrecke = null);
      await a.starte();
      q.strom.add(_p(0, 0));
      q.strom.add(_p(500, 300));
      await pumpEventQueue();
      expect(q.strom.hasListener, isTrue);

      final sitzung = Sitzung(ordner: () async => bibliothek);
      await sitzung.abmelden();

      expect(sitzung.zustand, Sitzungszustand.abgemeldet);
      expect(
        q.strom.hasListener,
        isFalse,
        reason: 'das Handy ortet nicht mehr',
      );
      expect(a.laeuft, isFalse);
      expect(a.punkte, isEmpty);
      expect(laufendeStrecke, isNull);
      expect(bibliothek.existsSync(), isFalse);
      expect(wecker.where((w) => w.isActive), isEmpty);
    });
  });
}
