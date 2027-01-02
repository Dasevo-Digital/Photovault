# Photo Vault

**Deine Fotobibliothek bleibt unter deiner Kontrolle.** Eine eigenständige
Foto- und Videoverwaltung für **macOS, Linux und Windows** – mit
Gesichtserkennung, Bildsuche in natürlicher Sprache und RAW-Entwicklung.
Ohne weitere Einrichtung arbeitet sie vollständig mit einer lokalen
Bibliothek; wahlweise lässt sie sich mit einem selbst betriebenen Photo Vault
Server verbinden.

Inspiriert von Immich, digiKam und Lightroom. Im lokalen Betrieb ist kein
Konto nötig: Die Datenbank ist eine SQLite-Datei, die Fotos liegen als normale
Dateien daneben, und sämtliche KI-Funktionen laufen über quelloffene Modelle
auf dem eigenen Rechner. Ausgeliefert wird kein einziges Modell mit. Nur wer
den optionalen eigenen Server einrichtet und eine Bibliothek damit verbindet,
überträgt deren Inhalte dorthin.

```
Lokal ohne Konto · Keine Telemetrie · Eigener Server nur auf Wunsch
```

Im lokalen Betrieb entstehen Netzwerkaufrufe beim ausdrücklich angestoßenen
Download von KI-Modellen und Geodaten, beim Laden von Karten- und
Geländedaten, bei der Abfrage von Wanderobjekten sowie bei einer manuell
gestarteten Aktualisierungsprüfung. Diese Abrufe übertragen keine Fotos oder
Kontodaten. Im optionalen Serverbetrieb werden dagegen Bibliotheksinhalte,
Änderungen und Kontodaten an den selbst gewählten Server übertragen. Alle
Fälle und die dabei beteiligten Stellen beschreiben die
Datenschutzinformationen auf [Deutsch](docs/datenschutz.md) und
[Englisch](docs/privacy.md).

## Optionaler eigener Server

Der mitgelieferte [Photo Vault Server](packages/server/README.md) ist kein
Dienst des Herausgebers. Wer ihn selbst betreibt, kann eine Bibliothek dorthin
umziehen und sie zwischen Desktop, Handy und Browser abgleichen. Der Server
speichert dann die Originale und die Datenbank, führt auf Wunsch die
Bildauswertung aus und verwaltet Konten, Geräte, Freigaben und Sicherungen.
Ein verbundener Rechner kann dem Server ausdrücklich als Rechenhilfe dienen;
dabei lädt er die zu bearbeitenden Aufnahmen und sendet die Ergebnisse zurück.

Die [Handy-App](apps/mobil/README.md) setzt einen solchen Server voraus. Sie
hält eine lokale Kopie der Datenbank und ausgewählter Medien, lädt benötigte
Dateien nach und kann die Kamerarolle auf den Server sichern. Der Server stellt
ausserdem eine Browseroberfläche und freiwillige Gastfreigaben bereit. Für den
Zugang stehen Passwort und TOTP sowie optional ein eigener OIDC-Anbieter zur
Verfügung.

## Bildschirmfotos

| Timeline | Entwickeln |
|---|---|
| ![Timeline nach Monaten gruppiert](docs/screenshots/timeline.png) | ![Entwickeln mit Histogramm und Reglern](docs/screenshots/entwickeln.png) |

| Karte | Personen |
|---|---|
| ![Fotoorte auf der Karte](docs/screenshots/karte.png) | ![Erkannte Personen](docs/screenshots/personen.png) |

Der Stammbaum, in drei seiner sechs Sichten:

![Stammbaum: der Ausschnitt um eine Person, mit berechneten Bezeichnungen](docs/screenshots/stammbaum.png)

Eltern oben, Kinder unten, Geschwister und Partner daneben. Unter jedem
Namen steht, wie die Person zur Mitte gehört – ausgerechnet, nicht
eingetippt. „Adoptivmutter" ist eine eigene Art der Verbindung.

![Sanduhr: vier Generationen aufwärts, drei abwärts, dazu die Seitenlinie](docs/screenshots/stammbaum-sanduhr.png)

Die Sanduhr zeigt Vorfahren und Nachkommen in einem Bild. Mit
eingeschalteter **Seitenlinie** stehen Geschwister daneben und deren
Kinder darunter – so werden auch Neffen, Nichten und Schwäger sichtbar.
Die gestrichelte Linie führt zur Adoptivmutter.

![Verwandte: alle Personen mit ihrer Bezeichnung, von den nächsten zu den entferntesten](docs/screenshots/stammbaum-verwandte.png)

Eingetragen werden nur Eltern, Kinder und Partner. Urgroßvater,
Adoptivmutter, Enkelin und Nichte rechnet die App daraus aus.

Die vier ersten Aufnahmen zeigen ausschließlich **gemeinfreie** Fotos aus
einer Demo-Bibliothek (NASA, National Archives, historische Aufnahmen) –
nie Bilder aus einer echten Sammlung. Auf den drei Stammbaum-Bildern ist
überhaupt kein Foto zu sehen; die gezeigte Familie ist frei erfunden. Wie
beides sichergestellt wird, steht in
[docs/screenshots/](docs/screenshots/).

## Herunterladen

Fertige Fassungen liegen unter [Releases](../../releases) – für alle drei
Plattformen:

| | Paket | Voraussetzung |
|---|---|---|
| **macOS** | Universal Binary, nativ auf Apple Silicon **und** Intel | ab macOS 14.0 |
| **Linux** | Flatpak-Bündel | flatpak |
| **Windows** | Verzeichnis zum Auspacken | Windows 10/11, x64 |

Die macOS-Mindestversion gibt nicht die App vor, sondern das Paket, über
das die KI-Modelle laufen (`flutter_onnxruntime` verlangt macOS 14.0). Der
eigene native Code kommt mit älteren Fassungen zurecht und schaltet
Einzelfunktionen ab, wo eine Schnittstelle fehlt.

### Linux

```bash
flatpak remote-add --if-not-exists --user flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user PhotoVault-*-x86_64.flatpak
flatpak run de.dasevo.photovault
```

Die GNOME-Laufzeit zieht Flatpak beim ersten Mal selbst nach. Das Bündel
bringt alles mit, was die App an Werkzeugen braucht – auch den
HEVC-Dekoder, ohne den HEIC-Fotos unsichtbar blieben und den manche
Distribution nicht mitliefert.

### macOS

Die App ist **nicht von Apple beglaubigt** (das erfordert ein
kostenpflichtiges Entwicklerkonto). macOS blockiert sie deshalb beim ersten
Start. So wird sie trotzdem geöffnet:

1. `Photo Vault.app` nach `/Programme` ziehen
2. Rechtsklick auf die App → **Öffnen** → im Dialog erneut **Öffnen**

Die Anwendung läuft mit **Hardened Runtime** und ignoriert damit
eingeschleuste Bibliotheken – trotz fehlender Beglaubigung.

Nur beim ersten Start nötig. Alternativ im Terminal:

```bash
xattr -dr com.apple.quarantine "/Applications/Photo Vault.app"
```

Wer das nicht möchte, baut die App selbst – siehe
[Aus dem Quellcode bauen](#aus-dem-quellcode-bauen).

### Windows

Archiv auspacken, `photo_vault.exe` starten. Es gibt bewusst kein
Installationspaket – nichts wird in die Registrierung geschrieben, nichts
verteilt sich über das System.

Beim ersten Start meldet sich SmartScreen, weil die Anwendung nicht
signiert ist (auch das erfordert ein kostenpflichtiges Zertifikat). Über
**Weitere Informationen → Trotzdem ausführen** startet sie.

Damit sie im Startmenü auftaucht, liegt `Verknuepfung-anlegen.cmd` bei –
ein Doppelklick genügt. Wird der Ordner später verschoben, muss die
Verknüpfung neu angelegt werden.

Alles, was die App für iPhone-Fotos, RAW und Video braucht, liegt im
Archiv. Windows böte für HEIC zwar eine eigene Schnittstelle an, öffnet
damit aber nur, wer die HEVC-Erweiterung im Store kauft – eine
Fotoverwaltung, die iPhone-Fotos erst nach einem Kauf anzeigt, ist keine.

### Für alle

Zu jedem Release gehört eine `SHA256SUMS.txt`. Prüfsumme des Downloads
vergleichen:

```bash
shasum -a 256 PhotoVault-*-macos-universal.zip   # macOS
sha256sum  PhotoVault-*-x86_64.flatpak           # Linux
certutil -hashfile PhotoVault-*-windows-x64.zip SHA256   :: Windows
```

Die App enthält **keine** KI-Modelle – die lädst du bei Bedarf in den
Einstellungen. Das hält den Download klein und macht nachvollziehbar,
welche Modelle aus welcher Quelle stammen.

## Plattformen

| Plattform | Status |
|---|---|
| macOS | vollständig unterstützt |
| Linux | unterstützt, als Flatpak – vier Entwickeln-Regler fehlen, siehe unten |
| Windows | unterstützt, als Archiv – dieselben vier Regler fehlen |
| iOS / Android | Code läuft grundsätzlich, aber nicht angepasst oder getestet |

**Es gibt keine Neben-Plattform.** Bibliothek, Entwickeln, Gesichter,
Texterkennung, Bildbeschreibung, Objektentfernung, Videoschnitt und
-wiedergabe laufen überall. Wo etwas anders ist, steht es unter
[Bekannte Grenzen](#plattformen) – vollständig, nicht ausgewählt.

Was ausserhalb von macOS anders gelöst ist, steht Phase für Phase in
[docs/plan_linux.md](docs/plan_linux.md) und
[docs/plan_windows.md](docs/plan_windows.md) – samt der Messwerte auf
echter Hardware.

## Funktionen

### Bibliothek & Organisation

- **Umzugsassistent** – unter „Importieren → Umzug“ einen entpackten
  Google-Takeout-Export oder dessen ZIP-Teile wählen. JSON- und XMP-Beilagen
  ergänzen Datum, Beschreibung, Sterne, Farbmarke, Schlagwörter, Favoriten,
  GPS und Albumzuordnungen. Vor dem Import zeigt der Plan die Dateiangaben
  und die vorgeschlagenen Ergänzungen; je Aufnahme lassen sie sich abwählen.
  Bei unterschiedlichen Beschreibungen sind beide Quellen sichtbar.
  Kamerakoordinaten bleiben erhalten. Identische Dateien aus mehreren
  Takeout-Alben werden einmal importiert und allen zugehörigen Alben
  zugeordnet. Widersprüchliche oder beschädigte Beilagen werden markiert.
  Bereits vorhandene Fotos bleiben unverändert und erscheinen wie alle
  anderen Ergebnisse in der Importquittung. Lightroom-Sammlungen und
  Entwicklungsschritte werden nicht aus einer Katalogdatei übernommen;
  dafür vorher die gewünschten Metadaten als XMP exportieren.
  Pro Umzug sind höchstens 200.000 Dateien und insgesamt 128 MiB
  JSON-/XMP-Beilagen vorgesehen. Größere Exporte vorher aufteilen.
- **Erinnerungen steuern** – in den Rückblicken Personen, Alben und
  einschließlich ihrer Grenzen ganze Datumszeiträume ausschließen. Das
  gilt auch für gemerkte Erinnerungen, Familientage, schönste Reisen und
  Jahresrückblicke einschließlich ihrer Zahlen. Die Fotos bleiben in der
  Bibliothek. Ausschlüsse werden mit verbundenen Geräten abgeglichen;
  geöffnete Rückblicke laden bei Änderungen neu. Die Weboberfläche bietet
  dieselbe Auswahl unter „Einstellungen“. Unlesbare Ausschlüsse geben
  Rückblicke nicht frei und lassen sich nach einem Hinweis neu speichern.
- **Beschriftungsvorschläge** – Empfänger eines mit Konten geteilten Albums
  schlagen pro Foto einen Ort, ein ungefähres Aufnahmejahr oder den Namen
  eines markierten Gesichts vor. Der Besitzer sieht die bisherigen Angaben
  und entscheidet über jeden Vorschlag. Hat sich das Foto während der
  Prüfung geändert, muss es erneut geprüft werden; gleichnamige Personen
  erfordern eine eindeutige Auswahl. Vorschläge, Verfasser, Zeitpunkte und
  Entscheidungen bleiben im Verlauf erhalten. Empfänger sehen ihren
  eigenen Verlauf. Entfernte oder gesperrte Fotos und entzogene Freigaben
  gewähren keinen Zugriff. Die Funktion benötigt einen aktuellen eigenen
  Server und steht in Desktop-, Mobil- und Weboberfläche zur Verfügung.
  Gesperrte Metadaten nehmen den Verlauf verschlüsselt mit; Sicherung und
  Wiederherstellung erhalten Verlauf und Erinnerungsfilter.

- **Timeline** – alle Fotos/Videos chronologisch nach Monat gruppiert, mit
  Scrubber zum schnellen Springen
- **Entdecken** – Einstiegsseite mit Personen, Orten, zuletzt hinzugefügten
  Alben/Fotos und einem **Rückblick**. Der fragt zuerst nach dem
  Kalendertag („heute vor X Jahren") und, wenn der nichts hergibt, nach
  dem Monat („im September vor 13 Jahren") – genauso wahr, und ohne eine
  Behauptung über den Tag. An einer gewachsenen Bibliothek trifft die
  Tagesfrage nur an 261 von 365 Tagen etwas; an den übrigen verschwand der
  Abschnitt früher wortlos. Aufnahmen mit einem Zeitstempel auf voller
  Stunde bleiben draussen: Das trifft der Zufall zweimal je Bibliothek,
  ein Einlesevorgang ohne Uhrzeit dagegen tausendfach – und „vor 20
  Jahren, an genau diesem Tag" wäre dann für jedes davon gelogen
- **Familientage** – oben in Entdecken: Geburtstage, Todestage und
  Hochzeitstage aus dem Stammbaum, heute und in den nächsten sieben
  Tagen, mit den Fotos der Menschen darunter („Oma wäre heute 100
  geworden"). Gedenktage, die über hundert Jahre zurückliegen, nur wenn
  sie rund sind
- **Rückblick und Jahresrückblick als Video** – jede Gruppe im Rückblick
  und die besten Fotos eines Jahres lassen sich als Diashow speichern:
  Titelkarte, langsamer Zoom und Schwenk, Überblendungen, MP4 in Full
  HD. Der **Jahresrückblick** („Dein Jahr …") zeigt dazu Fotos, Tage,
  Länder, den stärksten Monat, wer am häufigsten dabei war und die
  Reisen; die Auswahl gibt zuerst jedem Monat sein bestes Foto.
  Auf Wunsch läuft ein eigenes Musikstück darunter: wiederholt, wenn es
  kürzer ist, auf die Länge des Videos geschnitten, eine Sekunde ein- und
  drei Sekunden ausgeblendet (macOS über AVFoundation, sonst ffmpeg).
- **Erinnerungen** – eine eigene Seite unter „Entdecken“: die Rückblicke
  der letzten vierzehn Tage (nicht nur des heutigen), gemerkte
  Erinnerungen und die Reisen mit den meisten Lieblingsfotos (Favorit
  oder ab vier Sternen). Eine gemerkte Erinnerung hält ihre Auswahl fest
  und bleibt, bis man sie wieder vergisst; jede lässt sich als Video
  speichern.
- **Kalender** – Jahresübersicht mit Titelbild und Foto-/Videoanzahl je Jahr
- **Fotos im Kartenausschnitt** – ein Knopf über der flachen Karte
  stellt die Fotos des gerade sichtbaren Ausschnitts als Liste daneben
  (schmal: darunter), jüngstes zuerst. Die Liste folgt der Karte, sobald
  sie eine Viertelsekunde stillsteht, und rechnet auch über die
  Datumsgrenze hinweg richtig.
- **Karte** – Fotos mit GPS-Daten auf einer Karte (OpenStreetMap-Kacheln)
  oder wahlweise auf einem interaktiven 3D-Globus. Die dunkle Karte
  zeichnet dieselben OpenStreetMap-Kacheln umgefärbt – **ohne Anmeldung
  und ohne Schlüssel**; wer den feineren CARTO-Schnitt möchte, trägt
  unter *Einstellungen → Karte* einen eigenen Schlüssel ein
  (kostenlos und ohne Konto). Ausgeliefert wird keiner: Ein Schlüssel im
  Quelltext wäre für jeden lesbar, der das Verzeichnis öffnet. Ist die
  Bibliothek mit einem Server verbunden, kommen die Kacheln von
  OpenStreetMap und OpenTopoMap über ihn; die Kartendienste sehen dann
  nur den Server. Dazu
  lokale Umkehr-Geokodierung; lokale Umkehr-Geokodierung
  (GPS → Stadt/Land) über den offenen GeoNames-Datensatz, komplett offline.
  Dicht beieinanderliegende Fotos werden zoomabhängig zu einem Marker
  zusammengefasst und rücken beim Hineinzoomen wieder auseinander. Beide
  Ansichten haben Zoomknöpfe; wo die Plattform es hergibt (**macOS und
  Windows**) auch einen Knopf auf den eigenen Standort – einmalig
  abgefragt, nur angezeigt, nicht gespeichert. Gemessen: macOS ±35 m,
  Windows ±19 m bei 15 m tatsächlicher Abweichung. Unter Linux fehlt der
  Knopf mit Absicht, siehe `docs/ortung.md`
- **Statistiken** – Anzahl Medien, Speicherplatz, Fotos/Videos pro Jahr,
  Saisonalität pro Monat, häufigste Kameras
- **Import** – Mehrfachauswahl über den nativen Dateidialog oder direkt von
  einer erkannten Kamera/SD-Karte (DCIM-Ordner); Duplikate werden per
  SHA-256-Prüfsumme automatisch übersprungen. **Kamera-Presets** legen pro
  Kamera-Modell automatisch Album/Tags/Favorit-Status beim Import fest
  (digiKam-Stil)
- **Urheber und Copyright** – eine Vorlage in den Einstellungen (etwa
  „© {jahr} Name“, je Kamera abweichend über die Kamera-Presets) füllt beim
  Import, was weder die Datei (EXIF `Artist`/`Copyright`, XMP
  `dc:creator`/`dc:rights`) noch ihre XMP-Beilage nennt; vorhandene Angaben
  bleiben. Exportierte Fotos und XMP-Beilagen tragen die Angaben mit, der
  Export ohne Metadaten nicht
- **Fotokammer** – mit einem Server wahlweise „Erst in die Fotokammer“
  importieren (am Rechner und beim Hochladen im Browser): Die Fotos liegen
  dann schon auf dem Server, erscheinen aber nirgends, bis man sie sichtet
  und freigibt oder verwirft. Schon importierte Fotos lassen sich aus der
  Zeitleiste zurück in die Kammer legen; Freigeben holt sie dann samt Alben,
  Bewertungen und Bearbeitungen zurück
- **Alben & gespeicherte Suchen** – klassische Alben sowie "Intelligente
  Alben", die live die aktuellen Suchfilter statt einer festen Fotoliste
  festhalten
- **Favoriten, Sternebewertung (1–5) & Farbmarkierungen** (Lightroom-Stil),
  einzeln oder als Stapelaktion auf eine Auswahl
- **Angaben übertragen** – Bewertung, Farbmarkierung, Favorit, die von Hand
  vergebenen Schlagwörter, Beschreibung, Aufnahmezeit und Ort eines Fotos
  kopieren und auf eine Auswahl übertragen, je Angabe abwählbar
  (Auswahlleiste und Kontextmenü im Vollbild). Schlagwörter kommen hinzu,
  der Rest wird ersetzt; „Rückgängig“ stellt jedes Foto für sich wieder
  her
- **Mehrere Fotos auf einmal verorten** – in „Metadaten bearbeiten“ über
  Ortssuche oder Karte, mit „Rückgängig“
- **Rückgängig für Stapelaktionen** – nach Favorit, Bewertung, Farbe,
  Schlagwort oder Album auf einer Auswahl steht eine Meldung mit
  „Rückgängig". Zurück kommt der Zustand je Foto, nicht ein gemeinsamer
  Wert
- **Tags & Volltextsuche** über Dateiname, Beschreibung, Tags, erkannten
  Text im Foto (OCR) sowie KI-Bildbeschreibung. Dahinter liegt ein
  FTS5-Index, den drei Auslöser mitführen – die Suche liest also nicht
  jede Zeile durch. Der Auslöser für Änderungen fragt ausdrücklich nach,
  ob sich der Text wirklich geändert hat: `AFTER UPDATE OF spalte` feuert
  sonst, sobald die Spalte in der Anweisung *steht*, und Texterkennung
  wie Bildbeschreibung schreiben sie für die ganze Bibliothek
- **Suche in ganzen Sätzen** – „unscharfe Fotos vom letzten Sommer ohne
  Ort" wird in die passenden Filter übersetzt, **ohne Sprachmodell**: Was
  verstanden wurde, steht als Marke unter dem Feld, und was nicht
  verstanden wurde, bleibt Volltext. Erreicht werden Zeitraum, Personen,
  Orte, Kamera, Bewertung, Farbmarkierung, Medienart, Schärfe, ISO und die
  Herkunft des Datums. Blende und Brennweite bleiben bewusst aussen vor:
  Bei „Blende 2,8" ist nicht entschieden, ob genau 2,8 oder „mindestens so
  offen" gemeint ist, und ein halbverstandener Wert liefert etwas anderes,
  ohne dass man es der Trefferliste ansieht
- **Suche mit „ohne"** – „Anna ohne Bernd", „Berge ohne Strand": Personen
  und Schlagwörter lassen sich ausschliessen, in den Suchoptionen und im
  Satz. Dort nur unmittelbar vor einem bekannten Namen – vor einem
  unbekannten Wort bleibt „ohne" Text
- **Herkunft: aus einer Kamera oder empfangen** – ein Filter in den
  Suchoptionen (und in Sätzen wie „selbst aufgenommen“ oder „WhatsApp“)
  trennt eigene Aufnahmen von Empfangenem. Aus einer Kamera heisst:
  Hersteller und Modell stehen in der Datei, und der Name ist keiner, den
  ein Bote vergibt (WhatsApp, Signal, Telegram) oder ein Bildschirmfoto
  trägt. Ein unverändert per AirDrop geschicktes Foto trägt die Kameradaten
  des Absenders und zählt deshalb als „aus einer Kamera“.
- **Ein geratenes Aufnahmedatum sagt, dass es geraten ist.** Trägt eine
  Datei kein Aufnahmedatum, fällt der Import auf den Zeitstempel der Datei
  zurück – der letzte Ausweg, und nach jedem Kopieren und Zurückholen der
  Zeitpunkt eben dieses Vorgangs. Bisher landete der geratene Wert in
  derselben Spalte wie ein gemessener, und ab da konnte kein Bildschirm
  die beiden unterscheiden: Die Zeitleiste stellte eine halbe Kindheit auf
  einen Abend, und die Serienerkennung fand eine „Serie" mit
  neunhundert Mitgliedern. Ein geschätztes Datum steht jetzt als solches
  im Infoblatt und in der Liste, bleibt aus Erinnerungen und Serien
  heraus und lässt sich gezielt suchen. **Die Marke wird nicht geraten** –
  statt einer SQL-Regel über alles, was auf einer vollen Stunde liegt,
  sieht ein Durchgang in jeder Datei nach
- **Zeitzone aus der Datei** – der Aufnahmezeitpunkt bleibt die Ortszeit
  der Kamera, denn das ist die Zeit, an die man sich erinnert; der Versatz
  sagt nur dazu, in welcher Zone sie galt. Ein geschriebenes `+00:00`
  wird nicht geglaubt, wenn das Foto in einer Zone liegt, die nie UTC+0
  ist – das ist die Werkseinstellung einer nie gestellten Kamera
- **Familienstammbaum** (eigener Menüpunkt, ⌘0) – wer zu wem gehört, als
  eigene Angabe neben den erkannten Gesichtern: Eltern, Kinder und Partner,
  dazu Geburts- und Sterbedatum sowie – nur für die Bezeichnungen –
  optional das Geschlecht. Sechs Sichten auf dieselbe Familie:
  – **Zierbaum**: die unmittelbare Verwandtschaft räumlich angeordnet,
    ein Klick rückt eine Person in die Mitte. Gezeichnet als Baum mit
    sich verjüngenden Ästen, Ranken und dem Familiennamen unten – in
    zwei Farbsätzen (Gold auf Dunkel, Bronze auf Pergament) und mit
    mitgelieferten Schriften (EB Garamond und Great Vibes, beide OFL).
    Die Äste sind keine Verzierung: Jeder ist eine Eltern-Kind-Kante,
    und ein Schwager hängt am Haushalt **seiner** Frau. Lässt sich als
    PDF ausgeben
  – **Fächer**: bis zu vier Generationen Vorfahren als Ringe. Ein Platz im
    Ring hat immer genau einen Nachfolger nach innen – deshalb kann hier
    keine Linie mehrdeutig werden, und deshalb zeigt der Fächer
    ausschließlich Vorfahren. Hinter der letzten belegten Generation steht
    ein Ring gestrichelter Plätze als Einladung, weiterzugehen
  – **Sanduhr**: Vorfahren und Nachkommen über je drei Generationen in
    einem Bild; jeder Vorfahr steht über seinem eigenen Kind. Mit
    zuschaltbarer **Seitenlinie** stehen Geschwister daneben und deren
    Kinder darunter – erst dadurch werden Neffen, Nichten und Schwäger
    hier sichtbar
  – **Nachfahren**: alle Nachkommen als eingerückte Gliederung
  – **Verwandte**: *alle* Verwandten mit ihrer Bezeichnung, sortiert von
    den nächsten zu den entferntesten
  – **Zeitleiste**: eine Zeile je Person auf einer gemeinsamen Achse. Die
    einzige Ansicht, die **Gleichzeitigkeit** zeigt – wer sich überlappte,
    wer sich um wenige Jahre verpasst hat

  Neben leiblichen Eltern lassen sich **Adoptiv- und Pflegeeltern**
  eintragen; sie zählen überall als Eltern, werden gestrichelt gezeichnet
  und eigens benannt. Die Art einer bestehenden Verbindung lässt sich
  nachträglich ändern, ohne sie zu lösen und neu zu legen. Jede Person hat
  einen **Lebenslauf** – Hochzeit, Umzug, Beruf, Ausbildung, jeweils mit
  Datum, Ort und Notiz.

  Gespeichert werden nur Eltern, Kinder und Partner. **Vierzehn weitere
  Grade** lassen sich trotzdem direkt eintragen – Großelternteil,
  Urgroßelternteil, Enkelkind, Urenkelkind, Geschwisterkind,
  Halbgeschwisterkind, Onkel/Tante, Neffe/Nichte, Cousin/Cousine,
  Schwiegerelternteil, Schwiegerkind, Schwager/Schwägerin,
  Stiefelternteil, Stiefkind. Sie werden an der richtigen Zwischenperson
  eingehängt, statt dass man erst dorthin rücken muss; wo die Stelle nicht
  eindeutig ist (wessen Elternteil?), wird gefragt statt geraten. Grade,
  denen noch eine Zwischenperson fehlt, stehen grau da und nennen den
  Grund – ein Cousin braucht zuerst einen Onkel.

  Die Probe darauf ist die Gegenrechnung: Wer einen Neffen einträgt, muss
  hinterher von der Bezeichnungslogik auch als Neffe ausgewiesen werden.
  Für alle vierzehn Grade ist das ein Test.

  Dazu vier Wege nach draußen: **Fotos der Familie** (alle Bilder, auf
  denen jemand aus dem Verwandtschaftsnetz erkannt wurde), **Orte der
  Familie** (dieselben Fotos auf der Karte, eingefärbt nach
  Verwandtschaftsrichtung), eine **Tafel als PDF** zum Aufhängen und ein
  **GEDCOM-Export** (5.5.1). Angehörige lassen sich anlegen, wenn kein
  einziges Foto von ihnen in der Bibliothek liegt
- **Papierkorb** – in den Papierkorb verschieben, ansehen,
  wiederherstellen, endgültig löschen; automatische Leerung nach
  konfigurierbarer Frist. Was nur zusammen mit einer Aufnahme zu sehen
  ist, geht und kommt mit ihr: die Videohälfte eines Live Photos und die
  Varianten hinter einer Hauptversion. Aus einer Serie geht nur das
  gewählte Bild; ein anderes rückt als Titelbild nach. Zu erreichen über *Einstellungen →
  Papierkorb*, neben seiner eigenen Einstellung – wie der gesperrte
  Ordner auch. (Bis Fassung 2.2.1 war der Bildschirm dafür zwar
  vollständig gebaut, aber von keiner Stelle aufgerufen: Gelöschte
  Fotos lagen in einem Behälter, den niemand öffnen konnte.)
- **Integritätsprüfung** – findet fehlende Dateien (Original, Vorschau,
  Thumbnail, Entwicklung, Video-Trim, Restaurierung) und optional per
  Prüfsumme veränderte Originale; verwaiste DB-Einträge lassen sich direkt
  bereinigen, verwaiste **Dateien** ohne DB-Zeile wahlweise einzeln oder
  alle auf einmal

### Orte, Reisen und Familie

- **Weltkarte** – nicht die Fotokarte, sondern die Übersicht: welche Länder
  und Regionen besucht sind, welche geplant. Ein Klick malt das Land aus;
  die Umrisse kommen aus einer mitgelieferten Datei (1,1 MB, aus
  [Natural Earth](https://www.naturalearthdata.com) gebaut), nicht aus dem
  Netz. Die drei Zustände unterscheiden sich nicht nur im Farbton, sondern
  auch im Strichmuster des Randes – sonst wären es für einen
  Rotgrünblinden drei gleiche Flächen.
- **Ort von Hand setzen** – über einen Klick auf die Karte **oder über
  den Namen**: „Goslar" weiss man, 51,9° N / 10,4° O nicht. Für alles, was
  ohne GPS ankommt – eingescannte Bilder, Kameras ohne Empfänger, Fotos
  von anderen Leuten. Gibt es den Namen mehrfach, nennt die Antwort die
  Zahl der übrigen: „Springfield" existiert in den USA über zwanzig Mal,
  und eine Koordinate ohne diesen Hinweis sähe aus wie eine Tatsache.
- **Ort von den Nachbarn erben** – wer die Kamera ohne Empfänger dabei
  hatte, bekommt einen Vorschlag aus den Aufnahmen davor und danach. Der
  Wert liegt nicht im Finden, sondern im **Schweigen**: Gezählt wird, ob
  *alle* Nachbarn im Zeitfenster am selben Ort waren. Wer am selben
  Nachmittag in Hannover und in Hamburg fotografiert hat, bekäme sonst für
  alles dazwischen den Ort, der zeitlich zufällig näher lag. Als Vorschlag
  mit seiner Begründung, nie als stille Eintragung; ein übernommener Ort
  bleibt als geerbt gekennzeichnet
- **Ortsansicht** – ein Bildschirm für Land, Region und Ort, dreimal
  derselbe: Flagge und Zahlen im Kopf, darunter die nächste Ebene zum
  Weiterklicken, darunter die Fotos. Die Liste führt **auch das
  Unbesuchte** – eine Liste, die nur zeigt, wo man war, ist ein Spiegel
  der eigenen Fotos; erst mit den übrigen wird sie eine Landkarte.
- **Globus** – dieselben Punkte auf einer drehbaren Kugel, mit
  Geländeschattierung.
- **Reisen** – **vorgeschlagen statt verlangt**: Die App findet
  zusammenhängende Zeiträume fern von zu Hause selbst und fragt nach, statt
  ein leeres Formular hinzustellen. Dazu ein Reisetagebuch mit Kapiteln je
  Tag und einer Route über die Aufnahmeorte. **Von Hand geht es auch** –
  ein Vorschlag erkennt naturgemäss nur, was Fotos hergeben, und wer eine
  Woche ohne Kamera unterwegs war, soll die Reise trotzdem eintragen
  können. Angegeben wird der Zeitraum, die Bilder darin kommen mit.
  Die Übersicht zeigt Reisen und Aktivitäten als **Kacheln mit
  Titelbild, Zeitraum und Ort** – „Florenz, Toskana, Italien · 4 weitere
  Orte". Der Ort steht dabei nicht an der Reise, sondern an ihren
  Aufnahmen; er wird für alle Einträge in einer einzigen Abfrage
  zusammengelesen, und genannt wird der häufigste. Unverortete Aufnahmen
  verdrängen ihn nicht, und trug keine einen Ort, bleibt die Zeile leer
  statt „Unbekannt" zu behaupten.
- **Aktivitäten** – dasselbe eine Stufe kleiner: Wanderungen, Radtouren,
  Ausflüge, Besichtigungen, Bootsfahrten. Eine Aktivität steht für sich
  und kann zu einer Reise gehören; die Sonntagswanderung vor der Haustür
  braucht keinen Urlaub. Die Art wird nur **nach oben** behauptet – aus der
  Luftlinie zwischen zwei Fotos folgt sauber einzig „schneller als
  25 km/h heisst Fahrzeug"; nach unten wird der harmloseste Fall gewählt.
- **GPX-Spuren** – eine aufgezeichnete Spur bleibt: als Linie über der
  Foto-Route und als **Höhenprofil über der Strecke** (nicht über der Zeit,
  denn dort wird jede Rast eine Ebene und jeder Abstieg eine Wand). Auf-
  und Abstieg werden zweistufig gerechnet – erst geglättet, dann eine
  Schwelle von fünf Metern; die Schwelle allein reicht nicht, weil sie
  gegen den Abstand zweier Messungen wirkt und der beim Rauschen doppelt
  so gross ist wie dessen Ausschlag.
- **Gelände in drei Dimensionen** – zu einer Spur die Landschaft, ein
  **Luftbild** darauf, die Spur darüber. Sie zeigt etwas, das weder Karte
  noch Profil zeigt: *wo im Gelände* der Weg verläuft. Die Fläche zerfällt
  in Blöcke, und jeder holt seine Textur in der Stufe, die zu seiner
  Entfernung passt – nah 0,4 m je Bildpunkt statt der 5,9 m, die eine
  einzige Textur über den ganzen Ausschnitt hergäbe. Darüber lassen sich
  Wanderwege, Strassen und Ortsnamen einzeln zuschalten; **Höhenlinien
  rechnet die App selbst** aus dem Höhengitter (Marching Squares), was
  keinen einzigen Kachelabruf kostet und auf jeder Stufe scharf bleibt.
  Gipfel, Hütten und Quellen stehen als Schilder im Gelände, mit einer
  Sichtprüfung entlang der Blickachse – sonst schwebte ein Gipfelname
  durch den Berg davor. Ohne neue Abhängigkeit gebaut: gezeichnet wird
  mit `Canvas.drawVertices`, die Höhen kommen als freie terrarium-Kacheln
  von AWS Open Data.
- **Kameraflug mit Dramaturgie** – statt selbst zu drehen lässt sich die
  Kamera die Spur entlang fliegen: Sie folgt dem Weg in Blickrichtung,
  Höhe, Tempo und Steigung laufen mit. Der Flug beginnt mit einem Einflug
  aus der Übersicht und endet mit den Zahlen der Tour; unterwegs tauchen
  **die eigenen Fotos an der Stelle auf, an der sie entstanden sind**, und
  blenden wieder weg. Anhalten, Tempo ändern und an jede Stelle springen
  geht während des Flugs.
- **Der Überflug als Video** – zum Weitergeben an Leute, die die App nicht
  haben. Auflösung und Länge werden gefragt, nicht vorgegeben. Höhe, Tempo
  und Steigung stehen dabei **im Bild** und nicht darunter: Was aus der
  App herausgeht, ist die Leinwand und sonst nichts. Jedes Fach ist so
  breit wie die breiteste Fassung, die sein Wert im Lauf dieses Fluges
  annimmt – ein Fach, das mit seinem Inhalt wächst, verschöbe dreissigmal
  in der Sekunde alles rechts davon. Geschrieben wird über AVFoundation
  (macOS) bzw. das mitgelieferte ffmpeg (Linux, Windows), und zwar als
  rohe Bildpunkte durch `stdin` statt über tausend Einzeldateien.
- **Zwei Flugstile** – neben dem Überblick gibt es **„Nah dran"**: Die
  Kamera fliegt tief hinter einem Leuchtpunkt her, der Weg davor leuchtet
  und wird mit der Entfernung dünner, was hinter einem liegt,
  verschwindet. Am Anfang nennt eine Tafel die Tour mit Start, Ziel,
  Länge und Aufstieg, am Ende eine zweite das Ziel mit seiner Höhe; Fotos
  erscheinen als grosse Tafel und blenden nach ein paar Sekunden wieder
  aus. Zum Schluss hebt die Kamera über dem Ziel zum Rundblick ab. Dafür
  lädt die Ansicht drei Kilometer Landschaft um die Spur, überhöht nur
  anderthalbfach, schattiert weich und legt die Linie aufs Gelände statt
  auf die gemessene Höhe. Beim Video ist das Hochformat vorgeschlagen.
- **Familienstammbaum** – fünf Ansichten (Baum, Fächer, Sanduhr,
  Nachfahren, Liste) plus **Zeitleiste** und **Familienstatistik**.
  Adoptiv- und Pflegekanten sind eigene Arten, es gibt eine Kreisprüfung
  und einen Verwandtschaftsrechner. **GEDCOM 5.5.1 in beide Richtungen** –
  wer schon geforscht hat, muss nichts abtippen. Ereignisorte aus dem
  Lebenslauf landen auf Karte und Globus.
- **Standort** – ein Knopf setzt den eigenen Ort, auf allen drei
  Plattformen nativ. Die Genauigkeit kommt dabei aus der Datenbank hinter
  dem Dienst, nicht aus der Bibliothek.

### KI-Funktionen (alle offline, ONNX Runtime)

- **Gesichtserkennung & -clustering** – **YuNet** (Detektion) + **SFace**
  (Embedding), beide aus [OpenCV Zoo](https://github.com/opencv/opencv_zoo)
  (Apache-2.0). Unzugeordnete Gesichter werden per Union-Find-Clustering zu
  Gruppen vorgeschlagen (inkl. Vorschlag, welche bereits benannte Person es
  sein könnte); "Ähnliche mit auswählen" vergleicht jedes unbenannte Gesicht
  gegen das jeweils ähnlichste bereits ausgewählte Referenzgesicht
  (einstellbare Schwelle). Personen lassen sich zusammenführen, falls die
  Erkennung dieselbe reale Person zweimal angelegt hat. Ein einzelnes
  Gesicht lässt sich beiseitelegen; ein **ganzes Foto** lässt sich von der
  Suche ausnehmen – für Bilder, auf denen jeder Durchlauf neue „Gesichter"
  findet: eine Gemäldewand im Hintergrund, ein Zeitungsfoto, ein Plakat.
  Bereits erkannte Gesichter bleiben dabei stehen; die Ausnahme gilt dem
  Suchen, nicht dem Gefundenen.
- **Wiedererkennung nach dem Import** – jedes neu erkannte Gesicht wird
  von selbst mit den benannten Personen verglichen; wer nahe genug liegt,
  wird **vorgeschlagen**, nach Person gebündelt und mit einem Klick je
  Gruppe bestätigt. Zugeordnet wird nichts: Ein falscher Vorschlag, den
  jemand wegklickt, kostet Zeit – einer, den jemand übersieht und
  bestätigt, kostet eine falsche Zuordnung, und die fällt später niemandem
  mehr auf. Verglichen wird gegen die **persönliche** Schwelle jeder
  Person, in der steckt, was aus früheren Zusagen und Absagen gelernt
  wurde. Beiseitegelegte Gesichter bleiben draussen, bis man ausdrücklich
  danach fragt – sie sind entschieden; als eigener Durchgang lohnt es sich
  trotzdem, weil weggelegt wurde, bevor es die heutigen Personen gab
- **KI-Bildsuche** – natürlichsprachige Suche ("Sonnenuntergang am Meer")
  über **CLIP ViT-B/32** (OpenAI-Originalgewichte, MIT-Lizenz)
- **KI-Bildbeschreibung** – automatische (englische) Bildunterschrift pro
  Foto über **Florence-2**, fließt in die Volltextsuche mit ein und wird auf
  Wunsch ins Deutsche übersetzt. Liest dabei auch Schrift im Bild
  (Ladenschilder, Ortstafeln). An 40 echten Fotos gegen den Vorgänger
  ViT-GPT2 beurteilt: 27 statt 11 zutreffende Sätze
- **Gesprochenes in Videos** – die Tonspur jedes Videos über **Whisper
  small** abgehört, durchsuchbar unter „Gesprochenes" und im Info-Blatt zu
  lesen. Rund 100 Sprachen, vollständig auf dem Rechner; Stille und Musik
  ohne Worte werden verworfen statt mit erfundenen Sätzen gefüllt
- **KI-Tagging** – automatisches Zuordnen deutscher Alltagsbegriffe per
  CLIP-Zero-Shot-Klassifikation gegen eine feste Begriffsliste, statt eines
  zusätzlichen dedizierten Tagging-Modells. Der Begriff geht dabei in einer
  Satzschablone („a photo of …") und in einer von Hand geprüften englischen
  Fassung an den Encoder – gemessen der Unterschied zwischen F1 0,16 und
  0,48
- **KI-Objektmasken** – **SAM (Segment Anything) ViT-Base**: Vordergrund-/
  Hintergrund-Punkte setzen, Modell schlägt eine Maske vor, für gezielte
  Anpassungen nur auf einem Bildbereich im Entwickeln-Screen. Ergänzend
  **editierbare Vektor-Masken** (Freihand, Ellipse, Verlauf), die im
  Gegensatz zur KI-Maske später wieder verändert werden können
- **KI-Restaurierung** – **Real-ESRGAN x4** skaliert ein Foto um Faktor 4
  hoch und entrauscht es dabei. Läuft je nach Fotogröße mehrere Minuten und
  deshalb in einer **Hintergrund-Warteschlange**: anstoßen, in der App
  weiterarbeiten, Fortschritt jederzeit einsehbar. Die Warteschlange
  übersteht auch einen App-Neustart; das Original bleibt unverändert
- **Objektentfernung** – **LaMa** füllt eine übermalte Stelle mit dem,
  was dahinter plausibel ist: Mülleimer, Stromleitung, fremder Kopf am
  Bildrand. Der Pinsel arbeitet auf dem Original, das Ergebnis bleibt
  nicht-destruktiv
- **Kratzer und Staub in Scans finden** – im Werkzeug „Objekt
  entfernen“ sucht ein Knopf nach Schäden und legt sie als rote Maske über
  das Bild; ein Radierer nimmt heraus, was kein Schaden ist, und erst
  „Entfernen“ lässt LaMa füllen. Zwei Wege:
  - **Mit dem Modell „Kratzer finden (Old Photos)“** (75 MB, unter
    KI-Modelle): das U-Net aus Microsofts „Bringing Old Photos Back to
    Life“ (MIT), nach ONNX umgewandelt mit `tool/kratzermodell/umwandeln.py`
    – reproduzierbar, dieselbe Prüfsumme bei jedem Lauf. Es findet auch
    geschwungene und breitere Kratzer, Knicke und Risse.
  - **Ohne Modell** sucht ein morphologischer Zylinderhut nach langen,
    geraden Linien und hartem, vereinzeltem Staub.

  Gemessen an 58 grau gemachten Fotos mit je drei bis sechs künstlichen,
  geschwungenen Kratzern und an denselben Fotos ohne Kratzer:

  | | gefunden | davon richtig | Fehlfläche auf sauberen Fotos |
  |---|---:|---:|---:|
  | ohne Modell | 6 % | 22 % | 0,04 % |
  | mit Modell (Schwelle 0,6) | 42 % | 46 % | 0,51 % |

  Das Modell findet siebenmal mehr, markiert auf modernen, unbeschädigten
  Fotos aber auch mehr Kanten – es ist auf alte Abzüge trainiert. Darum
  bleibt es ein Vorschlag mit Radierer.
- **Einfärben** – **DDColor** gibt alten Schwarzweiss-Fotos Farbe. Das
  Modell sagt nur die Farbe voraus, die Helligkeit kommt aus dem Original
  in voller Auflösung – das Foto bleibt so scharf, wie es war. Im
  Bildeditor neben der Objektentfernung
- **Alte Fotos zeitlich einordnen** (Werkzeuge) – für eingescannte und
  undatierte Fotos schätzt die Bildsuche das Jahrzehnt: Der gespeicherte
  Bildvektor wird mit Sätzen wie „a photo taken in the 1960s“ verglichen,
  ohne zusätzliches Modell. Angezeigt wird eine Spanne; ist sie breiter als
  40 Jahre, gilt die Schätzung als zu unsicher und wird nicht angeboten.
  Satzwahl und Schärfe sind an 24 datierten Fotos von 2015 bis 2025
  ausgewählt (Mittel 2005, Spanne 22 Jahre). An echten alten Abzügen mit
  bekanntem Datum ist die Genauigkeit noch nicht gemessen.
- **Serienvergleich** – bei einer Serie stehen dieselben Gesichter
  spaltenweise nebeneinander, statt ganze Fotos zu vergleichen. Auf einem
  Gruppenbild sieht man nicht, wer blinzelt; auf den Ausschnitten sofort.
  Je Kopf die gemessene Schärfe und „Augen offen", und ein Rahmen um die
  Aufnahme mit dem schärfsten Gesicht – ein Vorschlag, keine Entscheidung
- **Geschlossene-Augen-Erkennung** – **OCEC**-Modell markiert beim Sichten
  Fotos, auf denen mindestens ein Gesicht die Augen geschlossen hat –
  hilfreich beim Aussortieren von Blinzlern aus Porträt-/Gruppenserien
- **Sichthilfen in der Vollansicht** – ein **Drittel-Raster** (Taste R)
  liegt genau auf dem Foto, nicht auf dem Fenster samt schwarzer Ränder;
  die **Fokus-Hervorhebung** (Taste P) markiert scharfe Kanten. Beide gibt
  es jetzt in jeder Vollansicht, im Sichtungsmodus zusätzlich als Knöpfe in
  der Hinweisleiste.
- **Unschärfe-Erkennung** – Laplace-basierter Schärfe-Score, z.B. zum
  Aussortieren verwackelter Serienbilder
- **Duplikate & ähnliche Fotos** – gruppiert Fotos mit sehr ähnlichen
  CLIP-Bild-Embeddings; **Serien-/Stapel-Erkennung** gruppiert zusätzlich
  nach visueller Ähnlichkeit UND zeitlicher Nähe (z.B. Serienbilder derselben
  Szene)
- **Modell-Verwaltung in der App** – unter Einstellungen lädst du alle
  benötigten Modelldateien direkt aus offiziellen Open-Source-Quellen
  (GitHub/HuggingFace) herunter. Es wird nichts mit der App selbst
  ausgeliefert; ohne Download laufen alle anderen Funktionen trotzdem
  normal, nur eben ohne die jeweilige KI-Funktion.

### RAW & Bildbearbeitung

- **Erweiterte RAW-Unterstützung** – alle Hersteller-RAW-Formate (nicht nur
  DNG), die macOS über ImageIO/CIRAWFilter beziehungsweise LibRaw unter
  Linux kennt
- **Hintergrund weichzeichnen** – der Regler „Weichzeichnen ← → Schärfe“
  einer Maske zeichnet links der Mitte weich; mit der umgekehrten
  Motivmaske ergibt das künstliche Tiefenschärfe
- **Nicht-destruktive Entwicklung** (Develop-Screen) – Anpassungen
  (Belichtung, Kontrast, Objektivkorrektur über CIRAWFilter, Masken-basierte
  gezielte Korrekturen) werden als Verlauf gespeichert, das Original bleibt
  unverändert; jeder Schritt lässt sich zurückverfolgen. Ausserhalb von
  macOS rechnet derselbe Fragment-Shader, der auch die Live-Vorschau
  zeichnet, das gespeicherte Ergebnis. Die Objektivkorrektur greift dort
  bei Sony-RAW nach den Korrekturdaten, die die Kamera in die Datei
  schreibt (`packages/kern/lib/services/objektivkorrektur.dart`), und bei
  RAW aller Hersteller nach den Objektivprofilen von Lensfun
  (Verzeichnung, Farbquerfehler, Randabdunklung;
  `packages/kern/lib/services/lensfun_datenbank.dart`), sobald sie unter
  Einstellungen → KI-Modelle geladen sind. Am Mac gelten sie nur für
  Objektive, die Core Image nicht selbst kennt. Dazu kommen auf allen
  Systemen, auch im Browser und am Telefon, vier Regler für Verzeichnung,
  Randabdunklung und Farbquerfehler von Hand
- **Tonwertkurve** – Punktkurve mit den Kanälen RGB, R, G und B; Punkte per
  Ziehen setzen und verschieben, langes Drücken entfernt sie. Monotone
  Interpolation nach Fritsch–Carlson, damit die Kurve zwischen zwei Punkten
  nicht überschwingt.
- **Farbmischer** – acht Farbbänder (Rot bis Magenta) mit je Farbton,
  Sättigung und Helligkeit, wie in Lightroom und darktable
- **Histogramm** im Entwickeln-Screen, umschaltbar zwischen **Helligkeit**
  (Luma-gewichtet) und **RGB** (die drei Kanäle additiv überlagert) –
  aktualisiert sich live zu den Reglern
- **Collagen** – zwei bis neun Fotos in einer Vorlage (Raster,
  nebeneinander, untereinander, gross links oder oben), als Quadrat, 3:2,
  2:3 oder 9:16, mit Abstand, runden Ecken und Hintergrundfarbe. Die
  Collage ist ein neues Foto und steht in der Zeitleiste bei ihren Fotos
  (Aufnahmezeit des jüngsten). Am Rechner ohne Server rechnet der Rechner
  selbst, sonst – und im Browser und am Handy – der Server
- **HDR und Panorama zusammenfügen** – in der Mehrfachauswahl unter
  „Zusammenfügen“. Eine Belichtungsreihe (2–9 Fotos) wird nach Mertens,
  Kautz und Van Reeth zu einem Bild verschmolzen, das in Lichtern und
  Schatten mehr Zeichnung hat; eine Reihe aus der Hand wird vorher
  ausgerichtet (Verschiebung und Drehung bis ±2°, auf Bruchteile eines
  Punkts). Ein Schwenk (2–12 Fotos, Reihenfolge beliebig) wird über
  Merkmale, RANSAC und die Drehungen der Kamera zu einem zylindrischen
  Panorama zusammengesetzt, in der Helligkeit angeglichen, weich
  überblendet und auf das grösste volle Rechteck zugeschnitten. Das
  Ergebnis ist ein neues Foto mit Zeit (auch einer Datierung), Zeitzone,
  Kamera und Ort der mittleren Aufnahme, ist von der Gesichtssuche
  ausgenommen und liegt vorn in einem Variantenstapel mit seinen Quellen;
  Alben, Favorit und Sterne aller bisher sichtbaren Quellen ziehen mit.
  Gerechnet wird am Rechner, auch mit Server (das Ergebnis geht wie ein
  Import hinauf); gesperrte Fotos und Videos bleiben aussen vor, auch
  wenn sie erst während des Rechnens gesperrt werden
- **Bildeditor** – Zuschneiden, Drehen, Spiegeln, Geradeziehen,
  Perspektive und Retusche, immer auf dem Original in voller Auflösung
  (HEIC und RAW wandelt das System dafür in voller Grösse). Gespeichert
  wird als JPEG: Das Foto zeigt danach die bearbeitete Fassung, das
  bisherige Original bleibt als Variante im selben Stapel und ist von der
  Gesichtssuche ausgenommen. In einer mit dem Server verbundenen
  Bibliothek ist der Editor noch abgeschaltet.
- **Einzelbild aus einem Video sichern** – im Vollbild hält ein Knopf
  oben rechts das Video an und legt das gezeigte Bild in voller Auflösung
  als eigenes Foto ab. Das Foto bekommt Aufnahmezeit, Ort und Kamera des
  Videos – auf die Sekunde, bei einem zugeschnittenen Video ab dessen
  Schnittanfang gerechnet –, damit es in der Zeitleiste neben dem Video
  steht und nicht beim Tag des Sicherns.
- **Video-Zuschnitt** – nicht-destruktiver Start-/Endpunkt-Schnitt über
  AVFoundation, Ergebnis als separate Datei, Original bleibt erhalten
- **Live Photos** – automatische Verknüpfung von Foto + Video bei
  gleichem Dateinamen; in der Vollbildansicht gedrückt halten spielt das
  Video ab (wie Apples Fotos-App)
- **Motion Photos von Google und Samsung** – diese Kameras hängen das
  Video hinten an das JPEG. Beim Import (und mit der Aufgabe „Live
  Photos“ für den Bestand) wird es herausgelöst, als eigenes Video mit Zeit
  und Ort des Fotos angelegt und verknüpft wie bei einem Live Photo.
  Erkannt am Camera-XMP (`Item:Semantic="MotionPhoto"`), am älteren
  `MicroVideoOffset` oder an Samsungs Kennung `MotionPhoto_Data` – und nur,
  wenn an der Stelle wirklich ein MP4 beginnt. Das Original-JPEG bleibt
  unverändert, das Video liegt danach also zweimal in der Bibliothek.
- **Panorama- & 360°-Fotos** – breite Panoramen werden in der Vollbildansicht
  automatisch bildfüllend gezeigt. Als equirechteckig (360°) erkannte Fotos
  bekommen eine eigene Ansicht mit drei umschaltbaren Modi: **3D-Kugel**
  (Umschauen aus dem Kugelmittelpunkt), **flaches Schwenken** und die
  unveränderte Originalvorschau
- **Videos nehmen an allem teil** – jedes Video bekommt beim Import ein
  Standbild in 2048 Punkten als *Vorschau*, nicht nur als Miniatur. Da
  jede Auswertungsstufe auf die Vorschau schaut, bekommen Videos damit
  Bildbeschreibung, Schlagwörter, Gesichter, Texterkennung und
  KI-Bildsuche – ohne dass eine einzige Stufe etwas von Videos wissen
  muss. Ihr Ort kommt aus dem `moov`-Kasten der Datei.
  **Ab zehn Sekunden Laufzeit reicht ein Standbild nicht** – dann werden
  bis zu fünf über die Länge verteilte Bilder ausgewertet. Bei einem
  Live-Photo-Fetzen von zwei Sekunden ist das eine Bild das ganze Video;
  bei neun Minuten wäre es eine Stichprobe von 0,2 Promille, und wer den
  Hund im Video sucht, fände ihn nur, wenn er zufällig in der ersten
  Sekunde ins Bild lief. Die Bilder werden nicht aufgehoben, und in der
  Suche zählt das **beste** – ein Mittelwert über verschiedene Szenen
  wäre ein Vektor, der zu nichts mehr recht passt
- **Farbraum bleibt erhalten** – Vorschau, Miniatur und Export tragen ihr
  Profil bei sich, **Display P3** dort, wo die Aufnahme mehr als sRGB
  hergibt. Was davon noch offen ist, steht unter
  [Funktionale Grenzen](#funktionale-grenzen)
- **XMP-Sidecar-Export und -Import** – Metadaten (Bewertung, Tags,
  Beschreibung) im Lightroom/darktable/digiKam-kompatiblen Format
  exportieren; beim Einlesen zeigt die App zuerst alle Abweichungen zum
  aktuellen Stand an und übernimmt sie einzeln oder gesammelt

### Sicherheit & Datenschutz

- **Gesperrter Ordner** – PIN-geschützter Bereich mit echter
  Dateiverschlüsselung (AES-256-GCM, Envelope Encryption: ein zufälliger
  Master-Key verschlüsselt die Dateien, der PIN selbst verschlüsselt nur
  diesen Master-Key über Argon2id). Gesperrte, gelöschte Fotos landen in
  einem eigenen, ebenfalls PIN-geschützten Papierkorb – nicht im normalen.
  PIN-Wechsel erfordert keine Neuverschlüsselung aller Dateien.
  Jede verschlüsselte Datei ist zusätzlich als Ganzes gesichert: Jeder Block
  ist an seine laufende Nummer gebunden, ein Abschlussblock hält ihre Anzahl
  fest. Wird eine Datei gekürzt oder werden Blöcke vertauscht, fällt das beim
  Entschlüsseln auf, statt eine stillschweigend verkürzte Datei zu liefern.
  Dateien im vorherigen Format werden unverändert weiter gelesen.
- **Sperren räumt auch die Datenbank auf.** Die Datei zu verschlüsseln
  genügt nicht: Was das Programm aus dem Bild *errechnet* hat, stünde
  sonst weiter im Klartext daneben. Beim Sperren gehen deshalb der
  erkannte Text, die Bildunterschrift, der Bildsuche-Vektor und die
  Schlagwörter der Bilderkennung – alles wird nach dem Entsperren neu
  berechnet. Was **bleibt**, ist ausdrücklich das Eigene: der eigene
  Beschreibungstext, selbst vergebene Schlagwörter und die Zuordnung
  eines Gesichts zu einer Person. Jedes Schlagwort führt dafür seit
  Schema 56 mit, woher es stammt; eine Handvergabe wird nie zur
  KI-Vergabe erklärt, auch dann nicht, wenn die Bilderkennung denselben
  Begriff später vorschlägt.

  **Was bleiben muss, liegt verschlüsselt daneben.** Das Aufnahmedatum,
  der Ort, die Kamera, die Schlagwörter und die Albenzugehörigkeit einer
  gesperrten Aufnahme standen früher weiter im Klartext in
  `library.sqlite` – wer die Datei öffnete, sah nicht das Foto, aber
  alles darüber. Sie liegen jetzt unter `vault_metadata/`, gebunden an
  denselben Schlüssel wie die Bilddatei und an die Kennung der Aufnahme,
  und wandern beim Entsperren zurück. Bestände aus älteren Fassungen
  bleiben lesbar.

  Eines bleibt bewusst liegen: die **Einbettung eines Gesichts**, rund
  512 Byte. Sie ist aus dem Bildinhalt abgeleitet und gehörte nach
  derselben Regel dazu — nur wurde sie aus einem an den Landmarken
  ausgerichteten Ausschnitt berechnet, und die Landmarken stehen nicht in
  der Zeile. Sie zu löschen hiesse, die Wiedererkennung für genau die
  gesperrten Fotos dauerhaft zu verschlechtern.
- **Ausweise und Karten finden** – fotografierte Pässe, Personalausweise,
  Führerscheine und Bankkarten erscheinen als Karte im Gesundheitsbildschirm
  und lassen sich mit einem Knopf in den gesperrten Ordner legen. Erkannt
  wird am erkannten Text, nicht am Bild: an der maschinenlesbaren Zone samt
  Prüfziffern, an einer Kartennummer in Vierergruppen, die die Luhn-Prüfung
  besteht, oder am Aufdruck. Was offen bleiben soll, wird einmal verworfen
  und nicht wieder vorgeschlagen.
- **Datenschutzexport** – ein Export, der die Metadaten abstreift: JPEG
  bis 2048 Bildpunkte, ohne EXIF, GPS oder XMP. Bekannte Gesichter werden
  unkenntlich gemacht, dazu Textzeilen, die Form und Inhalt eines
  Kennzeichens haben (mindestens ein Buchstabe und eine Ziffer, höchstens
  zwölf Zeichen, deutlich breiter als hoch). Beides geschieht **lokal**
  aus bereits gespeicherten Daten; es wird nichts hochgeladen und nichts
  neu analysiert. **Und was sich nicht säubern lässt, geht nicht mit** –
  ein Video kann den Weg über das Neurendern nicht gehen, ein Bild mit
  fehlgeschlagener Umwandlung ebenso wenig. Solche Aufnahmen werden
  ausgelassen und im Ergebnis benannt, statt unverändert mitzugehen.
- **Ein Paket zum Weitergeben** – mehrere Aufnahmen als *eine*
  passwortgeschützte Datei. Verschlüsselt sind nicht nur die Bilder,
  sondern auch die Dateinamen und das Verzeichnis darin; von aussen ist
  nur die Zahl der Einträge zu sehen. Beim Öffnen wird geprüft, bevor
  irgendetwas entpackt wird – erlaubte Einträge, keine Verweise, keine
  Pfade nach draussen, plausible Grösse –, danach jede Aufnahme gegen
  ihre Prüfsumme. Der Klartext liegt nur in einem privaten Ordner und
  wird auch bei einem Fehler wieder entfernt.
- **Hardened Runtime auf macOS** – die Anwendung ignoriert eingeschleuste
  Bibliotheken. Gemessen mit einer eigens gebauten Testbibliothek: ohne die
  Härtung lief fremder Code im Prozess mit, mit ihr nicht mehr. Die Prüfung
  „Library Validation" bleibt dabei aus – sie vergleicht
  Entwickler-Kennungen, und eine ad-hoc signierte Anwendung hat keine; jede
  mitgelieferte Bibliothek gälte als fremd und die Anwendung startete gar
  nicht.
- **Der Linux-Sandkasten lässt eine Menge aussen vor** – neben `~/.ssh`,
  `~/.gnupg` und dem Schlüsselbund auch `~/.var/app` (die Daten aller
  anderen Flatpaks, Passwortspeicher eingeschlossen), `~/.config`,
  `~/.pki`, `~/.aws`, `~/.kube`, `~/.docker` sowie Browser- und
  Mailprofile. Der Grund: Die Programmteile, die hier fremde Dateien
  auspacken – libheif, libde265, LibRaw –, sind ein beliebtes Ziel.
- **Manuelles Cloud-Backup** – kopiert neue Dateien (optional verschlüsselt
  mit einer Passphrase) in einen frei wählbaren Ordner (z.B. deinen
  Dropbox-/Google-Drive-Sync-Ordner) und wieder zurück. Geschrieben wird
  über eine Zwischendatei, damit ein Cloud-Programm nie eine halbfertige
  Datei zu sehen bekommt; passt sie dort nicht hinein (unter Flatpak fasst
  der Zwischenspeicher 789 MiB, Videos sind grösser), wird neben dem Ziel
  geschrieben. Eine Datei, die scheitert, bricht den Lauf nicht ab – sie
  gilt als nicht gesichert und wird gemeldet

### Bedienung

- **Die Menüleiste bleibt stehen.** Die Leiste mit den elf Bereichen gab
  es seit langem – nur legte sich jeder geöffnete Bildschirm über das
  ganze Fenster, weil ein Bildschirmwechsel sich die nächstgelegene Ebene
  sucht und es daneben keine gab. Die Fläche rechts neben der Leiste ist
  jetzt eine eigene Ebene: Alben, Personen, Orte, Reisen, Papierkorb,
  Werkzeuge und Einstellungen öffnen sich **darin**, mitsamt der Anzeige,
  wo man gerade ist. Wer ein Foto ansieht, über eine Wanderung fliegt
  oder ein Bild entwickelt, bekommt weiterhin das ganze Fenster – das
  sind 33 ausdrücklich benannte Stellen, an denen jeder Bildpunkt zählt.
  Ein Bereichswechsel räumt dabei auf, und derselbe Bereich noch einmal
  angetippt schliesst die offene Detailseite.
- **Befehlspalette (⌘K)** – ein Feld, das die Bereiche, Werkzeuge und
  Einstellungen durchsucht, statt sie im Menü zu suchen.
- **Ein Start, der scheitern darf** – ging beim Programmstart etwas
  schief, blieb früher ein Ladekreis stehen, der sich nie drehen würde.
  Jetzt steht dort, was schiefging, und was sich dagegen tun lässt.
- **Zweisprachige Oberfläche – Deutsch und Englisch.** Umschaltbar unter
  Einstellungen → Sprache, wahlweise fest oder der Systemsprache folgend;
  der Wechsel wirkt sofort, ohne Neustart. Datum, Uhrzeit und
  Tausendertrennung richten sich mit. Beim Wechsel bietet die App an, das
  Schlagwort-Vokabular mitzuziehen – selbst hinzugefügte Begriffe bleiben
  dabei unangetastet.
- **Helles/Dunkles/System-Erscheinungsbild**, native macOS-Typografie
  (San Francisco über `.AppleSystemUIFont`)
- **Tastaturkürzel** – ⌘1–⌘9 und ⌘0 für die Navigation, ⌘K für die
  Befehlspalette, F (Favorit), ⌫ (Löschen mit Bestätigung),
  Escape/Leertaste im Vollbild-Viewer, "?" öffnet eine Übersicht aller
  Kürzel
- **Sichtung auf dem zweiten Bildschirm (macOS, Linux, Windows)** – Z
  oder der Knopf im Vollbild öffnet ein zweites Fenster, auf einem zweiten
  Bildschirm im Vollbild, sonst halb so gross in der Mitte. Es zeigt gross
  das Foto, auf dem das Hauptfenster steht (Vollbild oder die Kachel mit
  dem Tastaturrahmen), samt Sternen, Farbe und Favorit; Tasten wirken dort
  wie im Hauptfenster, Esc schliesst es. Es läuft in einer eigenen kleinen
  Engine, die nur anzeigt und keine Bibliothek öffnet
- **Fokuspunkt im Vollbild** – ein Rahmen, wo die Kamera scharfgestellt
  hat: Fujifilm, OM System/Olympus, Canon, Sony, Panasonic, sonst EXIF
  `SubjectArea` (etwa iPhone). Gelesen beim Einschalten aus der
  Originaldatei, also auch für alle vorhandenen Fotos
- Einheitliches Design-Token-System für Abstände/Radien

## Aus dem Quellcode bauen

**Für die reine Nutzung nicht nötig** – dafür genügt der Download oben.
Weder das Flutter SDK noch Xcode müssen installiert sein; die
`Photo Vault.app`, das Flatpak und das Windows-Archiv laufen
eigenständig.

Dieser Abschnitt richtet sich an alle, die die App selbst bauen oder
weiterentwickeln möchten. Voraussetzung dafür:
[Flutter SDK](https://docs.flutter.dev/get-started/install)
(stabiler Kanal, ≥ 3.44; Dart ≥ 3.12). Die Plattformordner liegen
angepasst im Repo – `flutter create` ist nicht nötig und würde dort
ungefragt Dateien anlegen.

```bash
cd photo_vault

# Abhängigkeiten installieren
flutter pub get

# Der Datenbank-Code liegt fertig erzeugt im Repository. Nach einer
# Änderung am Schema neu erzeugen – im Kern, wo die Datenbank liegt:
(cd packages/kern && dart pub get && dart run build_runner build --delete-conflicting-outputs)

# Auf macOS starten
flutter run -d macos
```

Eine Fassung für einen App-Store wird mit `--dart-define=PV_STORE=true`
gebaut; sie zeigt den Ko-fi-Link nicht (siehe „Unterstützen“).

### Linux

Vorher prüfen, ob die Maschine alles hat – das Skript nennt für jedes
fehlende Stück den Installationsbefehl:

```bash
tool/linux_setup_check.sh
flutter run -d linux
```

Gebraucht werden neben dem Flutter SDK die Kommandozeilenwerkzeuge, über
die HEIC, RAW und Video laufen: `heif-convert` (Paket `libheif-examples`,
**samt HEVC-Dekoder**), `dcraw_emu` (`libraw-bin`) sowie
`ffmpeg`/`ffprobe`; zum Bauen ausserdem `libmpv-dev` für die
Videowiedergabe. Fehlt ein Laufzeit-Werkzeug, bleibt die App benutzbar,
nur diese eine Fähigkeit fehlt.

Das Flatpak-Bündel, das die Werkzeuge in bekannten Fassungen mitbringt,
entsteht mit:

```bash
tool/flatpak_bauen.sh --installieren --pruefen
```

Bauplan und Metadaten liegen unter
[packaging/flatpak/](packaging/flatpak/).

### Windows

Gebraucht werden Visual Studio Build Tools mit der Arbeitslast
„Desktopentwicklung mit C++". Ob die Installation vollständig ist, sagt
`vswhere -all` – ohne `-all` verschweigt es unvollständige Installationen.

```powershell
tool\windows_werkzeuge.ps1     # holt heif-dec, dcraw_emu, ffmpeg ins Paket
tool\windows_bauen.ps1         # baut und schnuert das Archiv
```

`windows_werkzeuge.ps1` baut libheif selbst, statt ein Fertigpaket zu
nehmen: Die üblichen Fertigpakete bringen 63 MB Abhängigkeiten mit, von
denen die App vier braucht – der eigene Bau kommt auf 16 MB. Das Werkzeug
heisst dort `heif-dec`; unter diesem Namen hat libheif `heif-convert` mit
Fassung 1.18 abgelöst.

**Falls du schon eine Bibliothek mit älterer Version dieses Projekts hast:**
Das Datenbankschema hat sich seit den ersten Versionen mehrfach erweitert
(aktuell Schema-Version 85: Kamera-Presets, RAW-Entwicklung, Video-Trim,
Gesichts-Clustering, gesperrter Ordner, gespeicherte Suchen,
Erscheinungsbild-Einstellungen, Vektor-Masken, KI-Restaurierungs-
Warteschlange, Tonwertkurve und Farbmischer, gelernte
Wiedererkennungs-Schwellen, Sprachwahl, Export-Voreinstellungen,
ignorierte Gesichter, Klarheit/Vignettierung, importierte Farbtabellen,
Ortsmarken für Länder und Regionen, Reisen und Reisetagebuch,
Ereignisorte im Stammbaum, Aktivitäten, GPX-Spuren, Herkunft der
Schlagwörter, von der Gesichtssuche ausgenommene Fotos, eigener
CARTO-Schlüssel für die dunkle Karte, Hintergrundaufgaben,
Bewertungen, geprüfte Video-Orte, Reihen und Serienvergleich,
Kartenstil und Ebenen der Geländeansicht, Wanderobjekte, geschätzte und
geprüfte Aufnahmedaten, geerbte Orte samt verworfenen Vorschlägen,
Video-Einbettungen mehrerer Standbilder, Zeitzonenversatz, Sortierung
der Zeitleiste, Tagesnotizen und Art einer Reise, Volltextsuchindex,
Metadaten-Datenschutz beim Export, vorgeschlagene Personen je Gesicht,
…). Drift
migriert das automatisch beim
ersten Start nach dem Update – es muss nichts manuell gelöscht werden,
vorhandene Fotos/Alben/Personen bleiben erhalten.

Kein Xcode-Handarbeit mehr nötig für die Gesichtserkennung: Sie läuft
komplett über ONNX Runtime (statt über Apples Vision-Framework).

### macOS-Entitlements (Datei-/Ordnerzugriff)

Im lokalen Betrieb braucht die App das Netz nur für die oben beschriebenen
Downloads, Karten- und Geländedaten, Wanderobjekte, Standortbestimmung und die
manuelle Aktualisierungsprüfung. Eine verbundene Bibliothek tauscht zusätzlich
Konten-, Bibliotheks- und Mediendaten mit dem vom Nutzer gewählten Photo Vault
Server aus. Die Einzelheiten stehen in den
[Datenschutzinformationen](docs/datenschutz.md).

Damit die (sandboxte) macOS-App Ordner importieren und Backups an frei
gewählte Orte schreiben darf, müssen in
`macos/Runner/DebugProfile.entitlements` und `Release.entitlements`
folgende Einträge vorhanden sein (im Repo bereits gesetzt):

```xml
<key>com.apple.security.files.user-selected.read-write</key>
<true/>
<key>com.apple.security.network.client</key>
<true/>
```

## KI-Modelle einrichten (in der App, nicht manuell)

**Einstellungen → KI-Modelle** zeigt für jedes Modell eine Karte mit
Download-Button:

| Modell | Zweck | Lizenz | Quelle |
|---|---|---|---|
| YuNet | Gesichtserkennung (Bounding Boxes) | Apache-2.0 | OpenCV Zoo |
| SFace | Gesichts-Embedding für Wiedererkennung/Clustering | Apache-2.0 | OpenCV Zoo |
| CLIP ViT-B/32 | KI-Bildsuche in natürlicher Sprache | MIT (OpenAI-Gewichte) | Xenova/HuggingFace |
| SAM ViT-Base | KI-Objektmasken für gezielte Entwicklungs-Anpassungen | Apache-2.0 (Meta Segment Anything) | Xenova/HuggingFace |
| Florence-2 base-ft | Automatische Bildbeschreibung (Englisch), liest auch Schrift im Bild | MIT (Microsoft) | onnx-community/HuggingFace |
| Whisper small | Spracherkennung in Videos, durchsuchbar | Apache-2.0 (OpenAI) | onnx-community/HuggingFace |
| OCEC | Erkennung geschlossener Augen (Blinzler) | MIT | PINTO0309/GitHub |
| Real-ESRGAN x4 | KI-Restaurierung (4× hochskalieren + entrauschen) | BSD-3-Clause | SceneWorks/HuggingFace |
| NAFNet (Deblurring) | KI-Schärfen verwackelter Fotos, als Variante neben dem Original | MIT (NAFNet), Apache-2.0 (BasicSR) | OpenCV Zoo/HuggingFace |
| OPUS-MT en→de | Bildbeschreibungen in die Oberflächensprache übersetzen | Apache-2.0 (Helsinki-NLP) | Xenova/HuggingFace |
| OPUS-MT de→en | Deutsche Suchanfragen und Schlagwörter für die Bildsuche übersetzen | Apache-2.0 (Helsinki-NLP) | Xenova/HuggingFace |
| LaMa | Objektentfernung – Störendes wegretuschieren, die Lücke wird gefüllt | Apache-2.0 (Samsung Research), ONNX-Export von Carve | Carve/HuggingFace |
| PaddleOCR (latin PP-OCRv5) | Texterkennung in Fotos, zwei Modelle mit zusammen 13,7 MB. **Unter macOS nicht nötig** – dort erledigt das Apples Vision-Framework ohne Download | Apache-2.0 (PaddleOCR) | PaddlePaddle |
| Objektivprofile (Lensfun) | Kein Modell, sondern die Objektivdatenbank von Lensfun: Verzeichnung, Farbquerfehler und Randabdunklung beim Entwickeln von RAW, 56 XML-Dateien mit zusammen 5,2 MB. Ein fester Stand, der mit einer Version von Photo Vault angehoben wird | CC BY-SA 3.0 (Lensfun-Projekt) | lensfun/GitHub |

Ein Klick auf "Herunterladen" lädt die Dateien direkt von GitHub bzw.
HuggingFace in den `models/`-Ordner der App (der Pfad je Plattform steht
unter [Architektur](#architektur)) – kein manuelles Kopieren nötig.
Bricht ein Download ab, wird er beim nächsten Versuch **fortgesetzt**
statt neu begonnen, und jede Datei wird nach dem Laden gegen ihre
Prüfsumme gehalten. Bei den grösseren Modellen macht das den Unterschied
zwischen „nochmal 400 MB" und „die letzten zwei". Danach werden neu importierte Fotos automatisch
analysiert; die jeweilige Funktion schaltet sich in der UI automatisch
frei, sobald das Modell installiert ist. Ohne Download laufen alle anderen
Funktionen normal weiter.

Die genauen Quell-URLs stehen zentral in `lib/services/model_catalog.dart`
– falls HuggingFace/GitHub Pfade ändern, reicht es, sie dort anzupassen.

### Transparenz zu den technischen Risiken

Konkrete Bugs wurden durch echtes Testen (nicht nur Codelesen) gefunden
und behoben:

- CLIPs Text-Encoder (Xenova-Export) hat kein `attention_mask`-Eingabefeld –
  das wurde entfernt, nur `input_ids` wird noch übergeben.
- CLIPs Text-Encoder erwartet `int64`-Token-IDs, `flutter_onnxruntime` legt aus
  einer normalen Dart-`List<int>` aber `int32`-Tensoren an – behoben durch
  `Int64List.fromList(...)`.
- YuNet/SFace (Teil der OpenCV-DNN-Familie) erwarten **BGR**-Kanalreihenfolge,
  nicht RGB – das war der Hauptgrund, warum keine Gesichter erkannt wurden.

Zusätzlich lesen die Inferenz-Services die tatsächlichen Ein-/Ausgabenamen
dynamisch aus `session.inputNames`/`session.outputNames` statt sie zu raten,
und Ein-/Ausgabe-Tensorformen für SAM/Florence-2 wurden vor dem Einbau real
gegen die ONNX-Dateien verifiziert (Python `onnx`/`onnxruntime`) statt
angenommen.

Verbleibendes, geringeres Risiko: Die Gesichts-Ausrichtung vor dem
SFace-Embedding beschränkt sich auf einen einfachen Bounding-Box-Crop (keine
5-Punkt-Landmark-Warp wie im Original) – das kostet etwas
Wiedererkennungsgenauigkeit, ist aber kein Funktionsfehler. Die
KI-Bildbeschreibung liefert englischen Text – ein vergleichbar kleines
mehrsprachiges Modell gibt es nicht, die mehrsprachigen liegen im
Gigabyte-Bereich. Der Umweg über das Übersetzungsmodell ist ausgemessen:
Er liefert flüssiges Deutsch und kostet 0,07 s je Satz.

## Gesperrter Ordner (Verschlüsselung)

**Einstellungen → Gesperrter Ordner** richtet einen PIN ein. Danach lassen
sich einzelne Fotos aus der normalen Bibliothek in den gesperrten Ordner
verschieben; sie werden dabei mit AES-256-GCM verschlüsselt auf der
Festplatte abgelegt und sind ohne PIN weder in der Timeline noch über den
normalen Papierkorb sichtbar oder wiederherstellbar. Der Master-Key gilt
nach PIN-Eingabe für die laufende App-Sitzung; ein PIN-Wechsel verpackt nur
den Master-Key neu, ohne alle Dateien erneut verschlüsseln zu müssen.

## Werkzeuge (eigener Menüpunkt)

**Werkzeuge** bündelt manuelle Trigger für Aufgaben, die nicht automatisch
im Hintergrund laufen sollen:

- **Gesichter scannen** – *nur neue Fotos* oder *alle Fotos erneut* (z.B.
  nach einem Update der Gesichtserkennung; bereits zugeordnete Gesichter
  bleiben dabei erhalten), inkl. einstellbarer **Ähnlichkeitsschwelle** für
  "Ähnliche mit auswählen" im Personen-Tab
- **Nachträglich berechnen** – für Fotos, die vor Installation des jeweiligen
  Modells importiert wurden: CLIP-Embeddings, KI-Tags, Bildbeschreibungen,
  Text in Fotos (OCR), Unschärfe-Score
- **Duplikate & ähnliche Fotos suchen** – gruppiert Fotos mit sehr
  ähnlichen CLIP-Embeddings (Kosinus-Ähnlichkeit über einstellbarer
  Schwelle); byte-identische Duplikate werden dagegen bereits beim Import
  per Prüfsumme automatisch ausgeschlossen. Alle gegen alle zu vergleichen
  wäre quadratisch, deshalb läuft eine Vorfilterung über 32 zufällige
  Projektionen (eine Form von Locality-Sensitive Hashing). An einer
  gewachsenen Bibliothek gegen einen vollständigen Lauf gehalten: 41 von
  42 Gruppen. Beim Aufräumen bleibt je Gruppe ein Foto: ein Favorit, sonst
  das am besten bewertete, dann die volle Auflösung (eine Fassung mit
  weniger als 1/1,2 der Pixel gilt als verkleinerte Kopie), dann ein RAW,
  dann das schärfere. Varianten eines Stapels suchen nur mit ihrer
  Hauptversion mit. Mit „Behalten“ lassen sich auch mehrere Fotos einer
  Gruppe auswählen; der Knopf der Gruppe legt die übrigen in den Papierkorb,
  und die behaltenen gelten danach nicht mehr als Duplikate voneinander
- **Messenger-Kopien stapeln** – mit dem Schalter „Gleiche Aufnahme in
  mehreren Formaten stapeln“ kommt eine verkleinerte Kopie aus einem
  Messenger (ohne Kamera, Ort und Aufnahmezeit, mit Zufallsnamen) verdeckt
  hinter ihr Original. Erkannt wird am Bildinhalt: erst die Bildeinbettung,
  dann ein Pixelvergleich der Miniaturen (32 × 32 Graustufen), dazu
  gleiches Seitenverhältnis, nicht grösser und nicht entfärbt. An einer
  echten Bibliothek fand das alle 20 Kopien und kein falsches Paar
- **Serienbilder gruppieren** – gruppiert visuell ähnliche UND zeitlich nah
  beieinander aufgenommene Fotos zur Durchsicht. Hier ist die **Zeit** der
  Vorfilter, nicht die Ähnlichkeit: Eine Serie verlangt ohnehin höchstens
  30 Sekunden Abstand, und diese Bedingung ist exakt statt geschätzt
- **Unbewertete Fotos sichten** – geführtes Durchgehen noch nicht bewerteter
  Fotos (Culling)
- **Gedrehte Fotos finden** – erkennt an den Gesichtern (Augen über dem
  Mund), welche Fotos quer oder auf dem Kopf stehen, etwa eingescannte
  Papierbilder, zeigt sie schon gedreht zum Abhaken und dreht die
  bestätigten nicht-destruktiv über Entwickeln. Ohne Gesicht kein
  Vorschlag. Im Scan-Arbeitsplatz gibt dieselbe Erkennung die Drehung
  jedes Papierbilds vor
- **Stichwortliste einlesen und speichern** – im Textformat von Lightroom,
  digiKam und Bridge. Die Hierarchie wird beim Einlesen aufgelöst, weil
  Photo Vault flache Schlagwörter hat; Ordnungsbegriffe in eckigen Klammern
  und Synonyme werden nicht übernommen
- **Vorschaubilder neu erstellen** – *nur fehlende* oder *alle neu
  erstellen*, für HEIC/RAW-Fotos, die vor Einrichtung der nativen
  Bildkonvertierung importiert wurden; ebenso **entwickelte Fotos neu
  rendern**
- **Aufnahmedatum aus RAW-Fotos nachtragen** – liest Datum, Kamera und
  Objektiv direkt aus RAW-Dateien und sortiert die Fotos an die richtige
  Stelle, auch im Monatsordner auf der Platte. Der einzige
  Nachtrage-Lauf, der vorhandene Angaben ändert statt nur zu ergänzen,
  und deshalb der einzige mit Rückfrage
- **Orte & Kameradaten einlesen** – GPS aus den Fotos übernehmen, daraus
  Land/Bundesland/Stadt auflösen, Kameramodelle nachtragen und
  **Kamera-Presets** verwalten
- **Zustand der Bibliothek** – eine Seite, die sagt, ob die Datenbank in
  Ordnung ist, wie viel Platz belegt ist, welche Modelle bereitliegen –
  und **welche Arbeit liegengeblieben ist**: Aufnahmen, die einen Ort von
  ihren zeitlichen Nachbarn erben könnten; erkannte Gesichter, die noch zu
  niemandem gehören; Gesichter, für die die Wiedererkennung eine Person
  vorschlägt; Aufnahmen mit einem fragwürdigen Aufnahmedatum; Videos, die
  bislang nur aus ihrem ersten Standbild beurteilt werden. Jede Zahl führt
  dorthin, wo sich die Sache erledigen lässt, und jede ist bewusst **enger
  als die Aufgabenliste**: Dort steht, was ein Lauf ansieht, hier steht,
  was er ändert. An einer gewachsenen Bibliothek sind das 8098 gegen 1097
  und 429 gegen 219 – eine Zahl, die mehr verspricht als die Liste
  dahinter zeigt, ist schlimmer als keine
- **Bibliotheks-Integritätsprüfung** – fehlende oder veränderte Dateien finden
- **XMP-Sidecars schreiben/einlesen** – Metadatenaustausch mit anderen
  Programmen in beide Richtungen
- **Live-Photo-Paare erneut prüfen** – für nachträglich zusammengeführte
  Foto-/Video-Bibliotheken

## Bildformat-Unterstützung (HEIC, RAW & Co.)

Flutter selbst (genauer: die Skia-Rendering-Engine) kann **HEIC/HEIF**
(Apples Standardformat für iPhone-Fotos) und **RAW-Formate** nicht
rendern – und das Dart-Paket `image`, das für Thumbnails verwendet wird,
kann sie ebenfalls nicht dekodieren. Ohne Gegenmaßnahme blieben solche
Fotos in der Timeline ohne Vorschaubild und ließen sich auch in der
Vollbildansicht nicht öffnen.

**Lösung auf macOS:** `macos/Runner/ImageConverter.swift` nutzt Apples
eigenes **ImageIO-Framework** (dieselbe Technik, die auch der Finder für
Vorschaubilder verwendet), um solche Dateien zu einer JPEG-Vorschau zu
konvertieren – einmalig beim Import, gespeichert unter
`previews/{assetId}.jpg`. Diese Vorschau wird für Thumbnail, Vollbildansicht
und Gesichtserkennung verwendet; das Originalformat bleibt unverändert in
`originals/` erhalten (wichtig für Backup-Treue). Dieselbe native
Komponente übernimmt außerdem den nicht-destruktiven Video-Zuschnitt
(AVFoundation) und die Objektivkorrektur für RAW-Import (CIRAWFilter).

**Lösung auf Linux und Windows:** Dieselben Aufgaben übernimmt
`lib/services/platform/desktop_image_tools.dart` über etablierte
Kommandozeilenwerkzeuge – `heif-convert` bzw. unter Windows `heif-dec`
für HEIC/HEIF, `dcraw_emu` für RAW, `ffmpeg`/`ffprobe` für Video. Eigene
FFI-Anbindungen an libheif, LibRaw und libavcodec zu bauen wäre der
aufwendigere Weg zum selben Ergebnis gewesen; für keine dieser
Bibliotheken gibt es ein brauchbares Dart-Paket. Im Flatpak wie im
Windows-Archiv sind die Werkzeuge mit im Paket.

**Der HEVC-Dekoder ist die Stolperstelle.** Manche Distribution liefert
libheif ohne aus: `heif-convert` öffnet die Datei dann zwar, kann den
Bildinhalt aber nicht auspacken. Das Flatpak kompiliert ihn deshalb fest
ein, statt ihn zur Laufzeit zu suchen; unter Windows wird libheif aus
demselben Grund selbst gebaut.

**Aufnahmewerte aus RAW-Dateien** gehen einen eigenen Weg. Die übliche
EXIF-Bibliothek liest nur TIFF- und JPEG-Strukturen – Canons **CR3** ist
aber ein ISO-BMFF-Container wie MP4 und liefert dort gemessen **null
Angaben**. Kamera und Objektiv blieben leer, und weil aus derselben
Quelle das Aufnahmedatum kommt, fiel auch das auf den Zeitstempel der
Datei zurück: In einer Bibliothek mit 909 CR3-Fotos lagen 891 Daten
falsch, 517 davon im falschen Monat.

Kommt aus einer RAW-Datei nichts, fragt die App deshalb das System bzw.
das mitgelieferte Werkzeug: **ImageIO** unter macOS, **`raw-identify`**
(LibRaw) unter Linux und Windows. An derselben Datei gegeneinander
gehalten liefern beide dieselben Werte; nur die Belichtungskorrektur
gibt `raw-identify` nicht aus. Für bereits importierte Fotos gibt es
**Werkzeuge → Aufnahmedatum aus RAW-Fotos nachtragen**.

**AVIF** liest dieselbe Bibliothek wie HEIC. Bis 1.9.0 wurden
AVIF-Dateien allerdings an den RAW-Entwickler weitergereicht, der sie
nicht öffnen kann – die Fotos blieben ohne Vorschau, obwohl der passende
Dekoder die ganze Zeit vorhanden war.

**HDR-Fotos mit Gain Map.** Neuere iPhones und Android-Telefone legen
neben das gewöhnliche Bild eine Gain Map: eine kleine Ebene, aus der ein
HDR-Bildschirm das Foto heller zeigt. Der Import merkt sich, welche Fotos
eine tragen (Apples Hilfsebene in HEIC und JPEG, Googles Ultra HDR und
ISO 21496-1); für ältere Fotos sieht ein Nachlauf am Server bzw. am
Rechner ohne Server einmal nach. Vorschauen tragen keine Gain Map. Auf
einem HDR-Bildschirm lädt der Betrachter im Browser deshalb das Original
(`/api/v1/aufnahmen/<id>/hdr`): ein JPEG in Chrome, Edge und Safari ab
26, ein HEIC nur in Safari, ein AVIF in Chrome und Safari. Firefox zeigt
keine Gain Map. Der Schalter **HDR anzeigen** in den Einstellungen gilt
für diesen Browser. Entwickelte und restaurierte Fotos und geteilte Fotos
ohne Ortsfreigabe bleiben SDR.

Beim Export nach JPEG geht die Gain Map mit, wenn im Exportdialog **HDR
erhalten** eingeschaltet ist (macOS 15 und neuer): Core Image schreibt das
SDR-Basisbild und daneben eine neue Gain Map nach ISO 21496-1. Das gilt
nicht für entwickelte oder restaurierte Fotos, nicht mit Wasserzeichen,
verdeckten Gesichtern oder im Datenschutzexport und nur mit dem
Ausgabeprofil „Eingebetteten Farbraum beibehalten“ – jeder dieser Schritte
kodiert das Bild neu, und die Gain Map fiele weg. Dann entsteht wie bisher
ein SDR-JPEG. „Original“ kopiert die Datei und behält sie ohnehin.

Im Vollbild am Mac und in der Handy-App unter iOS malt Flutter in eine
SDR-Fläche; heller als Weiss wird dort nichts. Mit dem Schalter **HDR
anzeigen** (Einstellungen → Erscheinungsbild am Mac, Einstellungen in der
Handy-App; Vorgabe aus, gilt nur für dieses Gerät) legt der Betrachter auf
einem HDR-Bildschirm eine native Ansicht über das Foto, die das Original
mit seiner Gain Map als EDR-Inhalt zeigt (`HdrBild.swift`). Sie nimmt
keine Maus- oder Berührungseingaben an und verschwindet, sobald das Foto
vergrössert ist oder Gesichts-, Text- oder Fokusrahmen darüber liegen –
dann zeigt Flutter das Foto wie bisher. Die Handy-App lädt dafür das
Original, aber erst, wenn ein Foto einen Moment steht.

Status prüfbar unter **Werkzeuge → Vorschaubilder → HEIC/HEIF & RAW-
Unterstützung**. JPG/PNG/WebP/GIF/BMP/TIFF funktionieren immer, unabhängig
von diesen Komponenten.

## Manuelles Backup verwenden

**Einstellungen → Jetzt sichern** → Zielordner wählen (z.B. dein lokaler
Dropbox- oder Google-Drive-Sync-Ordner):

```
<Zielordner>/PhotoVault-Backup/
  originals/{yyyy}/{mm}/{assetId}.{ext}   (nur, was dort noch fehlt)
  metadata.json                            (Favoriten, Beschreibungen, Tags,
                                            Alben, Bewertungen, Farbmarken, Orte,
                                            Serien und Varianten, Paare der
                                            Live Photos, eigene
                                            Bildbeschreibungen, Ausschluss von
                                            der Gesichtssuche)
```

**Fotos im gesperrten Ordner stehen dort nicht drin** – weder ihre Datei
noch ihr Name, ihre Beschreibung oder ihre Schlagwörter. Bis Fassung
2.2.0 wurden zwar ihre Dateien ausgelassen, ihre Metadaten aber
mitgeschrieben; in einem unverschlüsselten Backup in einem Cloud-Ordner
gab das genau preis, wovor der gesperrte Ordner schützen soll. **Was
eine frühere Sicherung bereits enthält, ändert das nicht** – im
Sicherungsziel wird nie gelöscht.

**Einstellungen → Wiederherstellen** → Backup-Ordner wählen: importiert alle
gefundenen Originaldateien (Duplikate werden über die Prüfsumme
übersprungen) und wendet `metadata.json` an. Personen, Gesichter,
Stammbaum und Reisen kommen nur aus einer Sicherung mit Passphrase zurück:
Nur sie trägt den verschlüsselten Schnappschuss der Datenbank.

Was eine Sicherung noch schreiben muss, entscheidet das Ziel: Liegt eine
Datei dort schon, wird sie übersprungen. Ein zweiter Ordner oder ein neues
Ziel bekommt so alle Originale. In einer Sicherung ohne Passphrase liegt
jedes Foto unter seinem Pfad; dort zählt außerdem, ob die Datei im Ziel
noch zur Aufnahme passt (Größe und Prüfsumme der letzten Beilage). Ein
bearbeitetes Foto wird deshalb neu kopiert. Die alte Datei bleibt dabei als
`….vorher-<Prüfsumme>.jpg` liegen, wenn die Bibliothek ihren Inhalt sonst
nirgends mehr hat.

## Speicherorte und Sicherungen

**Einstellungen → Speicherorte und Sicherungen** zeigt die geöffneten und
weiteren auf diesem Gerät bekannten Bibliotheken mit ihren konkreten Pfaden,
gruppiert nach den vom Betriebssystem gemeldeten Datenträgern. Auch nicht
verbundene Bibliotheken bleiben sichtbar. Nach einer erfolgreichen Erfassung
bleibt ihre letzte Laufwerkszuordnung bei abgezogenem Laufwerk als frühere
Angabe erhalten. Verweisen Bibliotheksdateien über symbolische Verknüpfungen
auf einen anderen Ort, wird auch dieser angezeigt.

Über **Vorhandene Bibliothek hinzufügen** lässt sich ein bisher nicht erfasster
Ordner aufnehmen. Gewählt wird der übergeordnete Ordner mit `library.sqlite`
und `library`, nicht nur der Originalordner. Das Hinzufügen öffnet keinen
Katalog, wechselt keine Bibliothek und verschiebt keine Fotos. Eine automatische
Suche über sämtliche Festplatten findet nicht statt.

Gespeicherte Sicherungsprüfungen nennen Ziel, Zeitpunkt und den damals
bestätigten Umfang. Diese Angaben bestätigen weder den heutigen Inhalt noch
voneinander unabhängige physische Sicherungsmedien. Fehlt der Zugriff oder die
Zuordnung, zeigt die Ansicht das ausdrücklich. Inaktive Kataloge werden für
die Übersicht nicht geöffnet oder migriert; ihre aktuellen Fotozahlen und
ihr vollständiger Sicherungsstand bleiben deshalb unbestimmt. Die Fotozahlen
und Detailgruppen darunter gelten für die geöffnete Bibliothek.

## Wiederherstellungsprobe, Importvorschau und Konflikte

Nach einer vollständigen Sicherung stellt Photo Vault automatisch bis zu drei
rotierend ausgewählte Originale in einer getrennten temporären Bibliothek
wieder her. Geprüft werden Prüfsummen, Metadaten, Tags und Albumzuordnungen;
ein vorhandener Datenbankschnappschuss zusätzlich auf Integrität und
Fremdschlüssel. Die temporären Dateien werden anschließend entfernt. Unter
**Einstellungen → Wiederherstellung erproben** lässt sich die Probe auch
manuell auslösen. Der Nachweis am Sicherungsziel nennt Zeitpunkt und Umfang;
ein früherer Erfolg bleibt bei einem Fehler als historischer Stand sichtbar.
Eine Stichprobe bestätigt nicht die gesamte Sammlung. Die automatische Probe
verwendet den bereits verfügbaren Schlüssel und prüft den mitgesicherten
Schlüsselumschlag auf Struktur. Ob die Passphrase den Schlüssel tatsächlich
öffnet, prüft der manuell ausgelöste Lauf. Das Originalbudget
beträgt 128 MiB, das Datenbankbudget 512 MiB; passt kein Original hinein,
wird kein Erfolg gemeldet. Die vollständige Dateiprüfung bleibt separat
verfügbar. Bei begrenzten oder unvollständigen Sicherungsläufen entsteht
kein neuer erfolgreicher Nachweis. Auch der Server führt diese Probe aus
und meldet Fehler an die verbundenen Apps.

**Stand im Zielordner.** Unter **Einstellungen → Automatisches Backup** steht,
wie viele Dateien und wie viel Speicher schon gesichert sind und was noch
aussteht – nützlich vor allem mit einer Menge je Lauf. Gezählt wird im Ziel
selbst, nicht an der Markierung der Aufnahmen: Nach einem Zielwechsel wäre die
falsch, und ein abgestecktes Laufwerk gilt als nicht erreichbar statt als
leer. Dafür braucht es die entsperrte Passphrase, weil die Dateien dort
verschlüsselte Namen tragen. Gesperrt zeigt die Anzeige, was der letzte Lauf
gesehen hat, mit Datum; dieser Stand liegt neben dem Probennachweis und nennt
nur Anzahlen und Mengen, keine Dateinamen.

Der Datei-, Ordner- und Kameraimport am Rechner zeigt vor der Übernahme eine
**Importvorschau**: vorhandene und ausgewählte Dubletten, nicht unterstützte
oder unlesbare Dateien, geschätzte Aufnahmedaten, Platzbedarf der Originale
sowie geplante Alben, Tags und Favoriten. Die Auswahl lässt sich ändern;
Regeln können vor dem Import bearbeitet und neu geprüft werden. Neue Regeln
reagieren auf Text im Dateinamen oder auf Dateiendungen. Regeln zur
Bilderkennung werden ausdrücklich erst nach der Analyse ausgewertet.
Die Vorschau schreibt keine Fotos oder Metadaten in die Bibliothek. Vor der
Übernahme werden Regelstand und Dateiinhalt erneut geprüft, bei Uploads
auch auf dem Server. Ein geänderter Stand erfordert eine neue Vorschau.
Vorschaubilder und Datenbank benötigen zusätzlichen Speicher.

**Einstellungen → Server → Änderungen und Konflikte** (am Telefon unter
**Konto**) zeigt wartende und dauerhaft abgelehnte Änderungen. Ändern zwei
Geräte dieselben Angaben unterschiedlich, bleibt die eigene Absicht erhalten,
während der aktuelle Serverstand in die Bibliothek kommt. Unabhängige Felder
können weiter zusammengeführt werden. Die Entscheidung lautet „Serverstand
behalten“ oder „Eigene Änderung erneut anwenden“ und gilt für die gesamte
ursprüngliche Aktion. Ändert sich der Serverstand während der Entscheidung,
muss der neue Vergleich bestätigt werden. Gesperrte oder entfernte Aufnahmen
können darüber nicht erneut verändert werden. Gespeicherte Absichten liegen
verschlüsselt vor; der getrennte Geräteschlüssel bleibt bei einer erneuerten Sitzung derselben
lokalen Bibliothek erhalten. Bewusstes Abmelden am Telefon löscht dessen
Bibliothekskopie einschließlich offener Änderungen und Konflikte; der
Bestätigungsdialog weist darauf hin. Fehlt dieser Schlüssel, werden Daten nicht durch einen
neuen Schlüssel überschrieben.

Für geprüfte Uploads und Konfliktschutz müssen Server und Apps diese
Funktionen unterstützen. Neue Apps halten geschützte Änderungen bei einem
älteren Server zurück. Server und Apps müssen dasselbe Katalogschema unterstützen. Bei einer
abweichenden Schemafassung stoppt der Abgleich; erst Server und alle
schreibenden Geräte gemeinsam aktualisieren. Die Geräteübersicht zeigt
zuletzt gemeldete Fassungen und ausstehende Änderungen. Bei gleichem Schema
können ältere Protokollstände weiterhin ohne Konfliktbasis senden; für
durchgängigen Schutz müssen alle schreibenden Geräte aktualisiert sein. Bereits vor der Aktualisierung
gespeicherte Befehle erhalten nachträglich eine Verschlüsselung, können
aber keine rückwirkende Konfliktbasis erhalten; diese Altaufträge werden
weiterhin nach dem bisherigen Verfahren abgearbeitet.

## Architektur

```
lib/
  db/database.dart              drift-Schema (Assets, Albums, Tags, People, PersonBeziehungen,
                                 Faces,
                                 Embeddings, CameraPresets, DevelopSettings/-History/-Masks,
                                 VideoTrims, RestoreJobs, PrivacySettings, BackupRecords,
                                 AppSettings, …)
  services/
    storage_paths.dart          Ordnerlayout auf der Festplatte
    import_service.dart         Duplikaterkennung, Kopieren, Thumbnail, EXIF-Datum
    native_image_converter.dart  Dart-Wrapper für HEIC/RAW-Konvertierung, Video-Trim, Objektivkorrektur
    raw_formats.dart             Zentrale Liste der als RAW erkannten Dateiendungen
    model_catalog.dart           Liste der quelloffenen KI-Modelle + Download-URLs
    model_download_service.dart  Lädt Modelldateien mit Fortschrittsanzeige herunter
    face_engine_service.dart     YuNet-Detektion + SFace-Embedding (ONNX Runtime)
    face_clustering_service.dart Union-Find-Clustering unzugeordneter Gesichter
    clip_service.dart            CLIP-Inferenz (ONNX Runtime) + Kosinus-Suche
    segmentation_service.dart    SAM-Inferenz für KI-Objektmasken
    vector_mask_service.dart     Editierbare Vektor-Maskenformen (normalisierte Koordinaten)
    florence_captioning_service.dart
                                 Florence-2-Inferenz für KI-Bildbeschreibung
    bart_tokenizer.dart          Wortzerleger dafür (Byte-Level-BPE, BART-Art)
    whisper_service.dart         Whisper-Inferenz für die Spracherkennung in Videos
    whisper_mel.dart             Log-Mel-Spektrogramm dafür (FFT der Länge 400)
    ai_tagging_service.dart      CLIP-Zero-Shot-Tagging gegen feste Begriffsliste
    eye_state_service.dart       OCEC-Inferenz für geschlossene Augen
    restore_service.dart         Real-ESRGAN-Inferenz (KI-Restaurierung)
    restore_queue_service.dart   Hintergrund-Warteschlange dafür (übersteht App-Neustart)
    tile_processor.dart          Generisches Zerlegen/Zusammensetzen großer Bilder in Kacheln
    blur_detection.dart          Laplace-basierter Unschärfe-Score
    histogram.dart               Tonwertverteilung (Helligkeit + RGB) für den Entwickeln-Screen
    stammbaum.dart               Verwandtschaftsgraph, Kreisprüfung, Ausschnitt um eine Person
    verwandtschaftsgrad.dart     Bezeichnungen: Schwester, Urgroßvater, Schwägerin, Cousine 2. Grades
    faechertafel.dart            Fächer-Geometrie (Ahnentafel in Polarkoordinaten) + Nachfahrengliederung
    sanduhr.dart                 Anordnung der Sanduhr: jeder Vorfahr über seinem eigenen Kind
    lebenslauf.dart              Ereignisarten und ihre Reihenfolge
    familienorte.dart            Einfärbung der Familienkarte nach Verwandtschaftsrichtung
    gedcom_export.dart           Ausgabe nach GEDCOM 5.5.1
    tafel_pdf.dart               Der Fächer als druckbares PDF (A3 quer)
    map_clustering.dart          Zoomabhängiges Zusammenfassen von Kartenmarkern
    reverse_geocoder.dart        Lokale GPS → Stadt/Land-Auflösung (GeoNames)
    vault_crypto.dart            AES-256-GCM-Dateiverschlüsselung + PIN-Envelope-Encryption
    xmp_writer.dart / xmp_reader.dart  XMP-Sidecar-Export bzw. -Import
    asset_format.dart            Erkennung von Panorama-/360°-Fotos und RAW
    integrity_check_service.dart Fehlende/veränderte Dateien finden
    export_service.dart          Foto-/Video-Export
    backup_service.dart          Manuelles Backup/Restore in einen Ordner
  state/library_state.dart       Verbindet DB + Services, State für die UI
  theme/                         app_theme.dart (Hell/Dunkel), app_spacing.dart (Design-Tokens)
  screens/                       Ein Screen je Feature
  widgets/                       Wiederverwendbare UI-Bausteine
```

Alle Daten liegen im App-Support-Ordner der jeweiligen Plattform – in den
Einstellungen auf einen beliebigen anderen Ordner verlegbar:

| Plattform | Ort |
|---|---|
| macOS | `~/Library/Containers/de.dasevo.photovault.mac/Data/Library/Application Support/de.dasevo.photovault.mac/PhotoVault/` |
| Linux (Flatpak) | `~/.var/app/de.dasevo.photovault/data/de.dasevo.photovault/PhotoVault/` |
| Windows | `%LOCALAPPDATA%\de.dasevo\photovault\PhotoVault\` |

Bis 3.19 trug die App den Platzhalter `com.example` aus der
Flutter-Vorlage in ihrer Kennung, und die Ordner hiessen entsprechend
(`com.example.photoVault`, `com.example.PhotoVault`,
`com.example\photo_vault`). Beim ersten Start unter der neuen Kennung holt
die App die Daten von dort, ohne etwas zu löschen. Unter macOS muss eine
Bibliothek ausserhalb des Programmordners danach einmal neu freigegeben
werden: Die Freigabe gilt nur für die Kennung, die sie angelegt hat. Die
App fragt beim Start danach.

Seit 3.71 heisst die Mac-App `de.dasevo.photovault.mac`, die Handy-App
unter iOS `de.dasevo.photovault.mobil`. Mit derselben Kennung hätte die
iPad-Fassung der Handy-App auf einem Mac mit Apple-Chip den Container der
Mac-App benutzt. Der erste Start der Mac-App holt die Daten aus dem
Container `de.dasevo.photovault` wie oben beschrieben; eine externe
Bibliothek ist danach wieder einmal freizugeben.

Den Container einer anderen App darf eine App unter macOS nur öffnen, wenn
sie vom selben Team signiert ist wie die App, der er gehört (#510, mit
Probe-Apps gemessen). Für die mit Developer ID signierte Fassung gilt das,
der Umzug läuft ohne Rückfrage. Eine anders signierte Fassung, etwa die
Testfassung, sieht den alten Ordner zwar, darf ihn aber nicht lesen. Dann
fragt die App beim Start: Im Ordnerdialog, der den alten Ordner schon
zeigt, „Öffnen“ wählen, und die Sperre ist aufgehoben; oder bewusst ohne
die bisherigen Daten beginnen.

Der Sandbox-Container unter macOS und der Flatpak-Datenordner unter Linux
sind keine Willkür: Beide entstehen aus der Bundle-Kennung, und beide
sorgen dafür, dass ein Testbau die echte Bibliothek nicht anfassen kann.

Darunter jeweils:

```
library/
  originals/{yyyy}/{mm}/{assetId}.{ext}
  previews/{assetId}.jpg           (konvertierte HEIC/RAW-Vorschau)
  thumbnails/{assetId}.jpg
  developed/{assetId}.jpg          (nur mit Entwicklungs-Anpassungen)
  restored/{assetId}.jpg           (nur mit KI-Restaurierung)
  trimmed/{assetId}.mp4            (nur mit Video-Zuschnitt)
  masks/{maskId}.png               (KI-Objektmasken)
  faces/{faceId}.jpg
  trash/{assetId}.{ext}
  vault/                            (verschlüsselte Dateien des gesperrten Ordners)
models/                            face_detection_yunet.onnx, face_recognition_sface.onnx,
                                    clip_image_encoder.onnx, clip_text_encoder.onnx,
                                    sam_vision_encoder.onnx, sam_prompt_mask_decoder.onnx,
                                    caption_encoder.onnx, caption_decoder.onnx, vocab.json,
                                    eye_state_ocec_n.onnx, real_esrgan_x4.onnx, …
geodata/                           GeoNames-Datensatz für die Umkehr-Geokodierung
library.sqlite
```

## Tests

`flutter test` deckt u.a. Verschlüsselung (Roundtrip, manipulierte Dateien,
falscher Schlüssel), Duplikat-/Serienerkennung, Suche, Schema-Migrationen,
Bildformate und das Design-Theme ab. Es werden **keine Beispielfotos
benötigt** – Testbilder entstehen zur Laufzeit, die Suite läuft direkt nach
dem Klonen durch.

HEIC/HEIF und RAW lassen sich auf macOS nicht automatisiert prüfen: Sie
laufen dort über die native Schicht, die in `flutter test` nicht
existiert. Für eine echte Prüfung lädt `tool/fetch_format_samples.sh`
Beispieldateien aus öffentlichen Quellen – Details und Lizenzhinweise in
[test/fixtures/README.md](test/fixtures/README.md). Unter Linux und
Windows geht es direkt: `test/werkzeuge_echt_test.dart` ruft die echten
Werkzeuge gegen echte Dateien auf – HEIC, AVIF, RAW, Video-Vorschaubild
und Video-Zuschnitt.

Tests, die Dateien aus dem Netz holen, tragen die Marke `netz` und laufen
**nicht** mit; sie zögen 1,4 GB bei jedem Lauf:

```bash
flutter test --tags netz --run-skipped test/modell_download_probe_test.dart
```

## Unterstützen

Photo Vault ist kostenlos und ohne Werbung. Wer die Arbeit daran
unterstützen möchte, kann auf [Ko-fi](https://ko-fi.com/superkuh86) einen
Kaffee spendieren. Derselbe Link steht in der App unter Einstellungen →
Über, auf dem Telefon und im Browser unter Konto. Fassungen für einen
App-Store zeigen ihn nicht: Apple und Google lassen Trinkgeld nur über ihre
eigene Bezahlung zu.

## Lizenz

Der Projektcode steht unter der [PolyForm Strict License 1.0.0](LICENSE) (© 2026 Dasevo Digital
und superkuh). Erlaubt sind die nichtkommerzielle Nutzung der App und das
Prüfen des Quellcodes; Kopieren, Ändern, Weitergeben und jede kommerzielle
Nutzung sind ohne gesonderte schriftliche Genehmigung nicht gestattet. Herkunft und
Lizenzen aller Drittinhalte – insbesondere die Namensnennung für die
Globus-Texturen (CC BY 4.0), die nachladbaren KI-Modelle, GeoNames und
OpenStreetMap – stehen in [NOTICE.md](NOTICE.md).

**Ab welcher Fassung.** PolyForm Strict gilt seit Version 3.19.1, eingeführt
mit Commit `96f18d4` vom 2. Oktober 2026. Die Fassungen bis einschließlich
3.19.0 (Tags bis `v3.19.0`) sind unter der MIT-Lizenz erschienen; für sie
gilt die `LICENSE`-Datei, die ihnen beiliegt.

## Bekannte Grenzen / nächste Schritte

### Plattformen

- **Alle drei Plattformen sind nutzbar.** Auf macOS laufen HEIC-/RAW-
  Umwandlung, Entwickeln, Video-Vorschaubild, Video-Zuschnitt und
  Texterkennung über eine native Schicht
  (`macos/Runner/ImageConverter.swift`); unter Linux und Windows
  übernehmen das Kommandozeilenwerkzeuge, ein Fragment-Shader und ein
  nachladbares ONNX-Modell.
- **Schärfe, Rauschunterdrückung, Klarheit und Vignettierung** rechnet
  unter Linux und Windows eine Folge von GPU-Stufen hinter dem
  Entwickeln-Shader (`lib/services/develop_nachbarn.dart`), mit Formeln,
  die an Core Image gemessen sind. An einer Prüftafel liegen sie im
  Mittel 0,3 bis 1,1 Stufen (von 255) neben dem macOS-Ergebnis; die
  Sollbilder stehen unter `test/fixtures/entwickeln_referenz`. Die
  Live-Vorschau zeigt alle vier auch beim Ziehen.
- **Texterkennung** nutzt auf macOS Apples Vision-Framework, sonst zwei
  nachladbare Modelle aus der PaddleOCR-Familie (erst finden, dann lesen).
  An einer deutschen Testtafel gemessen: 99,7 % der Zeichen richtig,
  Umlaute und `ß` kommen durch.
- **Was unter Windows anders bleibt:** Es gibt dort keinen Sandkasten wie
  unter macOS und Linux. Die Bibliothek liegt seit 3.28 im lokalen Profil
  (`%LOCALAPPDATA%`); bis 3.27 lag sie im Roaming-Profil (`%APPDATA%`), und
  wer sein Profil über einen Server synchronisierte, schleppte die ganze
  Bibliothek mit. Beim ersten Start zieht sie um, auf demselben Laufwerk
  ohne Kopie; geht das nicht, arbeitet die App am alten Ort weiter. Der
  Entschlüsselungs-Zwischenspeicher des gesperrten Ordners liegt nicht
  mehr im gemeinsamen `%TEMP%`, sondern in einem eigenen lokalen Ordner,
  den nur der eigene Benutzer lesen darf.
- **Was unter Linux anders bleibt:** Das Flatpak bekommt ein privates
  `/tmp` im Arbeitsspeicher; gemessen sind 789 MB. Klartext aus dem
  gesperrten Ordner kommt dorthin und damit nicht auf die Platte. Passt
  eine Datei nicht hinein, etwa ein grosses Video, weicht sie in den
  Cache-Ordner der App aus (`~/.var/app/de.dasevo.photovault/cache`), nur
  für den eigenen Benutzer lesbar und beim Verlassen des gesperrten
  Ordners wieder gelöscht.

### Funktionale Grenzen

- **Der Bildschirm zeichnet in sRGB.** Vorschau, Miniatur und Export
  tragen ihren Farbraum bei sich, Display P3 eingeschlossen – gezeichnet
  wird davon trotzdem in sRGB, weil Flutter sein Fenster auf allen drei
  Plattformen in sRGB rendert. Der Unterschied ist damit dort behoben, wo
  die Datei weitergegeben wird, und bleibt offen, wo sie angesehen wird.
- Die KI-Bildsuche berechnet Ähnlichkeit per Brute-Force über alle
  gespeicherten Embeddings – für private Bibliotheken (bis niedrige
  Zehntausende Fotos) schnell genug.
- KI-Bildbeschreibungen entstehen auf Englisch und werden auf Wunsch
  übersetzt (siehe oben). Ein Foto zu beschreiben dauert rund eine Sekunde,
  etwa fünfmal so lange wie mit dem abgelösten Modell – die Beschreibung
  läuft deshalb im Hintergrund.
- Die KI-Restaurierung hält das komplette 4× vergrößerte Ergebnis im
  Arbeitsspeicher (12 MP → ~49 MP). Die Warteschlange arbeitet deshalb
  bewusst nur einen Auftrag gleichzeitig ab.
- HDR-Fotos mit Gain Map zeigt der Browser auf einem HDR-Bildschirm hell
  (siehe Bildformat-Unterstützung); die Vorschauen selbst bleiben SDR.
  Einen HEIC zeigt nur Safari so – eine eigene HDR-Fassung als JPEG für
  Chrome legt der Server nicht an.
- **HDR und Panorama** rechnen in reinem Dart. Ein HDR wird höchstens
  24 MP gross (aus drei 24-MP-Aufnahmen gemessen rund 11 s und 0,7 GB
  Arbeitsspeicher), ein Panorama höchstens 50 MP und 30 000 Punkte an
  einer Seite (sechs 24-MP-Aufnahmen: rund 11 s, 0,4 GB). Was sich
  zwischen den Aufnahmen bewegt, kann doppelt oder halb durchsichtig
  erscheinen – es gibt weder eine Erkennung von Geisterbildern noch eine
  Nahtsuche. Ein Panorama setzt reine Drehungen der Kamera voraus:
  Parallaxe naher Gegenstände, Schwenks nach oben über etwa 68° und ein
  geschlossener Kreis von 360° werden nicht ausgeglichen. Das Ergebnis
  ist ein JPEG mit 8 Bit, ein 16-Bit-TIFF gibt es nicht.
- Die **Baum**-Sicht des Stammbaums zeigt bewusst nur die unmittelbare
  Verwandtschaft: Für Großeltern und Enkel in derselben Reihe ließe sich
  keine Verbindungslinie zeichnen, die stimmt. Mehrere Generationen zeigt
  stattdessen der **Fächer** – der kann dafür nur nach oben, weshalb es
  für die Gegenrichtung die **Nachfahrengliederung** gibt. Der Fächer
  bildet außerdem höchstens zwei Elternteile je Person ab; er ist auf
  Verdopplung gebaut. Die anderen Sichten zeigen alle.
- Der GEDCOM-Austausch geht in **beide Richtungen**, führt aber nur, was
  die App auch kennt: Namen, Geschlecht, Lebensdaten, Verwandtschaft und
  Ereignisorte. Beim Einlesen wird **nichts zusammengeführt** – jede
  Person wird neu angelegt, und mögliche Doppelte kommen als Liste zum
  Nachsehen. Ein Programm, das selbst entscheidet, welche zwei
  Grossmütter dieselbe sind, liegt irgendwann falsch, und eine falsch
  verschmolzene Person ist nicht mehr zu trennen.
- Die Sanduhr zeigt je drei Generationen und höchstens zwei Elternteile je
  Person; sie ist wie die Ahnentafel auf Verdopplung gebaut. Wer weiter
  hinauf will, nimmt den Fächer.
- Die Adoptiv-/Pflege-Unterscheidung gilt nur eine Stufe weit: Der Vater
  eines Adoptivvaters heißt Großvater. Für alles Weitere gibt es keine
  eigenen Wörter.

### Technische Altlasten

- **Unter Linux behält die C-Bibliothek freigegebenen Speicher.** Die
  KI-Modelle werden alle zwei Minuten freigegeben, wenn sie niemand
  benutzt – der Platz geht damit an glibc zurück, aber nicht ans System.
  Gemessen an einer Instanz nach knapp dreizehn Stunden: 2,4 GB belegt,
  davon 1,5 GB im Heap bei nur 62 MB Dart-Heap. Seit 1.9.5 wird nach jeder
  Freigabe `malloc_trim` gerufen (692 MB kamen dabei zurück, Kosten
  1–17 ms). Vollständig wird der Heap dadurch nicht leer: Was zwischen
  noch benutzten Objekten liegt, bleibt liegen.

- **Der 3D-Globus zeigt ab Zoomstufe 3 nichts Neues mehr** – und rastert
  seine Pins seit 1.9.4 auch nicht feiner. Vorher wurde das Raster beim
  Hereinzoomen immer feiner, bis fast jedes Foto einen eigenen Pin hatte;
  bei 1092 verorteten Fotos waren das 910 Pins und 262 ms je Einzelbild.
  Bei vier Bildern in der Sekunde wirkt eine Zoomgeste nicht langsam,
  sondern wirkungslos – genau so wurde es auch gemeldet. Gedeckelt sind
  es 259 Pins und 79 ms. Er rendert
  eine Erdtextur (8192×4096) und legt beim Heranzoomen Luftbildkacheln
  von Esri darüber, sobald die Ansicht feiner auflöst als Kachelstufe 6
  (`lib/services/globuskacheln.dart`, seit #9). Ohne Netz bleibt es bei
  der Textur, und weiteres Heranzoomen vergrössert nur. Gemessen auf
  echter GPU, vor den Kacheln (Kantenschärfe
  über den Alpen – bei 0°/0° blickt der Globus auf offenen Atlantik, wo
  jede Auflösung gleich strukturlos ist):

  | Zoom | 2K | 4K | 8K |
  |---:|---:|---:|---:|
  | 0 | 375 | 535 | 596 |
  | 2 | 109 | 156 | 174 |
  | 3 | 96 | 151 | 200 |
  | 4 | 81 | 131 | 182 |

  Echte Detailschärfe bräuchte Kacheln statt eines Bildes – bei Zoom 6
  wäre die Kugel rund 100.000 Pixel breit gerendert, die Textur müsste
  dafür etwa 200.000 × 100.000 Pixel gross sein. Deshalb die Kacheln:
  Der Shader des Globus (angepasste Kopie unter
  `third_party/flutter_earth_globe`) zeigt ein Mosaik um den Blickpunkt
  dort, wo es liegt. Über den Alpen bei Zoomstufe 3,5 ist die Bildmitte
  damit rund dreissigmal so scharf (Laplace-Varianz 35 → 1085, auf allen
  drei Plattformen gemessen). Ohne Luftbilder erscheint ab Stufe 3 der
  Hinweis auf den Pin-Tipp, mit ihnen ab Stufe 5: Straßen und Ortsnamen
  zeigt nur die Karte.

  Preis der grossen Textur: dekodiert 134 MB, während Flutters
  Bildspeicher 105 MB fasst – sie wird also nie zwischengespeichert
  (gemessen: „0 Bilder gehalten"). Die zweite Kopie als `Uint32List`,
  die das Original-Paket auch für den Shader-Weg anlegte, entsteht seit
  #9 nur noch für den CPU-Weg. Dazu kommt das Mosaik, höchstens 48 MB.
  Die Kartenansicht lässt den Globus beim Verlassen ausdrücklich los.
- Für die 360°-Kugelansicht wird `panorama_viewer` genutzt, nicht das
  ebenfalls eingebundene `flutter_earth_globe`: Letzteres rendert auf dem
  Testgerät nur Texturen aus gebündelten Assets sichtbar (mit identischem
  Bildinhalt gemessen: `AssetImage` 64,7 % nicht-schwarze Pixel,
  `FileImage`/`MemoryImage` jeweils 0,0 %) und ist damit für Fotos aus der
  Bibliothek unbrauchbar. Es bleibt für den Erd-Globus in der Kartenansicht
  zuständig, der eine Asset-Textur verwendet.
- Die Entwickeln-Regler laufen **auf macOS** weiterhin über Core Image,
  also über einen Umweg per Datei. Überall sonst rechnet derselbe
  Fragment-Shader das gespeicherte Ergebnis, der auch die Live-Vorschau
  zeichnet. Zwei Wege für dieselbe Rechnung sind eine Altlast – die
  Mathematik steht deshalb nur einmal da, sonst liefen beide früher oder
  später auseinander, ohne dass es auffällt.
- **Das OCR-Lesemodell wird beim ersten Laden umgeschrieben.** Sein
  `HardSwish`-Rechenschritt lieferte im Flutter-Prozess unter Linux
  durchweg null. **Die Ursache ist gefunden und lag nicht in diesem
  Projekt:** ONNX bis 1.22 liest die Rümpfe funktionsdefinierter
  Operatoren aus Text ein und wandelt Zahlen dabei mit einer Umwandlung
  um, die der Spracheinstellung folgt. Wo das Dezimaltrennzeichen ein
  Komma ist, wird aus dem Beiwert 1/6 eine Null – und der Schritt liefert
  konstant null. Nur Linux war betroffen: Dessen GTK-Anlauf setzt die
  Spracheinstellung des Systems, macOS und Windows tun das nicht. Behoben
  in `flutter_onnxruntime` 1.8.4.

  Die Umschreibung in `lib/services/onnx_hardswish.dart` bleibt liegen –
  sie ersetzt die 27 betroffenen Knoten durch `x · HardSigmoid(x)`, was
  die ONNX-Festlegung für `HardSwish` wörtlich ist, und ist
  gegengerechnet (grösste Abweichung 0,000). Als Altlast steht sie hier,
  weil sie seit 1.8.4 nichts mehr repariert.

  **Der Schaden blieb auf das Lesemodell beschränkt.** Nachgemessen auf
  einer deutschsprachigen Maschine, dieselbe Eingabe mit 1.8.3 und mit
  1.8.4: CLIP-Text, Übersetzung, Bildbeschreibung, SAM-Einbettung und
  Gesichts-Einbettung kommen bitgleich heraus. Für die dort benutzten
  Operatoren hat ONNX Runtime eigene Kerne und nimmt den Textweg gar nicht
  erst – anders als bei `HardSwish`, für den keiner existiert.
  Reproduktion, Sonden und Ausschlussliste unter
  [docs/hardswish_fehler/](docs/hardswish_fehler/).
- Siehe "Transparenz zu den technischen Risiken" oben.


### Erweiterte Abläufe

Speicherorte und Sicherungen bieten einen Sicherungsassistenten. Vor lokaler
Freigabe werden zwei externe Kopien frisch inhaltlich geprüft. Unterschiedliche
Dateisystemkennungen beweisen keine physische Unabhängigkeit; diese muss der
Benutzer ausdrücklich bestätigen. Geplante Prüfungen referenzierter Ordner
zeigen neue, geänderte und fehlende Dateien. Neue Dateien kommen nur nach
Bestätigung hinzu; unerreichbare Laufwerke sind keine Löschanweisung.

Im Infoblatt lässt sich eine Datierung nach Tag, Monat, Jahr oder Zeitraum
mit Herkunft eintragen. Das ursprüngliche Aufnahmedatum bleibt erhalten.
Zeiträume stehen im Kalender bei ihrem Beginn, die Datumssuche berücksichtigt
Überschneidungen. XMP und Sicherungen tragen Bereich und Herkunft mit.

Der neutrale RAW-Export als lineares 16-Bit-TIFF beginnt am RAW-Original.
Er übernimmt keine JPEG-Vorschaufassung und keine daran vorgenommenen Änderungen.
macOS nutzt den RAW-Decoder mit linearem Fließkomma-Arbeitsraum und RGBA16-Ausgabe
(bis 50 Megapixel); Linux/Windows nutzen LibRaw mit `-6 -W -g 1 1 -o 1`.
Nicht unterstützte Dateien brechen ab, statt als 8-Bit-Ersatz ausgegeben zu werden.
Dies ist der eigene höherpräzise Exportweg; der bisherige Vorschaueditor und
seine ICC-JPEG-Ausgabe bleiben getrennte Verarbeitungspfade. HDR-Ausgabe ist
kein Teil dieses Formats.

Der Suchindex lässt sich in der Textsuche optional einschalten. Ein Kugelbaum
verwirft nur mathematisch ausgeschlossene Teilbäume und fällt bei ungeeigneten
Vektoren auf vollständige Bewertung zurück. Aufbauzeit und zusätzlicher Speicher
können sich bei kleinen oder gleichmäßig verteilten Beständen nicht lohnen.
Ein Modell- oder Vektorwechsel erzeugt einen neuen Index; Suchfilter gelten
bei jeder Abfrage neu.

`release.py vorbereiten` legt Version und Tag nur lokal an. Builds verwenden
eigene Arbeitskopien; vorhandene Arbeitsordner auf Testrechnern bleiben erhalten.
`entwurf` veröffentlicht Quellen erst nach Prüfung aller erwarteten Pakete.
Der Serverablauf verlangt den inventarisierten `server_daten`-Ordner,
prüft ihn gegen den laufenden Dienst und sichert im angehaltenen Zustand
Daten, Programm und effektive Dienstkonfiguration. Inhaltsprüfung, SQLite-Prüfung,
Platz für Sicherung und Rückweg sowie ein Gesundheitscheck sind vorgeschrieben.
Bei fehlgeschlagenem Start werden Programm und Daten gemeinsam zurückgesetzt.
Rückfallstände bleiben zur Abnahme erhalten. Jeder Produktiveingriff erfordert
eine eigene ausdrückliche Bestätigung.
