# API-Schlüssel

Ein API-Schlüssel gibt einem Skript, Home Assistant oder einem
Bilderrahmen Zugang zum Server – ohne Passwort und nur mit den Rechten, die
er beim Anlegen bekommt. Angelegt und widerrufen wird er im Browser unter
**Konto → API-Schlüssel**.

- Der Schlüssel beginnt mit `pvk_` und steht **nur einmal** da, gleich nach
  dem Anlegen. Der Server speichert nur seinen SHA-256-Hash; wer ihn
  verloren hat, widerruft ihn und legt einen neuen an.
- Jeder Schlüssel gehört zu einem Konto und sieht nur dessen Bibliothek.
  Ein Konto hat höchstens 50.
- Er gilt bis zum gewählten Datum (oder unbegrenzt) und bis er widerrufen
  wird. In der Liste steht, wann und von welcher Adresse er zuletzt
  benutzt wurde.
- `photo_vault_server konto abmelden NAME --alle` meldet alle Geräte ab und
  widerruft alle Schlüssel des Kontos.

## Rechte

| Recht | erlaubt |
| ----- | ------- |
| Lesen | Alben und Aufnahmen auflisten, jede Datei abrufen (auch Originale, mit Ort) |
| Bilderrahmen | Zufallsbild und Rückblick, als Bild ohne Ortsangaben; einzelne Bilder (`miniatur`, `vorschau`, `ansicht`, `voll`), ebenfalls ohne Ort |
| Hochladen | Dateien hochladen; jede landet im gewählten Album |
| Kennzahlen | nur Zahlen: Fotos, Videos, Reisen, Länder, Städte und Speicherplatz – keine Namen, keine Bilder |

„Lesen“ und „Bilderrahmen“ gelten für die ganze Bibliothek oder nur für
ausgewählte Alben, „Kennzahlen“ immer für die ganze. Gesperrte Aufnahmen und der Papierkorb bleiben immer
aussen vor, der Bilderrahmen nimmt auch nichts aus dem Archiv und keine
Videos.

Alles andere ist verboten (403), auch mit allen Rechten: Ein Schlüssel
kann keine Konten, Passwörter, Geräte, Freigaben oder Schlüssel verwalten,
keine Befehle schicken und nichts abgleichen. Verweigerte Anfragen,
abgelaufene und unbekannte Schlüssel stehen im Protokoll des Servers
(höchstens einmal in zehn Minuten je Anlass). Wer von einer Adresse 30
unbekannte Schlüssel in 15 Minuten schickt, wartet danach (429); die
Anmeldung der Geräte bleibt davon unberührt.

## Übergabe

Als Kopf `Authorization: Bearer pvk_…`. Wo ein Gerät nur Benutzername und
Passwort kennt (Basic-Anmeldung), ist der Schlüssel das Passwort; der
Benutzername ist beliebig. In der Adresse selbst nimmt der Server keinen
Schlüssel an – Adressen landen in Protokollen und Verläufen.

In den Beispielen steht `https://fotos.example.de` für die Adresse des
Servers und `$PV_SCHLUESSEL` für den Schlüssel.

## Wege

| Weg | Recht | Antwort |
| --- | ----- | ------- |
| `GET /api/v1/schluessel/selbst` | – | was der Schlüssel darf |
| `GET /api/v1/schluessel/alben` | Lesen | `{alben: [{id, name, anzahl}]}` |
| `GET /api/v1/schluessel/aufnahmen?album=&anzahl=&nach=` | Lesen | `{aufnahmen: […], weiter}`, die neuesten zuerst |
| `GET /api/v1/schluessel/kennzahlen` | Kennzahlen | `{fotos, videos, reisen, laender, staedte, bytes}` |
| `GET /api/v1/aufnahmen/<id>/<art>` | Lesen oder Bilderrahmen | die Datei, mit `Range` |
| `GET /api/v1/rahmen/zufall` | Bilderrahmen | ein Foto |
| `GET /api/v1/rahmen/rueckblick` | Bilderrahmen | ein Foto von diesem Tag in früheren Jahren |
| `PUT /api/v1/sofort?name=<Dateiname>` | Hochladen | 201 `{ausgang, aufnahme, album}` |

`aufnahmen` ohne `album` ist die Zeitleiste (ohne Archiv), bei einem
Schlüssel für einzelne Alben alles aus diesen Alben. `anzahl` ist 1 bis 500
(Vorgabe 100); `weiter` ist das `nach` der nächsten Seite, `null` am Ende.
`<art>` ist `miniatur`, `vorschau`, `ansicht`, `voll`, `original`,
`wiedergabe`, `jpeg` oder `abspielbar`.

`rahmen/zufall` und `rahmen/rueckblick` kennen:

- `album=<id>` – nur aus diesem Album (eines, das der Schlüssel sieht).
- `art=` – `ansicht` (Vorgabe), `vorschau`, `miniatur` oder `voll`.
- `wechsel=<Sekunden>` – innerhalb eines Zeitfensters kommt dasselbe Bild.
  Wer alle zehn Sekunden fragt, sieht mit `wechsel=300` nur alle fünf
  Minuten ein neues. Ohne `wechsel` ist jedes Bild ein anderes.
- `format=json` – statt des Bildes `{id, aufgenommen, jahreHer?,
  beschreibung?, breite?, hoehe?, bild}`; `bild` ist der Weg zur Datei.

Die Antwort trägt `Cache-Control: no-store` und im Kopf `PV-Aufnahme` die
Kennung des Fotos. Der Rückblick nimmt, was an diesem Tag in früheren
Jahren entstand, sonst etwas aus diesem Monat in früheren Jahren und ohne
beides ein Zufallsbild.

## Beispiele

### curl

```sh
# Was darf der Schlüssel?
curl -H "Authorization: Bearer $PV_SCHLUESSEL" \
  https://fotos.example.de/api/v1/schluessel/selbst

# Die ersten 50 Aufnahmen eines Albums
curl -H "Authorization: Bearer $PV_SCHLUESSEL" \
  "https://fotos.example.de/api/v1/schluessel/aufnahmen?album=ALBUM&anzahl=50"

# Ein Original herunterladen
curl -H "Authorization: Bearer $PV_SCHLUESSEL" -o foto.jpg \
  https://fotos.example.de/api/v1/aufnahmen/KENNUNG/original

# Ein Foto hochladen (landet im Album des Schlüssels)
curl -X PUT -H "Authorization: Bearer $PV_SCHLUESSEL" \
  -H "Content-Type: application/octet-stream" \
  --data-binary @IMG_0001.jpg \
  "https://fotos.example.de/api/v1/sofort?name=IMG_0001.jpg"
```

### Kachel auf einer Startseite (Homepage)

Mit einem Schlüssel, der nur „Kennzahlen“ darf, zeigt
[Homepage](https://gethomepage.dev) die Zahlen in einer Kachel. Der Schlüssel
kommt dort in eine Datei oder Umgebungsvariable, nicht in `services.yaml`:

```yaml
- PhotoVault:
    href: https://fotos.example.de
    widget:
      type: customapi
      url: https://fotos.example.de/api/v1/schluessel/kennzahlen
      refreshInterval: 300000
      headers:
        Authorization: Bearer {{HOMEPAGE_FILE_PHOTOVAULT_KEY}}
      mappings:
        - { field: fotos, label: Fotos, format: number }
        - { field: videos, label: Videos, format: number }
        - { field: laender, label: Länder, format: number }
        - { field: bytes, label: Speicherplatz, format: bytes }
```

`bytes` ist die Größe aller Originale ohne Papierkorb und gesperrten Ordner,
nicht der freie Platz des Servers.

### Home Assistant: Kamera mit Fotos

Mit einem Schlüssel mit dem Recht „Bilderrahmen“ zeigt die Integration
„Generic Camera“ (Allgemeine Kamera) ein Foto aus der Bibliothek, etwa auf
einem Dashboard:

- Standbild-Adresse:
  `https://fotos.example.de/api/v1/rahmen/zufall?wechsel=300`
  (oder `…/rahmen/rueckblick?wechsel=3600`)
- Authentifizierung: `basic`
- Benutzername: beliebig, etwa `homeassistant`
- Passwort: der Schlüssel
- Keine Stream-Adresse.

Home Assistant holt das Standbild alle paar Sekunden; `wechsel` sorgt
dafür, dass es sich nur alle fünf Minuten (bzw. stündlich) ändert.

### Bilderrahmen

Ein Rahmen, der eine Bildadresse mit Basic-Anmeldung abrufen kann, bekommt
dieselbe Adresse wie Home Assistant. Für einen selbst gebauten Rahmen,
etwa einen kleinen Rechner mit Bildschirm, genügt ein Skript:

```sh
#!/bin/sh
# Alle fünf Minuten ein neues Foto nach /srv/rahmen/bild.jpg
while true; do
  curl -fsS -H "Authorization: Bearer $PV_SCHLUESSEL" \
    -o /srv/rahmen/neu.jpg \
    "https://fotos.example.de/api/v1/rahmen/zufall?art=voll&album=ALBUM" &&
    mv /srv/rahmen/neu.jpg /srv/rahmen/bild.jpg
  sleep 300
done
```

Wer Datum oder Beschreibung einblenden will, fragt mit `format=json` und
holt danach das Bild unter `bild`:

```sh
curl -H "Authorization: Bearer $PV_SCHLUESSEL" \
  "https://fotos.example.de/api/v1/rahmen/rueckblick?format=json"
# {"id":"…","aufgenommen":"2023-12-07T15:21:00.000","jahreHer":3,
#  "beschreibung":"Oma am Hafen","bild":"/api/v1/aufnahmen/…/ansicht"}
```

## Verwalten über die Schnittstelle

Mit der Anmeldung eines Geräts oder des Browsers – nie mit einem
Schlüssel:

| Weg | |
| --- | --- |
| `GET /api/v1/konto/schluessel` | die Schlüssel des Kontos, ohne Geheimnis |
| `POST /api/v1/konto/schluessel` | `{name, lesen?, rahmen?, hochladen?: albumId, alben?: [albumId], ablauf?: ISO-Zeit}` → 201 `{schluessel, geheimnis}` |
| `DELETE /api/v1/konto/schluessel/<id>` | widerruft ihn sofort |
