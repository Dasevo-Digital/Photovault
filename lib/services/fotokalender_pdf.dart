/// Setzt den Fotokalender (#607) als PDF: je Monat eine Seite, oben das
/// Foto, darunter das Kalendarium mit den Familientagen.
library;

import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'fotobuch.dart' show Fotobuchformat;

/// Eine Monatsseite, fertig zum Setzen – nur Bytes und Text, damit sie in
/// ein eigenes Isolate passt.
@immutable
class Kalenderblatt {
  final Uint8List jpeg;

  /// „Januar 2027“.
  final String ueberschrift;
  final int jahr;
  final int monat;

  /// Was an einem Tag steht, nach Tag des Monats.
  final Map<int, List<String>> eintraege;

  const Kalenderblatt({
    required this.jpeg,
    required this.ueberschrift,
    required this.jahr,
    required this.monat,
    this.eintraege = const {},
  });
}

/// In welcher Spalte [tag] steht, wenn die Woche mit [wochenbeginn]
/// anfängt ([DateTime.monday] … [DateTime.sunday]).
int kalenderSpalte(DateTime tag, int wochenbeginn) =>
    (tag.weekday - wochenbeginn) % 7;

/// Die Zeilen, die ein Monat braucht: vier bis sechs Wochen.
int kalenderZeilen(int jahr, int monat, int wochenbeginn) {
  final tage = DateTime(jahr, monat + 1, 0).day;
  final versatz = kalenderSpalte(DateTime(jahr, monat), wochenbeginn);
  return ((versatz + tage) / 7).ceil();
}

const _rand = 12 * PdfPageFormat.mm;

/// Baut das PDF in einem eigenen Isolate. [wochentage] sind die sieben
/// Kürzel ab [wochenbeginn]; [schrift] die TrueType-Datei wie beim
/// Fotobuch.
Future<Uint8List> baueFotokalender({
  required List<Kalenderblatt> blaetter,
  required List<String> wochentage,
  required int wochenbeginn,
  required Fotobuchformat format,
  required ByteData schrift,
  String? titel,
}) => Isolate.run(
  () => _baue(
    blaetter: blaetter,
    wochentage: wochentage,
    wochenbeginn: wochenbeginn,
    format: format,
    schrift: schrift,
    titel: titel,
  ),
);

Future<Uint8List> _baue({
  required List<Kalenderblatt> blaetter,
  required List<String> wochentage,
  required int wochenbeginn,
  required Fotobuchformat format,
  required ByteData schrift,
  String? titel,
}) async {
  final font = pw.Font.ttf(schrift);
  final dokument = pw.Document(title: titel);
  final seite = format.seite.copyWith(
    marginLeft: _rand,
    marginRight: _rand,
    marginTop: _rand,
    marginBottom: _rand,
  );
  final grau = PdfColors.grey600;
  final linie = PdfColors.grey400;

  if (titel != null && titel.trim().isNotEmpty) {
    dokument.addPage(
      pw.Page(
        pageFormat: seite,
        build: (_) => pw.Center(
          child: pw.Text(
            titel.trim(),
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: font, fontSize: 34),
          ),
        ),
      ),
    );
  }

  for (final b in blaetter) {
    final zeilen = kalenderZeilen(b.jahr, b.monat, wochenbeginn);
    final versatz = kalenderSpalte(DateTime(b.jahr, b.monat), wochenbeginn);
    final tage = DateTime(b.jahr, b.monat + 1, 0).day;
    final hoehe = seite.availableHeight;
    final bildHoehe = hoehe * (format == Fotobuchformat.a4Quer ? 0.5 : 0.56);
    final kopf = 30.0;
    final wochenkopf = 14.0;
    final zeilenHoehe = (hoehe - bildHoehe - kopf - wochenkopf - 8) / zeilen;
    final spaltenBreite = seite.availableWidth / 7;

    pw.Widget zelle(int zeile, int spalte) {
      final tag = zeile * 7 + spalte - versatz + 1;
      final wochenende =
          DateTime(b.jahr, b.monat, 1 + spalte - versatz).weekday >=
          DateTime.saturday;
      final gilt = tag >= 1 && tag <= tage;
      return pw.Container(
        width: spaltenBreite,
        height: zeilenHoehe,
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(
          color: gilt && wochenende ? PdfColors.grey100 : null,
          border: pw.Border(
            top: pw.BorderSide(color: linie, width: 0.5),
            left: spalte == 0
                ? pw.BorderSide.none
                : pw.BorderSide(color: linie, width: 0.5),
          ),
        ),
        child: !gilt
            ? pw.SizedBox()
            : pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '$tag',
                    style: pw.TextStyle(
                      font: font,
                      fontSize: 11,
                      color: wochenende ? grau : PdfColors.black,
                    ),
                  ),
                  for (final e in b.eintraege[tag] ?? const <String>[])
                    pw.Text(
                      e,
                      maxLines: 2,
                      style: pw.TextStyle(
                        font: font,
                        fontSize: 6.5,
                        color: PdfColors.grey800,
                      ),
                    ),
                ],
              ),
      );
    }

    dokument.addPage(
      pw.Page(
        pageFormat: seite,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.SizedBox(
              height: bildHoehe,
              width: seite.availableWidth,
              child: pw.Image(pw.MemoryImage(b.jpeg), fit: pw.BoxFit.cover),
            ),
            pw.SizedBox(
              height: kopf,
              child: pw.Align(
                alignment: pw.Alignment.bottomLeft,
                child: pw.Text(
                  b.ueberschrift,
                  style: pw.TextStyle(font: font, fontSize: 20),
                ),
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Row(
              children: [
                for (final w in wochentage)
                  pw.SizedBox(
                    width: spaltenBreite,
                    height: wochenkopf,
                    child: pw.Text(
                      w,
                      style: pw.TextStyle(font: font, fontSize: 8, color: grau),
                    ),
                  ),
              ],
            ),
            for (var z = 0; z < zeilen; z++)
              pw.Row(children: [for (var s = 0; s < 7; s++) zelle(z, s)]),
          ],
        ),
      ),
    );
  }
  return dokument.save();
}
