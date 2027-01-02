# Photo Vault Server

Der Server zu Photo Vault (Issue #86): eine Bibliothek ohne Oberfläche,
die Uploads annimmt, auswertet und an Desktop und Handy ausliefert. Er
benutzt denselben Kern wie die App (`packages/kern`) und dieselbe ONNX
Runtime, damit Ergebnisse gleich sind, egal wo sie gerechnet werden.

**Stand: Stufe 2.** Konten mit Passwort und TOTP, je Konto eine eigene
Bibliothek, Geräte einzeln abmeldbar, optional OIDC. Die Desktop-App
verbindet sich (Einstellungen → Server): Sie hält eine Kopie der
Bibliothek, gleicht sie ab und arbeitet offline weiter; eine bestehende
Bibliothek zieht auf Wunsch auf den Server um. Teilen zwischen Konten
folgt in Stufe 6.

## Was er tut

- Nimmt Dateien in Stücken an (tus 1.0.0) und importiert sie wie die App:
  Miniatur, Vorschau, Aufnahmedaten, Dubletten über die Prüfsumme.
- Bearbeitet jede neue Aufnahme nach wie die App: Live Photos und Motion
  Photos zusammenführen, Kameravorgaben und Regeln anwenden, Ortsnamen
  eintragen (mit GeoNames-Daten, siehe unten).
- Wertet danach aus, in derselben Reihenfolge wie die Hintergrundanalyse
  der App: Bildanalyse (Schärfe, Gesichter, CLIP), Texterkennung,
  Schlagwörter, Bildbeschreibung, Spracherkennung in Videos,
  Wiedererkennung benannter Personen. Gesammelt: Ein Durchgang beginnt
  zehn Sekunden nach der letzten neuen Datei, nicht nach jeder einzelnen.
  Modelle werden erst geladen, wenn es etwas für sie gibt, und nach einer
  Minute ohne Arbeit wieder freigegeben.

- Jedes Konto hat seine eigene Bibliothek – eine eigene Datenbank in
  einem eigenen Ordner, nicht eine gemeinsame, die filtert. Gerechnet wird
  immer nur in einer Bibliothek zugleich; die Modelle teilen sich alle.

## Einstellungen

Alles über Umgebungsvariablen, gleich ob Docker, systemd oder von Hand:

| Variable                  | Vorgabe               |                                         |
|---------------------------|-----------------------|-----------------------------------------|
| `PV_DATEN`                | `./daten`             | Konten, Bibliotheken, Uploads           |
| `PV_ADRESSE`              | `127.0.0.1`           | worauf gehört wird                      |
| `PV_PORT`                 | `8790`                |                                         |
| `PV_MODELLE`              | `<PV_DATEN>/modelle`  | die KI-Modelle                          |
| `PV_ONNXRUNTIME`          | im Bündel `lib/`      | `libonnxruntime.so` für die Modelle     |
| `PV_WEB` | im Bündel `web/` | Ordner der Weboberfläche (`/app/`); `aus` schaltet sie ab |
| `PV_BESCHLEUNIGER`        | `cpu`                 | `openvino`, `cuda`, siehe Beschleuniger |
| `PV_SELBST_RECHNEN`       | `alles`               | `nichts` oder Stufen, siehe Rechenhilfe |
| `PV_KARTEN`               | `an`                  | `aus`: keine Kartenkacheln über den Server |
| `PV_SPEICHER_WARNUNG`     | `85`                  | ab so viel Prozent belegt: knapp        |
| `PV_SPEICHER_MINDEST`     | `2`                   | unter so vielen GB frei: keine Uploads  |
| `PV_SICHERUNG`            | –                     | Ziel der nächtlichen Sicherung, siehe unten |
| `PV_SICHERUNG_UM`         | `03:30`               | wann sie läuft (Ortszeit)               |
| `PV_GEODATEN`             | `<PV_DATEN>/geodaten` | GeoNames für Ortsnamen                  |
| `PV_TOTP`                 | `pflicht`             | `frei`: TOTP nur, wer es einrichtet     |
| `PV_PROXY`                | –                     | vertraute Proxys, siehe unten           |
| `PV_OEFFENTLICH`          | –                     | Adresse von aussen, z. B. `https://fotos.example.de` (für OIDC) |
| `PV_HEIMADRESSE`          | –                     | wo die Geräte den Server im Heimnetz finden, siehe „Heimnetz“ |
| `PV_HEIMNETZ_PORT`        | `8791`                | worauf er dafür mit TLS hört            |
| `PV_OIDC_AUSSTELLER`      | –                     | `issuer` des OIDC-Anbieters             |
| `PV_OIDC_CLIENT`          | –                     | Client-ID                               |
| `PV_OIDC_GEHEIMNIS`       | –                     | Client-Geheimnis                        |
| `PV_OIDC_GEHEIMNIS_DATEI` | –                     | … oder aus einer Datei (Docker Secret)  |
| `PV_MELDEN_URL`           | –                     | Benachrichtigungen, siehe „Gesundheit und Benachrichtigungen“ |
| `PV_MELDEN_ART`           | aus der Adresse       | `ntfy`, `gotify` oder `webhook`         |
| `PV_MELDEN_TOKEN`         | –                     | Zugang beim Empfänger (ntfy, Webhook: Bearer; Gotify: Schlüssel) |
| `PV_GERAETE_WARNUNG`      | `7`                   | nach so vielen Tagen ohne Sicherung gilt ein Telefon als überfällig; `aus`: nie |

In `PV_DATEN` liegen `server.sqlite` (Konten und Geräte),
`server.schluessel` (verschlüsselt die TOTP-Geheimnisse; beide nur für
den Besitzer lesbar), `bibliotheken/<Konto>/` und `eingang/<Konto>/`,
dazu `tmp/` für Zwischendateien (Abzüge für neue Geräte, Collagen,
Umwandlungen, Schnappschüsse der Sicherung; der Server leert den Ordner
beim Start) und `server.lauf`, an dessen Sperre die Kommandozeile einen
laufenden Server erkennt.
Gesichert gehört der ganze Ordner; nur `kartenkacheln/`, der
Zwischenspeicher der Karten (höchstens 1 GB, siehe unten), darf fehlen.
Die nächtliche Sicherung (siehe „Sicherung aufs NAS“) nimmt
`server.sqlite` und `server.schluessel` mit.
Fehlt der Schlüssel, legt der Server einen neuen an. Fotos, Konten und
Passwörter bleiben; nicht mehr lesbar sind dann die TOTP-Einrichtungen
(`konto totp-zuruecksetzen`, die Wiederherstellungscodes gelten weiter),
die Adressen der Freigabe-Links (die Freigaben stehen ohne Link in der
Liste und lassen sich löschen; neu anlegen), der Schlüssel der
Serversicherung und das Geheimnis der Aussensicherung (beide neu
einrichten).

**Speicher:** Der Server misst alle fünf Minuten den freien Platz unter
`PV_DATEN`. Knapp ist er ab `PV_SPEICHER_WARNUNG` Prozent belegt oder unter
10 GB frei – dann zeigen die Apps eine Warnung (Desktop: Statuszeile und
Einstellungen → Server, Telefon: oben und unter Konto). Unter
`PV_SPEICHER_MINDEST` GB nimmt er keine Uploads mehr an (507): Eine Platte,
die mitten im Schreiben der Datenbank voll läuft, kann sie beschädigen.
Alles andere läuft weiter, und jeder Wechsel steht im Protokoll. Jeder
Upload bekommt seinen Platz zugesagt, bevor er schreibt, und die Zusage
wächst mit dem, was ankommt; was mit allen laufenden Uploads zusammen
nicht mehr passt, wird mit 507 abgewiesen. Ein Upload, der 60 Sekunden
lang nichts schickt, endet mit 408; ein tus-Upload macht danach an der
Stelle weiter, an der er stand.

**Belegung je Konto und Grenze:** Die Kontoverwaltung (Weboberfläche →
Verwaltung, Rechner und Telefon unter Konten) zeigt, was die Bibliothek
jedes Kontos belegt, getrennt nach Originalen, Fassungen und Papierkorb;
die Summe ist der Ordner `bibliotheken/<Konto>`. Gemessen wird höchstens
stündlich und im Takt des Papierkorbs, dazwischen zählen angenommene
Uploads mit. Ein Verwalter kann je Konto eine Grenze in GB setzen. Der
Papierkorb zählt mit, Beiträge anderer zu den geteilten Alben und Dateien
von Gästen auch – beim Besitzer. Darüber antworten Hochladen, Sofort und
Beiträge mit 507 und `code: pv_kontingent_voll`; die Handy-Sicherung hält
an und nennt den Grund, ältere Apps halten an wie bei vollem Server. Vor
einem Nein wird neu gemessen, so gibt ein geleerter Papierkorb den Platz
gleich frei. Ab 90 % warnt die Gesundheit (`kontingente`), und das Konto
sieht es in den Apps und unter Konto im Browser. Der Umzug einer ganzen
Bibliothek vom Rechner prüft die Grenze nicht.

**Modelle:** dieselben Dateien wie in der App. Am einfachsten den Inhalt
des Modellordners der App (Einstellungen → KI-Modelle) nach `PV_MODELLE`
kopieren. Fehlt ein Modell, überspringt der Server die Auswertung, die es
braucht; ohne ONNX Runtime alle, die ein Modell brauchen.

**Objektivprofile:** Die Dateien `lensfun_*.xml` (in der App unter
Einstellungen → KI-Modelle → „Objektivprofile (Lensfun)“) gehören
ebenfalls nach `PV_MODELLE`. Mit ihnen korrigiert „JPEG – volle Grösse“
ein entwickeltes RAW aus dem Original wie die App; ohne sie gelten nur
die Handregler des Objektivs. Gelesen werden sie beim ersten Gebrauch,
nach dem Kopieren also den Server neu starten.

**Ortsnamen:** `cities1000.txt`, `admin1CodesASCII.txt` und
`countryInfo.txt` von GeoNames (dieselben Dateien wie in der App) nach
`PV_GEODATEN`. Ohne sie bleiben die Ortsnamen leer, die Koordinaten nicht.

## Verbundene Geräte

Ein Gerät hält eine Kopie der Bibliothek (dasselbe Schema wie die App) und
folgt den Änderungen des Servers. **Der Server ist der einzige
Schreiber:** Das Gerät schickt seine Änderungen als Befehle, wendet sie
vorweg selbst an und gleicht danach mit dem Stand des Servers ab – auch
nach Tagen ohne Verbindung.

- Jede Bibliothek schreibt mit, welche Zeile sich ändert
  (`pv_aenderungen`, über Trigger). Ein Gerät holt die Änderungen seit
  seinem Stand ab, mit Long-Poll bis 30 Sekunden.
- Abgeglichen wird alles ausser dem, was nur auf einem Rechner gilt
  (Sicherungen, Aufträge, Ansicht, PIN und Tresorschlüssel).
- Dateien kommen bei Bedarf (`/dateien/<pfad>`); Miniaturen und
  Gesichtsausschnitte lädt die App im Hintergrund vor.
- Was in der Kopie Dateien schreiben würde (Sperren, Entwickeln,
  Videoschnitt, Restaurieren), geht verbunden noch nicht; die App sagt
  es. Importieren lädt zum Server hoch, und die Auswertung läuft dort.
- **Papierkorb (#296):** Endgültig löscht der Server – auf Wunsch eines
  Geräts oder des Browsers (`POST /papierkorb/leeren`) und nach der Frist
  aus den Einstellungen der Bibliothek, die er alle sechs Stunden prüft
  (aus, solange niemand sie einschaltet). Erst gehen die Zeilen, dann die
  Dateien samt gewandelten Fassungen. Die Geräte erfahren es über den
  Abgleich und räumen dabei auch ihre geholten Dateien weg, Miniaturen und
  Gesichtsausschnitte eingeschlossen.

**Umzug:** Eine Bibliothek, die bisher nur auf einem Rechner lag, zieht
mit allen Dateien in eine leere Bibliothek des Servers (Einstellungen →
Server → „Diese Bibliothek auf den Server umziehen“). Die leere Bibliothek
wird dabei beiseitegelegt (`bibliotheken/<Konto>.vor-umzug-<Zeit>`), nicht
gelöscht; ein unterbrochener Umzug setzt fort.

## Konten

**Das erste Konto entsteht in der App.** Hat der Server noch keines,
bietet die Desktop- oder Handy-App beim Verbinden an, es mit dem
eingegebenen Namen und Passwort anzulegen; es wird Verwalter, danach
folgt die Einrichtung von TOTP wie bei jeder Anmeldung. Das geht nur,
solange es kein Konto gibt, und nur aus dem Heimnetz (private Adressen,
auch über VPN) – nicht über einen Proxy, dem der Server nicht traut, und
nicht von aussen: Wer den Server zuerst erreicht, bekommt ihn.

**Weitere Konten legt ein Verwalter in der App an** (Desktop:
Einstellungen → Server → Konten verwalten; Handy: Konto → Konten
verwalten). Dort setzt er auch Passwörter neu, setzt TOTP zurück,
entsperrt und entfernt Konten. Ein entferntes Konto verliert seine Geräte;
seine Bibliothek legt der Server beiseite
(`bibliotheken/<Konto>.entfernt-<Zeit>`), gelöscht wird sie nur von Hand.
Ein begonnener Umzug vom Rechner (`bibliotheken/<Konto>.umzug`) geht dabei
weg. Solche Umzüge stehen auch in der Weboberfläche unter Verwaltung, mit
Grösse und „Umzug verwerfen“; von allein verwirft der Server sie, sobald die
Bibliothek des Kontos nicht mehr leer ist (dann wird der Umzug nie fertig)
oder sie 30 Tage unverändert liegen. Wer statt umzuziehen die Bibliothek des
Servers holt, verwirft ihn am Rechner gleich mit.
Das eigene Konto ändert jeder für sich. Löschen kann es jeder ebenfalls
selbst, auf dem Telefon und im Browser unter Konto (bestätigt mit dem
Passwort und dem TOTP-Code). Das Konto ist sofort weg; seine Bibliothek liegt
als `bibliotheken/<Konto>.geloescht-<Zeit>` noch 30 Tage beiseite, damit der
Verwalter sie sichern kann, und wird danach von allein gelöscht. Der letzte
Verwalter kann sich nicht selbst löschen.

Auf der Kommandozeile geht dasselbe – auch das erste Konto, und wer auf
der Maschine Befehle ausführen darf, darf ohnehin alles:

```sh
photo_vault_server konto anlegen NAME [--verwalter] [--totp-spaeter]
photo_vault_server konto liste
photo_vault_server konto passwort NAME            # neu setzen, alle Geräte ab
photo_vault_server konto totp-zuruecksetzen NAME  # Telefon verloren
photo_vault_server konto entsperren NAME          # nach Fehlversuchen
photo_vault_server konto geraete NAME             # mit „gesichert vor N Tagen, M offen“
photo_vault_server konto abmelden NAME (GERÄT | --alle)  # --alle: auch API-Schlüssel
photo_vault_server konto oidc-loesen NAME
photo_vault_server konto sicherungsdoppel NAME [--seit=JJJJ-MM-TT] [--ausfuehren]
photo_vault_server sicherung liste [--von=ORDNER]
photo_vault_server sicherung zurueckspielen [STAND] [--von=ORDNER] [--ausfuehren]
```

`konto anlegen` fragt das Passwort (mindestens 12 Zeichen), zeigt einen
QR-Code für die Authenticator-App und nimmt den ersten Code entgegen;
danach stehen dort zehn Wiederherstellungscodes, je einer für eine
Anmeldung ohne Telefon. Mit `--totp-spaeter` richtet die erste Anmeldung
TOTP ein. Das erste Konto ist Verwalter; gab es aus der Zeit vor den
Konten eine Bibliothek (`bibliotheken/standard`), gehört sie ihm.

`konto sicherungsdoppel` findet Doppel, die eine neu eingerichtete
Handy-App vor 3.73 hochgeladen hat: dieselbe Aufnahme ein zweites Mal, weil
iOS sie mit anders geschriebenen Metadaten lieferte (#516). Ohne
`--ausfuehren` zeigt der Befehl nur die Liste. Mit `--ausfuehren` legt er
jedes Doppel in den Papierkorb; Favorit, Sterne, Farbe, Alben und
Schlagwörter gehen dabei auf die Aufnahme über, die bleibt. Liegt ein
Doppel in einem Stapel, nimmt die Aufnahme, die bleibt, dort seinen Platz
ein, etwa neben einem RAW oder als Original hinter einer Bearbeitung vom
Telefon. Führt das Doppel einen gewöhnlichen Variantenstapel an, ist es
meist eine Bearbeitung, die kaum etwas ändert: Es bleibt, und die Aufnahme
kommt als Original dahinter (#517). Den Server vorher anhalten.

**Anmelden** in zwei Schritten: Name und Passwort, dann der Code. Das
Gerät bekommt ein Token, das es bei jeder Anfrage als
`Authorization: Bearer pv1_…` mitschickt; der Server hält davon nur den
SHA-256. Ein Gerät, das 180 Tage nicht da war, ist abgemeldet.

**Bremse:** Nach fünf Fehlversuchen in Folge aus einem Netz ist ein Name
dort eine Minute gesperrt, danach doppelt so lange bis höchstens eine
Stunde – auch Namen, die es nicht gibt, damit die Sperre nichts verrät. Aus
anderen Netzen geht es weiter, der Inhaber kommt von dort aus hinein. Als
ein Netz zählt eine
IPv4-Adresse für sich und bei IPv6 das ganze /64. Erst nach 50
Fehlversuchen in Folge, gleich aus welchen Netzen, gilt die Sperre
überall; eine gelungene Anmeldung setzt diesen Zähler zurück. Die Sperre
gilt für Passwort, Code und OIDC und ebenso nach der Anmeldung: beim
Ändern des Passworts, bei neuen Wiederherstellungscodes (dafür braucht es
Passwort und Code) und beim Löschen des Kontos. Wer dabei dreimal in Folge
danebenliegt, dessen Gerät ist abgemeldet; jeder Fehlversuch steht im
Protokoll. Ein Passkey meldet auch bei gesperrtem Konto an, denn die
Sperre gehört zu Passwort und Code. Ein Netz mit zehn Fehlversuchen in 15 Minuten wird
abgewiesen, bevor gerechnet wird. Hinter einem Reverse Proxy braucht all
das `PV_PROXY` (siehe unten), sonst kommt jede Anfrage aus demselben Netz.

## Reverse Proxy und VPN

Der Server spricht nur HTTP; TLS macht der Proxy. Damit die Bremse die
Adresse des Absenders sieht und nicht die des Proxys, gehört der Proxy in
`PV_PROXY` – Adressen oder Netze, mit Komma getrennt, oder `privat` für
Heimnetz, Docker-Netze und den eigenen Rechner. `X-Forwarded-For` gilt
nur von dort.

Caddy:

```
fotos.example.de {
    reverse_proxy 127.0.0.1:8790
}
```

nginx – Uploads der Apps kommen in Stücken; ein Stück darf so gross sein
wie `client_max_body_size`. Drei Wege schicken eine Datei aber in einer
einzigen Anfrage und brauchen eine eigene, grosse Grenze:

- `PUT /api/v1/sofort` – die Sofortsicherung von iOS, die das System im
  Hintergrund hochlädt, mit Videos, wenn eingeschaltet
- `POST /api/v1/teilen/<Link>/beitrag` – Dateien von Gästen über einen
  Freigabe-Link (bis 2 GB)
- `POST /api/v1/geteilt/<Album>/beitrag` – Beiträge zu einem geteilten
  Album aus Weboberfläche und Apps (bis 2 GB)

Ohne diese Blöcke antwortet nginx über 64 MB mit 413, obwohl der Server
die Datei annähme; die Grenzen prüft der Server selbst.

```nginx
server {
    listen 443 ssl;
    server_name fotos.example.de;
    client_max_body_size 64m;
    proxy_request_buffering off;
    proxy_read_timeout 300s;
    proxy_set_header Host $http_host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    location / {
        proxy_pass http://127.0.0.1:8790;
    }
    # Eine Datei in einer Anfrage (siehe oben).
    location = /api/v1/sofort {
        client_max_body_size 0;
        proxy_pass http://127.0.0.1:8790;
    }
    location ~ ^/api/v1/(teilen|geteilt)/[^/]+/beitrag$ {
        client_max_body_size 2g;
        proxy_pass http://127.0.0.1:8790;
    }
}
```

Ein Cloudflare-Tunnel lässt je Anfrage höchstens 100 MB durch, und das
lässt sich nicht ändern. Über ihn kommen grössere Videos von Gästen und
aus geteilten Alben nicht an; die Sofortsicherung von iOS lässt solche
Videos dann liegen, und die App holt sie bei ihrem nächsten Lauf in
Stücken nach.

`$http_host` reicht den Namen samt Port weiter, so wie der Browser ihn
schickt; `$host` lässt den Port weg. Ist der Proxy von aussen auf einem
anderen Port als 443 erreichbar (etwa `https://fotos.example.de:8443`,
der Router leitet auf nginx weiter), passt dann die Herkunft der
Weboberfläche nicht mehr zur Adresse, und ältere Browser ohne
`Sec-Fetch-Site` bekommen bei jedem Schreiben 403. Neuere Browser sagen
selbst, dass die Anfrage von derselben Seite kommt; dort genügt das. Mit
`PV_OEFFENTLICH` vergleicht der Server zusätzlich mit dieser Adresse.

Läuft der Server in Docker, kommt die Verbindung vom Docker-Netz, nicht
von 127.0.0.1: dann `PV_PROXY=privat`. Nur über VPN: `PV_ADRESSE` auf die
Adresse im VPN setzen, ohne Proxy und ohne `PV_PROXY`.

## Heimnetz

Mit der Adresse von aussen geht auch zu Hause jeder Upload über Router
und Proxy, mit einem VPN am Telefon sogar über dessen Ausgang, und ohne
Internet sichert das Telefon gar nicht. Mit `PV_HEIMADRESSE` sprechen die
Geräte im eigenen Netz direkt mit dem Server:

```sh
PV_HEIMADRESSE=nas.example:8791   # Name oder Adresse im Heimnetz, wahlweise mit Port
```

Der Server hört dann zusätzlich auf `PV_HEIMNETZ_PORT` (Vorgabe 8791,
alle Adressen) mit TLS und einem selbst ausgestellten Zertifikat, das er
in `PV_DATEN/heimnetz.zertifikat` ablegt und selbst erneuert. Dieser Port
antwortet nur Verbindungen aus dem eigenen Netz. Den Proxy braucht es dafür
nicht; im Docker-Bild gehört der Port nach aussen weitergeleitet, und zwar
nur an die Adresse des Rechners im Heimnetz (`-p <Adresse im Heimnetz>:8791:8791`;
mit einem anderen Port draussen steht er in `PV_HEIMADRESSE`). Mit
`-p 8791:8791` nimmt Docker auch IPv6 an und reicht solche Verbindungen
über `docker-proxy` weiter; der Server sieht sie dann alle vom Gateway des
Docker-Netzes, auch die von aussen. Darum gelten an diesem Port weder
Köpfe eines Proxys noch die Rechte des Heimnetzes (das erste Konto
einrichten, die Gesundheit ohne Anmeldung) – er ist nur für Geräte mit
Token. Den Port nie im Router freigeben.

Die Geräte lernen Adresse und Fingerabdruck des Zertifikats über die
Adresse von aussen (`GET /api/v1/heimnetz`). Bei jedem Netzwechsel und vor
jeder Sicherung probieren sie die Heimadresse mit einer Sekunde Frist;
antwortet dort der Server mit genau diesem Zertifikat, geht alles dorthin,
sonst nach aussen. Ein fremdes WLAN mit demselben Adressbereich bekommt so
nie ein Token: Ein anderes Gerät unter derselben Adresse scheitert schon am
Handschlag. Reines HTTP gibt es für diesen Weg nicht. Was das Telefon
selbst nicht lädt – Videos im Spieler, die Sofortsicherung von iOS, die das
System hochlädt –, geht weiter über die Adresse von aussen.

## OIDC

Optional, zusätzlich zum Passwort: Anmelden über einen eigenen Anbieter
(Authentik, Keycloak, Pocket ID …). Beim Anbieter einen vertraulichen
Client anlegen, Weiterleitung `<PV_OEFFENTLICH>/api/v1/anmelden/oidc/zurueck`,
Bereiche `openid profile`. Dann:

```sh
PV_OEFFENTLICH=https://fotos.example.de
PV_OIDC_AUSSTELLER=https://anmeldung.example.de/application/o/fotos/
PV_OIDC_CLIENT=photo-vault
PV_OIDC_GEHEIMNIS_DATEI=/run/secrets/oidc
```

Ein Konto meldet sich zuerst mit Passwort an und verknüpft dann seine
Anmeldung beim Anbieter (`POST /api/v1/konto/oidc`); danach geht es ohne
Passwort. Die Zwei-Faktor-Prüfung liegt dann beim Anbieter. Zurück zur
App führt nur ein Weg auf demselben Gerät (`http://127.0.0.1:…` oder das
Schema `photovault:`), und den Code löst nur ein, wer den Prüfer der App
kennt (PKCE) – eine untergeschobene Anmeldeadresse bringt einem Fremden
nichts.

## Passkeys

Ohne Einstellung: Wer angemeldet ist, legt unter Einstellungen → Konto
einen Passkey an – im Browser, auf dem Telefon („Eigenes Konto“) oder am
Rechner. Angemeldet wird dann mit „Mit Passkey anmelden“, ohne Passwort.
Weil das Gerät dabei Gesicht, Fingerabdruck oder PIN prüft, folgt kein
TOTP-Code, auch wenn TOTP Pflicht ist. Aus demselben Grund gilt die Sperre
nach falschen Passwörtern für den Passkey nicht.

Ein Passkey gehört zu dem Hostnamen, unter dem er angelegt wurde, und
geht nur über HTTPS (oder `localhost`). Wer den Server unter einer
anderen Adresse erreicht – im Heimnetz über die IP, von aussen über den
Namen –, braucht je Adresse einen eigenen. Telefon und Rechner fragen
nicht selbst nach dem Passkey, sondern öffnen dafür `/app/passkey.html`
im Browser; zurück geht es wie bei OIDC über einen Port auf demselben
Gerät mit PKCE. Der Server hält nur den öffentlichen Schlüssel
(`server.sqlite`, Tabelle `passkeys`); eine Herkunftsbescheinigung des
Geräts wird nicht verlangt.

## API-Schlüssel

Für Skripte, Home Assistant und Bilderrahmen: Unter Einstellungen → Konto
im Browser legt jeder Schlüssel mit eingeschränkten Rechten an – lesen
(ganze Bibliothek oder einzelne Alben), Zufallsbild und Rückblick für einen
Bilderrahmen (immer ohne Ort), hochladen in ein festes Album, reine
Kennzahlen für eine Startseite –, mit
Ablaufdatum, widerrufbar. Übergeben wird er als `Authorization: Bearer
pvk_…` oder als Passwort einer Basic-Anmeldung. Alles, was nicht
ausdrücklich freigegeben ist, verweigert der Server; Konten, Passwörter,
Geräte und Schlüssel verwaltet ein Schlüssel nie. In `server.sqlite`
(Tabelle `apischluessel`) steht nur sein Hash. Wege und Beispiele (curl,
Home Assistant, Bilderrahmen): [docs/api-schluessel.md](../../docs/api-schluessel.md).

## Docker

Das Bild bringt alles mit: den Server, die ONNX Runtime 1.28.3 und die
Werkzeuge für HEIC, RAW und Video. Gebaut wird vom Wurzelordner des Repos
aus, für amd64 und arm64:

```sh
docker buildx build -f packages/server/Dockerfile \
  --platform linux/amd64,linux/arm64 -t photo-vault-server .
```

Die ONNX Runtime lädt der Bau aus der eigenen Freigabe `onnxruntime-1.28.3`
auf GitHub (die Freigaben von Microsoft sind seit 22.11.2026 nicht mehr
erreichbar). Liegen die Archive
(`onnxruntime-linux-x64-1.28.3.tgz`, `onnxruntime-linux-aarch64-1.28.3.tgz`)
woanders, nimmt der Bau sie mit `--build-arg ORT_QUELLE=<adresse des
ordners>` oder aus einem lokalen Ordner mit `--build-context
ort-archiv=<ordner>`. In beiden Fällen gilt ein Archiv nur, wenn seine Summe
in `third_party/flutter_onnxruntime/onnxruntime-pruefsummen.txt` steht. Für
die App unter Linux und Windows macht die Umgebungsvariable
`PV_ONNXRUNTIME_QUELLE` dasselbe (Adresse oder `file://` auf einen Ordner).

Starten, die Daten in einem eigenen Volume, nur auf dem eigenen Rechner
erreichbar (davor gehört der Reverse Proxy):

```sh
docker run -d --name photo-vault -p 127.0.0.1:8790:8790 --stop-timeout 120 \
  -e PV_PROXY=privat -e TZ=Europe/Berlin \
  -v photo-vault-daten:/daten photo-vault-server
docker exec -it photo-vault photo_vault_server konto anlegen NAME
```

**Zeitzone:** `TZ` sollte dieselbe sein wie auf den Geräten (oben als
Beispiel `Europe/Berlin`). Ohne sie rechnet der Container in UTC, und
einige Kalenderdaten, die ein Gerät schickt – etwa die Tagesnotiz einer
Reise oder Daten im Stammbaum –, landen am Server einen Tag daneben. Der
Server weist beim Start darauf hin, wenn er in UTC läuft. Mit systemd gilt
die Zeitzone des Rechners.

Der Server läuft im Bild als Benutzer `photovault` (UID 8790). Wer statt
eines Volumes einen Ordner einbindet, gibt ihn diesem Benutzer
(`chown -R 8790:8790 …`). Die Gesundheitsprüfung des Bildes
(`photo_vault_server --lebenszeichen`) fragt `/api/v1/gesundheit` und
meldet den Container krank, wenn der Speicher voll ist oder die Datenbank
kein Schreiben annimmt (siehe „Gesundheit und Benachrichtigungen“). Ein
Beispiel für Docker Compose mit Einstellungen liegt in `beispiele/`.

**Beenden:** Nach `SIGTERM` nimmt der Server nichts Neues mehr an und
wartet bis zu 90 Sekunden auf laufende Anfragen (ein Upload, der gerade
importiert wird, ein Befehl mitten im Schreiben) und auf eine laufende
Sicherung; ein zweites Signal beendet sofort. Docker wartet ohne
`--stop-timeout` (Compose: `stop_grace_period`) nur 10 Sekunden, systemd
120.

## Gesundheit und Benachrichtigungen

`GET /api/v1/gesundheit` sagt, wie es dem Server geht – aus dem Heimnetz
ohne Anmeldung (für Werkzeuge wie Uptime Kuma), sonst nur für Verwalter.
Jeder Bereich hat eine Stufe `ok`, `warnung` oder `fehler`, das Ganze die
schlimmste; bei `fehler` antwortet der Server mit 503, sonst mit 200:

| Bereich | `warnung` | `fehler` |
|---|---|---|
| `speicher` | knapp (`PV_SPEICHER_WARNUNG`) oder nicht messbar | voll (`PV_SPEICHER_MINDEST`): keine Uploads mehr |
| `datenbank` | – | `server.sqlite` oder der Datenordner nehmen kein Schreiben an |
| `sicherung` | noch nicht eingerichtet, 36 Stunden ohne Erfolg | letzter Lauf gescheitert, Ziel nicht eingehängt |
| `aussensicherung` | acht Tage ohne Erfolg | letzter Lauf gescheitert |
| `bibliotheken` | – | eine Bibliothek lässt sich nicht öffnen |
| `umzuege` | ein Umzug vom Rechner liegt seit einem Tag unverändert (mit Konto, Grösse und letzter Änderung) | – |
| `kontingente` | ein Konto belegt 90 % seiner Grenze oder mehr (mit Konto, Belegung und Grenze) | – |
| `geraete` | ein Telefon hat seit `PV_GERAETE_WARNUNG` Tagen keinen Lauf seiner Sicherung ohne Fehler gemeldet (mit Konto, Gerät, zuletzt gesichert, offenen Aufnahmen und Fehler des letzten Laufs) | – |
| `warteschlangen` | – | – (nur Auskunft: Auswertung, Videofassungen, Prüfung von Gastdateien) |

Gründe und Kontonamen stehen nur in der Antwort für Verwalter. Das
Lebenszeichen im Docker-Bild meldet nur `speicher` und `datenbank` als
krank: Eine gescheiterte Sicherung ist kein Grund, den Container
neu zu starten.

**Benachrichtigungen:** Mit `PV_MELDEN_URL` meldet der Server, wenn der
Speicher knapp oder voll wird, die Datenbank kein Schreiben annimmt, eine
Sicherung scheitert oder überfällig ist, eine Bibliothek sich nicht öffnen
lässt, ein Konto nach Fehlversuchen gesperrt wird und wenn ein Kontakt
Zugang zu einem Nachlass verlangt. Er sieht alle fünf Minuten nach; bleibt
es schlecht, kommt die Meldung einmal am Tag wieder, wird es wieder gut,
einmal eine Entwarnung. Ein Telefon, das nicht mehr sichert (`geraete`),
meldet er genau einmal je Ausfall, auch über einen Neustart hinweg; der
nächste Lauf ohne Fehler beendet den Ausfall. Höchstens 30 Meldungen je
Stunde.

```sh
PV_MELDEN_URL=https://ntfy.example.org/photo-vault          # ntfy, Thema als Pfad
PV_MELDEN_URL=https://gotify.example.org/message?token=…    # Gotify
PV_MELDEN_URL=https://hooks.example.org/photo-vault         # JSON an einen Webhook
```

Die Art folgt aus der Adresse (`…/message` ist Gotify, ein Host mit
„ntfy“ im Namen ntfy, sonst ein Webhook), `PV_MELDEN_ART` legt sie
ausdrücklich fest. Ein Webhook bekommt `{quelle, ereignis, stufe, titel,
text, zeit}`. Die Meldungen nennen Konten beim Namen; wer das nicht über
einen fremden Dienst schicken will, nimmt einen eigenen ntfy- oder
Gotify-Server.

## Beschleuniger

Die Modelle rechnen auf der CPU, solange `PV_BESCHLEUNIGER` nichts anderes
sagt:

| Wert | |
|---|---|
| `openvino` | Intel-Grafik über OpenVINO (`openvino:NPU`, `openvino:CPU`, `openvino:GPU.1` … für andere Geräte) |
| `cuda`, `cuda:1` | NVIDIA über CUDA (braucht eine ONNX Runtime mit CUDA und die CUDA-Bibliotheken) |
| `coreml` | nur zum Prüfen auf einem Mac |

**Jedes Modell besteht erst eine Gegenprobe.** Seine ersten drei Läufe
rechnen auf dem Beschleuniger und auf der CPU; nur wenn die Ausgaben
übereinstimmen (Kosinus ≥ 0,9999, Abweichung ≤ 1 %) **und** der
Beschleuniger im besten Lauf nicht langsamer ist (den ersten, in dem er
oft noch übersetzt, nicht gezählt), übernimmt er. Sonst bleibt das Modell
auf der CPU. `GET /api/v1/auswertung` zeigt unter `beschleuniger`, welche
Modelle geprüft, noch in Prüfung oder verworfen sind (mit Grund), und
unter `tempo` die Millisekunden je Lauf auf beiden Seiten. Jedes Ergebnis
vermerkt in der Bibliothek, mit welchem Modell, wo und worauf es gerechnet
wurde.

**Gemessen auf einer Intel Iris Xe** (i9-12900HK, Container mit vier
Kernen und 4 GiB): CLIP rechnet auf der Grafik 30 statt 50 ms, die
Gesichtserkennung 6 statt 10 ms – die Ergebnisse sind dieselben wie auf
der CPU. Texterkennung, Augenprüfung und die Bildbeschreibung sind dort
langsamer oder laden nicht und bleiben auf der CPU. Weil die
Bildbeschreibung den grössten Teil der Zeit braucht, war ein ganzer
Durchgang über 30 Bilder mit der Grafik nur 3 % schneller (100 statt
103 s) und brauchte 1,5 GB mehr Speicher. **Auf einer solchen Grafik ist
die CPU die bessere Wahl** – zumal der Server dann mit derselben Fassung
der ONNX Runtime rechnet wie die App.

**Intel-Grafik mit Docker:** Das Bild mit OpenVINO baut ein eigenes Ziel
(nur amd64):

```sh
docker buildx build -f packages/server/Dockerfile --target openvino \
  --platform linux/amd64 -t photo-vault-server:openvino .
docker run -d --name photo-vault -p 127.0.0.1:8790:8790 --stop-timeout 120 \
  --device /dev/dri --group-add "$(stat -c %g /dev/dri/renderD128)" \
  -e PV_PROXY=privat -e TZ=Europe/Berlin \
  -v photo-vault-daten:/daten photo-vault-server:openvino
```

Es bringt Intels Bau der ONNX Runtime mit OpenVINO mit – den gibt es fertig
nur bis Fassung 1.24.1, die App rechnet mit 1.28.3. Der Server sagt das
beim Start; auf der CPU können Ergebnisse deshalb minimal anders ausfallen
als in der App. OpenVINO übersetzt die Modelle für die Grafik beim ersten
Laden und legt sie unter `<PV_DATEN>/beschleuniger` ab.

**Intel-Grafik mit systemd:** Das Bündel mit OpenVINO baut das Ziel
`paket-openvino` (nur amd64):

```sh
docker buildx build -f packages/server/Dockerfile --target paket-openvino \
  --platform linux/amd64 --output type=local,dest=aus .
```

Eingerichtet wird es wie unter „Einzeldatei mit systemd“, dazu der
Treiber (Ubuntu 26.04; Debian hat ihn nicht), die Gruppe `render` und
eine Ergänzung der Einheit, die dem Server den Render-Knoten zeigt:

```sh
sudo apt install intel-opencl-icd libze-intel-gpu1 libze1
sudo usermod -aG render photovault
sudo mkdir -p /etc/systemd/system/photo-vault-server.service.d
sudo cp /opt/photo-vault-server/systemd/intel-grafik.conf \
  /etc/systemd/system/photo-vault-server.service.d/
```

In `/etc/photo-vault-server.env`:

```
PV_ONNXRUNTIME=/opt/photo-vault-server/lib/openvino/libonnxruntime.so.1.24.1
PV_BESCHLEUNIGER=openvino
```

In einem LXC-Container unter Proxmox reicht der Wirt den Render-Knoten
durch – als `root` auf dem Wirt, mit der Kennung der Gruppe `render` im
Container (`getent group render`, unter Ubuntu 26.04 meist 991):

```sh
pct set <ID> -dev0 /dev/dri/renderD128,gid=991,mode=0660
```

**Die Bildbeschreibung ist empfindlich:** Sie wählt Wort für Wort das
wahrscheinlichste nächste, und schon die Rundung einer anderen Fassung der
ONNX Runtime oder eines anderen Prozessors kann ein Wort kippen – danach
geht der Satz anders weiter. Gemessen an zehn Bildern: Schärfe, CLIP,
Texterkennung und Gesichter waren zwischen Linux und macOS, 1.24.1 und
1.28.3 gleich, die Beschreibung in sechs bis neun Fällen anders
formuliert. Das gilt auch für die Rechenhilfe.

## Rechenhilfe

Ein verbundener Rechner kann für den Server mitrechnen (App:
Einstellungen → Server → „Für den Server mitrechnen“). Solange die App
offen ist, holt er Aufträge für Bildanalyse, Texterkennung und
Bildbeschreibung, rechnet sie mit seinen Modellen und schickt die
Ergebnisse zurück; eingetragen wird auf dem Server, nach denselben Regeln
wie bei seinen eigenen Läufen. Spracherkennung bleibt beim Server.

- **Nie doppelt:** Der Server vergibt jede Aufnahme je Art an höchstens
  einen – an einen Rechner oder an sich selbst. Ein Auftrag gilt zehn
  Minuten; wird ein Rechner zugeklappt, nimmt danach ein anderer ihn.
- **Was ein Rechner nicht rechnen kann** (Datei nicht lesbar, Modell
  fehlt), gibt er zurück; dann rechnet es der Server, und kein Rechner
  bekommt es wieder, bis der Server neu startet.
- **Geprüft wird, was ankommt:** Länge und Werte der Einbettung, Lage der
  Gesichter, Grösse der Ausschnitte und Texte. Was nicht passt, lehnt der
  Server ab.
- Die Kopie auf dem Rechner wächst dabei nicht: Fehlt dort eine Datei,
  holt er sie in eine Zwischenablage und löscht sie nach dem Rechnen.
- Was auf den Ergebnissen aufbaut (Schlagwörter, Wiedererkennung),
  rechnet der Server danach selbst.
- Die Herkunft jedes Ergebnisses nennt den Rechner (z. B.
  `Rechner (macOS)`) statt `Server (Linux)`.

Mit `PV_SELBST_RECHNEN` rechnet der Server nur noch, was dort steht:
`nichts`, oder Stufen mit Komma, z. B.
`PV_SELBST_RECHNEN=schlagwoerter,spracherkennung,wiedererkennung` für
einen schwachen Server, dem die Rechner die Bildmodelle abnehmen. Bekannt
sind `bildanalyse`, `videobilder`, `texterkennung`, `schlagwoerter`,
`tiere`, `bildbeschreibung`, `spracherkennung` und `wiedererkennung`. Was dann kein Rechner übernimmt,
bleibt offen, bis einer kommt.

## Weboberfläche

Unter `/app/` liefert der Server eine Oberfläche für den Browser:
Anmeldung (mit TOTP), Zeitleiste mit Erinnerungen, Betrachter mit Angaben,
Suche, Alben, Personen, Karte, Reisen mit ihren Aktivitäten (samt Route),
Stammbaum und Lebensbaum,
Statistik, Duplikate, Papierkorb, Entwickeln, Mehrfachauswahl, die
Einstellungen der Bibliothek und – für Verwalter – Speicher, Sicherung,
Auswertung und Konten. Sie spricht Deutsch und Englisch (nach dem Browser
oder wie in den Einstellungen gewählt). Die Dateien in `web/` brauchen
keinen Bauschritt und sprechen dieselbe Schnittstelle wie die Apps;
Vorlagenbilder und Schriften des Lebensbaums kommen beim Bau aus den
Assets der App dazu (`web/lebensbaum`, `web/schrift`).

**Bedient wie die Handy-App:** Die Zeitleiste ist nach Monaten und Tagen
gegliedert; ein Klick auf das Datum wählt den ganzen Tag, langes Drücken
und Ziehen (mit der Maus im Auswahlmodus auch ohne Warten) wählt einen
Bereich, am Rand rollt das Raster mit. Zwei Finger bzw. Strg und Mausrad
ändern die Zahl der Spalten (gemerkt je Browser), rechts erscheint beim
Rollen eine Bildlaufleiste, die beim Ziehen den Monat zeigt. Das Blatt der
Auswahl bietet Teilen (wo der Browser Dateien teilen kann), Favorit,
Album, Herunterladen, Papierkorb und eine Reihe der Alben. Im Betrachter
blättert Wischen zur Seite, nach unten wischen schliesst, nach oben zeigt
die Angaben; zwei Finger, Doppeltipp oder Mausrad zoomen. Dazu kommen die
Favoriten (`GET /api/v1/aufnahmen?favoriten=1`) und das Hochladen: Dateien
oder einen ganzen Ordner auswählen oder ins Fenster ziehen, es geht derselbe
tus-Weg (`/api/v1/hochladen`, Stücke zu 8 MB) und derselbe Import wie von
der App. Wie beim Import am Rechner (Issue #524) rechnet der Browser vorher
die SHA-256 jeder Datei und fragt, was schon da ist (`/api/v1/pruefsummen`);
das geht nicht noch einmal über die Leitung. XMP-Beilagen daneben
(`name.xmp`, `name.ext.xmp`) liest der Server (`/api/v1/beilage`), eine
darktable-Bearbeitung darin geht an `/api/v1/darktable`. Ein entpackter
Google-Takeout-Ordner bringt Aufnahmezeit, Ort, Beschreibung, Favorit und
Album mit, nach denselben Regeln wie der Umzug am Rechner. Bei 429 und 5xx
oder ohne Verbindung wartet der Browser wie die App (2, 5, 10, 20, 30 s);
was danach noch scheitert, lädt „Erneut versuchen“ gezielt neu – dort
weiter, wo der Server steht, statt von vorn. Wird das Hochladen geschlossen
oder neu begonnen, gibt der Browser die halben Uploads auf; was sonst liegen
bleibt (Fenster zu, Telefon ohne Netz), räumt der Server nach zwei Tagen
ohne neues Stück weg, bei knappem Speicher nach zwölf Stunden. „Jetzt
ansehen“ zeigt die Fotos des Laufs (`#/hochgeladen`), „In ein Album legen …“
legt sie zusammen ab.

Hat das Konto Regeln oder Kameravorgaben, zeigt der Browser vor dem
Hochladen, was sie mit jeder neuen Datei tun werden (Issue #528). Er liest
dafür keine Aufnahmedaten selbst, sondern schickt Auszüge – Anfang und Ende
jeder Datei, bei MP4, MOV und HEIC die Boxen `moov` und `meta` – an
`/api/v1/importplan`. Der Server legt daraus eine Datei der vollen Länge an
(die Lücken bleiben leer) und rechnet mit denselben Lesern denselben Plan
wie die Rechner-App. Welche Dateien hochgehen, lässt sich dort abwählen. Der
Upload trägt den Regelstand des Plans; hat sich eine Regel inzwischen
geändert, lehnt der Server ab (`pv_import_regeln_geaendert`) und der Browser
fragt neu. Danach zeigt „Beleg“ je Datei, was geschah und welche Regeln
gegriffen haben, auch als CSV. In der Fotokammer und ohne Regeln geht das
Hochladen ohne Vorschau.

**Tastenkürzel** wie am Rechner: Pfeiltasten bewegen einen Rahmen durchs
Raster (mit Umschalt wächst die Auswahl), ⏎ öffnet, F setzt Favoriten,
0–5 Sterne, 6–9 Farbmarken, Entf legt in den Papierkorb; im Betrachter
dazu Leertaste und I für die Angaben. „?“ zeigt die Übersicht.

**Als App installieren:** Safari („Zum Home-Bildschirm“), Chrome und Edge
(„Installieren“) legen die Oberfläche mit eigenem Symbol an und öffnen sie
ohne Adressleiste (`web/manifest.webmanifest`). Einen Service Worker gibt
es nicht: Ohne Server zeigt die Oberfläche ohnehin nichts.

**Entwickeln im Browser** rechnet mit WebGL 2 dieselben Shader wie die App
unter Linux und Windows; Tonkurve und Farbmischer baut der Server
(`GET /api/v1/entwickeln/<id>`). Rohformate und HEIC entwickelt der Browser
aus der Vorschau.

**Spur und Landschaft** wie am Rechner: Eine Aktivität mit GPX-Spur zeigt
die Spur auf der Karte, Kennzahlen und ein Höhenprofil, und „Gelände
ansehen“ öffnet sie in 3D (`web/gelaende.js` mit MapLibre GL JS 6.11.2 und
mp4-muxer 5.2.2, beide mitgeliefert und erst dann geladen): Wanderkarte,
Strassenkarte oder Luftbild, Wanderwege, Ortsnamen, selbst gerechnete
Höhenlinien, Gipfel/Hütten/Quellen, vier Tageszeiten, der Flug mit Einflug,
Messwerten, Fotos an ihrer Stelle und Abspann, und der Flug als MP4
(WebCodecs; Chrome, Edge, Safari ab 16.4, Firefox ab 130). Höhen von AWS
(Tilezen), Luftbild und Beschriftung von Esri und Wanderwege von Waymarked
Trails holt der **Browser** dafür direkt; die CSP lässt genau diese zu.
Gipfel, Hütten und Quellen fragt dagegen der **Server** bei Overpass
(`GET /api/v1/wanderobjekte`) und merkt sie sich in der Bibliothek, wie der
Rechner.

**Karten über den Server** (Issue #180). Die Karten von OpenStreetMap und
OpenTopoMap holt der Server selbst (`GET /api/v1/karte/…`, in der
Weboberfläche, auf dem Handy und am verbundenen Rechner): mit eigener
Kennung (`PhotoVault-Server/<Fassung>`), höchstens vier Abrufe zugleich und
nur, was ein Gerät anfragt – beim Ansehen und beim Vorladen am Rechner, das
ganze Gegenden um die Fotos holt. Ein Server ohne Weg ins Internet schaltet
es mit `PV_KARTEN=aus` ab (die Geräte holen dann selbst, und der Browser
wird zum Anbieter weitergeleitet); hinter einem
Proxy nimmt er `HTTPS_PROXY`. Er hält jede Kachel so lange vor, wie
der Anbieter sagt, mindestens aber eine Woche, zusammen höchstens 1 GB in
`<PV_DATEN>/kartenkacheln`. Die Anbieter sehen damit nur den Server, nicht
die IP-Adresse von Besuchern und Geräten. Ist der Anbieter nicht
erreichbar, liefert er die letzte Kopie.

**Die Sitzung ist ein Gerät.** Der Browser bekommt ein Token wie die App,
aber in einem Cookie, das nur der Server liest (`HttpOnly`,
`SameSite=Strict`, über HTTPS `Secure`). In der Geräteliste steht es als
„Browser (…)“ und lässt sich dort abmelden; „Passwort neu setzen“ mit
„andere abmelden“ wirft es ebenso hinaus.

**Gegen fremde Seiten** (CSRF) stehen drei Dinge: `SameSite=Strict`,
der Kopf `X-PV-Web`, den jede schreibende Anfrage tragen muss und den eine
fremde Seite nicht setzen kann, und der Abgleich von `Origin` bzw.
`Sec-Fetch-Site` mit der eigenen Adresse. Anfragen mit Geräte-Token sind
davon nicht betroffen.

**Jede Antwort trägt** `X-Content-Type-Options: nosniff`,
`Referrer-Policy: no-referrer`, `X-Frame-Options: DENY`,
`Cross-Origin-Opener-Policy` und `Cross-Origin-Resource-Policy:
same-origin` sowie eine Content-Security-Policy – für die Seite eine, die
nur eigene Skripte und Stile erlaubt, für alles andere `default-src
'none'; sandbox`, damit eine direkt geöffnete JSON- oder Bilddatei
nichts ausführt. JSON wird nie zwischengespeichert (`no-store`). HSTS
setzt der Reverse Proxy.

Hinter einem Reverse Proxy braucht `Secure` die Angabe `PV_PROXY` (nur
einem vertrauten Proxy glaubt der Server `X-Forwarded-Proto: https`).
Die Prüfungen dazu stehen in `test/web_test.dart`.

## Regeln für neue Fotos

Eine Regel legt passende Fotos in ein Album, vergibt Schlagwörter oder macht
sie zu Favoriten: nach Ort (Umkreis), Datumsbereich, Dateiname, Dateiendung
oder KI-Schlagwort. Beim Import greifen Regeln am Server genauso wie am
Rechner, also auch für alles, was das Handy hochlädt. Regeln mit
KI-Schlagwort greifen, sobald die Auswertung das Schlagwort vergeben hat.

Angelegt werden sie am Rechner oder in der Weboberfläche unter
Einstellungen. Dort lässt sich eine Regel auch auf die Fotos anwenden, die
schon da sind; vorher sagt ein Probelauf, wie viele es träfe. Papierkorb und
Gesperrtes bleiben dabei aussen vor.

## Teilen per Link

Ein Album oder eine Auswahl lässt sich als Link teilen (Browser und
Handy-App): mit Ablauf, auf Wunsch mit Passwort, Originale nur mit
Erlaubnis. Wer den Link öffnet, sieht `/teilen/<link>` – Bilder neu
gerechnet ohne Metadaten, Videos als H.264 ohne Metadaten, sonst nichts.
Gesperrte Aufnahmen und der Papierkorb kommen nie mit. Der Link zeigt auf
`PV_OEFFENTLICH`, sonst auf die Adresse, die der vertraute Proxy meldet.

**Gäste können zu einem Album beitragen**, wenn der Link es erlaubt. Ihre
Dateien gehen nicht in die Bibliothek, sondern werden zum Beitrag:

1. Der Server schreibt die Datei in `gaeste/<id>/` der Bibliothek, ohne
   sie zu öffnen (je Datei höchstens 2 GB, je Absender 300 in der Stunde).
2. Ein eigener Prozess (`photo_vault_server gast-pruefen`) dekodiert sie –
   ohne Netz und ohne die Umgebung des Servers, mit Frist – und schreibt
   sie neu: Bilder als JPEG, Videos als H.264. Mit hinüber gehen nur
   Aufnahmezeit, Ort und Kamera. Das Original des Gastes wird gelöscht.
3. Der Besitzer sieht die Beiträge unter Konto und nimmt sie an (dann
   kommen sie in Bibliothek und Album) oder lehnt sie ab.

Gastdecoder benötigen vollständige Betriebssystem-Isolation. Linux verwendet
`bubblewrap` mit eigenem Dateisystem, Prozess-, Benutzer-, Netz- und IPC-Namensraum.
Das Laufzeitsystem und die private Eingangskopie sind nur lesbar; geschrieben
wird ausschließlich in einen privaten Ausgabeordner. Serverdaten werden nicht
eingebunden. Unter macOS gilt ein verweigerndes `sandbox-exec`-Profil mit
gezielten Lese- und Schreibfreigaben. Nicht verfügbare Isolation führt zur
Abweisung des Beitrags. Es gibt keinen ungeschützten Ersatzweg.

Benötigt werden `bubblewrap` und `procps` unter Linux. Die Container enthalten
beide Pakete; der Wirt muss die Namensräume erlauben. Bei verschachtelten
Containern müssen außerdem die private `/proc`-Einbindung und die zugehörigen
Syscalls erlaubt sein. Das Standardprofil von Docker reicht dafür nicht immer
aus; ohne passende Laufzeitkonfiguration bleiben Gastbeiträge gesperrt.
Die systemd-Einheit
führt die dafür erlaubten Namensräume auf; in einem LXC-Container braucht sie
die Ergänzung `lxc.conf` (siehe „Einzeldatei mit systemd“). Die Gastprüfung im Entwicklungsbetrieb
benötigt ein übersetztes Programm: Ein Dart-Skript würde zusätzliche Quell- und
Paketverzeichnisse lesbar machen und wird deshalb abgewiesen.

CPU-Zeit, Dateigröße, offene Dateien und Wandzeit sind begrenzt. Unter Linux
begrenzt zusätzlich `RLIMIT_AS` den virtuellen Adressraum auf 8 GiB. Auf beiden
Systemen überwacht der Elternprozess alle 200 ms den gesamten Prozessbaum
(höchstens 1,5 GiB RSS) und den Ausgabeumfang (2 GiB). Diese Aufsicht lässt ein
kurzes Überschreiten zwischen zwei Messungen zu; für eine harte gemeinsame
Speichergrenze sollte der Server zusätzlich in einer begrenzten cgroup laufen.
Ein Timeout beendet auch die Decoder-Kinder. Die Fehlerausgabe wird auf 16 KiB
begrenzt. Zurückkopiert werden nur reguläre Ergebnisdateien, keine Verweise.

JSON-Anfragen werden bereits vor der Anmeldung begrenzt: Anmeldungen auf
16 KiB, sonstige JSON-Körper auf 8 MiB, insgesamt höchstens 16 gleichzeitig
und 20 Sekunden Lesezeit. Binäre Datei- und tus-Ströme behalten ihre eigenen
Uploadgrenzen. Sync-Befehle sind einzeln auf 6 MiB und 50.000 Vergleichszeilen
begrenzt; der Client bildet daraus Stapel bis 8 MiB. Eine atomare Änderung
wird bei Übergröße vollständig abgewiesen.

## Sicherung aufs NAS

Der Server sichert jede Nacht jede Bibliothek nach `PV_SICHERUNG` –
verschlüsselt (AES-256-GCM) und im Format der automatischen Sicherung der
App, also mit ihr wiederherstellbar. Geschrieben wird nur, was am Ziel
noch fehlt; ein neues, leeres Ziel füllt sich beim nächsten Lauf von
selbst. Gelöscht wird am Ziel nichts aus der Bibliothek, und vom
Datenbankstand bleiben sieben Generationen.

Die Fotokammer wird mitgesichert, in `fotokammer/` neben den Daten: Sie
liegt oft nur auf dem Server, wenn die Karte schon formatiert ist. Das ist
die einzige Stelle, an der am Ziel gelöscht wird: Eine Kopie geht sieben
Tage, nachdem ihr Eintrag die Kammer verlassen hat. Beim Wiederherstellen
kommen diese Fotos in das Album „Fotokammer (wiederhergestellt)“.

**Einrichten:** `PV_SICHERUNG` auf einen Ordner setzen, der auf dem NAS
liegt, dann in der App als Verwalter unter Einstellungen → Server →
„Sicherung einrichten“ eine Passphrase festlegen (mindestens 12 Zeichen,
später nicht änderbar). Ohne sie lässt sich nichts wiederherstellen – sie
gehört nicht auf den Server. Der Server legt dabei eine Kennmarke ins Ziel
(`PHOTOVAULT-SICHERUNGSZIEL.json`) und sichert nur, wenn sie da ist: Ist
das NAS nicht eingehängt, ist der Ordner leer und liegt auf der eigenen
Platte – dorthin zu sichern, füllte sie still. Ein wirklich neues Ziel
nimmt „Ziel neu einrichten“ an.

Damit der Server nachts ohne Passphrase sichern kann, liegt der Schlüssel
zusätzlich mit `server.schluessel` verschlüsselt im Datenordner. Den Stand
sehen Verwalter in der App; ein gescheiterter Lauf, eine fehlende
Kennmarke oder 36 Stunden ohne Erfolg erscheinen als Warnung.

**Serverdaten:** Jeder Lauf sichert auch die Konten, Geräte, Freigaben
und Passkeys (`server.sqlite`) und `server.schluessel`, ohne den die
TOTP-Einrichtungen und Freigabe-Links nicht lesbar sind. Sie liegen in
`PhotoVault-Server/` neben den Ordnern der Konten, verschlüsselt mit dem
Schlüssel der Sicherung; zum Öffnen genügt die Passphrase. Die Datenbank
wird mit `VACUUM INTO` kopiert, also vollständig, auch während der Server
schreibt. Jede Kopie wird vor dem Ablegen geprüft (`quick_check`, danach
vollständig entschlüsselt und mit der Prüfsumme verglichen). Es bleiben
sieben Stände.

**Wiederherstellen:** In der Desktop-App eine neue, leere Bibliothek
öffnen, unter Einstellungen → Sicherung „Wiederherstellen“ den Ordner
`<Konto>_<Kennung>/PhotoVault-AutoBackup` auf dem NAS wählen und die
Passphrase eingeben. Soll die Bibliothek wieder auf den Server, danach
„Diese Bibliothek auf den Server umziehen“.

Ist der Datenordner des Servers verloren, kommen zuerst die Serverdaten
zurück, dann melden sich alle mit ihren bisherigen Passwörtern, Passkeys
und TOTP-Codes an:

```sh
photo_vault_server sicherung liste                 # die Stände, der jüngste zuerst
photo_vault_server sicherung zurueckspielen        # nur prüfen (fragt die Passphrase)
photo_vault_server sicherung zurueckspielen --ausfuehren   # Server vorher anhalten
```

Ohne `--ausfuehren` prüft der Befehl den jüngsten Stand (oder den
genannten) vollständig und ändert nichts. Mit `--ausfuehren` legt er
`server.sqlite`, `server.schluessel` und `sicherung-schluessel.json` nach
`vor-wiederherstellung-<Zeit>/` im Datenordner und spielt den Stand
zurück; die nächtliche Sicherung läuft danach ohne neues Einrichten
weiter. Ein Server, der den Datenordner noch nutzt, wird erkannt (über
eine Dateisperre auf `server.lauf`), dann geschieht nichts. Die Sicherung
kommt aus `PV_SICHERUNG` oder mit `--von=ORDNER` von woanders, etwa aus
einem Download vom Speicher ausser Haus. Unter Docker den Container
anhalten und den Befehl in einem eigenen ausführen, mit demselben Volume
und dem Ziel der Sicherung:

```sh
docker stop photo-vault
docker run --rm -it -v photo-vault-daten:/daten -v /mnt/sicherung:/sicherung \
  -e PV_SICHERUNG=/sicherung photo-vault-server sicherung zurueckspielen --ausfuehren
docker start photo-vault
```

War der Schlüssel ein anderer, muss die Sicherung ausser Haus neu
eingerichtet werden; der Befehl sagt es dann.

**Ausser Haus:** Ein Brand oder Einbruch trifft Server und NAS zugleich.
Darum kann der Server die fertige Sicherung zusätzlich zu einem Speicher
ausser Haus bringen, nach S3 (Amazon, Backblaze B2, Hetzner, Wasabi, MinIO)
oder WebDAV (Nextcloud, Synology, Storage Box). Eingerichtet wird das in der
Weboberfläche als Verwalter unter Konto → „Sicherung ausser Haus“; es braucht
zuerst die Sicherung aufs NAS.

Übertragen wird, was die Sicherung geschrieben hat, also Fotos, Datenbank
und Beilage verschlüsselt und Dateinamen als HMAC. Der Anbieter sieht weder
Fotos noch Dateinamen, wohl aber die Grösse und Anzahl der Dateien und die
Namen der Konto-Ordner. Der Lauf beginnt nach jeder nächtlichen Sicherung,
überträgt nur, was fehlt oder sich geändert hat, und macht nach einem Abbruch
dort weiter; der erste darf also Tage dauern. Danach kommen Stichproben
zurück und werden mit dem Original verglichen. Fotos werden am Ziel nie
gelöscht, nur Generationen der Datenbank, die es auch daheim nicht mehr gibt.
Die Zugangsdaten liegen mit `server.schluessel` verschlüsselt im
Datenordner, in `aussensicherung.json`.

Zum Wiederherstellen genügen der Speicher und die Passphrase: den Ordner
`<Konto>_<Kennung>/PhotoVault-AutoBackup` mit einem beliebigen Werkzeug
herunterladen (rclone, Cyberduck) und in der App wie oben öffnen, die
Serverdaten aus `PhotoVault-Server/` mit
`sicherung zurueckspielen --von=ORDNER`.

**Mit systemd** braucht das Ziel ein `ReadWritePaths=` (die Einheit
schützt das Dateisystem sonst gegen Schreiben):

```sh
sudo systemctl edit photo-vault-server   # [Service] ReadWritePaths=/mnt/sicherung
```

**SMB-Freigabe in einem LXC-Container unter Proxmox:** Ein
unprivilegierter Container kann SMB nicht selbst einhängen. Der Wirt
hängt die Freigabe ein und reicht den Ordner durch; `uid`/`gid` sind die
des Benutzers `photovault` im Container plus 100000 (`id photovault`):

```sh
# als root auf dem Wirt
mkdir -p /mnt/pv-sicherung
install -m 600 /dev/null /root/.smb-pv-sicherung   # username=…, password=…
echo '//NAS/Freigabe /mnt/pv-sicherung cifs credentials=/root/.smb-pv-sicherung,uid=100999,gid=100988,file_mode=0660,dir_mode=0770,_netdev,nofail 0 0' >> /etc/fstab
mount /mnt/pv-sicherung
pct set <ID> -mp1 /mnt/pv-sicherung,mp=/mnt/sicherung
```

## Einzeldatei mit systemd

Dasselbe Programm als Bündel (`bin/`, `lib/` mit SQLite und ONNX Runtime,
`systemd/`), je Plattform ein tar.gz:

```sh
docker buildx build -f packages/server/Dockerfile --target paket \
  --platform linux/amd64,linux/arm64 --output type=local,dest=aus .
```

Auf dem Server (Debian 12 und neuer, Ubuntu 22.04 und neuer):

```sh
sudo apt install ffmpeg libheif-examples libheif-plugin-libde265 libraw-bin \
  libvips-tools libjxl-tools bubblewrap procps
sudo tar -xzf photo-vault-server-linux-amd64.tar.gz -C /opt
sudo useradd --system --user-group --home-dir /var/lib/photo-vault-server \
  --shell /usr/sbin/nologin photovault
sudo cp /opt/photo-vault-server/systemd/photo-vault-server.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now photo-vault-server
sudo -u photovault env PV_DATEN=/var/lib/photo-vault-server \
  /opt/photo-vault-server/bin/photo_vault_server konto anlegen NAME
```

Die Daten liegen unter `/var/lib/photo-vault-server`. Eigene Einstellungen
gehören nach `/etc/photo-vault-server.env` (eine `NAME=wert`-Zeile je
Variable; ein Beispiel liegt als `systemd/photo-vault-server.env.beispiel`
im Bündel). Gibt es `libheif-plugin-libde265` auf einer älteren Fassung
nicht, steckt der HEVC-Dekoder noch in `libheif1` selbst; das Programm
heisst dort `heif-convert` statt `heif-dec`, der Server kennt beide Namen.

Beim Aktualisieren das Bündel tauschen und die Einheit aus `systemd/` neu
kopieren, wenn sie sich geändert hat (danach `daemon-reload`). Seit 3.49.4
erlaubt sie bubblewrap mehr Namensräume; mit der älteren Einheit weist der
Server Beiträge von Gästen ab. Ob die Gastprüfung bereit ist, steht beim
Start im Protokoll („Dateien von Gästen: isolierte Prüfung bereit“).

**In einem LXC-Container** (etwa unter Proxmox) braucht die Einheit eine
Ergänzung. Dort überdeckt lxcfs Teile von `/proc`, vollständig sichtbar ist
es nur unter `/dev/.lxc/proc`. `PrivateDevices=yes` ersetzt `/dev` und
blendet es aus, und der Kernel verweigert bubblewrap ein eigenes `/proc`:

```sh
sudo mkdir -p /etc/systemd/system/photo-vault-server.service.d
sudo cp /opt/photo-vault-server/systemd/lxc.conf \
  /etc/systemd/system/photo-vault-server.service.d/
sudo systemctl daemon-reload
sudo systemctl restart photo-vault-server
```

Mit `intel-grafik.conf` (siehe „Beschleuniger“) ist sie unnötig – die
schaltet `PrivateDevices` schon ab – und darf nicht zusätzlich liegen, weil
sie die Grafik wieder verbirgt.

## Von Hand

```sh
cd packages/server
dart pub get
PV_DATEN=/pfad/zu/daten PV_ONNXRUNTIME=/pfad/zu/libonnxruntime.so.1.28.3 \
  dart run bin/photo_vault_server.dart
```

Bilder, Videos und Ton liest der Server über dieselben Werkzeuge wie die
App unter Linux: `ffmpeg`/`ffprobe`, `heif-dec` (libheif mit
HEVC-Plugin) und `dcraw_emu`/`raw-identify` (LibRaw). Fehlen sie, gehen
JPEG, PNG und die anderen Formate, die Dart selbst liest, trotzdem.

## Schnittstelle (`/api/v1`, Protokoll 2)

Ohne Token gehen nur `zustand`, `gesundheit` (aus dem Heimnetz) und die
Wege der Anmeldung.

| Anfrage | |
|---|---|
| `GET /zustand` | Lebenszeichen; ob TOTP Pflicht und OIDC eingerichtet ist |
| `GET /gesundheit` | aus dem Heimnetz ohne Token, sonst Verwalter: `{stufe, zeit, bereiche: {speicher, datenbank, sicherung, aussensicherung, bibliotheken, umzuege, kontingente, geraete, warteschlangen}}`; 503 bei `fehler` (siehe „Gesundheit und Benachrichtigungen“) |
| `POST /anmelden` | `{name, passwort, geraet}` → `{token}` oder `{schritt: totp \| totp_einrichten, vorgang, …}` |
| `POST /einrichten` | wie `/anmelden`, legt aber zuerst das erste Konto an – nur aus dem Heimnetz (von aussen immer 403, auch mit Konten) und nur ohne Konto (sonst 409); `zustand` meldet dann `einrichten: true` |
| `POST /anmelden/totp` | `{vorgang, code}` – Code oder Wiederherstellungscode → `{token, geraet}` |
| `GET /anmelden/oidc?geraet&rueckweg&pruefwert&zustand` | im Browser öffnen: weiter zum Anbieter |
| `POST /anmelden/oidc/einloesen` | `{code, pruefer}` → `{token}` (Verknüpfen: mit Token → `{verknuepft}`) |
| `POST /abmelden` | dieses Gerät abmelden |
| `GET /konto` | Name, TOTP, Passwort ja/nein, übrige Wiederherstellungscodes, OIDC |
| `GET /konto/belegung` | was die eigene Bibliothek belegt: `{originale, fassungen, papierkorb, sonstiges, gesamt, belegt, gemessen, grenze?, anteil?, stufe}` |
| `POST /konto/loeschen` | `{passwort, code?}` (ohne Passwort: `{name}`) – das eigene Konto löschen |
| `POST /konto/passwort` | `{alt, neu, code, andereAbmelden?}` |
| `POST /konto/wiederherstellungscodes` | `{passwort, code}` → zehn neue |
| `POST /konto/oidc` | `{rueckweg, pruefwert}` → `{adresse}` zum Verknüpfen |
| `GET /geraete`, `DELETE /geraete/<id>` | angemeldete Geräte, eines abmelden; Telefone, die ihre Sicherung melden, mit `sicherung: {gemeldet, gesichert, offen, fehler, ueberfaellig}` |
| `POST /geraete/stand` | Stand des Abgleichs `{fassung, schema, plattform, offen, erfolgreich}` und/oder das Ende eines Laufs der Sicherung `{sicherung: {offen, fehler?}}` (nur Zähler und ein Kennwort wie `serverVoll`; die Zeit nimmt der Server) |
| `GET /konto/schluessel`, `POST /konto/schluessel`, `DELETE /konto/schluessel/<id>` | API-Schlüssel (siehe [docs/api-schluessel.md](../../docs/api-schluessel.md)) |
| `GET /konten`, `POST /konten` | Verwalter: alle Konten, je Konto die Telefone mit ihrer Sicherung (`sicherung`, wie in `/geraete`); `{name, passwort, verwalter?}` legt eines an |
| `POST /konten/<id>/passwort\|totp-zuruecksetzen\|entsperren`, `DELETE /konten/<id>` | Verwalter: für ein anderes Konto – `{neu}` meldet dessen Geräte ab; Entfernen legt die Bibliothek beiseite |
| `POST /konten/<id>/kontingent` | Verwalter: `{bytes}` setzt die Grenze eines Kontos (auch des eigenen), `null` oder 0 hebt sie auf; die Kontenliste nennt `kontingent` und `belegung` wie `GET /konto/belegung` |
| `DELETE /konten/<id>/umzug` | Verwalter: verwirft den begonnenen Umzug eines Kontos (auch des eigenen) → `{verworfen, bytes}`; die Kontenliste nennt ihn als `umzug: {bytes, dateien, zuletzt}` |
| `GET /abgleich/stand` | wie weit das Protokoll reicht |
| `GET /abgleich/aenderungen?nach=N&warten=25` | geänderte Zeilen seit N (Long-Poll) |
| `POST /abgleich/zeilen` | einzelne Zeilen, wie der Server sie sieht |
| `GET /abgleich/abzug` | die ganze Bibliothek als SQLite-Datei |
| `GET /dateien/<pfad>` | eine Datei der Bibliothek, mit `Range` |
| `PUT /dateien/<pfad>` | abgeleitete Datei eines Geräts ablegen – nur `developed/`, `masks/`, `trimmed/`, `restored/`; erst die Datei, dann der Befehl, der auf sie zeigt (Issue #109) |
| `POST /umzug/beginnen`, `GET /umzug/stand`, `…/umzug/hochladen` (tus), `POST /umzug/abschliessen` | Umzug einer bestehenden Bibliothek; nur in eine leere, sonst 409 `pv_umzug_nicht_leer` (und der begonnene Umzug ist verworfen) |
| `DELETE /umzug` | verwirft den begonnenen Umzug des Kontos → `{verworfen, bytes}` |
| `GET /bibliothek` | Schema, Zahl der Aufnahmen |
| `GET /aufnahmen?anzahl=300&nach=…` | Zeitleiste, neueste zuerst; `weiter` der Antwort ist `nach` der nächsten Seite |
| `GET /ansicht/stand?bisher=…&warten=25` | `{stand}` – kehrt zurück, sobald der Stand von `bisher` abweicht oder die Zeit um ist (höchstens 30 s); damit bleibt die Weboberfläche von selbst aktuell, auch mit den Fotos von Partnern in der eigenen Zeitleiste |
| `GET /aufnahmen/<id>` | alle Angaben einer Aufnahme |
| `GET /aufnahmen/<id>/miniatur\|vorschau\|original` | die Datei, mit `Range` |
| `GET /aufnahmen/<id>/voll` | das Foto in voller Auflösung für den Betrachter: JPEG, PNG, WebP und GIF unverändert, HEIC, RAW und DNG als JPEG in Originalgrösse ohne Angaben, einmal gewandelt und neben der Bibliothek aufgehoben (höchstens 2 GB, `vollbild/`); 422, wenn es sich nicht wandeln lässt (Issue #256) |
| `POST /aufnahmen/<id>/fernsehadresse` | `{art?: "wiedergabe" \| "abspielbar"}` → `{adresse, bis}` – eine Adresse für den Fernseher (Google Cast, AirPlay), der das Video ohne Anmeldung holt: genau dieses eine eigene Video in dieser Fassung, vier Stunden lang, nur im Speicher des Servers; 404 für Fotos und gesperrte Aufnahmen (`funktionen.fernsehen`, Issue #542) |
| `GET /fernsehen/<schluessel>/<art>` | ohne Anmeldung: das Video hinter einer Fernsehadresse, mit `Range` und `cross-origin-resource-policy: cross-origin`; 404, sobald die Adresse abgelaufen, das Gerät abgemeldet oder die Aufnahme gesperrt ist |
| `POST /pruefsummen` | `{pruefsummen: [SHA-256 …]}` → `{vorhanden: {pruefsumme: kennung}}` – was schon da ist (Sicherung der Kamerarolle, Hochladen im Browser) |
| `POST /hauptversion` | `{von: SHA-256, auf: SHA-256}` → `{aufnahme: kennung \| null}` – im Variantenstapel des eigenen Kontos wird die Datei `auf` wieder Hauptversion, wenn gerade `von` oben liegt (die Handy-Sicherung nach einer in Fotos zurückgesetzten Bearbeitung); `null` ohne solchen Stapel, wenn oben inzwischen eine andere Fassung liegt oder eine der beiden gesperrt oder im Papierkorb ist (`funktionen.hauptversion`, Issue #779) |
| `POST /beilage` | `{xmp}` (höchstens 2 MB) → `{angaben, darktable}`: eine XMP-Beilage, gelesen wie beim Import am Rechner; `angaben` ist der Text für das Feld `xmp` der Upload-Metadaten (oder `null`), `darktable`, ob eine darktable-Bearbeitung darin steht (`funktionen.beilage`, Issue #524) |
| `GET /importplan` | `{regelstand, regeln, vorgaben, spaetereRegeln}` – der Stand der Import-Regeln: Mit `regeln` oder `vorgaben` > 0 lohnt eine Vorschau (`funktionen.planvorschau`, Issue #528) |
| `POST /importplan` | `{dateien: [{name, groesse, geaendert?, sha256?, stuecke?: [[ab, base64] …]}]}` (höchstens 100 Dateien, je 16 Stücke, zusammen 5 MB) → `{regelstand, spaetereRegeln, dateien: [{art, datum?, geschaetzt?, regeln?, vorgabe?, alben?, tags?, favorit?, ohneZiel?}]}` – der Import-Plan aus Auszügen, wie die Rechner-App ihn zeigt; `art` ist `neu`, `vorhanden`, `doppelt`, `format`, `beilage` oder `fehler`. 400 bei unbrauchbaren Angaben, 413 bei zu grossen Auszügen, 409 `pv_import_regeln_geaendert`, wenn sich die Regeln während der Prüfung ändern |
| `PUT /sofort?name=…&geaendert=…` | eine ganze Datei als Körper, in einer Anfrage: so schickt iOS Fotos im Hintergrund, wenn die Handy-App nicht läuft (`funktionen.sofort`). → 201 `{ausgang, aufnahme}`, auch für eine Dublette; 422, wenn der Import scheitert |
| `POST /suche/text` | `{text}` → `{vektor, text}` – Suchtext für die Bildsuche eingebettet; 404 ohne Modell |
| `GET /karte/<stil>/<z>/<x>/<y>.png` | eine Kartenkachel, beim Anbieter geholt und vorgehalten (`funktionen.karte`, Issue #180): `osm` bis Stufe 19, `topo` (OpenTopoMap) bis 17; alles andere 404. `cache-control: private, max-age=…` mit der verbleibenden Haltbarkeit (mindestens sieben Tage ab dem Abruf); 502, wenn der Anbieter nicht antwortet und keine ältere Kopie da ist |
| `GET /alben/<id>/aktivitaet`, `GET /geteilt/<id>/aktivitaet` | Kommentare und „Gefällt mir“ eines geteilten Albums, für den Besitzer bzw. einen Empfänger: `{kommentare: [{id, aufnahme?, name, text, angelegt, eigener, loeschbar}], gefaellt: {Aufnahme: {anzahl, ich, namen}}}` (Issue #297) |
| `POST …/kommentare`, `DELETE …/kommentare/<k>`, `PUT\|DELETE …/gefaellt/<aufnahme>` | unter beiden Wegen: `{text, aufnahme?}` schreibt (höchstens 2000 Zeichen); entfernen darf der Schreiber seinen, der Besitzer jeden |
| `GET\|PUT\|DELETE /alben/<id>/regel` | ein Album, das sich selbst füllt: `{personen: [Kennung], alle?, ab?: "JJJJ-MM-TT"}` legt die Regel an und füllt gleich → `{regel, dazu}`; danach alle zehn Minuten. Was der Besitzer herausnimmt, kommt nicht zurück; DELETE lässt liegen, was darin ist (Issue #298) |
| `GET /partner`, `PUT\|DELETE /partner/<konto>` | Partnerfreigabe: `{meine, mitMir}`; PUT mit `{ab?, personen?}` gibt nur frei, was ab dem Tag aufgenommen ist und mindestens eine der Personen zeigt – auch jede einzelne Datei (Issue #293, #299); `mitOrt` (allein geschickt, bleibt die Einschränkung) siehe unten |
| `PUT /alben/<id>/teilungen/<konto>` | `{beitragen, mitOrt?}` teilt ein Album mit einem anderen Konto (Issue #105) |
| Der Ort für andere Konten | Je Albumteilung und Partnerfreigabe `mitOrt` (Vorgabe `false`, auch für ältere Teilungen; Issue #463). Ohne: kein `ort`, keine `stadt` und kein `land` in den Zeilen, dafür `ohneOrt: true`; Bilder ohne GPS, XMP und IPTC im Anhang (`miniatur`, `vorschau`, `ansicht`, `voll`); `original` eines Fotos als JPEG mit Aufnahmezeit und Kamera wie `jpeg`; ein Video nur als Fassung ohne Metadaten (`original` wie `abspielbar`, `wiedergabe` 404, solange sie fehlt). Gilt der Zugang als Nachlasskontakt, kommt der Ort mit |
| `PUT /partner/von/<konto>/zeitleiste` | `{an}` – die Fotos dieses Partners in der eigenen Zeitleiste (`/aufnahmen` in der Vorgabe-Reihenfolge, mit `konto` und `von` an jeder seiner Zeilen, und `/zeitleiste/monate`) |
| `POST /partner/von/<konto>/uebernehmen`, `POST /geteilt/<id>/uebernehmen` | `{aufnahmen: [kennung, …]}` (höchstens 50) – Fotos aus der Partnerfreigabe bzw. einem geteilten Album in die eigene Bibliothek übernehmen: das Original (ohne Ortsfreigabe oder aus einer Privatzone ohne Ort), Aufnahmezeit, Beschreibung, Urheber und Rechte, mit Ortsfreigabe der Ort; die Herkunft steht in `assets.herkunft`. Die Kopie gehört dem eigenen Konto, zählt zu seinem Speicher und bleibt, wenn die Freigabe endet. → `{ergebnisse: [{quelle, aufnahme?, ausgang}]}` mit `imported`, `duplicateSkipped`, `schonDa`, `verborgen`, `wartet` (Video ohne Ort wird noch gewandelt), `fehlt`, `voll` oder `fehler` (Issue #700) |
| `GET /nachlass`, `PUT\|DELETE /nachlass/<konto>`, `POST /nachlass/<konto>/ablehnen` | Nachlasskontakte: wen das Konto benannt hat und für wen es benannt ist (`{kontakte, fuerMich, fristen}`); PUT `{frist}` mit 7, 14, 30 oder 90 Tagen benennt (höchstens fünf), DELETE nimmt samt Zugang zurück (Issue #300) |
| `POST\|DELETE /nachlass/von/<konto>/anfordern` | der Kontakt verlangt Zugang → `{faellig}` oder zieht die Anfrage zurück. Widerspricht der Besitzer nicht bis `faellig`, sieht der Kontakt die Bibliothek wie ein Partner, ohne Einschränkung; nach einem Widerspruch erst eine Woche später wieder |
| `POST /collage` | `{ids, vorlage?, format?, abstand?, ecken?, hintergrund?, vorschau?}`: zwei bis neun eigene Fotos in einer Vorlage (`raster`, `reihe`, `stapel`, `gross_links`, `gross_oben`), Format `quadrat`, `quer`, `hoch` oder `story`. Mit `vorschau` ein kleines JPEG, sonst 201 `{aufnahme}` – ein neues Foto zur Zeit des jüngsten darin (Issue #301) |
| `GET /papierkorb`, `POST /papierkorb/leeren` | was im Papierkorb liegt; `{ids}` oder `{alle: true}` löscht endgültig → `{geloescht, stand}` (Issue #296) |
| `POST /befehle` | Änderungen als Befehle: einzeln `{art, werte}` oder im Stapel `{befehle: [{kennung, art, werte}]}` – jede Kennung höchstens einmal |
| `POST/HEAD/PATCH/DELETE /hochladen…` | Hochladen in Stücken nach tus 1.0.0 |
| `GET /auswertung` | ob ausgewertet wird, Stufe und Fortschritt; der Beschleuniger und seine Gegenproben |
| `GET /sicherung` | Verwalter: `{stufe: aus \| nichtEingerichtet \| zielFehlt \| fehler \| veraltet \| ok, ziel, laeuft, naechster, letzterErfolg, konten: [{konto, dateien, neu, fehlgeschlagen}]}` |
| `POST /sicherung/einrichten`, `/sicherung/ziel`, `/sicherung/jetzt` | Verwalter: `{passphrase}` einmalig; neues Ziel annehmen; sofort sichern |
| `GET /speicher` | `{stufe: ausreichend \| knapp \| voll \| unbekannt, gesamt, frei, belegt}` – bei `voll` antworten Hochladen und Umzug mit 507; hat das Konto eine Grenze, dazu `konto` wie `GET /konto/belegung` |
| `GET /heimnetz` | `{adresse, fingerabdruck}` – wo die Geräte den Server im Heimnetz finden und der SHA-256 seines Zertifikats dort; `{}` ohne `PV_HEIMADRESSE` (siehe „Heimnetz“) |
| `POST /rechnen/auftraege` | `{arten, teile?, anzahl?}` → `{auftraege: [{id, art, aufnahme, datei, teile?, deutsch?}], gueltig}` – Arbeit für einen Rechner (Rechenhilfe) |
| `POST /rechnen/ergebnis` | `{auftrag, ergebnis}` – trägt ein; 409, wenn der Auftrag abgelaufen oder fremd ist, 400 bei unbrauchbaren Werten |
| `POST /rechnen/zurueck` | `{auftrag, auslassen?}` – ohne Ergebnis zurück; mit `auslassen` rechnet es der Server |
| `POST /auswertung` | einen Durchgang sofort anstossen |
| `GET /kammer` | `{eintraege: [{id, name, groesse, datum, art, kamera?, modell?, breite?, hoehe?}], anzahl, bytes}` – die Fotokammer: hochgeladen, aber noch nicht in der Bibliothek |
| `GET /kammer/<id>/miniatur`, `GET /kammer/<id>/vorschau` | JPEG; 404 ohne Wandler |
| `GET /kammer/<id>/vollbild` | Foto in voller Auflösung; was sich direkt anzeigen lässt, unverändert, sonst als JPEG; 422, wenn es sich nicht wandeln lässt |
| `POST /kammer/freigeben` | `{ids, ziel?: {album?, schlagwoerter?, breite?, laenge?}}` → `{ergebnisse: [{id, ausgang, aufnahme?, fehler?}]}` – in die Bibliothek, wie ein gewöhnlicher Upload; wenige auf einmal schicken. Das Album wird nach dem Namen gesucht und angelegt, wenn es fehlt; den Ort bekommen nur Fotos ohne eigenen (`funktionen.fotokammer` ≥ 4) |
| `POST /kammer/sichten` | `{ids, sterne?, abgelehnt?}` → `{geaendert}` – das Urteil beim Sichten; `GET /kammer` trägt es als `sterne` und `abgelehnt`, die Sterne gehen beim Freigeben mit (`funktionen.fotokammer` ≥ 3) |
| `PUT /darktable/<id>` | Körper: die XMP-Datei einer darktable-Bearbeitung → 202. Der Server rendert sie mit `darktable-cli` und trägt das Ergebnis als Entwicklung ein. 501 ohne das Programm (`funktionen.darktable`), 422 ohne `darktable:history` |
| `GET /darktable/<id>` | `{stand}`: `laeuft`, `fertig`, `fehler` oder `keiner` |
| `POST /kammer/verwerfen` | `{ids}` → `{verworfen}` – endgültig, ohne Papierkorb; kam das Foto aus der Bibliothek, bleibt die Aufnahme im Papierkorb |
| `POST /kammer/aufnehmen` | `{ids}` (Aufnahmen der Bibliothek) → `{ergebnisse: [{aufnahme, ausgang, kammer?, fehler?}]}` – zurück in die Kammer: Die Aufnahme geht in den Papierkorb, die Datei als harter Link in die Kammer; Freigeben holt die Aufnahme samt Alben und Bearbeitungen zurück (`funktionen.fotokammer` ≥ 2) |

Beim Hochladen gehören zu `Upload-Metadata` `filename` und `geaendert`
(Änderungszeit der Datei in Millisekunden – der letzte Anhalt fürs Datum,
wenn die Datei keines trägt). Die Antwort auf das letzte Stück trägt
`Pv-Ausgang` und `Pv-Aufnahme`, bei `failed` ausserdem `Pv-Fehler` (der
Grund, URL-kodiert). Mit `regelstand` (aus `/api/v1/importplan`) in den
Metadaten rechnet der Server den Plan für die ganze Datei und wendet ihn an;
stimmt der Stand nicht mehr, scheitert der Upload mit
`pv_import_regeln_geaendert`. Die Antwort trägt dann `Pv-Regeln`
(URL-kodiertes JSON: `regeln`, `vorgabe`, `alben`, `tags`, `favorit`,
`ohneZiel`), dasselbe steht in `ergebnis.regeln` des Upload-Stands; ist es zu
lang für einen Kopf, steht es nur dort. Die App versucht einen Upload nach 408, 425, 429,
500, 502, 503, 504 oder ohne Verbindung bis zu fünfmal neu und macht dort
weiter, wo der Server steht.

Mit `kammer` = `1` in den Metadaten landet die Datei in der Fotokammer des
Kontos (`<Bibliothek>/fotokammer/<Kennung>/`) statt in der Bibliothek; die
Antwort trägt dann `Pv-Ausgang: kammer` und `Pv-Kammer`. Was Bibliothek
oder Kammer schon haben, meldet sie als `duplicateSkipped`. Ob ein Server
das kann, steht in `funktionen.fotokammer`.

## Prüfen

```sh
dart analyze
dart test
```

`test/oidc_test.dart` spielt den Anbieter selbst. `test/onnx_ffi_test.dart`
läuft nur mit `PV_ONNXRUNTIME`. Ob die Modelle
über FFI dasselbe rechnen wie die App über das Plugin, prüft
`tool/abdruck_ffi.dart` (Aufruf im Kopf der Datei).
