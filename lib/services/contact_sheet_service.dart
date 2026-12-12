import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:kern/db/database.dart';
import 'export_service.dart';
import 'package:kern/services/storage_paths.dart';

/// Das Dateiformat eines Kontaktblatts – als Kürzel und als Endung.
///
/// Hier und nicht im Bedienbaustein: Dort zählt jede Zeichenkette mit
/// lesbaren Buchstaben als Oberflächentext, der übersetzt gehört
/// (`keine_festen_texte_test`). Eine Dateiendung ist keiner.
const kontaktblattFormat = 'pdf';
const kontaktblattEndung = '.$kontaktblattFormat';

/// Baut ein schlichtes, druckbares Kontaktblatt aus einer Auswahl.
///
/// Es nutzt vorhandene JPEG-Vorschaubilder; bei fehlender Vorschau wird die
/// Originaldatei nur dann verwendet, wenn sie sich lokal als Bild dekodieren
/// lässt. Videos und nicht dekodierbare Formate erscheinen damit nicht als
/// irreführende leere Kachel und werden in [ContactSheetResult.skipped]
/// ausgewiesen.
class ContactSheetService {
  const ContactSheetService(this._paths, this._exporter);

  final StoragePaths _paths;
  final ExportService _exporter;

  /// Die lange Kante eines Bildes im Blatt. Eine Kachel ist 170 pt breit,
  /// gut 6 cm; 800 Punkte reichen auch gedruckt.
  static const bildKante = 800;

  /// **Dekodieren und Setzen laufen in einem eigenen Isolat (#596)**, wie
  /// beim Fotobuch: Bis 3.84 stand die Oberfläche dabei still, bei hundert
  /// Fotos sekundenlang. Und ohne Miniatur ging das Original unverkleinert
  /// ins PDF – ein Blatt mit zwanzig Kamerafotos wog so Hunderte MB.
  Future<ContactSheetResult> create(List<AssetData> assets) async {
    // Videos gelten als ausgelassen (BEA-118, BEA-120): Sie haben zwar ein
    // Vorschaubild, sind auf einem Kontaktblatt aber nicht darstellbar.
    final kandidaten = [
      for (var i = 0; i < assets.length; i++)
        if (assets[i].type != 'VIDEO') i,
    ];
    final miniaturen = <String?>[];
    for (final i in kandidaten) {
      // Der Name aus der Zeile, nicht aus der Kennung: Neu erzeugte
      // Miniaturen tragen einen Zusatz (siehe bildnachlauf.dart).
      final rel = assets[i].thumbnailRelativePath;
      final f = rel == null ? null : _paths.absolute(rel);
      miniaturen.add(f != null && await f.exists() ? f.path : null);
    }
    final bilder = await Isolate.run(() => _bereite(miniaturen, bildKante));
    // Nur wo die Miniatur fehlt oder sich nicht lesen lässt: das Original,
    // sofern es sich als Bild dekodieren lässt.
    final ohne = [
      for (var k = 0; k < kandidaten.length; k++)
        if (bilder[k] == null) k,
    ];
    if (ohne.isNotEmpty) {
      final quellen = <String?>[];
      for (final k in ohne) {
        try {
          quellen.add(
            (await _exporter.resolveSourceFile(assets[kandidaten[k]])).path,
          );
        } catch (_) {
          quellen.add(null);
        }
      }
      final aus = await Isolate.run(() => _bereite(quellen, bildKante));
      for (var j = 0; j < ohne.length; j++) {
        bilder[ohne[j]] = aus[j];
      }
    }
    final kacheln = [
      for (var k = 0; k < kandidaten.length; k++)
        if (bilder[k] case final bild?)
          (
            bild,
            '${kandidaten[k] + 1}  ${_date(assets[kandidaten[k]].fileCreatedAt)}',
          ),
    ];
    final bytes = await Isolate.run(() => _setze(kacheln));
    return ContactSheetResult(
      bytes: bytes,
      included: kacheln.length,
      skipped: assets.length - kacheln.length,
    );
  }

  /// Liest die Bilder unter [pfade] und gibt sie als JPEG ohne
  /// Beipackzettel zurück, höchstens [kante] Punkte lang; `null`, was sich
  /// nicht lesen lässt.
  static Future<List<Uint8List?>> _bereite(
    List<String?> pfade,
    int kante,
  ) async {
    final aus = <Uint8List?>[];
    for (final pfad in pfade) {
      aus.add(pfad == null ? null : _bereiteEines(File(pfad), kante));
    }
    return aus;
  }

  static Uint8List? _bereiteEines(File datei, int kante) {
    try {
      var decoded = img.decodeImage(datei.readAsBytesSync());
      if (decoded == null) return null;
      if (decoded.width > kante || decoded.height > kante) {
        decoded = decoded.width >= decoded.height
            ? img.copyResize(decoded, width: kante)
            : img.copyResize(decoded, height: kante);
      }
      // **Die Beipackzettel müssen weg, bevor das Bild ins PDF geht.**
      //
      // `decodeImage` liest die EXIF-Blöcke mit, `encodeJpg` schreibt
      // sie wieder hinaus – das eingebettete JPEG trug sonst alles mit,
      // was darin stand. Aus einem erzeugten Kontaktblatt liess sich das
      // Bild herausschneiden und darin standen Kamera, Modell und die
      // **GPS-Koordinaten der Aufnahme**.
      //
      // Das ist kein Randfall des Rückfalls auf die Originaldatei: In
      // einer gewachsenen Bibliothek trägt ein guter Teil der
      // Vorschaubilder GPS und die Mehrheit eine Kameraangabe. Und ein
      // Kontaktblatt ist genau das Blatt, das man ausdruckt und
      // weitergibt – sichtbar stehen darauf nur Nummer und Datum.
      //
      // Eine frische [img.ExifData] statt `clear()`: Der Anhang kann
      // ein eigenes Vorschaubild enthalten (`thumbnailData`), und das
      // hinge sonst weiter daran.
      decoded.exif = img.ExifData();
      return Uint8List.fromList(img.encodeJpg(decoded));
    } catch (_) {
      // Ein nicht lesbares Bild wird durch den nächsten Kandidaten ersetzt.
      return null;
    }
  }

  static Future<Uint8List> _setze(List<(Uint8List, String)> kacheln) {
    final document = pw.Document();
    final tiles = [
      for (final (bild, text) in kacheln)
        pw.Container(
          width: 170,
          padding: const pw.EdgeInsets.all(4),
          child: pw.Column(
            children: [
              pw.SizedBox(
                height: 112,
                child: pw.Center(
                  child: pw.Image(pw.MemoryImage(bild), fit: pw.BoxFit.contain),
                ),
              ),
              pw.SizedBox(height: 3),
              // Nur Nummer und Datum: Die PDF-Standardschrift kann keine Namen
              // mit jedem Unicode-Zeichen setzen, und ein Kontaktblatt braucht
              // keine privaten Dateinamen preiszugeben.
              pw.Text(text, style: const pw.TextStyle(fontSize: 8)),
            ],
          ),
        ),
    ];
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => tiles,
      ),
    );
    return document.save();
  }

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}

class ContactSheetResult {
  const ContactSheetResult({
    required this.bytes,
    required this.included,
    required this.skipped,
  });

  final Uint8List bytes;
  final int included;
  final int skipped;
}
