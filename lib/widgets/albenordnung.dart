import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/reihenfolge.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../theme/app_spacing.dart';
import 'namens_dialog.dart';
import 'selection_action_bar.dart' show confirmDialog;

/// Albenordner und die Reihenfolge der Alben am Rechner (#542).
///
/// **Eine Ebene.** Ein Ordner ist eine Überschrift im Kachelfeld, kein
/// eigener Bildschirm; was nicht in einem Ordner liegt, steht oben. Warum
/// nicht verschachtelt, steht an der Tabelle (`AlbumOrdner`).
///
/// Geschrieben wird nur über Befehle – sie gehen zum Server und zu den
/// anderen Geräten, und jede Änderung lässt sich zurücknehmen.

/// Ein Abschnitt der Albenseite: ein Ordner – `null` für oben – und seine
/// Alben in ihrer Reihenfolge.
typedef Albenabschnitt = ({AlbumOrdnerData? ordner, List<AlbumData> alben});

/// Ordnet [alben] (schon in ihrer Reihenfolge) den [ordner]n zu: zuerst
/// der Abschnitt oben, dann jeder Ordner. Ein Album, dessen Ordner es hier
/// (noch) nicht gibt – ein anderes Gerät hat ihn gerade angelegt oder
/// gelöscht –, steht oben, statt zu verschwinden.
List<Albenabschnitt> albenAbschnitte(
  List<AlbumData> alben,
  List<AlbumOrdnerData> ordner,
) {
  final bekannt = {for (final o in ordner) o.id};
  return [
    (
      ordner: null,
      alben: [
        for (final a in alben)
          if (a.ordnerId == null || !bekannt.contains(a.ordnerId)) a,
      ],
    ),
    for (final o in ordner)
      (
        ordner: o,
        alben: [
          for (final a in alben)
            if (a.ordnerId == o.id) a,
        ],
      ),
  ];
}

/// Legt [album] in den Ordner [ordnerId] (`null`: oben) vor das Album
/// [vor] (`null`: ans Ende) und bietet „Rückgängig“ an.
Future<void> albumEinordnen(
  AppDatabase db,
  AppTexte t,
  List<Albenabschnitt> abschnitte,
  AlbumData album, {
  required String? ordnerId,
  String? vor,
}) async {
  final ziel = [
    for (final a in abschnitte)
      if (a.ordner?.id == ordnerId) ...a.alben,
  ];
  final reihe = [
    for (final a in ziel)
      if (a.id != album.id) a.id,
    album.id,
  ];
  final stellen = {for (final a in ziel) a.id: a.position};
  final neu = <String, ({String? ordnerId, double? position})>{
    for (final e in neueStellen(
      reihe: reihe,
      stellen: {...stellen, album.id: album.position},
      bewegt: [album.id],
      vor: vor,
    ).entries)
      e.key: (ordnerId: ordnerId, position: e.value),
  };
  // Das gezogene Album wechselt den Ordner, auch wenn seine Stelle zufällig
  // passt.
  neu[album.id] ??= (ordnerId: ordnerId, position: album.position);
  if (album.ordnerId == ordnerId &&
      neu.length == 1 &&
      neu[album.id]!.position == album.position) {
    return;
  }
  final alle = {
    for (final a in abschnitte)
      for (final x in a.alben) x.id: x,
  };
  final alt = {
    for (final id in neu.keys)
      if (alle[id] case final a?)
        id: (ordnerId: a.ordnerId, position: a.position),
  };
  await db.fuehreAus(AlbenEinordnen(neu));
  melde.erfolg(
    t.albumVerschoben(album.name),
    aktion: (
      beschriftung: t.allgRueckgaengig,
      beiDruck: () => db.fuehreAus(AlbenEinordnen(alt)),
    ),
  );
}

/// Fragt nach einem Namen und legt einen Ordner an; gibt seine Kennung
/// zurück. Ein neuer Ordner hat keine Stelle und steht nach Namen hinter
/// den verschobenen.
Future<String?> ordnerAnlegen(BuildContext context, AppDatabase db) async {
  final t = AppTexte.of(context);
  final name = await frageNamen(
    context,
    titel: t.albenOrdnerNeu,
    feldbeschriftung: t.albenOrdnerName,
    uebernehmen: t.allgErstellen,
  );
  if (name == null) return null;
  final id = const Uuid().v4();
  await db.fuehreAus(AlbumOrdnerAnlegen(id, name, DateTime.now()));
  return id;
}

/// Was sich an einem Ordner tun lässt.
enum _Ordneraktion { umbenennen, nachOben, nachUnten, aufloesen }

/// Die Überschrift eines Ordners: Name, Menü und Ziel zum Hineinziehen
/// eines Albums (es kommt ans Ende).
class Ordnerkopf extends StatelessWidget {
  const Ordnerkopf({
    super.key,
    required this.db,
    required this.abschnitte,
    required this.ordner,
    required this.titel,
  });

  final AppDatabase db;
  final List<Albenabschnitt> abschnitte;

  /// `null`: der Abschnitt oben.
  final AlbumOrdnerData? ordner;
  final String titel;

  List<AlbumOrdnerData> get _alleOrdner => [
    for (final a in abschnitte) ?a.ordner,
  ];

  Future<void> _aktion(BuildContext context, _Ordneraktion aktion) async {
    final o = ordner!;
    final t = AppTexte.of(context);
    switch (aktion) {
      case _Ordneraktion.umbenennen:
        final name = await frageNamen(
          context,
          titel: t.albenOrdnerUmbenennen,
          feldbeschriftung: t.albenOrdnerName,
          vorgabe: o.name,
        );
        if (name != null && name != o.name) {
          await db.fuehreAus(AlbumOrdnerUmbenennen(o.id, name));
        }
      case _Ordneraktion.nachOben || _Ordneraktion.nachUnten:
        final reihe = [for (final x in _alleOrdner) x.id];
        final i = reihe.indexOf(o.id);
        final vor = aktion == _Ordneraktion.nachOben
            ? (i > 0 ? reihe[i - 1] : null)
            : (i + 2 < reihe.length ? reihe[i + 2] : null);
        if (aktion == _Ordneraktion.nachOben && i == 0) return;
        if (aktion == _Ordneraktion.nachUnten && i == reihe.length - 1) return;
        final neu = neueStellen(
          reihe: reihe,
          stellen: {for (final x in _alleOrdner) x.id: x.position},
          bewegt: [o.id],
          vor: vor,
        );
        if (neu.isNotEmpty) await db.fuehreAus(AlbumOrdnerAnordnen(neu));
      case _Ordneraktion.aufloesen:
        if (!context.mounted ||
            !await confirmDialog(
              context,
              t.albenOrdnerAufloesen,
              t.albenOrdnerAufloesenFrage(o.name),
              bestaetigen: t.albenOrdnerAufloesen,
            )) {
          return;
        }
        final darin = [
          for (final a in abschnitte)
            if (a.ordner?.id == o.id) ...a.alben,
        ];
        await db.fuehreAus(AlbumOrdnerLoeschen(o.id));
        melde.erfolg(
          t.albenOrdnerAufgeloest(o.name),
          aktion: (
            beschriftung: t.allgRueckgaengig,
            beiDruck: () async {
              await db.fuehreAus(
                AlbumOrdnerAnlegen(
                  o.id,
                  o.name,
                  o.angelegtAm,
                  position: o.position,
                ),
              );
              await db.fuehreAus(
                AlbenEinordnen({
                  for (final a in darin)
                    a.id: (ordnerId: o.id, position: a.position),
                }),
              );
            },
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final stil = Theme.of(context).textTheme.titleMedium;
    return SliverToBoxAdapter(
      child: DragTarget<AlbumData>(
        onWillAcceptWithDetails: (d) => d.data.ordnerId != ordner?.id,
        onAcceptWithDetails: (d) =>
            albumEinordnen(db, t, abschnitte, d.data, ordnerId: ordner?.id),
        builder: (context, kandidaten, _) => Container(
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
            0,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: kandidaten.isEmpty
                ? null
                : Theme.of(context).colorScheme.primaryContainer,
          ),
          child: Row(
            children: [
              if (ordner != null) ...[
                const Icon(Icons.folder_outlined, size: 20),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(child: Text(titel, style: stil)),
              if (ordner != null)
                PopupMenuButton<_Ordneraktion>(
                  icon: const Icon(Icons.more_horiz),
                  onSelected: (a) => _aktion(context, a),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: _Ordneraktion.umbenennen,
                      child: Text(t.albenOrdnerUmbenennen),
                    ),
                    PopupMenuItem(
                      value: _Ordneraktion.nachOben,
                      enabled: _alleOrdner.first.id != ordner!.id,
                      child: Text(t.albenOrdnerNachOben),
                    ),
                    PopupMenuItem(
                      value: _Ordneraktion.nachUnten,
                      enabled: _alleOrdner.last.id != ordner!.id,
                      child: Text(t.albenOrdnerNachUnten),
                    ),
                    PopupMenuItem(
                      value: _Ordneraktion.aufloesen,
                      child: Text(t.albenOrdnerAufloesen),
                    ),
                  ],
                )
              else
                // Gleich hoch wie eine Ordnerzeile mit Menü.
                const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}

/// Das Menü an einer Albumkachel: in einen Ordner, nach oben, in einen
/// neuen Ordner.
class AlbumOrdnerMenue extends StatelessWidget {
  const AlbumOrdnerMenue({
    super.key,
    required this.db,
    required this.abschnitte,
    required this.album,
  });

  final AppDatabase db;
  final List<Albenabschnitt> abschnitte;
  final AlbumData album;

  static const _neu = '\u0000neu';
  static const _oben = '\u0000oben';

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final ordner = [for (final a in abschnitte) ?a.ordner];
    return PopupMenuButton<String>(
      tooltip: t.albumInOrdner,
      icon: const Icon(Icons.drive_file_move_outline, size: 18),
      onSelected: (wahl) async {
        final String? ziel;
        if (wahl == _neu) {
          ziel = await ordnerAnlegen(context, db);
          if (ziel == null) return;
        } else {
          ziel = wahl == _oben ? null : wahl;
        }
        await albumEinordnen(db, t, abschnitte, album, ordnerId: ziel);
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(enabled: false, child: Text(t.albumInOrdner)),
        if (album.ordnerId != null)
          PopupMenuItem(value: _oben, child: Text(t.albumOhneOrdner)),
        for (final o in ordner)
          if (o.id != album.ordnerId)
            PopupMenuItem(
              value: o.id,
              child: Row(
                children: [
                  const Icon(Icons.folder_outlined, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(child: Text(o.name)),
                ],
              ),
            ),
        PopupMenuItem(
          value: _neu,
          child: Row(
            children: [
              const Icon(Icons.create_new_folder_outlined, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Text(t.albenOrdnerNeu),
            ],
          ),
        ),
      ],
    );
  }
}

/// Eine Albumkachel, die sich ziehen lässt – auf ein anderes Album (davor,
/// in dessen Ordner) oder auf eine Ordnerüberschrift.
class ZiehbaresAlbum extends StatelessWidget {
  const ZiehbaresAlbum({
    super.key,
    required this.db,
    required this.abschnitte,
    required this.album,
    required this.child,
  });

  final AppDatabase db;
  final List<Albenabschnitt> abschnitte;
  final AlbumData album;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DragTarget<AlbumData>(
      onWillAcceptWithDetails: (d) => d.data.id != album.id,
      onAcceptWithDetails: (d) => albumEinordnen(
        db,
        AppTexte.of(context),
        abschnitte,
        d.data,
        ordnerId: album.ordnerId,
        vor: album.id,
      ),
      builder: (context, kandidaten, _) => Draggable<AlbumData>(
        data: album,
        feedback: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 180,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                const Icon(Icons.photo_album_outlined),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(album.name, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.4, child: child),
        child: kandidaten.isEmpty
            ? child
            : DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border(
                    left: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 4,
                    ),
                  ),
                ),
                child: child,
              ),
      ),
    );
  }
}
