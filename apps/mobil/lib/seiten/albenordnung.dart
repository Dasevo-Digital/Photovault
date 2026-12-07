import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/reihenfolge.dart';
import 'package:uuid/uuid.dart';

import '../einfuegbares_menue.dart';
import '../l10n/app_localizations.dart';

/// Albenordner und die Reihenfolge der Alben am Telefon (#542) – wie am
/// Rechner und im Browser.
///
/// **Eine Ebene.** Ein Ordner ist ein Abschnitt in der Albenliste, kein
/// eigener Bildschirm; was in keinem Ordner liegt, steht oben. Warum nicht
/// verschachtelt, steht an der Tabelle (`AlbumOrdner`).
///
/// **Langer Druck statt Ziehen.** Am Rechner zieht man ein Album mit der
/// Maus in einen Ordner. Am Telefon gehört Ziehen dem Blättern; ein langer
/// Druck auf ein Album öffnet ein Blatt mit „Nach vorn“, „Nach hinten“ und
/// den Ordnern.
///
/// Geschrieben wird nur über Befehle aus dem Kern – sie gehen zum Server
/// und zu den anderen Geräten –, und jede Änderung lässt sich zurücknehmen.

/// Ein Abschnitt der Albenliste: ein Ordner – `null` für oben – und seine
/// Alben in ihrer Reihenfolge.
typedef Albenabschnitt = ({AlbumOrdnerData? ordner, List<AlbumData> alben});

/// Ordnet [alben] (schon in ihrer Reihenfolge, siehe `watchAlbums`) den
/// [ordner]n zu: zuerst der Abschnitt oben, dann jeder Ordner. Ein Album,
/// dessen Ordner es hier (noch) nicht gibt – ein anderes Gerät hat ihn
/// gerade angelegt oder gelöscht –, steht oben, statt zu verschwinden.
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

/// Die Ordner aus [abschnitte] in ihrer Reihenfolge.
List<AlbumOrdnerData> _ordnerIn(List<Albenabschnitt> abschnitte) => [
  for (final a in abschnitte) ?a.ordner,
];

/// Der Abschnitt, in dem [album] gerade steht.
Albenabschnitt _abschnittVon(
  List<Albenabschnitt> abschnitte,
  AlbumData album,
) => abschnitte.firstWhere(
  (a) => a.alben.any((x) => x.id == album.id),
  orElse: () => abschnitte.first,
);

/// Legt [album] in den Ordner [ordnerId] (`null`: oben) vor das Album
/// [vor] (`null`: ans Ende) und bietet „Rückgängig“ an. Nur das Album und,
/// wenn dort noch keine Stellen vergeben sind, seine neuen Nachbarn
/// bekommen eine Stelle ([neueStellen]).
Future<void> albumEinordnen(
  BuildContext context,
  AppDatabase db,
  List<Albenabschnitt> abschnitte,
  AlbumData album, {
  required String? ordnerId,
  String? vor,
}) async {
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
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
  // Das Album wechselt den Ordner, auch wenn seine Stelle zufällig passt.
  final bisher = _abschnittVon(abschnitte, album).ordner?.id;
  neu[album.id] ??= (ordnerId: ordnerId, position: album.position);
  if (bisher == ordnerId &&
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
  bote.showSnackBar(
    SnackBar(
      content: Text(t.albumVerschoben(album.name)),
      persist: false,
      action: SnackBarAction(
        label: t.variantenRueckgaengig,
        onPressed: () => db.fuehreAus(AlbenEinordnen(alt)),
      ),
    ),
  );
}

/// Fragt nach einem Namen und legt einen Ordner an; gibt seine Kennung
/// zurück. Ein neuer Ordner hat keine Stelle und steht nach Namen hinter
/// den verschobenen.
Future<String?> ordnerAnlegen(BuildContext context, AppDatabase db) async {
  final t = AppTexte.of(context);
  final name = await frageText(
    context,
    titel: t.albenOrdnerNeu,
    beschriftung: t.albenOrdnerName,
    knopf: t.auswahlAlbumAnlegen,
  );
  if (name == null) return null;
  final id = const Uuid().v4();
  await db.fuehreAus(AlbumOrdnerAnlegen(id, name, DateTime.now()));
  return id;
}

/// Fragt nach einem Text; `null` heisst abgebrochen. Mit [leerErlaubt]
/// darf er leer sein (eine Beschreibung entfernen), sonst nicht (ein
/// Name).
Future<String?> frageText(
  BuildContext context, {
  required String titel,
  required String beschriftung,
  required String knopf,
  String vorgabe = '',
  bool mehrzeilig = false,
  bool leerErlaubt = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _Textfrage(
    titel: titel,
    beschriftung: beschriftung,
    knopf: knopf,
    vorgabe: vorgabe,
    mehrzeilig: mehrzeilig,
    leerErlaubt: leerErlaubt,
  ),
);

/// Eigenes Widget, damit das Feld erst mit dem Dialog verschwindet (siehe
/// `_Namensfrage` in alben.dart).
class _Textfrage extends StatefulWidget {
  const _Textfrage({
    required this.titel,
    required this.beschriftung,
    required this.knopf,
    required this.vorgabe,
    required this.mehrzeilig,
    required this.leerErlaubt,
  });

  final String titel;
  final String beschriftung;
  final String knopf;
  final String vorgabe;
  final bool mehrzeilig;
  final bool leerErlaubt;

  @override
  State<_Textfrage> createState() => _TextfrageState();
}

class _TextfrageState extends State<_Textfrage> {
  late final _feld = TextEditingController(text: widget.vorgabe);

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  void _fertig() {
    final text = _feld.text.trim();
    if (text.isNotEmpty || widget.leerErlaubt) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return AlertDialog(
      title: Text(widget.titel),
      content: TextField(
        controller: _feld,
        autofocus: true,
        contextMenuBuilder: einfuegbaresMenue,
        textCapitalization: TextCapitalization.sentences,
        minLines: widget.mehrzeilig ? 3 : 1,
        maxLines: widget.mehrzeilig ? 8 : 1,
        keyboardType: widget.mehrzeilig ? TextInputType.multiline : null,
        decoration: InputDecoration(
          labelText: widget.beschriftung,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: widget.mehrzeilig ? null : (_) => _fertig(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.abbrechen),
        ),
        FilledButton(onPressed: _fertig, child: Text(widget.knopf)),
      ],
    );
  }
}

/// Was sich an einem Ordner tun lässt.
enum _Ordneraktion { umbenennen, nachOben, nachUnten, aufloesen }

/// Die Überschrift eines Abschnitts der Albenliste (als Sliver): oben
/// „Alben“ mit „Neuer Ordner“, sonst der Ordner mit seinem Menü.
class Ordnerkopf extends StatelessWidget {
  const Ordnerkopf({
    super.key,
    required this.db,
    required this.abschnitte,
    required this.ordner,
  });

  final AppDatabase db;
  final List<Albenabschnitt> abschnitte;

  /// `null`: der Abschnitt oben.
  final AlbumOrdnerData? ordner;

  Future<void> _aktion(BuildContext context, _Ordneraktion aktion) async {
    final o = ordner!;
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final alle = _ordnerIn(abschnitte);
    switch (aktion) {
      case _Ordneraktion.umbenennen:
        final name = await frageText(
          context,
          titel: t.albenOrdnerUmbenennen,
          beschriftung: t.albenOrdnerName,
          knopf: t.speichern,
          vorgabe: o.name,
        );
        if (name != null && name != o.name) {
          await db.fuehreAus(AlbumOrdnerUmbenennen(o.id, name));
        }
      case _Ordneraktion.nachOben || _Ordneraktion.nachUnten:
        final reihe = [for (final x in alle) x.id];
        final i = reihe.indexOf(o.id);
        final oben = aktion == _Ordneraktion.nachOben;
        if (oben ? i <= 0 : i < 0 || i == reihe.length - 1) return;
        final neu = neueStellen(
          reihe: reihe,
          stellen: {for (final x in alle) x.id: x.position},
          bewegt: [o.id],
          vor: oben
              ? reihe[i - 1]
              : (i + 2 < reihe.length ? reihe[i + 2] : null),
        );
        if (neu.isNotEmpty) await db.fuehreAus(AlbumOrdnerAnordnen(neu));
      case _Ordneraktion.aufloesen:
        final ja = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.albenOrdnerAufloesen),
            content: Text(t.albenOrdnerAufloesenFrage(o.name)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(t.abbrechen),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(t.albenOrdnerAufloesen),
              ),
            ],
          ),
        );
        if (ja != true) return;
        final darin = [
          for (final a in abschnitte)
            if (a.ordner?.id == o.id) ...a.alben,
        ];
        await db.fuehreAus(AlbumOrdnerLoeschen(o.id));
        bote.showSnackBar(
          SnackBar(
            content: Text(t.albenOrdnerAufgeloest(o.name)),
            persist: false,
            action: SnackBarAction(
              label: t.variantenRueckgaengig,
              onPressed: () async {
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
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final o = ordner;
    final alle = _ordnerIn(abschnitte);
    final stil = Theme.of(context).textTheme.titleMedium;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
      sliver: SliverToBoxAdapter(
        child: Row(
          children: [
            if (o != null) ...[
              const Icon(Icons.folder_outlined, size: 20),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                o?.name ?? t.navAlben,
                style: stil,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (o == null)
              IconButton(
                tooltip: t.albenOrdnerNeu,
                icon: const Icon(Icons.create_new_folder_outlined),
                onPressed: () => ordnerAnlegen(context, db),
              )
            else
              PopupMenuButton<_Ordneraktion>(
                tooltip: t.albenOrdnerMenue(o.name),
                icon: const Icon(Icons.more_horiz),
                onSelected: (a) => _aktion(context, a),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _Ordneraktion.umbenennen,
                    child: Text(t.albenOrdnerUmbenennen),
                  ),
                  PopupMenuItem(
                    value: _Ordneraktion.nachOben,
                    enabled: alle.first.id != o.id,
                    child: Text(t.albenOrdnerNachOben),
                  ),
                  PopupMenuItem(
                    value: _Ordneraktion.nachUnten,
                    enabled: alle.last.id != o.id,
                    child: Text(t.albenOrdnerNachUnten),
                  ),
                  PopupMenuItem(
                    value: _Ordneraktion.aufloesen,
                    child: Text(t.albenOrdnerAufloesen),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Wohin ein Album soll: in den Ordner [ordnerId] (`null`: oben) vor
/// [vor] (`null`: ans Ende) – mit [neu] erst in einen neuen Ordner.
typedef _Albumziel = ({String? ordnerId, String? vor, bool neu});

/// Was ein langer Druck auf ein Album anbietet (#542): innerhalb seines
/// Abschnitts nach vorn oder hinten, in einen anderen Ordner, nach oben
/// oder in einen neuen Ordner.
Future<void> zeigeAlbumOrdnung(
  BuildContext context,
  AppDatabase db,
  List<Albenabschnitt> abschnitte,
  AlbumData album,
) async {
  final t = AppTexte.of(context);
  final hier = _abschnittVon(abschnitte, album);
  final reihe = [for (final a in hier.alben) a.id];
  final i = reihe.indexOf(album.id);
  final ordner = _ordnerIn(abschnitte);
  final ziel = await showModalBottomSheet<_Albumziel>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      Widget eintrag(
        IconData symbol,
        String text,
        _Albumziel ziel, {
        bool aktiv = true,
      }) => ListTile(
        enabled: aktiv,
        leading: Icon(symbol),
        title: Text(text),
        onTap: () => Navigator.pop(context, ziel),
      );
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  album.name,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              eintrag(Icons.arrow_back, t.albumNachVorn, aktiv: i > 0, (
                ordnerId: hier.ordner?.id,
                vor: i > 0 ? reihe[i - 1] : null,
                neu: false,
              )),
              eintrag(
                Icons.arrow_forward,
                t.albumNachHinten,
                aktiv: i >= 0 && i < reihe.length - 1,
                (
                  ordnerId: hier.ordner?.id,
                  vor: i + 2 < reihe.length ? reihe[i + 2] : null,
                  neu: false,
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  t.albumInOrdner,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              if (hier.ordner != null)
                eintrag(Icons.vertical_align_top, t.albumOhneOrdner, (
                  ordnerId: null,
                  vor: null,
                  neu: false,
                )),
              for (final o in ordner)
                if (o.id != hier.ordner?.id)
                  eintrag(Icons.folder_outlined, o.name, (
                    ordnerId: o.id,
                    vor: null,
                    neu: false,
                  )),
              eintrag(Icons.create_new_folder_outlined, t.albenOrdnerNeu, (
                ordnerId: null,
                vor: null,
                neu: true,
              )),
            ],
          ),
        ),
      );
    },
  );
  if (ziel == null || !context.mounted) return;
  var ordnerId = ziel.ordnerId;
  if (ziel.neu) {
    ordnerId = await ordnerAnlegen(context, db);
    if (ordnerId == null || !context.mounted) return;
  }
  await albumEinordnen(
    context,
    db,
    abschnitte,
    album,
    ordnerId: ordnerId,
    vor: ziel.vor,
  );
}
