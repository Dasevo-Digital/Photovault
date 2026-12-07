#!/bin/bash
# **Die Videobearbeitung unter macOS, an echtem AVFoundation gemessen (#542).**
#
# Wie tool/flugvideo_nativ_probe.sh: Das Skript schneidet den Block
# zwischen FLUGVIDEO-ANFANG und FLUGVIDEO-ENDE woertlich aus
# `macos/Runner/ImageConverter.swift`, uebersetzt ihn einzeln und laesst
# `Videobearbeiter` ein Probevideo bearbeiten - einmal hochkant
# aufgenommen (mit Drehung in den Metadaten, wie vom Telefon), einmal
# quer. ffprobe prueft danach Groesse, Laenge und Tonspur.
#
# Braucht ffmpeg nur fuer das Probevideo und die Pruefung, nicht fuer die
# Bearbeitung selbst.
#
#   tool/videobearbeitung_nativ_probe.sh
set -euo pipefail
cd "$(dirname "$0")/.."
QUELLE=macos/Runner/ImageConverter.swift
ORDNER=$(mktemp -d)
trap 'rm -rf "$ORDNER"' EXIT

{
  echo 'import AVFoundation'
  echo 'import Accelerate'
  echo 'import Foundation'
  sed -n '/===== FLUGVIDEO-ANFANG =====/,/===== FLUGVIDEO-ENDE =====/p' "$QUELLE"
  cat <<'MAIN'

// --- Der Pruefstand ---
// Aufruf: probe <quelle> <ziel> <start> <ende> <drehung> <stumm> <tempo> [l o b h]
let a = CommandLine.arguments
var ausschnitt: CGRect?
if a.count >= 12 {
  ausschnitt = CGRect(x: Double(a[8])!, y: Double(a[9])!,
                      width: Double(a[10])!, height: Double(a[11])!)
}
let warte = DispatchSemaphore(value: 0)
var grund: String?
Videobearbeiter.bearbeite(
  quelle: URL(fileURLWithPath: a[1]), ziel: URL(fileURLWithPath: a[2]),
  start: Double(a[3])!, ende: Double(a[4])!, drehung: Int(a[5])!,
  stumm: a[6] == "1", ausschnitt: ausschnitt, tempo: Double(a[7])!
) { g in grund = g; warte.signal() }
warte.wait()
if let grund = grund {
  FileHandle.standardError.write("FEHLER: \(grund)\n".data(using: .utf8)!)
  exit(1)
}
MAIN
} > "$ORDNER/probe.swift"

echo "== uebersetzen =="
swiftc -O -o "$ORDNER/probe" "$ORDNER/probe.swift"

echo "== Probevideos =="
# 640 x 360, sechs Sekunden, mit Ton.
ffmpeg -v error -f lavfi -i testsrc=size=640x360:rate=30:duration=6 \
  -f lavfi -i sine=frequency=440:duration=6 -c:v libx264 -pix_fmt yuv420p \
  -c:a aac -shortest "$ORDNER/quer.mp4"
# Dasselbe, als haette ein Telefon es hochkant aufgenommen: gespeichert
# quer, abgespielt um 90 Grad gedreht (360 x 640).
ffmpeg -v error -display_rotation -90 -i "$ORDNER/quer.mp4" -c copy \
  "$ORDNER/hochkant.mp4"

pruefe() {
  local name=$1 erwartet=$2
  local ist
  ist=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height \
    -of csv=p=0 "$ORDNER/$name.mp4")
  local dauer
  dauer=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$ORDNER/$name.mp4")
  local ton
  ton=$(ffprobe -v error -select_streams a -show_entries stream=codec_type \
    -of csv=p=0 "$ORDNER/$name.mp4" | head -1)
  echo "$name: ${ist} (erwartet $erwartet), ${dauer} s, Ton: ${ton:-keiner}"
  [ "$ist" = "$erwartet" ] || { echo "FALSCH: $name"; exit 1; }
}

echo "== bearbeiten =="
# Quer, eine Vierteldrehung im Uhrzeigersinn, 1..5 s, doppelt so schnell.
"$ORDNER/probe" "$ORDNER/quer.mp4" "$ORDNER/a.mp4" 1 5 1 0 2
pruefe a "360,640"
# Hochkant (aufrecht 360 x 640), linke Haelfte, stumm.
"$ORDNER/probe" "$ORDNER/hochkant.mp4" "$ORDNER/b.mp4" 0 6 0 1 1 0 0 0.5 1
pruefe b "180,640"
# Hochkant, oberes Viertel, gegen den Uhrzeigersinn, halbes Tempo.
"$ORDNER/probe" "$ORDNER/hochkant.mp4" "$ORDNER/c.mp4" 0 2 3 0 0.5 0 0 1 0.25
pruefe c "160,360"
# Kopfueber, sonst nichts.
"$ORDNER/probe" "$ORDNER/quer.mp4" "$ORDNER/d.mp4" 0 6 2 0 1
pruefe d "640,360"
echo "== alles gut =="
