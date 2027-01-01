import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/asset_display_path.dart' show lesbarerPfad;
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/freistellen.dart';
import 'package:path/path.dart' as p;

import '../state/library_state.dart';
import 'automasken.dart';
import 'hochskalieren_ablegen.dart' show Hochskalierablage;

export 'package:kern/services/freistellen.dart' show Freistellhintergrund;

/// Unter diesem Schlüssel steht ein Freistellen (#616) in der
/// Aufgabenleiste – einer zur Zeit: Das Segmentierungsmodell rechnet
/// ohnehin nur eines nach dem anderen.
const freistellenSchluessel = 'freistellen';

/// So lang ist die lange Seite des Bilds, auf dem die Maske gesucht wird.
/// SAM rechnet auf 1024 Punkten; mehr brächte nur Speicher.
const _maskenKante = 1024;

/// Warum ein Freistellen scheiterte.
enum Freistellgrund {
  /// Das Segmentierungsmodell ist nicht installiert.
  keinModell,

  /// Das Foto liess sich weder entwickeln noch lesen.
  unlesbar,

  /// Das Modell fand kein Motiv (eine leere Maske).
  nichtsGefunden,
}

class Freistellfehler implements Exception {
  const Freistellfehler(this.grund);

  final Freistellgrund grund;

  @override
  String toString() => 'Freistellfehler(${grund.name})';
}

/// Stellt das Motiv von [foto] frei und legt es als PNG vor [hintergrund]
/// als Variante neben das Foto – als Strom für die Aufgabenleiste (0 bis
/// 100). [zusatz] steht im Dateinamen ([freistellName]), [fertig] bekommt
/// die Kennung der neuen Aufnahme.
///
/// **Aus der Entwicklung.** Freigestellt wird das Foto, wie es entwickelt
/// ist, in voller Grösse (höchstens [freistellenHoechstensPixel]) – das,
/// was man sieht. Die Maske sucht die Motiv-Maske des Entwickelns auf
/// einer verkleinerten Fassung *desselben* Bilds; so passt sie auch, wenn
/// die Entwicklung beschnitten oder gedreht hat.
///
/// Abbrechen wirkt vor dem Ablegen; was schon abgelegt wird, kommt zu
/// Ende (siehe [Hochskalierablage.abgebrochen]).
Stream<ImportProgress> freistellenLauf(
  LibraryState library,
  AssetData foto,
  Freistellhintergrund hintergrund, {
  required String zusatz,
  void Function(String assetId)? fertig,
}) {
  final abbruch = Completer<void>();
  late final StreamController<ImportProgress> aus;
  Future<void>? lauf;
  aus = StreamController<ImportProgress>(
    onListen: () {
      lauf =
          _stelleFreiUndLegeAb(
                library,
                foto,
                hintergrund,
                zusatz: zusatz,
                melde: (s) {
                  if (!abbruch.isCompleted) aus.add(s);
                },
                abgebrochen: () => abbruch.isCompleted,
                fertig: fertig,
              )
              .then<void>(
                (_) {},
                onError: (Object e, StackTrace s) {
                  if (!abbruch.isCompleted) aus.addError(e, s);
                },
              )
              // Nicht abwarten: Nach dem Kündigen wird `close` erst
              // erfüllt, wenn [lauf] es ist.
              .whenComplete(() => unawaited(aus.close()));
    },
    onCancel: () {
      if (!abbruch.isCompleted) abbruch.complete();
      return lauf;
    },
  );
  return aus.stream;
}

Future<void> _stelleFreiUndLegeAb(
  LibraryState library,
  AssetData foto,
  Freistellhintergrund hintergrund, {
  required String zusatz,
  required void Function(ImportProgress stand) melde,
  required bool Function() abgebrochen,
  void Function(String assetId)? fertig,
}) async {
  const gesamt = 100;
  final name = foto.originalFileName;
  if (!library.segmentationHalter.installiert) {
    throw const Freistellfehler(Freistellgrund.keinModell);
  }
  melde(ImportProgress(0, gesamt, currentFile: name));
  final vorlage = await _vorlage(library, foto);
  if (vorlage == null) throw const Freistellfehler(Freistellgrund.unlesbar);
  if (abgebrochen()) return;
  melde(ImportProgress(20, gesamt, currentFile: name));

  final klein = await _imIsolat(_kleineFassung, vorlage);
  if (klein == null) throw const Freistellfehler(Freistellgrund.unlesbar);
  if (abgebrochen()) return;
  final gesichter = await _gesichter(library, foto);
  final e = await library.segmentationHalter.mit(
    (sam) => erkenneAutomaske(
      Automaske.motiv,
      klein,
      gesichter: gesichter,
      frage: () => SamSegmentierer(sam).bereite(klein),
    ),
  );
  if (e == null) throw const Freistellfehler(Freistellgrund.keinModell);
  final maske = e.maske;
  if (e.ausgang != Automaskenausgang.gefunden || maske == null) {
    throw const Freistellfehler(Freistellgrund.nichtsGefunden);
  }
  if (abgebrochen()) return;
  melde(ImportProgress(60, gesamt, currentFile: name));

  final png = await _imIsolat(_png, (vorlage, maske, hintergrund));
  if (png == null) throw const Freistellfehler(Freistellgrund.unlesbar);
  if (abgebrochen()) return;
  melde(ImportProgress(85, gesamt, currentFile: name));

  final arbeit = await Directory.systemTemp.createTemp('pv_freistellen_');
  try {
    final datei = File(p.join(arbeit.path, 'freigestellt.png'));
    await datei.writeAsBytes(png, flush: true);
    if (abgebrochen()) return;
    final id = await library.legeAbgeleitetAb(
      Hochskalierablage.datei(
        originalId: foto.id,
        datei: datei,
        name: freistellName(name, zusatz),
        abgebrochen: abgebrochen,
      ),
    );
    if (id == null) return;
    fertig?.call(id);
    melde(ImportProgress(gesamt, gesamt, assetId: id, getan: 1));
  } finally {
    try {
      await arbeit.delete(recursive: true);
    } on FileSystemException {
      // Liegt im Temp-Ordner und wird dort ohnehin geräumt.
    }
  }
}

/// Das entwickelte Foto in voller Grösse; geht das nicht, die lesbare
/// Fassung, wie sie in der Bibliothek liegt.
Future<Uint8List?> _vorlage(LibraryState library, AssetData foto) async {
  try {
    final entwickelt = await library.restoreQueue.entwickeltesJpeg(foto);
    if (entwickelt != null) return entwickelt;
  } on Object {
    // Dann eben die lesbare Fassung.
  }
  try {
    return await (await library.paths.bereit(lesbarerPfad(foto))).readAsBytes();
  } on Object {
    return null;
  }
}

/// Die erkannten Gesichter – nur, wenn die Entwicklung nicht beschnitten
/// oder gedreht ist: Ihre Rahmen beziehen sich auf das ganze Foto, die
/// Maske auf das entwickelte.
Future<List<Gesichtsrahmen>> _gesichter(
  LibraryState library,
  AssetData foto,
) async {
  try {
    final einstellungen = await library.db.developSettingsForAsset(foto.id);
    if (!Bildzuschnitt.aus(einstellungen?.cropJson).istGanz) return const [];
    return await gesichtsrahmen(library.db, foto.id);
  } on Object {
    return const [];
  }
}

/// [arbeit] mit [wert] in einem eigenen Isolat – eine eigene Funktion,
/// damit der Abschluss nichts mitnimmt als diese beiden.
Future<R> _imIsolat<A, R>(R Function(A) arbeit, A wert) =>
    Isolate.run(() => arbeit(wert));

img.Image? _kleineFassung(Uint8List vorlage) {
  final bild = leseVorlage(vorlage);
  return bild == null ? null : verkleinertAuf(bild, _maskenKante);
}

Uint8List? _png((Uint8List, img.Image, Freistellhintergrund) werte) =>
    stelleFreiAlsPng(werte.$1, werte.$2, werte.$3);
