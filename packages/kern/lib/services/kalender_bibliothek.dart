/// Was die Termine aus dem Kalender (#763) in der Bibliothek brauchen: die
/// Aufnahmezeiten, an denen sie gemessen werden, und die Fotos, die zu
/// einem Termin gehören.
library;

import 'package:drift/drift.dart';

import '../db/database.dart';
import '../db/rasterzeile.dart';
import 'kalendertermine.dart';

/// Nur Aufnahmen mit genauer Zeit: Was nur aufs Jahr oder den Monat datiert
/// ist (#599), steht nicht an einem bestimmten Tag.
const _genauDatiert = " AND (datum_von IS NULL OR datum_genauigkeit = 'tag')";

/// Die Aufnahmezeiten der sichtbaren Aufnahmen in Millisekunden seit 1970,
/// aufsteigend – das, womit [termineMitFotos] rechnet. [bedingung] beginnt
/// mit ` AND` (etwa die einer Partnerfreigabe).
Future<List<int>> aufnahmezeitenFuerTermine(
  AppDatabase db, {
  String bedingung = '',
  List<Variable<Object>> werte = const [],
}) async {
  final zeilen = await db
      .customSelect(
        'SELECT file_created_at AS z FROM assets '
        'WHERE $rasterSichtbar$_genauDatiert$bedingung ORDER BY file_created_at',
        variables: werte,
        readsFrom: {db.assets},
      )
      .get();
  return [for (final z in zeilen) z.read<DateTime>('z').millisecondsSinceEpoch];
}

/// Die Termine aus [eintraege], die Fotos in der Bibliothek haben.
Future<List<Termin>> termineDerBibliothek(
  AppDatabase db,
  Iterable<Kalendereintrag> eintraege, {
  Iterable<String> ausschluss = const [],
  DateTime? jetzt,
}) async {
  final heute = jetzt ?? DateTime.now();
  return termineMitFotos(
    termineAus(
      eintraege,
      bis: DateTime(heute.year, heute.month, heute.day + 2),
      ausschluss: ausschluss,
    ),
    await aufnahmezeitenFuerTermine(db),
  );
}

/// Die Kennungen der sichtbaren Aufnahmen im Zeitfenster von [t],
/// chronologisch.
Future<List<String>> aufnahmenImTermin(AppDatabase db, Termin t) async {
  final zeilen = await db
      .customSelect(
        'SELECT id FROM assets WHERE $rasterSichtbar$_genauDatiert '
        'AND file_created_at >= ? AND file_created_at < ? '
        'ORDER BY file_created_at, id',
        variables: [Variable<DateTime>(t.von), Variable<DateTime>(t.bis)],
        readsFrom: {db.assets},
      )
      .get();
  return [for (final z in zeilen) z.read<String>('id')];
}

/// Ein Vorschlag „Termin als Album“: der Name, den das Album bekäme, und
/// seine Fotos.
typedef Terminalbum = ({Termin termin, String name, List<String> ids});

/// So viele Fotos braucht ein Termin für einen Albumvorschlag. Ein
/// einzelnes Foto beim Elternabend ist kein Album.
const terminalbumMindestens = 3;

/// So viele Vorschläge höchstens, die jüngsten zuerst.
const terminalbumHoechstens = 30;

/// Die eigenen Termine, aus denen ein Album werden kann (#763).
///
/// **Der Name ist der Termin.** Kehrt ein Termin wieder – das Sommerfest
/// jedes Jahr –, trägt das Album das Jahr dazu, sonst hiessen fünf Alben
/// gleich. Gibt es ein Album mit dem Namen schon, fehlt der Vorschlag: Er
/// ist dann längst angenommen oder von Hand angelegt.
///
/// Termine eines Partners ([Termin.konto]) bleiben draussen – ihre Fotos
/// liegen in seiner Bibliothek, nicht in dieser.
Future<List<Terminalbum>> termineAlsAlben(
  AppDatabase db,
  Iterable<Termin> termine, {
  int mindestens = terminalbumMindestens,
  int hoechstens = terminalbumHoechstens,
}) async {
  final eigene = [
    for (final t in termine)
      if (t.konto == null) t,
  ]..sort((a, b) => b.von.compareTo(a.von));
  final jahre = <String, Set<int>>{};
  for (final t in eigene) {
    jahre.putIfAbsent(terminSuchform(t.titel), () => {}).add(t.von.year);
  }
  final vorhanden = {
    for (final a in await db.alleAlben()) terminSuchform(a.name.trim()),
  };
  final ergebnis = <Terminalbum>[];
  final vergeben = <String>{};
  for (final t in eigene) {
    if (ergebnis.length >= hoechstens) break;
    final mehrmals = jahre[terminSuchform(t.titel)]!.length > 1;
    final name = mehrmals ? '${t.titel} ${t.von.year}' : t.titel;
    final schluessel = terminSuchform(name);
    if (vorhanden.contains(schluessel) || vergeben.contains(schluessel)) {
      continue;
    }
    final ids = await aufnahmenImTermin(db, t);
    if (ids.length < mindestens) continue;
    vergeben.add(schluessel);
    ergebnis.add((termin: t, name: name, ids: ids));
  }
  return ergebnis;
}
