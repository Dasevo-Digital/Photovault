import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/asset_format.dart' show bildendung;
import 'package:kern/services/lensfun_datenbank.dart';
import 'package:kern/services/objektivkorrektur.dart';
import 'package:kern/services/objektivprofil.dart';
import 'package:kern/services/raw_formats.dart';

/// Die Objektivprofile aus Lensfun (#792) für die Entwicklung aus dem
/// Original (#793): dieselben Dateien wie in der App, im Ordner der
/// Modelle (`PV_MODELLE`), und dieselben Regeln wie `Objektivprofile` der
/// App.
///
/// - **Nur RAW.** Ein JPEG oder HEIC hat die Kamera schon korrigiert.
/// - **Keine doppelte Korrektur.** Eine Sony-Datei mit eigenen
///   Korrekturdaten entzerrt schon der Wandler (objektivkorrektur.dart);
///   vom Profil bleiben dann Farbquerfehler und Randabdunklung.
/// - **Die Angaben aus der Bibliothek.** Kamera, Objektiv, Brennweite und
///   Blende stehen in der Aufnahme; die Datei muss dafür nicht gelesen
///   werden.
///
/// Am Mac nimmt Core Image für die Objektive, die es selbst kennt, seine
/// eigene Korrektur statt des Profils. Das kann der Server nicht
/// nachbilden; ein RAW aus der Mac-Entwicklung weicht ohnehin in Farbe und
/// Tonwerten ab (siehe [Vollentwicklungen]).
///
/// Gelesen wird die Datenbank einmal, beim ersten Gebrauch – wie die
/// Modelle: Wer die Dateien später in den Ordner legt, startet den Server
/// neu.
class Serverobjektivprofile {
  Serverobjektivprofile(Directory modelle)
    : _laden = _ladeAus(modelle.path),
      _sofort = false;

  /// Mit einer fertigen Datenbank, ohne Dateien – für Tests.
  Serverobjektivprofile.mit(LensfunDatenbank? db)
    : _laden = null,
      _sofort = true,
      _db = db;

  final Future<LensfunDatenbank?> Function()? _laden;
  final bool _sofort;
  Future<LensfunDatenbank?>? _geladen;
  LensfunDatenbank? _db;

  /// Sony-Datei (Pfad, Grösse, Zeit) → trägt eigene Korrekturdaten.
  final _sony = <String, bool>{};

  static Future<LensfunDatenbank?> Function() _ladeAus(String ordner) =>
      () => Isolate.run(() => LensfunDatenbank.ausOrdner(ordner));

  /// Die Datenbank, oder `null`, wenn sie fehlt oder unvollständig ist.
  Future<LensfunDatenbank?> datenbank() async {
    if (_sofort) return _db;
    return _geladen ??= _laden!().then(
      (db) {
        protokoll(
          db == null
              ? 'Objektivprofile: keine im Ordner der Modelle'
              : 'Objektivprofile: aus Lensfun geladen',
        );
        return db;
      },
      onError: (Object e) {
        protokoll('Objektivprofile nicht lesbar: $e');
        return null;
      },
    );
  }

  /// Das Profil für [aufnahme], deren Original [original] ist – oder
  /// `null`, wenn es keins gibt. Zu fragen nur mit eingeschalteter
  /// Objektivkorrektur.
  Future<Objektivprofil?> suche(AssetData aufnahme, File original) async {
    final endung = bildendung(aufnahme.relativePath, aufnahme.dateiformat);
    if (!rawImageExtensions.contains(endung)) return null;
    final db = await datenbank();
    if (db == null) return null;
    final gefunden = db.suche(
      hersteller: aufnahme.cameraMake,
      modell: aufnahme.cameraModel,
      objektiv: aufnahme.lensModel,
      brennweite: aufnahme.focalLengthMm,
      blende: aufnahme.fNumber,
    );
    final profil = gefunden.profil;
    if (profil == null || !profil.hatProfil) return null;
    if (endung == '.arw' && await _traegtSonyKorrektur(original)) {
      return profil.ohneVerzeichnung();
    }
    return profil;
  }

  Future<bool> _traegtSonyKorrektur(File datei) async {
    try {
      final s = await datei.stat();
      final schluessel =
          '${datei.path}|${s.size}|${s.modified.microsecondsSinceEpoch}';
      if (_sony[schluessel] case final schon?) return schon;
      final pfad = datei.path;
      final ja = await Isolate.run(
        () => leseSonyVerzeichnung(File(pfad).readAsBytesSync()) != null,
      );
      _sony[schluessel] = ja;
      while (_sony.length > 256) {
        _sony.remove(_sony.keys.first);
      }
      return ja;
    } catch (_) {
      return false;
    }
  }
}
