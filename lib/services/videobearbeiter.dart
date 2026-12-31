import 'dart:io';

import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:kern/services/videobearbeitung.dart';

import 'flugvideo.dart' show h264Schalter;

/// Videobearbeitung unter Linux und Windows über ffmpeg (#542) – das
/// Gegenstück zu `Videobearbeiter` in `macos/Runner/ImageConverter.swift`.
///
/// Die Schalter baut [ffmpegBearbeitung] im Kern; hier wird nur gefragt,
/// was das mitgelieferte ffmpeg kann, und es aufgerufen.

final _filterListen = <String, Future<Set<String>>>{};

/// Wie lange ein Neukodieren höchstens dauern darf (#596) – auch ein
/// langes 4K-Video mit Beruhigung auf einem langsamen Rechner bleibt
/// weit darunter.
const kodiergrenze = Duration(hours: 3);

/// Die Namen der Filter, die [ffmpeg] kennt – leer, wenn es sich nicht
/// fragen lässt. Einmal je Programm gefragt.
///
/// **Gefragt statt angenommen:** Das Windows-Paket bringt ein ffmpeg mit,
/// das nur die Filter enthält, die Photo Vault aufruft
/// (tool/windows_ffmpeg.sh), unter Linux kommt es aus dem Flatpak-Rahmen
/// oder dem System. Ein Schalter für etwas, das dieses ffmpeg nicht kann,
/// endete beim Speichern in „Unknown filter“.
Future<Set<String>> ffmpegFilter(String ffmpeg) =>
    _filterListen[ffmpeg] ??= () async {
      try {
        final r = await DesktopImageTools.laufeBegrenzt(ffmpeg, const [
          '-hide_banner',
          '-filters',
        ], grenze: DesktopImageTools.auskunftsgrenze);
        if (r == null || r.exitCode != 0) return <String>{};
        return filterAusListe('${r.stdout}');
      } catch (_) {
        return <String>{};
      }
    }();

/// Die Filternamen aus der Ausgabe von `ffmpeg -filters` – Zeilen wie
/// „ .. atempo   A->A   Adjust audio tempo.“ (ältere Fassungen haben drei
/// Merkzeichen vorn, „TSC“).
Set<String> filterAusListe(String ausgabe) => {
  for (final m in RegExp(
    r'^\s*[A-Z.]{2,3}\s+(\w+)\s+\S*->\S*',
    multiLine: true,
  ).allMatches(ausgabe))
    m.group(1)!,
};

/// Was das ffmpeg hier an Videos bearbeiten kann – [Videomoeglichkeiten.keine]
/// ohne ffmpeg.
Future<Videomoeglichkeiten> ffmpegMoeglichkeiten() async {
  final ffmpeg = await DesktopImageTools.aufruf('ffmpeg');
  if (ffmpeg == null) return Videomoeglichkeiten.keine;
  final filter = await ffmpegFilter(ffmpeg);
  // Ohne Filterliste (ein ffmpeg, das sich nicht fragen lässt) bleibt es
  // beim Schneiden, das kein Filter braucht.
  if (filter.isEmpty) return const Videomoeglichkeiten(schneiden: true);
  return Videomoeglichkeiten.ausFiltern(filter);
}

/// Rechnet [quelle] von [start] bis [ende] mit [b] nach [zielPfad].
/// `true` bei Erfolg.
///
/// Beruhigen mit vidstab braucht zwei Durchgänge: Der erste misst die
/// Bewegung und schreibt sie in eine Datei, der zweite gleicht aus. Beide
/// laufen in einem eigenen Arbeitsordner, damit die Datei im Filter ohne
/// Pfad auskommt.
Future<bool> bearbeiteVideoMitFfmpeg(
  File quelle, {
  required double start,
  required double ende,
  required Videobearbeitung b,
  required String zielPfad,
}) async {
  final ffmpeg = await DesktopImageTools.aufruf('ffmpeg');
  if (ffmpeg == null || ende <= start) return false;
  final filter = await ffmpegFilter(ffmpeg);
  final beruhigung = b.ruhig ? beruhigungAus(filter) : Beruhigung.keine;
  final (breite, hoehe) = await _groesse(quelle);
  final a = b.ausschnitt ?? Videoausschnitt.ganz;
  final kodierer = await h264Schalter(
    ffmpeg,
    breite: (breite * a.breite).round(),
    hoehe: (hoehe * a.hoehe).round(),
    bilderJeSekunde: 30,
  );
  final arbeit = await Directory.systemTemp.createTemp('pv_videobearbeitung_');
  try {
    List<String> schalter({bool erkennen = false}) => ffmpegBearbeitung(
      quelle: quelle.absolute.path,
      ziel: File(zielPfad).absolute.path,
      start: start,
      ende: ende,
      b: b,
      videokodierer: kodierer,
      beruhigung: beruhigung,
      vidstabErkennen: erkennen,
      tonMitTempo: filter.contains('atempo'),
      tonMitZeitlupe: Videomoeglichkeiten.ausFiltern(filter).zeitlupeMitTon,
    );
    // Neu kodieren darf dauern, aber nicht ewig (#596): Ein hängendes
    // ffmpeg hielt die Bearbeitung sonst für immer offen.
    if (beruhigung == Beruhigung.vidstab) {
      final r = await DesktopImageTools.laufeBegrenzt(
        ffmpeg,
        schalter(erkennen: true),
        grenze: kodiergrenze,
        arbeitsordner: arbeit.path,
      );
      if (r == null || r.exitCode != 0) return false;
    }
    final r = await DesktopImageTools.laufeBegrenzt(
      ffmpeg,
      schalter(),
      grenze: kodiergrenze,
      arbeitsordner: arbeit.path,
    );
    return r != null && r.exitCode == 0 && await File(zielPfad).exists();
  } catch (_) {
    return false;
  } finally {
    try {
      await arbeit.delete(recursive: true);
    } catch (_) {}
  }
}

/// Breite und Höhe der Bildspur über ffprobe – nur für die Datenrate der
/// Kodierer ohne Qualitätsstufe; ohne ffprobe gilt 1080p.
Future<(int, int)> _groesse(File datei) async {
  const vorgabe = (1920, 1080);
  final ffprobe = await DesktopImageTools.aufruf('ffprobe');
  if (ffprobe == null) return vorgabe;
  try {
    final r = await DesktopImageTools.laufeBegrenzt(
      ffprobe,
      grenze: DesktopImageTools.auskunftsgrenze,
      [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height',
        '-of',
        'csv=p=0',
        datei.path,
      ],
    );
    if (r == null) return vorgabe;
    final teile = '${r.stdout}'.trim().split(',');
    if (r.exitCode != 0 || teile.length < 2) return vorgabe;
    final b = int.tryParse(teile[0]);
    final h = int.tryParse(teile[1]);
    return b == null || h == null ? vorgabe : (b, h);
  } catch (_) {
    return vorgabe;
  }
}
