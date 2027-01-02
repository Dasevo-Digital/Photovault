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
///
/// [entwicklungVoll]: ob der Server entwickelte Fotos für die volle Grösse
/// aus dem Original rechnet (#793, [Sitzung.entwicklungVollMoeglich]).
/// Sonst sagt die Zeile, dass sie höchstens 4096 px gross kommen – bis
/// hierher stand dort „volle Grösse“ ohne Einschränkung.
Future<Teilart?> frageTeilart(
  BuildContext context, {
  required bool mitFotos,
  required bool mitVideos,
  bool privatzone = false,
  bool entwicklungVoll = false,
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
                          entwicklungVoll
                              ? t.teilenJpegAusOriginal
                              : t.teilenJpegGespeichert,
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

/// Wie viele der geholten Fotos nur in ihrer gespeicherten Entwicklung
/// kamen (#793), und bei genau einem der Grund, den der Server nennt.
typedef JpegBilanz = ({int gespeichert, String? grund});

/// Holt die Fotos [aufnahmen] als JPEG vom Server – gewandelt wird dort,
/// mit der Bearbeitung (`GET /api/v1/aufnahmen/<id>/jpeg`) – und teilt sie.
/// Videos bleiben aussen vor, wie im Browser.
///
/// **Volle Grösse (#793).** Kann der Server es
/// ([Sitzung.entwicklungVollMoeglich]), rechnet er ein entwickeltes Foto
/// aus dem Original – Sekunden, bei grossen Fotos Minuten. Die App fragt
/// dann erst nach ([warteAufEntwicklung]) und meldet [fortschritt] mit
/// der Nummer des Fotos, ihrer Anzahl und dem Anteil (0..1); geladen wird,
/// wenn es fertig ist.
Future<JpegBilanz> teileAlsJpeg(
  Sitzung sitzung,
  List<({String id, String name, bool video})> aufnahmen,
  int kante, {
  void Function(int nummer, int anzahl, double anteil)? fortschritt,
}) async {
  final verbindung = sitzung.abgleich?.verbindung;
  if (verbindung == null) throw KeineVerbindung('ohne Server');
  final voll = kante == 0 && sitzung.entwicklungVollMoeglich;
  final fotos = [
    for (final a in aufnahmen)
      if (!a.video) a,
  ];
  final ordner = await neuerTeilordner();
  final dateien = <XFile>[];
  final namen = <String>[];
  var gespeichert = 0;
  String? grund;
  for (final (i, a) in fotos.indexed) {
    final ziel = File(p.join(ordner.path, '${a.id}.jpg'));
    final pfad = 'api/v1/aufnahmen/${Uri.encodeComponent(a.id)}/jpeg';
    if (voll) {
      final stand = await warteAufEntwicklung(
        verbindung,
        a.id,
        fortschritt: (anteil) => fortschritt?.call(i + 1, fotos.length, anteil),
      );
      if (stand['entwicklung'] == 'gespeichert') {
        gespeichert++;
        grund = stand['grund'] as String?;
      }
    }
    await verbindung.ladeHerunter(
      voll
          ? '$pfad?entwicklung=voll'
          : '$pfad${kante > 0 ? '?kante=$kante' : ''}',
      ziel,
    );
    dateien.add(XFile(ziel.path, mimeType: 'image/jpeg'));
    namen.add('${p.basenameWithoutExtension(a.name)}.jpg');
  }
  if (dateien.isNotEmpty) await teileDateien(dateien, namen);
  return (gespeichert: gespeichert, grund: gespeichert == 1 ? grund : null);
}

/// Fragt den Server nach der Entwicklung von [id] aus dem Original, bis
/// sie fertig ist (#793): `jpeg?entwicklung=voll&pruefen=1` antwortet mit
/// `bereit: false` und dem Fortschritt, solange er rechnet. Gibt die
/// letzte Antwort zurück – mit `entwicklung` `original`, `gespeichert`
/// (samt `grund`) oder ohne, wenn es nichts zu rechnen gab. Nach
/// [hoechstens] gibt die App auf; der Server bricht nach zehn Minuten
/// selbst ab.
Future<Map<String, Object?>> warteAufEntwicklung(
  Serververbindung verbindung,
  String id, {
  void Function(double anteil)? fortschritt,
  Duration abstand = const Duration(seconds: 1),
  Duration hoechstens = const Duration(minutes: 30),
}) async {
  final uhr = Stopwatch()..start();
  while (true) {
    final d = await verbindung.hole(
      'api/v1/aufnahmen/${Uri.encodeComponent(id)}/jpeg',
      parameter: const {'entwicklung': 'voll', 'pruefen': '1'},
    );
    if (d['bereit'] != false || uhr.elapsed > hoechstens) return d;
    final anteil = d['fortschritt'];
    if (anteil is num) fortschritt?.call(anteil.toDouble().clamp(0, 1));
    await Future<void>.delayed(abstand);
  }
}

/// [teileAlsJpeg] mit Meldungen: erst „wird geholt“, bei der vollen
/// Grösse der Fortschritt der Entwicklung, danach, ob Fotos nur in ihrer
/// gespeicherten Entwicklung kamen – wie der Export am Rechner (#788).
/// Wirft wie [teileAlsJpeg]; die Meldung des Fortschritts ist dann schon
/// zu.
Future<void> teileAlsJpegMitMeldung(
  ScaffoldMessengerState bote,
  AppTexte t,
  Sitzung sitzung,
  List<({String id, String name, bool video})> aufnahmen,
  int kante,
) async {
  final text = ValueNotifier(t.teilenWandelt);
  bote.showSnackBar(
    SnackBar(
      content: ValueListenableBuilder<String>(
        valueListenable: text,
        builder: (_, s, _) => Text(s),
      ),
      // Bis alles geholt ist; danach geht sie von selbst.
      duration: const Duration(hours: 1),
    ),
  );
  final JpegBilanz bilanz;
  try {
    bilanz = await teileAlsJpeg(
      sitzung,
      aufnahmen,
      kante,
      fortschritt: (nummer, anzahl, anteil) {
        final prozent = (anteil * 100).round();
        text.value = anzahl == 1
            ? t.teilenEntwickelt(prozent)
            : t.teilenEntwickeltVon(nummer, anzahl, prozent);
      },
    );
  } finally {
    bote.hideCurrentSnackBar();
  }
  if (bilanz.gespeichert == 0) return;
  bote.showSnackBar(
    SnackBar(
      content: Text(nurGespeichertHinweis(t, bilanz)),
      duration: const Duration(seconds: 8),
    ),
  );
}

/// Was die App sagt, wenn Fotos nur in ihrer gespeicherten Entwicklung
/// kamen (#793): bei einem der Grund des Servers, sonst wie viele.
String nurGespeichertHinweis(AppTexte t, JpegBilanz bilanz) {
  final grund = switch (bilanz.grund) {
    'maske_fehlt' => t.teilenGrundMaske,
    'farbtabelle_fehlt' => t.teilenGrundFarbtabelle,
    'original_fehlt' => t.teilenGrundOriginal,
    'nicht_dekodierbar' => t.teilenGrundNichtLesbar,
    'zu_gross' => t.teilenGrundZuGross,
    'zeit' => t.teilenGrundZeit,
    'fremd' => t.teilenGrundFremd,
    _ => null,
  };
  return grund != null && bilanz.gespeichert == 1
      ? t.teilenNurGespeichertWeil(grund)
      : t.teilenNurGespeichert(bilanz.gespeichert);
}
