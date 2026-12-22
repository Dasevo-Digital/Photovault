import 'dart:math';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';

/// **„An diesem Tag" lädt nicht mehr die ganze Bibliothek.**
///
/// Die Rückblick-Kachel der Übersicht suchte zwei Fotos, indem sie alle
/// 7341 in Objekte umsetzte – 56 Spalten je Zeile für einen Vergleich von
/// Monat und Tag. Jetzt wird zuerst nur nach Kennung und Datum gefragt und
/// erst die Handvoll Treffer vollständig geladen:
///
/// ```
/// alles laden, in Dart filtern   253,2 ms
/// erst Kennung und Datum          32,6 ms
/// ```
///
/// Zwei Dinge müssen dabei stimmen, und beide prüft dieser Prüfstand:
///
/// - **Dieselbe Antwort.** Verglichen wird gegen die alte Rechnung, hier
///   wortgetreu nachgebaut. Ein Weg über `strftime(…, 'localtime')` wäre
///   noch schneller gewesen, wurde aber verworfen: an einem ganzen Jahr
///   der echten Bibliothek durchgespielt lieferte er zwar überall dieselbe
///   Anzahl, bei gleichen Zeitstempeln aber eine andere Reihenfolge.
/// - **Die Spaltennamen.** Die schlanke Abfrage liest ihre Spalten über
///   Namen, die sie selbst vergibt. Stimmte einer nicht, liefe das Lesen
///   in einen Fehler – und ohne diesen Prüfstand erst beim Anwender.
///
/// **Seit #648 fragt sie je Jahr einen Zeitraum ab** statt Kennung und
/// Datum der ganzen Bibliothek. Dass dabei dieselbe Antwort herauskommt –
/// über alle Tage eines Schaltjahres, an den Rändern um Mitternacht –,
/// und dass keine der Abfragen mehr über die ganze Tabelle läuft, prüfen
/// die beiden letzten Gruppen.
/// **Die Fixtures tragen krumme Uhrzeiten, und das ist Absicht.**
///
/// Seit Fassung 3.13.0 fallen Aufnahmen auf voller Stunde aus den
/// Erinnerungen: An der echten Bibliothek liegen dort 1097 statt der
/// erwarteten zwei, 948 davon auf ein und derselben Sekunde, und am 27.
/// August waeren sie alle auf einmal als „vor 20 Jahren" erschienen
/// (siehe [AppDatabase.assetsOnThisDay]). Geprueft wird hier
/// Sichtbarkeit, Sortierung und Schaltjahr – nicht die Uhrzeit; die
/// runden Werte von frueher waren Bequemlichkeit, nicht Aussage.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> foto(
    String id, {
    required DateTime wann,
    String typ = 'IMAGE',
    String? verknuepft,
    String? stapel,
    bool titelbild = false,
    bool papierkorb = false,
    bool gesperrt = false,
  }) => db.insertAsset(
    AssetsCompanion.insert(
      id: id,
      relativePath: 'originals/$id.jpg',
      originalFileName: '$id.jpg',
      type: typ,
      checksum: id,
      fileCreatedAt: wann,
      importedAt: wann,
      isTrashed: Value(papierkorb),
      isLocked: Value(gesperrt),
      linkedAssetId: Value(verknuepft),
      stackId: Value(stapel),
      isStackCover: Value(titelbild),
    ),
  );

  /// Die Fassung, die es vorher gab – Wort für Wort.
  Future<List<String>> alterWeg(DateTime heute) async {
    final alle = await db.select(db.assets).get();
    return (alle
            .where(
              (a) =>
                  !a.isTrashed &&
                  !a.isLocked &&
                  (a.type == 'IMAGE' || a.linkedAssetId == null) &&
                  (a.stackId == null || a.isStackCover) &&
                  a.fileCreatedAt.month == heute.month &&
                  a.fileCreatedAt.day == heute.day &&
                  a.fileCreatedAt.year != heute.year,
            )
            .toList()
          ..sort((a, b) => b.fileCreatedAt.compareTo(a.fileCreatedAt)))
        .map((a) => a.id)
        .toList();
  }

  test('derselbe Tag in früheren Jahren, neueste zuerst', () async {
    await foto('a2024', wann: DateTime(2024, 8, 15, 10, 17));
    await foto('a2025', wann: DateTime(2025, 8, 15, 10, 17));
    await foto('heuer', wann: DateTime(2026, 8, 15, 10, 17));
    await foto('tagsdrauf', wann: DateTime(2024, 8, 16, 10, 17));

    final heute = DateTime(2026, 8, 15);
    final ids = (await db.assetsOnThisDay(heute)).map((a) => a.id).toList();
    expect(ids, [
      'a2025',
      'a2024',
    ], reason: 'das Foto von heute ist kein Rückblick');
    expect(ids, await alterWeg(heute));
  });

  test('was ausgeblendet gehört, bleibt ausgeblendet', () async {
    // Genau die Regel, die überall sonst gilt (_isPrimaryGridEntry) – sie
    // steht nur einmal, und die schlanke Abfrage benutzt dieselbe.
    await foto('sichtbar', wann: DateTime(2024, 8, 15, 12, 17));
    await foto(
      'videohaelfte',
      wann: DateTime(2024, 8, 15, 11, 17),
      typ: 'VIDEO',
      verknuepft: 'sichtbar',
    );
    await foto(
      'stapelmitglied',
      wann: DateTime(2024, 8, 15, 10, 17),
      stapel: 's1',
    );
    await foto(
      'papierkorb',
      wann: DateTime(2024, 8, 15, 9, 17),
      papierkorb: true,
    );
    await foto('tresor', wann: DateTime(2024, 8, 15, 8, 17), gesperrt: true);
    await foto('freiesvideo', wann: DateTime(2024, 8, 15, 7, 17), typ: 'VIDEO');

    final heute = DateTime(2026, 8, 15);
    final ids = (await db.assetsOnThisDay(heute)).map((a) => a.id).toList();
    expect(ids, ['sichtbar', 'freiesvideo']);
    expect(ids, await alterWeg(heute));
  });

  test('ohne Treffer wird gar nicht erst nachgeladen', () async {
    await foto('anderer', wann: DateTime(2024, 3, 3, 9, 17));
    expect(await db.assetsOnThisDay(DateTime(2026, 8, 15)), isEmpty);
  });

  test('der 29. Februar findet nur Schaltjahre', () async {
    // Der Tag, an dem eine Rechnung über den Jahrestag leicht danebengreift.
    await foto('schalt', wann: DateTime(2024, 2, 29, 12, 17));
    await foto('erster', wann: DateTime(2023, 3, 1, 12, 17));
    final heute = DateTime(2028, 2, 29);
    final ids = (await db.assetsOnThisDay(heute)).map((a) => a.id).toList();
    expect(ids, ['schalt']);
    expect(ids, await alterWeg(heute));
  });

  test('viele Treffer kommen vollstaendig und sortiert zurueck', () async {
    // Das Nachladen geht über `id IN (…)`; die Reihenfolge daraus ist die
    // der Datenbank, nicht die gewünschte – sortiert wird danach.
    for (var jahr = 2010; jahr < 2026; jahr++) {
      for (var stunde = 0; stunde < 5; stunde++) {
        await foto('f$jahr-$stunde', wann: DateTime(jahr, 8, 15, stunde, 17));
      }
    }
    final heute = DateTime(2026, 8, 15);
    final ids = (await db.assetsOnThisDay(heute)).map((a) => a.id).toList();
    expect(ids, hasLength(80));
    expect(ids, await alterWeg(heute));
    expect(ids.first, 'f2025-4');
    expect(ids.last, 'f2010-0');
  });

  group('je Jahr ein Zeitraum (#648)', () {
    /// Die Monatsfrage, wie sie vorher lief: alle Zeilen in der Folge der
    /// Tabelle, je Jahr höchstens [hoechstens].
    Future<List<String>> alterMonat(DateTime heute, int hoechstens) async {
      final alle = await (db.select(
        db.assets,
      )..orderBy([(t) => OrderingTerm.asc(t.rowId)])).get();
      final jeJahr = <int, List<String>>{};
      for (final a in alle) {
        final wann = a.fileCreatedAt;
        if (a.isTrashed || a.isLocked) continue;
        if (wann.month != heute.month || wann.year == heute.year) continue;
        if (wann.day == heute.day) continue;
        final liste = jeJahr.putIfAbsent(wann.year, () => []);
        if (liste.length < hoechstens) liste.add(a.id);
      }
      return [for (final l in jeJahr.values) ...l]..sort();
    }

    Future<void> gemischteBibliothek() async {
      // Viele Aufnahmen knapp nach und knapp vor Mitternacht: Dort
      // entscheidet die Ortszeit über den Tag, und dort lägen die Fehler
      // eines falsch gezogenen Zeitraums. Dazu zwei unsinnige Zeitstempel,
      // die nicht hunderte Jahre leerer Zeiträume nach sich ziehen dürfen.
      final zufall = Random(648);
      final von = DateTime(1990);
      for (var i = 0; i < 1500; i++) {
        // Ein Tag zwischen 1990 und 2030, eine Stunde dazu.
        final tag = DateTime(
          von.year,
          von.month,
          von.day + zufall.nextInt(40 * 365),
          zufall.nextInt(24),
        );
        final wann = switch (i % 3) {
          0 => DateTime(tag.year, tag.month, tag.day, 0, 0, 17),
          1 => DateTime(tag.year, tag.month, tag.day, 23, 59, 43),
          _ => DateTime(tag.year, tag.month, tag.day, tag.hour, 17, 9),
        };
        await foto('f$i', wann: wann, papierkorb: i % 97 == 0);
      }
      await foto('windows', wann: DateTime(1601, 3, 4, 5, 6, 7));
      await foto('ueberlauf', wann: DateTime(2106, 3, 4, 5, 6, 7));
    }

    test('dieselbe Antwort an jedem Tag eines Schaltjahres', () async {
      await gemischteBibliothek();
      for (
        var heute = DateTime(2028, 1, 1);
        heute.year == 2028;
        heute = DateTime(heute.year, heute.month, heute.day + 1)
      ) {
        final ids = [for (final a in await db.assetsOnThisDay(heute)) a.id];
        expect(
          ids..sort(),
          (await alterWeg(heute))..sort(),
          reason: 'am $heute',
        );
      }
      expect(
        [for (final a in await db.assetsOnThisDay(DateTime(2027, 3, 4))) a.id],
        containsAll(['windows', 'ueberlauf']),
        reason: 'auch das Unsinnige kommt wie vorher, nur am Stück',
      );
    });

    test('der Monat nimmt je Jahr die zuerst eingelesenen', () async {
      // Vorher hing das am Plan: Mit Statistik lief SQLite die Tabelle in
      // der Folge des Einlesens ab, ohne über den Index nach Datum. Die
      // App hat eine Statistik, also gilt jetzt immer deren Folge.
      await gemischteBibliothek();
      for (var monat = 1; monat <= 12; monat++) {
        final heute = DateTime(2028, monat, 15);
        for (final hoechstens in [2, 1000]) {
          final ids = [
            for (final a in await db.assetsInDiesemMonat(
              heute,
              hoechstensJeJahr: hoechstens,
            ))
              a.id,
          ];
          expect(
            ids..sort(),
            await alterMonat(heute, hoechstens),
            reason: 'im Monat $monat, höchstens $hoechstens je Jahr',
          );
        }
      }
    });

    test('keine der Abfragen läuft über die ganze Tabelle', () async {
      final mitschnitt = _Mitschnitt();
      await db.close();
      final beobachtet = db = AppDatabase(
        NativeDatabase.memory().interceptWith(mitschnitt),
      );
      await gemischteBibliothek();

      // Ohne den Zeitraum lief die Frage entweder über die Tabelle oder
      // über den ganzen Index mit nichts als „nicht im Papierkorb, nicht
      // gesperrt" – je nachdem, ob SQLite schon eine Statistik hatte.
      // Beides wird geprüft; die App führt sie beim Öffnen nach.
      final ganz = RegExp(
        r'^(SCAN assets|SEARCH assets .*\(is_trashed=\? AND is_locked=\?\)$)',
      );
      for (final statistik in [false, true]) {
        if (statistik) await beobachtet.customStatement('ANALYZE');
        for (final frage in [
          () => beobachtet.assetsOnThisDay(DateTime(2026, 12, 22)),
          () => beobachtet.assetsInDiesemMonat(DateTime(2026, 2, 28)),
        ]) {
          mitschnitt.abfragen.clear();
          await frage();
          final gestellt = List.of(mitschnitt.abfragen);
          expect(gestellt, isNotEmpty);
          for (final (sql, werte) in gestellt) {
            // Erste und letzte Aufnahme: min() und max() lesen je einen
            // Eintrag am Rand des Index, auch wenn der Plan es nicht sagt.
            if (sql.contains('min(file_created_at)')) continue;
            final plan = [
              for (final z
                  in await beobachtet
                      .customSelect(
                        'EXPLAIN QUERY PLAN $sql',
                        variables: [for (final w in werte) Variable(w)],
                      )
                      .get())
                z.read<String>('detail'),
            ];
            expect(
              plan.where(ganz.hasMatch),
              isEmpty,
              reason: 'Statistik: $statistik\n$sql\n$plan',
            );
          }
        }
      }
    });
  });
}

/// Schreibt mit, welche Abfragen gestellt werden.
class _Mitschnitt extends QueryInterceptor {
  final abfragen = <(String, List<Object?>)>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    abfragen.add((statement, args));
    return super.runSelect(executor, statement, args);
  }
}
