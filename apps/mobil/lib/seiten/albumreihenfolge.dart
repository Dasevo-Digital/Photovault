import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/reihenfolge.dart';
import 'package:kern/services/sortierung.dart';

import '../bilder.dart';
import '../formate.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'albenordnung.dart' show frageText;
import 'ansichtsleiste.dart';

/// Beschreibung, Sortierung und eigene Reihenfolge eines Albums am Telefon
/// (#542) – wie am Rechner und im Browser. Alles gehört zum Album, nicht
/// zum Gerät: Es geht als Befehl zum Server und gilt überall, auch in
/// geteilten Alben und am Freigabe-Link.

/// Die Beschreibung von [album] bearbeiten; leer nimmt sie weg. Danach
/// „Rückgängig“.
Future<void> bearbeiteAlbumbeschreibung(
  BuildContext context,
  AppDatabase db,
  AlbumData album,
) async {
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
  final alt = album.beschreibung;
  final neu = await frageText(
    context,
    titel: t.albumBeschreibungBearbeiten,
    beschriftung: t.albumBeschreibung,
    knopf: t.speichern,
    vorgabe: alt ?? '',
    mehrzeilig: true,
    leerErlaubt: true,
  );
  if (neu == null || neu == (alt ?? '')) return;
  await db.fuehreAus(AlbumBeschreibungSetzen(album.id, neu));
  bote.showSnackBar(
    SnackBar(
      content: Text(t.albumBeschreibungGeaendert),
      persist: false,
      action: SnackBarAction(
        label: t.variantenRueckgaengig,
        onPressed: () => db.fuehreAus(AlbumBeschreibungSetzen(album.id, alt)),
      ),
    ),
  );
}

/// Wie die Fotos von [album] stehen: eine der Reihenfolgen der Zeitleiste
/// oder die eigene. Mit der eigenen bietet der Hinweis danach [anordnen]
/// an.
Future<void> waehleAlbumsortierung(
  BuildContext context,
  AppDatabase db,
  AlbumData album, {
  required VoidCallback anordnen,
}) async {
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
  final jetzt = album.sortierung;
  final eigene = Albumsortierung.istEigene(jetzt);
  final gewaehlt = Albumsortierung.raster(jetzt);
  // `null` im Ergebnis ist abgebrochen; die eigene Reihenfolge kommt als
  // `(null,)`.
  final wahl = await showModalBottomSheet<(Rastersortierung?,)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      Widget zeile(Rastersortierung? r, String text) {
        final an = r == null ? eigene : !eigene && r == gewaehlt;
        return ListTile(
          leading: Icon(an ? Icons.check : null),
          title: Text(text),
          selected: an,
          onTap: () => Navigator.pop(context, (r,)),
        );
      }

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  t.albumSortierung,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final r in Rastersortierung.values)
                zeile(r, Ansichtsleiste.sortierungText(t, r)),
              zeile(null, t.albumEigeneReihenfolge),
            ],
          ),
        ),
      );
    },
  );
  if (wahl == null) return;
  final wert = Albumsortierung.alsWert(wahl.$1);
  if (wert == jetzt) return;
  await db.fuehreAus(AlbumSortierungSetzen(album.id, wert));
  if (wahl.$1 == null) {
    bote.showSnackBar(
      SnackBar(
        content: Text(t.albumReihenfolgeEigeneHinweis),
        action: SnackBarAction(label: t.albumAnordnen, onPressed: anordnen),
      ),
    );
  }
}

/// Öffnet [AlbumAnordnen]; steht das Album noch nicht in der eigenen
/// Reihenfolge, gilt sie ab jetzt – Anordnen heisst, sie zu setzen.
Future<void> ordneAlbumAn(
  BuildContext context,
  Sitzung sitzung,
  AlbumData album,
) async {
  if (!Albumsortierung.istEigene(album.sortierung)) {
    await sitzung.db.fuehreAus(
      AlbumSortierungSetzen(album.id, Albumsortierung.eigene),
    );
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AlbumAnordnen(sitzung: sitzung, album: album),
    ),
  );
}

/// Die Fotos eines Albums als Liste zum Umordnen (#542): lange drücken
/// oder am Griff ziehen.
///
/// **Ein eigener Modus statt Ziehen im Raster.** Im Raster gehört der
/// lange Druck der Auswahl und das Ziehen danach dem Auswählen mehrerer
/// Kacheln. Eine Liste mit Griff ist am Telefon eindeutig, rollt beim
/// Ziehen von selbst und bietet VoiceOver „Nach oben“ und „Nach unten“.
///
/// Jedes Ablegen ist ein Befehl ([AlbumReihenfolgeSetzen]) mit nur den
/// Stellen, die sich ändern ([neueStellen]), und „Rückgängig“.
class AlbumAnordnen extends StatefulWidget {
  const AlbumAnordnen({super.key, required this.sitzung, required this.album});

  final Sitzung sitzung;
  final AlbumData album;

  @override
  State<AlbumAnordnen> createState() => _AlbumAnordnenState();
}

class _AlbumAnordnenState extends State<AlbumAnordnen> {
  StreamSubscription<List<AssetData>>? _abo;

  /// Die Fotos, wie sie gerade stehen – nach dem Ablegen gleich in der
  /// neuen Reihenfolge, bis die Kopie sie bestätigt.
  List<AssetData>? _aufnahmen;

  AppDatabase get _db => widget.sitzung.db;

  @override
  void initState() {
    super.initState();
    // Scheitert eine Abfrage (etwa, weil die Bibliothek beim Abmelden
    // schliesst), bleibt die letzte Liste stehen; die nächste Änderung
    // fragt neu.
    _abo = _db.watchAlbumAssets(widget.album.id).listen((a) {
      if (mounted) setState(() => _aufnahmen = a);
    }, onError: (Object _, StackTrace _) {});
  }

  @override
  void dispose() {
    _abo?.cancel();
    super.dispose();
  }

  /// Legt das Foto an der Stelle [von] an die Stelle [nach] – gezählt
  /// wie bei [ReorderableListView.onReorderItem], also ohne das Foto
  /// selbst.
  Future<void> _lege(int von, int nach) async {
    final liste = _aufnahmen;
    if (liste == null || nach == von) return;
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final reihe = [for (final a in liste) a.id];
    final bewegt = reihe[von];
    final rest = [...reihe]..removeAt(von);
    final vor = nach < rest.length ? rest[nach] : null;
    setState(() {
      final neu = [...liste];
      neu.insert(nach, neu.removeAt(von));
      _aufnahmen = neu;
    });
    final stellen = await _db.albumStellen(widget.album.id);
    final neu = neueStellen(
      reihe: reihe,
      stellen: stellen,
      bewegt: [bewegt],
      vor: vor,
    );
    if (neu.isEmpty) return;
    final alt = {for (final id in neu.keys) id: stellen[id]};
    await _db.fuehreAus(AlbumReihenfolgeSetzen(widget.album.id, neu));
    bote.showSnackBar(
      SnackBar(
        content: Text(t.albumReihenfolgeGeaendert),
        persist: false,
        action: SnackBarAction(
          label: t.variantenRueckgaengig,
          onPressed: () =>
              _db.fuehreAus(AlbumReihenfolgeSetzen(widget.album.id, alt)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final datum = datumMittel(sprache);
    final liste = _aufnahmen;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.albumAnordnen),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.albumAnordnenFertig),
          ),
        ],
      ),
      body: liste == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(t.albumAnordnenHinweis),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: liste.length,
                    onReorderItem: _lege,
                    itemBuilder: (context, i) {
                      final a = liste[i];
                      return ListTile(
                        key: ValueKey(a.id),
                        leading: SizedBox.square(
                          dimension: 56,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Miniatur(
                              paths: widget.sitzung.paths,
                              relativ: a.thumbnailRelativePath,
                              zeile: Rasterzeile.aus(a),
                            ),
                          ),
                        ),
                        title: Text(
                          a.originalFileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(datum.format(a.fileCreatedAt.toLocal())),
                        trailing: ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              Icons.drag_handle,
                              semanticLabel: t.albumAnordnenGriff,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
