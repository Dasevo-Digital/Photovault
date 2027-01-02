import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:kern/services/exif_camera.dart';
import 'package:kern/services/lensfun_datenbank.dart';
import 'package:kern/services/raw_formats.dart';
import 'package:kern/services/raw_identify_parser.dart';
import 'package:path/path.dart' as p;

import 'develop_render.dart';
import 'native_image_converter.dart';

/// Die Objektivprofile aus Lensfun (#792) für die App: Datenbank laden,
/// zur Aufnahme das passende Profil suchen und es an die Regler hängen.
///
/// **Eine Stelle für alle Renderwege.** [NativeImageConverter.developImage]
/// ruft [haengeAn] vor jedem Render – das gezeigte Bild, das Speichern, der
/// Export, die Arbeitsvorschauen. Das Profil steht nicht in der Datenbank:
/// Es folgt aus der Datei, und eine neuere Fassung der Datenbank soll ohne
/// Umschreiben jeder Entwicklung wirken.
///
/// **Nur RAW.** Ein JPEG oder HEIC hat die Kamera schon korrigiert; ein
/// zweites Mal entzerrt, würde es verbogen. Für sie bleiben die
/// Handregler.
///
/// **Keine doppelte Korrektur.**
/// - Am Mac kennt Core Image viele Objektive selbst
///   (`isLensCorrectionSupported`). Dann nimmt ImageConverter.swift nur die
///   Handregler und lässt das Lensfun-Profil liegen.
/// - Unter Linux und Windows entzerrt eine Sony-Datei mit eigenen
///   Korrekturdaten schon bei der Umwandlung (objektivkorrektur.dart).
///   Vom Profil bleiben dann Farbquerfehler und Randabdunklung.
class Objektivprofile {
  Objektivprofile._();

  /// Der Ordner der Modelle, in dem die Dateien der Datenbank liegen –
  /// gesetzt von LibraryState. Ohne ihn gibt es keine Profile.
  static String? get modellordner => _modellordner;
  static set modellordner(String? ordner) {
    if (ordner == _modellordner) return;
    _modellordner = ordner;
    vergiss();
  }

  static String? _modellordner;

  static Future<LensfunDatenbank?>? _laden;
  static final _aufnahmen = <String, Aufnahmedaten>{};
  static final _sony = <String, bool>{};

  /// Nach dem Laden oder Entfernen der Datenbank: beim nächsten Render neu
  /// einlesen.
  static void vergiss() {
    _laden = null;
    _aufnahmen.clear();
    _sony.clear();
  }

  /// Die geladene Datenbank, oder `null`, wenn sie fehlt oder unvollständig
  /// ist. Gelesen wird einmal, im Hintergrund: gut 5 MB XML.
  static Future<LensfunDatenbank?> datenbank() {
    final ordner = _modellordner;
    if (ordner == null) return Future.value();
    return _laden ??= Isolate.run(() => LensfunDatenbank.ausOrdner(ordner))
        .catchError((Object e) {
          debugPrint('Objektivprofile nicht lesbar: $e');
          return null;
        });
  }

  /// Das Profil für [datei], mit dem Grund, wenn es keines gibt. Für die
  /// Anzeige im Entwickeln.
  static Future<Objektivsuche> suche(File datei) async {
    final db = await datenbank();
    if (db == null) return Objektivsuche.ohneDatenbank;
    final c = (await _aufnahmedaten(datei)).kamera;
    return db.suche(
      hersteller: c.make,
      modell: c.model,
      objektiv: c.lensModel,
      brennweite: c.focalLengthMm,
      blende: c.fNumber,
    );
  }

  /// Die Angaben der Datei zu Kamera und Objektiv, wie die Suche sie sah.
  static Future<CameraInfo> kamera(File datei) async =>
      (await _aufnahmedaten(datei)).kamera;

  /// [a] mit dem Profil für [datei], wenn eines passt und die Korrektur
  /// eingeschaltet ist; sonst [a] selbst.
  static Future<DevelopAdjustments> haengeAn(
    File datei,
    DevelopAdjustments a,
  ) async {
    if (!a.lensCorrectionEnabled || a.objektivprofil != null) return a;
    if (!istRaw(datei.path) || _modellordner == null) return a;
    try {
      final s = await suche(datei);
      var profil = s.profil;
      if (profil == null || !profil.hatProfil) return a;
      if (await _entzerrtSchonBeimWandeln(datei)) {
        profil = profil.ohneVerzeichnung();
      }
      return a.mitObjektivprofil(profil);
    } catch (e) {
      debugPrint('Objektivprofil für ${p.basename(datei.path)}: $e');
      return a;
    }
  }

  /// Ob Lensfun für diese Datei überhaupt in Frage kommt.
  static bool istRaw(String pfad) =>
      rawImageExtensions.contains(p.extension(pfad).toLowerCase());

  static Future<Aufnahmedaten> _aufnahmedaten(File datei) async {
    final schluessel = await _schluessel(datei);
    final schon = _aufnahmen[schluessel];
    if (schon != null) return schon;
    final daten =
        await (aufnahmedatenFuerTests ??
            NativeImageConverter.readCameraMetadata)(datei);
    _aufnahmen[schluessel] = daten;
    while (_aufnahmen.length > 64) {
      _aufnahmen.remove(_aufnahmen.keys.first);
    }
    return daten;
  }

  /// Sony-Dateien mit eigenen Korrekturdaten entzerrt unter Linux und
  /// Windows schon die Umwandlung (`DesktopImageTools`, siehe
  /// objektivkorrektur.dart) – am Mac nicht, dort gilt Core Image.
  static Future<bool> _entzerrtSchonBeimWandeln(File datei) async {
    if (!DevelopRender.istMassgeblich) return false;
    if (p.extension(datei.path).toLowerCase() != '.arw') return false;
    final schluessel = await _schluessel(datei);
    return _sony[schluessel] ??=
        await NativeImageConverter.lensCorrectionStatus(datei) ==
        Objektivkorrekturstand.ausDerDatei;
  }

  static Future<String> _schluessel(File datei) async {
    final s = await datei.stat();
    return '${datei.path}|${s.size}|${s.modified.microsecondsSinceEpoch}';
  }

  /// Ersetzt im Test das Lesen der Aufnahmedaten.
  @visibleForTesting
  static Future<Aufnahmedaten> Function(File)? aufnahmedatenFuerTests;

  /// Setzt im Test eine Datenbank, ohne Dateien zu lesen.
  @visibleForTesting
  static void setzeFuerTests(LensfunDatenbank? db) {
    vergiss();
    _modellordner = db == null ? null : '';
    _laden = db == null ? null : Future.value(db);
  }
}
