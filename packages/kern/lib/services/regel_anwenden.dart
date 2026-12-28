import 'dart:convert';

import 'package:drift/drift.dart' show Variable;

import '../db/database.dart';
import '../db/rasterzeile.dart' show rasterSichtbar;
import 'regelpruefung.dart';
import 'search_filters.dart' show herkunftVon;

/// Eine Regel auf das, was schon da ist.
///
/// Beim Import greifen die Regeln von selbst, auch am Server. Nur eine neue
/// Regel kam bisher nie an die Fotos heran, die vor ihr da waren: Wer „alles
/// aus Italien ins Album“ anlegte, bekam ein leeres Album.
///
/// Dieselbe Auswertung wie beim Import ([regelTrifftZu]), damit der Probelauf
/// und das Anwenden nichts anderes finden als eine Regel im Betrieb.

/// Die sichtbaren Aufnahmen, auf die [regel] zutrifft. Gesperrtes und der
/// Papierkorb gehören nicht dazu.
Future<List<String>> regelTreffer(
  AppDatabase db,
  AutomationRuleData regel,
) async {
  final kiTags = regel.triggerType == 'aiTag'
      ? await db.kiTagNamesByAssetId()
      : const <String, Set<String>>{};
  final zeilen = await db
      .customSelect(
        'SELECT id, type, latitude, longitude, file_created_at, '
        'original_file_name, camera_make FROM assets WHERE $rasterSichtbar',
        readsFrom: {db.assets},
      )
      .get();
  return [
    for (final z in zeilen)
      if (regelTrifftZu(
        regel,
        breite: z.readNullable<double>('latitude'),
        laenge: z.readNullable<double>('longitude'),
        datum: z.read<DateTime>('file_created_at'),
        kiTags: kiTags[z.read<String>('id')]?.toList() ?? const [],
        dateiname: z.read<String>('original_file_name'),
        herkunft: herkunftVon(
          hersteller: z.readNullable<String>('camera_make'),
          dateiname: z.read<String>('original_file_name'),
          istVideo: z.read<String>('type') == 'VIDEO',
        ),
      ))
        z.read<String>('id'),
  ];
}

/// Tut für alle Treffer, was die Regel verlangt, und gibt ihre Zahl zurück.
///
/// Als Befehle wie jede Änderung, damit die Geräte davon erfahren; in
/// Portionen, damit keiner zu gross wird. Ein Album, das es nicht mehr gibt,
/// fällt weg, die übrigen Aktionen gelten trotzdem.
///
/// [treffer] spart den zweiten Durchlauf, wenn der Aufrufer sie schon hat
/// (etwa für [regelRueckweg]).
Future<int> regelAnwenden(
  AppDatabase db,
  AutomationRuleData regel, {
  List<String>? treffer,
}) async {
  final alle = treffer ?? await regelTreffer(db, regel);
  if (alle.isEmpty) return 0;
  final album = regel.targetAlbumId;
  final albumDa =
      album != null && (await db.alleAlben()).any((a) => a.id == album);
  final namen = await _schlagwortnamen(db, regel);
  for (final teil in inStuecken(alle, groesse: 500)) {
    if (albumDa) await db.fuehreAus(AlbumFuellen(album, teil));
    if (regel.autoFavorite) await db.fuehreAus(FavoritSetzen(teil, true));
    for (final name in namen) {
      await db.fuehreAus(SchlagwortAnheften(teil, name));
    }
    // Als Befehl: Die Geräte erfahren davon, und „Aus dem Archiv holen“
    // nimmt es zurück (#722).
    if (regel.autoArchive ?? false) {
      await db.fuehreAus(ArchivSetzen(teil, true));
    }
  }
  return alle.length;
}

/// Was [regelAnwenden] mit [treffer] täte, wieder zurücknimmt – vorher zu
/// erfragen, solange alles noch so ist wie vorher.
///
/// Nur das, was die Regel ändert: Was schon im Album, im Archiv oder unter
/// den Favoriten lag oder das Schlagwort schon trug, bleibt so. Damit wirkt
/// „Rückgängig“ nach dem Anwenden auf Vorhandenes (#722), ohne fremde
/// Ordnung mitzunehmen.
Future<List<Befehl<Object?>>> regelRueckweg(
  AppDatabase db,
  AutomationRuleData regel,
  List<String> treffer,
) async {
  if (treffer.isEmpty) return const [];
  final rueckweg = <Befehl<Object?>>[];
  final zustand = <String, ({bool archiv, bool favorit})>{};
  for (final teil in inStuecken(treffer, groesse: 500)) {
    for (final z
        in await db
            .customSelect(
              'SELECT id, is_archived, is_favorite FROM assets '
              'WHERE id IN (SELECT value FROM json_each(?))',
              variables: [Variable<String>(jsonEncode(teil))],
              readsFrom: {db.assets},
            )
            .get()) {
      zustand[z.read<String>('id')] = (
        archiv: z.read<bool>('is_archived'),
        favorit: z.read<bool>('is_favorite'),
      );
    }
  }
  List<String> ohne(bool Function(String id) schon) => [
    for (final id in treffer)
      if (!schon(id)) id,
  ];

  final album = regel.targetAlbumId;
  if (album != null && await db.albumVorhanden(album)) {
    final schonDrin = <String>{
      for (final z
          in await db
              .customSelect(
                'SELECT asset_id FROM album_assets WHERE album_id = ?',
                variables: [Variable<String>(album)],
                readsFrom: {db.albumAssets},
              )
              .get())
        z.read<String>('asset_id'),
    };
    final neu = ohne(schonDrin.contains);
    if (neu.isNotEmpty) rueckweg.add(AusAlbumNehmen(album, neu));
  }
  if (regel.autoFavorite) {
    final neu = ohne((id) => zustand[id]?.favorit ?? true);
    if (neu.isNotEmpty) rueckweg.add(FavoritSetzen(neu, false));
  }
  for (final name in await _schlagwortnamen(db, regel)) {
    final schon = <String>{
      for (final z
          in await db
              .customSelect(
                'SELECT at.asset_id AS id FROM asset_tags at '
                'JOIN tags t ON t.id = at.tag_id WHERE t.name = ?',
                variables: [Variable<String>(name)],
                readsFrom: {db.assetTags, db.tags},
              )
              .get())
        z.read<String>('id'),
    };
    final neu = ohne(schon.contains);
    if (neu.isNotEmpty) rueckweg.add(SchlagwortAbnehmen(neu, name));
  }
  if (regel.autoArchive ?? false) {
    final neu = ohne((id) => zustand[id]?.archiv ?? true);
    if (neu.isNotEmpty) rueckweg.add(ArchivSetzen(neu, false));
  }
  return rueckweg;
}

Future<List<String>> _schlagwortnamen(
  AppDatabase db,
  AutomationRuleData regel,
) async {
  final kennungen = (await db.tagIdsForAutomationRule(regel.id)).toSet();
  return [
    for (final t in await db.alleTags())
      if (kennungen.contains(t.id)) t.name,
  ];
}
