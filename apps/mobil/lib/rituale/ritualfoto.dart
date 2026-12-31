import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:photo_manager/photo_manager.dart';

import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'ritualkanal.dart';
import 'ritualplan.dart';

/// Ein Foto für das Ritual-Album [albumId] aufnehmen (#725).
///
/// Die Kamera legt das Foto in die Mediathek des Telefons; von dort nimmt
/// es die gewöhnliche Sicherung mit, und danach kommt es ins Album
/// (`Uebernahme.ritualfotos`). Bis dahin merkt sich der Sicherungsstand
/// das Foto: Die Erinnerung von heute entfällt gleich, auch ohne Netz.
///
/// **Nie über der App-Sperre oder in der Gastansicht.** Unter iOS liegt
/// das letzte Foto des Rituals über dem Sucher – das wäre ein Foto aus der
/// Bibliothek ohne Freigabe. Wer hierher kommt, hat das schon geprüft
/// (siehe `Start`); hier wird es noch einmal gefragt.
Future<void> nimmRitualfotoAuf(
  BuildContext context,
  Sitzung sitzung,
  String albumId,
) async {
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
  if (sitzung.inGastansicht || (sitzung.appSperre?.gesperrt ?? false)) return;
  final album = await sitzung.db.albumMitKennung(albumId);
  if (album == null) return;
  final vorlage = Platform.isIOS ? await _vorlage(sitzung, albumId) : null;
  if (sitzung.inGastansicht || (sitzung.appSperre?.gesperrt ?? false)) return;
  final String? pfad;
  final sperre = sitzung.appSperre;
  Future<String?> aufnahme() => Ritualkanal.nimmAuf(
    vorlage: vorlage,
    texte: {
      'ausloesen': t.ritualKameraAusloesen,
      'abbrechen': t.abbrechen,
      'wechseln': t.ritualKameraWechseln,
      'vorlage': t.ritualKameraVorlage,
    },
    bildschirmAus: sperre?.kameraBildschirmAus,
  );
  try {
    // Das Foto zählt für die App-Sperre nicht als Abwesenheit (#746).
    pfad = await (sperre == null ? aufnahme() : sperre.mitKamera(aufnahme));
  } on Kamerafehler catch (f) {
    bote.showSnackBar(
      SnackBar(
        content: Text(switch (f) {
          Kamerafehler.keineKamera => t.ritualKeineKamera,
          Kamerafehler.keinZugriff => t.ritualKeinKamerazugriff,
          Kamerafehler.anderer => t.ritualFotoNichtGespeichert,
        }),
      ),
    );
    return;
  }
  if (pfad == null) return;
  final datei = File(pfad);
  final jetzt = DateTime.now();
  try {
    final AssetEntity abgelegt;
    try {
      if (!(await PhotoManager.requestPermissionExtend()).hasAccess) {
        bote.showSnackBar(
          SnackBar(content: Text(t.ritualFotoNichtGespeichert)),
        );
        return;
      }
      abgelegt = await PhotoManager.editor.saveImageWithPath(
        pfad,
        title: 'Ritual_${_stempel(jetzt)}.jpg',
        creationDate: jetzt,
        // In den Ordner der Kamera: Wer die Sicherung auf „Kamera“
        // beschränkt hat, sichert so auch das Ritualfoto.
        relativePath: Platform.isAndroid ? 'DCIM/Camera' : null,
      );
    } on Object catch (f) {
      debugPrint('Ritualfoto ablegen: $f');
      bote.showSnackBar(SnackBar(content: Text(t.ritualFotoNichtGespeichert)));
      return;
    }
    sitzung.sicherung?.merkeRitualfoto(abgelegt.id, albumId, jetzt);
    unawaited(Ritualplaner.aktiv?.jetzt());
    final e = sitzung.sicherung?.einstellungen;
    bote.showSnackBar(
      SnackBar(
        content: Text(
          e == null || !e.an
              ? t.ritualFotoOhneSicherung
              : t.ritualFotoGespeichert(album.name),
        ),
      ),
    );
  } finally {
    try {
      if (datei.existsSync()) datei.deleteSync();
    } on FileSystemException {
      // Der Zwischenspeicher räumt das System selbst auf.
    }
  }
}

/// Das letzte Foto des Rituals als Datei auf dem Telefon – oder `null`,
/// wenn es keines gibt oder es gerade nicht zu holen ist (ohne Netz). Die
/// Kamera wartet höchstens ein paar Sekunden darauf.
Future<String?> _vorlage(Sitzung sitzung, String albumId) async {
  try {
    final fotos = [
      for (final a in await sitzung.db.assetsInAlbumOnce(albumId))
        if (a.type == 'IMAGE') a,
    ];
    if (fotos.isEmpty) return null;
    final letztes = fotos.reduce(
      (a, b) => b.fileCreatedAt.isAfter(a.fileCreatedAt) ? b : a,
    );
    final ansicht = displayRelativePath(letztes);
    final relativ = istDirektAnzeigbar(ansicht)
        ? ansicht
        : letztes.thumbnailRelativePath;
    if (relativ == null) return null;
    final f = await sitzung.paths
        .bereit(relativ)
        .timeout(const Duration(seconds: 4));
    return f.existsSync() ? f.path : null;
  } on Object catch (f) {
    debugPrint('Vorlage des Rituals: $f');
    return null;
  }
}

String _stempel(DateTime t) {
  String z(int n) => n.toString().padLeft(2, '0');
  return '${t.year}${z(t.month)}${z(t.day)}_${z(t.hour)}${z(t.minute)}${z(t.second)}';
}
