import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/stichwortliste.dart';
import 'package:photo_vault/widgets/stichwortliste_karten.dart';

/// Stichwortlisten im Format von Lightroom (#511).
void main() {
  const lightroom =
      '﻿Orte\r\n'
      '\tEuropa\r\n'
      '\t\tParis\r\n'
      '\t\t\t{Lutetia}\r\n'
      '\t\t\t{Paname}\r\n'
      '\t\tBerlin\r\n'
      '[Personen]\r\n'
      '\tAnna\r\n'
      '\r\n'
      'Texas\r\n'
      '\tParis\r\n';

  test('Hierarchie, Synonyme und Ordnungsbegriffe', () {
    final liste = liesStichwortliste(lightroom);
    final namen = [for (final s in liste) s.name];
    expect(namen, [
      'Orte',
      'Europa',
      'Paris',
      'Berlin',
      'Personen',
      'Anna',
      'Texas',
    ]);
    final paris = liste.firstWhere((s) => s.name == 'Paris');
    expect(paris.oberbegriffe, ['Orte', 'Europa'], reason: 'der erste gewinnt');
    expect(paris.synonyme, ['Lutetia', 'Paname']);
    expect(liste.firstWhere((s) => s.name == 'Personen').nurOrdnung, isTrue);
    final anna = liste.firstWhere((s) => s.name == 'Anna');
    expect(anna.nurOrdnung, isFalse);
    expect(anna.oberbegriffe, ['Personen']);
  });

  test('ein Sprung um zwei Ebenen bricht die Kette nicht', () {
    final liste = liesStichwortliste('A\n\t\t\tB\n\tC\n');
    expect(liste.firstWhere((s) => s.name == 'B').oberbegriffe, ['A']);
    expect(liste.firstWhere((s) => s.name == 'C').oberbegriffe, ['A']);
  });

  test('der Plan zählt Neues, Vorhandenes, Ordnung und Synonyme', () {
    final plan = stichwortlistePlan(liesStichwortliste(lightroom), {'Berlin'});
    expect(plan.neu, ['Orte', 'Europa', 'Paris', 'Anna', 'Texas']);
    expect(plan.vorhanden, 1);
    expect(plan.ordnung, 1);
    expect(plan.synonyme, 2);
  });

  test('gespeichert wird flach, alphabetisch, ohne Doppelte', () {
    expect(
      schreibeStichwortliste([
        'berlin',
        'Anna',
        'Zoo',
        'Anna',
        ' ',
        'mit\tTab',
      ]),
      'Anna\nberlin\nmit Tab\nZoo\n',
    );
    expect(schreibeStichwortliste(const []), '');
    final zurueck = liesStichwortliste(schreibeStichwortliste(['Ö', 'Ä']));
    expect([for (final s in zurueck) s.name], ['Ä', 'Ö']);
  });

  test('UTF-16 mit Marke und Latin-1 werden gelesen', () {
    final utf16 = [
      0xFF,
      0xFE,
      for (final c in 'Bär\n'.codeUnits) ...[c & 0xFF, c >> 8],
    ];
    expect(dekodiereStichwortliste(utf16), 'Bär\n');
    expect(dekodiereStichwortliste(latin1.encode('Köln\n')), 'Köln\n');
    expect(dekodiereStichwortliste(utf8.encode('Zürich\n')), 'Zürich\n');
  });

  test(
    'SchlagwoerterAnlegen legt an, ohne Fotos, und lässt Vorhandenes',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.ensureTag('Berlin');
      await db.fuehreAus(const SchlagwoerterAnlegen(['Paris', ' Berlin ', '']));
      final namen = [for (final t in await db.alleTags()) t.name];
      expect(namen, ['Berlin', 'Paris']);
      expect(
        (await db.alleTags()).firstWhere((t) => t.name == 'Paris').id,
        schlagwortKennung('Paris'),
      );
    },
  );
}
