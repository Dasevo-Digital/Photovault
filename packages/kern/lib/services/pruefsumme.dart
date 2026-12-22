/// **SHA-256 als Hex – nicht auf dem Faden, der fragt** (#536).
///
/// Die Prüfsumme einer Datei stand an über vierzig Stellen als
/// `(await sha256.bind(datei.openRead()).first).toString()` da. Gerechnet
/// wurde sie damit in dem Isolat, das fragte – am Rechner meist dem der
/// Oberfläche. `sha256` ist reines Dart und schafft kompiliert rund
/// 200 MB/s: Ein Foto mit 30 MB kostet 150 ms, ein Video mit 2 GB zehn
/// Sekunden, die der Oberfläche fehlen – zwischen den Lesehäppchen
/// verteilt, aber nicht weniger.
///
/// Hier steht die Rechnung einmal, in drei Formen: für eine Datei, für
/// Bytes im Speicher und für eine Kopie, die ihre Prüfsumme gleich
/// mitrechnet. Wer schon in einem eigenen Isolat läuft (die
/// Integritätsprüfung über `compute`), nimmt [pruefsummeHier] und spart
/// sich ein zweites.
library;

import 'dart:convert' show ChunkedConversionSink;
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart' show visibleForTesting;

import '../berechne.dart';

/// Nur für Prüfstände: erfährt jedes ganze Lesen einer Datei durch
/// [pruefsummeDerDatei] und [kopiereMitPruefsumme] (#677). Gerufen im
/// Isolat, das fragt – gelesen wird in einem eigenen, das diese Variable
/// nicht sieht.
@visibleForTesting
void Function(String pfad)? beiGanzemLesen;

/// SHA-256 der Datei [pfad] als Hex, gerechnet in einem eigenen Isolat.
Future<String> pruefsummeDerDatei(String pfad) {
  beiGanzemLesen?.call(pfad);
  return berechne(pruefsummeHier, pfad);
}

/// SHA-256 der Datei [pfad] als Hex, gerechnet **in diesem** Isolat – nur
/// für Code, der selbst schon abseits der Oberfläche läuft.
Future<String> pruefsummeHier(String pfad) async =>
    (await sha256.bind(File(pfad).openRead()).first).toString();

/// Ab dieser Grösse rechnet [pruefsummeDerBytes] in einem eigenen Isolat.
///
/// Darunter lohnt der Umweg nicht: 64 KB sind kompiliert eine Viertel
/// Millisekunde Rechnung, und Wörter oder Pfade (die meisten übrigen
/// `sha256.convert`) noch viel weniger.
const pruefsummeImIsolatAb = 64 * 1024;

/// SHA-256 von [bytes] als Hex; ab [pruefsummeImIsolatAb] in einem eigenen
/// Isolat. Die Bytes werden dafür einmal kopiert – ein Bruchteil dessen,
/// was die Rechnung kostet.
Future<String> pruefsummeDerBytes(Uint8List bytes) async =>
    bytes.length < pruefsummeImIsolatAb
    ? sha256.convert(bytes).toString()
    : berechne(_bytesHashen, bytes);

String _bytesHashen(Uint8List bytes) => sha256.convert(bytes).toString();

/// Kopiert [quelle] nach [ziel] und gibt die SHA-256 der **geschriebenen**
/// Bytes zurück – in einem Durchgang und in einem eigenen Isolat.
///
/// So prüft die Sicherung ihre Kopien seit #493, und so kopiert seit #536
/// auch der Import: Er hashte bisher die Quelle, kopierte und las die
/// Kopie zum Hashen ein zweites Mal ganz ein, um sicherzugehen, dass in der
/// Bibliothek liegt, was geprüft wurde. Wer beim Kopieren mitrechnet, hat
/// dieselbe Gewissheit: Gehasht ist genau, was geschrieben wurde. Das
/// kostet kaum mehr als das Hashen allein (200 MB kompiliert 0,92 s
/// gegen 0,95 s), das Kopieren geht darin auf.
///
/// Gelesen und geschrieben wird in Blöcken zu einem MB und blockierend –
/// das Isolat gehört dieser einen Kopie, und jeder Umweg über die
/// asynchrone Ein- und Ausgabe kostete bei Häppchen zu 64 KB ein Achtel
/// mehr. Kein `IOSink`: Der meldet einen Schreibfehler (Platte voll, keine
/// Rechte) nicht dem, der auf ihn wartet (siehe `VaultCrypto.decryptFile`).
/// Ein halb geschriebenes [ziel] bleibt bei einem Fehler liegen; aufräumen
/// muss der Aufrufer, der weiss, was er angelegt hat.
///
/// Mit [festschreiben] kehrt es erst zurück, wenn das Betriebssystem die
/// Bytes an das Laufwerk gegeben hat (`fsync`). Die Sicherung will das;
/// der Import tat es mit `File.copy` nie, und an einer Festplatte kostete
/// es ihn je Foto spürbar Zeit.
Future<String> kopiereMitPruefsumme(
  String quelle,
  String ziel, {
  bool festschreiben = false,
}) {
  beiGanzemLesen?.call(quelle);
  return berechne(_kopierenUndHashen, (quelle, ziel, festschreiben));
}

const _block = 1 << 20;

String _kopierenUndHashen((String, String, bool) auftrag) {
  final (quelle, ziel, festschreiben) = auftrag;
  late final Digest ergebnis;
  final hash = sha256.startChunkedConversion(
    ChunkedConversionSink<Digest>.withCallback((d) => ergebnis = d.single),
  );
  final ein = File(quelle).openSync();
  try {
    final aus = File(ziel).openSync(mode: FileMode.write);
    try {
      final puffer = Uint8List(_block);
      for (
        var n = ein.readIntoSync(puffer);
        n > 0;
        n = ein.readIntoSync(puffer)
      ) {
        // Der Hash kopiert, was er noch nicht verrechnen kann; der Puffer
        // ist danach frei für den nächsten Block.
        hash.add(Uint8List.sublistView(puffer, 0, n));
        aus.writeFromSync(puffer, 0, n);
      }
      if (festschreiben) aus.flushSync();
    } finally {
      aus.closeSync();
    }
  } finally {
    ein.closeSync();
  }
  hash.close();
  return ergebnis.toString();
}
