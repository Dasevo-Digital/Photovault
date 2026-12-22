import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'weitergabe.dart' show teileDateien;

/// Die Grössen, in denen ein Foto als JPEG geteilt werden kann – wie im
/// Browser (web/app.js, `JPEG_GROESSEN`, #210). `0` ist die volle Grösse.
const jpegKanten = [0, 4096, 2048, 1024];

/// Was geteilt werden soll: das Original (`null` im Ergebnis von
/// [frageTeilart] heisst abgebrochen) oder ein JPEG mit dieser [kante].
typedef Teilart = ({bool original, int kante});

/// Fragt wie der Browser beim Herunterladen: Original oder JPEG in einer
/// der vier Grössen. Ohne Fotos ([mitFotos]) stehen die JPEG-Zeilen
/// ausgegraut da. Mit [privatzone] sagt „Original“, dass es aus einer
/// Privatzone ohne Ort hinausgeht (#542, siehe `Weitergabe`).
Future<Teilart?> frageTeilart(
  BuildContext context, {
  required bool mitFotos,
  required bool mitVideos,
  bool privatzone = false,
}) {
  final t = AppTexte.of(context);
  String groesse(int kante) =>
      kante == 0 ? t.jpegVolleGroesse : t.jpegKante(kante);
  return showModalBottomSheet<Teilart>(
    context: context,
    showDragHandle: true,
    // So hoch wie nötig: Sonst schneidet die Vorgabe (9/16 des Bildschirms)
    // auf kleinen Telefonen die letzte Grösse ab.
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(t.teilenOriginal),
              subtitle: Text(
                [
                  t.teilenOriginalHinweis,
                  if (privatzone) t.teilenPrivatzone,
                ].join(' '),
              ),
              onTap: () => Navigator.pop(context, (original: true, kante: 0)),
            ),
            for (final kante in jpegKanten)
              ListTile(
                enabled: mitFotos,
                leading: const Icon(Icons.image_outlined),
                title: Text(groesse(kante)),
                subtitle: kante == 0
                    ? Text(
                        [
                          t.teilenJpegHinweis,
                          if (mitVideos) t.teilenOhneVideos,
                        ].join(' '),
                      )
                    : null,
                onTap: () =>
                    Navigator.pop(context, (original: false, kante: kante)),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Woran die Ordner der JPEG-Kopien zu erkennen sind.
const _jpegOrdner = 'pv_jpeg_';

/// Worin die Ordner zum Teilen liegen: der Ordner für Temporäres. Tests
/// geben sich einen eigenen – sonst räumt [raeumeJpegKopienAuf] eines
/// gleichzeitig laufenden Tests (beim Start einer Sitzung) ihre Kopien
/// weg, bevor sie geteilt sind.
@visibleForTesting
Directory? teilordnerWurzel;

/// Ein neuer Ordner für Kopien zum Teilen – JPEGs und Fotos ohne Ort aus
/// einer Privatzone (#542). [raeumeJpegKopienAuf] räumt ihn beim nächsten
/// Start oder Abmelden weg.
Future<Directory> neuerTeilordner() => neuerTemporaerordner(_jpegOrdner);

/// Ein neuer Ordner unter dem Ordner für Temporäres (in Tests unter
/// [teilordnerWurzel]), dessen Name mit [praefix] beginnt –
/// [raeumeTemporaereOrdnerAuf] mit demselben Präfix räumt ihn weg.
Future<Directory> neuerTemporaerordner(String praefix) =>
    (teilordnerWurzel ?? Directory.systemTemp).createTemp(praefix);

/// Löscht die JPEG-Kopien früherer Teilvorgänge (#437) – beim Start und
/// beim Abmelden. Gleich nach dem Teilen geht es nicht: Die empfangende
/// App liest die Dateien womöglich erst später. Liegen blieben so
/// Hunderte MB, nach dem Abmelden auch Fotos des vorigen Kontos.
/// [in_] ist für Tests; sonst der Ordner für Temporäres.
Future<void> raeumeJpegKopienAuf({Directory? in_}) =>
    raeumeTemporaereOrdnerAuf(_jpegOrdner, in_: in_);

/// Löscht im Ordner für Temporäres (oder [in_]) alle Ordner, deren Name
/// mit [praefix] beginnt, und gibt zurück, wie viele Bytes darin lagen.
/// Einzelne Dateien mit demselben Namen bleiben: Die legt die App nicht
/// an, sie gehören jemand anderem.
Future<int> raeumeTemporaereOrdnerAuf(String praefix, {Directory? in_}) async {
  final wurzel = in_ ?? teilordnerWurzel ?? Directory.systemTemp;
  var frei = 0;
  try {
    await for (final e in wurzel.list(followLinks: false)) {
      if (e is! Directory || !p.basename(e.path).startsWith(praefix)) {
        continue;
      }
      try {
        await for (final d in e.list(recursive: true, followLinks: false)) {
          if (d is File) frei += await d.length();
        }
      } on FileSystemException {
        // Gezählt wird, was sich zählen liess; gelöscht wird trotzdem.
      }
      await e.delete(recursive: true);
    }
  } on FileSystemException {
    // Beim nächsten Mal.
  }
  return frei;
}

/// Holt die Fotos [aufnahmen] als JPEG vom Server – gewandelt wird dort,
/// mit der Bearbeitung (`GET /api/v1/aufnahmen/<id>/jpeg`) – und teilt sie.
/// Videos bleiben aussen vor, wie im Browser.
Future<void> teileAlsJpeg(
  Sitzung sitzung,
  List<({String id, String name, bool video})> aufnahmen,
  int kante,
) async {
  final verbindung = sitzung.abgleich?.verbindung;
  if (verbindung == null) throw KeineVerbindung('ohne Server');
  final ordner = await neuerTeilordner();
  final dateien = <XFile>[];
  final namen = <String>[];
  for (final a in aufnahmen) {
    if (a.video) continue;
    final ziel = File(p.join(ordner.path, '${a.id}.jpg'));
    await verbindung.ladeHerunter(
      'api/v1/aufnahmen/${Uri.encodeComponent(a.id)}/jpeg'
      '${kante > 0 ? '?kante=$kante' : ''}',
      ziel,
    );
    dateien.add(XFile(ziel.path, mimeType: 'image/jpeg'));
    namen.add('${p.basenameWithoutExtension(a.name)}.jpg');
  }
  if (dateien.isEmpty) return;
  await teileDateien(dateien, namen);
}
