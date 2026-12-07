/// Urheber und Rechte einer Aufnahme (#542): was `dc:creator` und
/// `dc:rights` im XMP bzw. `Artist` und `Copyright` im EXIF sagen.
///
/// **Woher sie kommen, in dieser Reihenfolge.** Die Beilage neben der Datei
/// (darktable, Lightroom), dann die Datei selbst (EXIF, sonst ihr
/// eingebettetes XMP), zuletzt die Vorlage der Bibliothek – die einer
/// passenden Kameravorgabe vor der allgemeinen.
///
/// **Jede Quelle gilt als Ganzes.** Nennt die Datei nur einen Urheber, kommt
/// das Copyright nicht aus der Vorlage dazu: Die Vorlage spricht für den
/// Besitzer der Bibliothek, die Datei womöglich für jemand anderen. „Anna“
/// als Urheber neben „© Max“ als Rechten wäre eine Angabe, die niemand
/// gemacht hat.
///
/// **Die Vorlage überschreibt nichts.** Sie füllt nur Aufnahmen, die weder
/// das eine noch das andere tragen – beim Import wie nachträglich
/// ([UrhebervorlageAnwenden]). Was die Dateien schon vor Schema 105 trugen,
/// liest [leseUrheberangabenNach] einmal ein, damit die Vorlage dort nicht
/// fälschlich etwas einträgt.
library;

import 'dart:convert';
import 'dart:io';

import 'package:exif/exif.dart';

import '../berechne.dart';
import '../db/database.dart';
import 'storage_paths.dart';
import 'xmp_lesen.dart';

/// Urheber und Rechte – jedes für sich `null`, wenn nichts dasteht.
class Urheberangaben {
  const Urheberangaben({this.urheber, this.rechte});

  /// Wie [Urheberangaben.new]; leerer Text heisst „keine Angabe“, und
  /// überlange Texte werden gekürzt (siehe [hoechstensZeichen]).
  factory Urheberangaben.bereinigt(String? urheber, String? rechte) =>
      Urheberangaben(urheber: _text(urheber), rechte: _text(rechte));

  static const keine = Urheberangaben();

  /// So lang darf jede der beiden Angaben werden. Eine Datei kann im EXIF
  /// ein Megabyte Text tragen; in der Datenbank, im Abgleich und in den
  /// Metadaten eines Uploads (`Beilagenangaben.hoechstensBytes`) hätte das
  /// nichts zu suchen. Ein ausführlicher Rechtehinweis braucht kaum 300.
  static const hoechstensZeichen = 500;

  /// Der Platzhalter für das Aufnahmejahr; [jahrPlatzhalterEnglisch] gilt
  /// ebenso, damit eine englische Vorlage nicht am deutschen Wort scheitert.
  static const jahrPlatzhalter = '{jahr}';
  static const jahrPlatzhalterEnglisch = '{year}';

  final String? urheber;
  final String? rechte;

  bool get leer => urheber == null && rechte == null;

  /// Die Vorlage für eine Aufnahme aus [jahr].
  Urheberangaben fuerJahr(int jahr) =>
      Urheberangaben.bereinigt(_mitJahr(urheber, jahr), _mitJahr(rechte, jahr));

  @override
  bool operator ==(Object other) =>
      other is Urheberangaben &&
      other.urheber == urheber &&
      other.rechte == rechte;

  @override
  int get hashCode => Object.hash(urheber, rechte);

  @override
  String toString() => 'Urheberangaben($urheber, $rechte)';
}

/// Die Vorlagen einer Bibliothek, noch mit Platzhalter: die allgemeine
/// ([AppSettings.urheberVorlage]) und die der Kameravorgaben, die Urheber
/// oder Rechte nennen, je (Hersteller, Modell).
class Urhebervorlagen {
  const Urhebervorlagen(this.allgemein, this.jeKamera);

  final Urheberangaben allgemein;
  final Map<(String, String), Urheberangaben> jeKamera;

  bool get leer => allgemein.leer && jeKamera.isEmpty;

  /// Was eine Aufnahme dieser Kamera aus [jahr] bekommt. Eine Kameravorgabe
  /// ersetzt die allgemeine Vorlage ganz – nennt sie nur einen Urheber,
  /// kommen die Rechte nicht von dort dazu.
  Urheberangaben fuer(String? kamera, String? modell, int jahr) =>
      ((kamera == null || modell == null ? null : jeKamera[(kamera, modell)]) ??
              allgemein)
          .fuerJahr(jahr);
}

String? _text(String? wert) {
  final t = wert?.trim();
  if (t == null || t.isEmpty) return null;
  return t.length <= Urheberangaben.hoechstensZeichen
      ? t
      : t.substring(0, Urheberangaben.hoechstensZeichen).trim();
}

String? _mitJahr(String? vorlage, int jahr) => vorlage
    ?.replaceAll(Urheberangaben.jahrPlatzhalter, '$jahr')
    .replaceAll(Urheberangaben.jahrPlatzhalterEnglisch, '$jahr');

/// `Artist` (0x013B) und `Copyright` (0x8298) aus bereits gelesenen
/// EXIF-Tags (`package:exif`).
///
/// Der Text kommt aus den Bytes und nicht aus `printable`: Viele Kameras
/// schreiben Umlaute in Latin-1, und `printable` macht daraus eine
/// Byte-Darstellung. Ein Copyright „Fotograf\0Bearbeiter“ (so trennt EXIF
/// die beiden) liest `package:exif` nur bis zur Null – der Fotograf ist
/// gemeint. Canon füllt ungesetzte Felder mit Leerzeichen; das zählt als
/// nichts.
Urheberangaben urheberAusExif(Map<String, IfdTag> tags) =>
    Urheberangaben.bereinigt(
      _exifText(tags['Image Artist']),
      _exifText(tags['Image Copyright']),
    );

String? _exifText(IfdTag? tag) {
  final werte = tag?.values;
  if (werte is! IfdBytes) return null;
  final bytes = werte.bytes;
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// Wie weit vom Dateianfang nach einem eingebetteten XMP-Paket gesucht wird
/// – dieselbe Tiefe und aus demselben Grund wie `xmpSuchtiefe` der App
/// (`lib/services/xmp_reader.dart`): Bei JPEG, HEIC und den TIFF-Ablegern
/// steht es vorn, und eine Rohdatei ganz zu lesen kostete mehr als der
/// Rest des Imports.
const urheberXmpSuchtiefe = 1024 * 1024;

/// `dc:creator` und `dc:rights` aus dem XMP, das in [datei] eingebettet
/// ist – etwa bei einem JPEG aus Lightroom, das sie nur dort trägt.
Future<Urheberangaben> urheberAusEingebettetemXmp(File datei) async {
  RandomAccessFile? griff;
  try {
    griff = await datei.open();
    final xmp = xmpAusBytes(await griff.read(urheberXmpSuchtiefe));
    final felder = xmp == null ? null : parseXmpContent(xmp);
    return Urheberangaben.bereinigt(felder?.urheber, felder?.rechte);
  } on FileSystemException {
    return Urheberangaben.keine;
  } finally {
    await griff?.close();
  }
}

/// Was [datei] selbst nennt: die EXIF-Angaben, sonst das eingebettete XMP.
Future<Urheberangaben> urheberangabenDerDatei(File datei) async {
  Map<String, IfdTag> tags = const {};
  try {
    tags = await readExifFromFile(datei);
  } catch (_) {
    // Kein EXIF, das `package:exif` lesen kann – bleibt das XMP.
  }
  final exif = urheberAusExif(tags);
  return exif.leer ? urheberAusEingebettetemXmp(datei) : exif;
}

/// [urheberangabenDerDatei] für viele Dateien, als Paare (Urheber, Rechte)
/// – zum Rechnen in einem eigenen Isolat.
Future<List<(String?, String?)>> _leseAusDateien(List<String> pfade) async => [
  for (final pfad in pfade)
    switch (await urheberangabenDerDatei(File(pfad))) {
      final a => (a.urheber, a.rechte),
    },
];

/// Der einmalige Nachlauf, der Urheber und Rechte aus den Dateien liest,
/// die vor Schema 105 ohne sie in die Bibliothek kamen.
const nachlaufUrheberangaben = 'nachlauf-urheberangaben-1';

/// Liest Urheber und Rechte aus den Originalen aller Fotos, die noch keine
/// tragen ([NachtragsAbfragen.fotosOhneUrheberangaben]), und trägt
/// ein, was die Dateien nennen. Gibt zurück, wie viele etwas bekamen.
///
/// **Warum vor der Vorlage.** Bis Schema 104 las der Import diese Angaben
/// nicht. Ein Foto aus Annas Kamera mit „Anna“ im EXIF stand deshalb ohne
/// Urheber in der Bibliothek, und „Vorlage auf vorhandene Fotos anwenden“
/// hätte ihm den Namen des Besitzers gegeben.
///
/// Nur dort aufzurufen, wo die Originale liegen: am Server und an einem
/// Rechner ohne Server. Gelesen wird in einem eigenen Isolat, in Stücken:
/// Je Datei sind es ein paar Kilobyte EXIF, ohne eins bis zu
/// [urheberXmpSuchtiefe].
Future<int> leseUrheberangabenNach(
  AppDatabase db,
  StoragePaths paths, {
  bool Function()? abbrechen,
}) async {
  const stueck = 200;
  final kandidaten = await db.fotosOhneUrheberangaben();
  var gefunden = 0;
  for (var i = 0; i < kandidaten.length; i += stueck) {
    if (abbrechen?.call() ?? false) break;
    final teil = kandidaten.skip(i).take(stueck);
    final ids = <String>[];
    final pfade = <String>[];
    for (final (id, relativ) in teil) {
      try {
        final datei = await paths.bereit(relativ);
        if (!await datei.exists()) continue;
        ids.add(id);
        pfade.add(datei.path);
      } on Object {
        // Eine Referenz, deren Ziel fehlt: Dann eben ohne.
      }
    }
    if (pfade.isEmpty) continue;
    final gelesen = await berechne(_leseAusDateien, pfade);
    for (var j = 0; j < ids.length; j++) {
      final a = Urheberangaben.bereinigt(gelesen[j].$1, gelesen[j].$2);
      if (a.leer) continue;
      await db.uebernimmUrheberangabenAusDatei(ids[j], a);
      gefunden++;
    }
  }
  return gefunden;
}
