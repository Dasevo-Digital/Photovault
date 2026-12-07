# Photo Vault im Mac App Store

Die Mac-App gibt es auf zwei Wegen: weiter als Zip mit Developer-ID-Signatur
aus den Releases und zusätzlich über den Mac App Store (#529). Gebaut wird
beides aus demselben Stand und unter derselben Kennung
`de.dasevo.photovault.mac`. Wer von einem Weg zum anderen wechselt, behält
deshalb seine Bibliothek: Beide Fassungen nutzen denselben Sandbox-Container.

## Was die Store-Fassung anders macht

| | Developer ID (Zip) | Mac App Store |
|---|---|---|
| Rechte | `macos/Runner/Release.entitlements` | `macos/Runner/Store.entitlements` |
| Ausnahme für frühere Kennungen | ja (übernimmt alte Container) | nein |
| `PV_STORE` | nicht gesetzt | `true` |
| „Nach Aktualisierung suchen“ | ja | nein, Hinweis auf den App Store |
| „Photo Vault unterstützen“ (Ko-fi) | ja | nein |
| `CFBundleVersion` | wie die Fassung, z. B. `3.80.0` | ganze Zahl, z. B. `380000` |
| Signatur | Developer ID, notarisiert | Apple Distribution über die Cloud-Signatur von Xcode |

Die Weiche für die Rechte ist die Build-Variable `PV_RECHTE` in
`macos/Runner/Configs/AppInfo.xcconfig` (Vorgabe `Release`). Über
`CODE_SIGN_ENTITLEMENTS` auf der Befehlszeile ginge es nicht: Das träfe auch
die Frameworks aus CocoaPods.

`PV_STORE` (`packages/kern/lib/unterstuetzen.dart`) blendet aus, was Apple
im Store nicht zulässt. Ein Link zu einer Trinkgeldseite außerhalb von
Apples Bezahlung verstößt gegen Richtlinie 3.1.1, und ein eigener Weg zu
neuen Fassungen gegen Richtlinie 2.4.5 (viii).

### Build-Nummer

App Store Connect nimmt jede Build-Nummer einer App nur einmal an, und für
einen zweiten Upload derselben Fassung (etwa nach einer Ablehnung) muss sie
größer sein. `release.py store_buildnummer` rechnet deshalb
`Haupt × 100000 + Neben × 1000 + Flick × 10 + Lauf`:

| Fassung | Lauf | Build |
|---|---|---|
| 3.80.0 | 0 | 380000 |
| 3.80.0 | 1 (zweiter Upload) | 380001 |
| 3.80.1 | 0 | 380010 |
| 4.0.0 | 0 | 400000 |

## Bauen und hochladen

```
python3 tool/release.py store 3.80.0              # bauen und prüfen
python3 tool/release.py store 3.80.0 --hochladen  # dazu zu App Store Connect
python3 tool/release.py store 3.80.0 --lauf 1 --hochladen   # zweiter Upload (z. B. nach einer Ablehnung)
python3 tool/release.py store 3.80.0 --probe      # jetziger Stand, ohne Marke, nie hochladen
```

Voraussetzungen:

- Die Marke `v<fassung>` existiert, und HEAD weicht außerhalb von `tool/`
  nicht von ihr ab (wie bei `bauen`). Nur `--probe` baut den jetzigen Stand.
- In der lokalen `ziele.json` stehen `mac_team` (die Team-ID) und
  `asc_schluessel`: die Namen der Schlüsselbund-Einträge für den API-Schlüssel
  von App Store Connect (`.p8`, Key-ID, Issuer-ID). Die Werte selbst stehen nur
  im Schlüsselbund. Für die Dauer des Bauens liegt der Schlüssel in einer
  Datei, die nur der Nutzer lesen kann, danach wird sie gelöscht.
- Ein Verteilungszertifikat muss nicht im Schlüsselbund liegen. Xcode
  signiert über `-allowProvisioningUpdates` mit dem API-Schlüssel in der
  Cloud, wie bei der Handy-App.

Der Ablauf:

1. `flutter build macos --release --config-only --dart-define=PV_STORE=true`
   mit Fassung und Build-Nummer. Danach prüft der Schritt in
   `Flutter-Generated.xcconfig`, dass `PV_STORE=true`, Fassung und Nummer
   wirklich ankommen.
2. `xcodebuild archive` mit `PV_RECHTE=Store`. DerivedData und Archiv liegen
   im Arbeitsordner (`arbeit_basis`, ein `.noindex`-Ordner), nicht unter
   `build/`.
3. Die reinen Ressourcen-Bündel unter `Contents/Resources` verlieren im
   Archiv ihre Signatur (`store_ressourcenbuendel_entsiegeln`). Swift Package
   Manager legt sie für Plugins mit Ressourcen an, etwa
   `share_plus_share_plus.bundle` mit dem Privacy-Manifest; ein Programm
   enthalten sie nicht. Xcode signiert sie beim Archivieren mit der
   Entwickleridentität, der Export signiert sie aber nicht neu. App Store
   Connect lehnte 3.81.0 (381000) deshalb mit ITMS-90284 ab. Ohne eigene
   Signatur versiegelt die Signatur der App sie als gewöhnliche Dateien, wie
   CocoaPods es mit seinen Ressourcen-Bündeln ohnehin hält.
4. `xcodebuild -exportArchive` mit `method app-store-connect`. Das ergibt
   ein mit dem Installer-Zertifikat signiertes `.pkg`.
5. Prüfung des Pakets (`_pruefe_store_paket`), die abfängt, was App Store
   Connect sonst erst nach dem Hochladen ablehnt:
   - Kennung, Fassung, Build-Nummer und Kategorie
   - die Rechte: Sandbox an, kein `get-task-allow`, passende
     `application-identifier` und `team-identifier`, keine Ausnahme außer der
     für `/Volumes/`, keine Hardened-Runtime-Ausnahmen
   - das eingebettete Profil: macOS, keine Geräteliste, nicht für alle Geräte
   - die Signatur der App (`codesign --verify --deep --strict`)
   - die Signatur jedes Teils: Bündel, Frameworks und Bibliotheken tragen
     „Apple Distribution“ bzw. „3rd Party Mac Developer Application“, keins
     die Entwickleridentität (`store_signatur_maengel`)
6. Mit `--hochladen` dasselbe Archiv mit `destination upload`.
7. Aufräumen: DerivedData, Archiv und die zur Prüfung ausgepackte App werden
   gelöscht. Das Paket und `SHA256SUMS.txt` liegen danach in
   `<upload_basis>/PhotoVault-MacAppStore-v<fassung>-<build>/`.

**Das Paket nie auf dem eigenen Mac installieren.** Es trägt dieselbe Kennung
wie die installierte App und öffnet deren Bibliothek. Eine für den Store
signierte App startet außerdem nur, wenn sie aus dem Store kommt.

## Rechte der Store-Fassung und ihre Begründung

App Store Connect fragt bei der Einreichung nach dem Zweck jeder
Sandbox-Ausnahme. Die Antworten:

| Recht | Wofür |
|---|---|
| `app-sandbox` | Pflicht im Mac App Store |
| `files.user-selected.read-write` | Ordner und Dateien, die man selbst wählt: Speicherort der Bibliothek, Import, Export, Sicherungsziel |
| `files.bookmarks.app-scope` | Der gewählte Speicherort der Bibliothek bleibt nach einem Neustart erreichbar |
| `personal-information.location` | Nur auf Knopfdruck: zeigt den eigenen Standort auf der Karte an. Er wird weder gespeichert noch verschickt (`NSLocationUsageDescription`) |
| `network.client` | Optionaler eigener Photo Vault Server, Kartenkacheln, Laden der Erkennungsmodelle |
| `network.server` | Nur `127.0.0.1`: Nach der Anmeldung beim Anbieter (OIDC) kehrt der Browser über einen Port auf diesem Rechner zur App zurück |
| `temporary-exception.files.absolute-path.read-only` `/Volumes/` | „Von Kamera importieren“: Die App erkennt eingesteckte Speicherkarten und Kameras und liest deren `DCIM`-Ordner, ohne dass man ihn erst im Dialog wählen muss. Nur lesend; der Import kopiert und löscht nichts auf der Karte |

Die Ausnahme für `/Volumes/` ist die einzige, die Apple ablehnen könnte.
Falls das passiert, bleibt der Import von Karte über „Dateien importieren“
mit dem Ordnerdialog möglich. Dann fällt die Ausnahme weg, und die
automatische Erkennung eingesteckter Karten gibt es nur in der
Developer-ID-Fassung.

## Weitere Prüfpunkte

- **Kein Konto nötig.** Die Mac-App arbeitet ohne Server und ohne Anmeldung.
  Der eigene Server ist optional.
- **Konto löschen (Richtlinie 5.1.1 (v)).** Wer mit der App ein Konto auf
  einem eigenen Server angelegt hat, kann es auch in der App löschen:
  Einstellungen → Server → „Mein Konto …“ → „Konto löschen …“. Gefragt wird
  nach dem Passwort und, falls eingerichtet, nach dem Code aus der
  Authenticator-App. Der Server löscht das Konto sofort und meldet seine
  Geräte ab. Die Fotos legt er noch 30 Tage beiseite und löscht sie danach
  endgültig. Die Kopie auf diesem Mac bleibt wie beim Trennen als eigene
  Bibliothek erhalten.
- **Erkennungsmodelle (Richtlinie 2.5.2).** Modelle für Gesichter,
  Bildinhalt und Texterkennung lädt die App auf Wunsch nach. Das sind
  ONNX-Daten, die von der eingebauten ONNX Runtime ausgewertet werden, kein
  ausführbarer Code.
- **Verschlüsselung.** Außer HTTPS über das System nutzt die App AES-256-GCM
  mit PBKDF2 (Dart-Paket `cryptography`) für den gesperrten Ordner und
  verschlüsselte Sicherungen. Deshalb setzt die Info.plist
  `ITSAppUsesNonExemptEncryption` nicht. Die Exportfrage wird in App Store
  Connect beim Build beantwortet (TestFlight → Build → „Fehlende
  Konformität“ → Verwalten): Standardalgorithmen, nichts Eigenes. Solange
  sie offen ist, lässt sich der Build keiner Version zuordnen.
- **Frankreich.** Wer bei Standardalgorithmen den Vertrieb in Frankreich
  bejaht, muss erst Unterlagen zur Verschlüsselung hochladen. Nach Apples
  Freigabe kommt ein Schlüssel für `ITSEncryptionExportComplianceCode` in
  die Info.plist, also ein neuer Build. Deshalb ist Frankreich seit 3.81.0
  aus der Verfügbarkeit genommen und die Frage mit „Nein“ beantwortet
  (#584).
- **China (Festland).** Dort verlangt App Store Connect für Apps mit
  KI-Funktionen (Gesichter, Bildinhalt, Tiere) eine Sicherheitsbewertung und
  eine Registrierung als Dienst für KI-generierte Inhalte. Wie bei der
  iPhone-App ist China deshalb nicht in der Verfügbarkeit; Hongkong, Macau
  und Taiwan sind es.
- **App-Sandbox-Informationen.** App Store Connect übernimmt die Ausnahmen
  nicht aus dem Build. Auf der Versionsseite trägt man die Ausnahme für
  `/Volumes/` über „+“ selbst ein und begründet sie (Text wie in den
  Prüfhinweisen).
- **Datenschutz.** `macos/Runner/PrivacyInfo.xcprivacy`: kein Tracking, keine
  erfassten Daten. Begründete Zugriffe: `UserDefaults` (CA92.1, eigene
  Einstellungen) und Dateizeiten (C617.1 und 3B52.1, Dateien in der eigenen
  Bibliothek und vom Nutzer gewählte Dateien).
- **Kategorie.** `LSApplicationCategoryType` ist
  `public.app-category.photography`.
