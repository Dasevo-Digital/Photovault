import BackgroundTasks
import Flutter
import UIKit
import UserNotifications
import WidgetKit
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Die Sicherung der Kamerarolle im Hintergrund: Die Aufgabe läuft in
    // einer eigenen Flutter-Engine, die die Plugins selbst braucht. Beide
    // Anmeldungen müssen vor dem Ende von didFinishLaunching geschehen –
    // mit Szenen meldet Flutter die Plugins sonst zu spät an.
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
      if let registrar = registry.registrar(forPlugin: "Zusatzfotos") {
        Zusatzfotokanal.richteEin(registrar)
      }
      if let registrar = registry.registrar(forPlugin: "Netz") {
        Netzkanal.richteEin(registrar)
      }
    }
    Abdeckung.richteEin()
    // Ein Tipp auf die Erinnerung eines Rituals (#725) startet die App und
    // kommt gleich danach.
    Rituale.richteMitteilungenEin()
    // Das Widget „Vor x Jahren“ (#467): Den Zustand der App-Sperre sagt
    // sonst erst Flutter, wenn die Oberfläche startet. So stimmt er auch,
    // wenn iOS die App nach einem Update nur für die Sicherung im
    // Hintergrund startet; Abdeckung.an ist dieselbe Einstellung. Vor dem
    // ersten Entsperren liest UserDefaults nur „aus“.
    if application.isProtectedDataAvailable {
      GemeinsameAppSperre.gleiche(Abdeckung.an)
    }
    WorkmanagerPlugin.registerBGProcessingTask(withIdentifier: "de.dasevo.photovault.sicherung")
    // Kurze Auffrischungen über den Tag (BGAppRefreshTask, rund 30 s je
    // Lauf): Die Verarbeitungsaufgabe allein lässt iOS meist nur nachts am
    // Ladekabel laufen (#214).
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: "de.dasevo.photovault.sicherung.kurz",
      earliestBeginInSeconds: NSNumber(value: 15 * 60))
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Das Video des Überfluges (lib/seiten/landschaft.dart).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Flugvideo") {
      Flugvideokanal.richteEin(registrar)
    }
    // AirPlay im Betrachter (lib/fernseher.dart).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Fernseher") {
      Fernseherkanal.richteEin(registrar)
    }
    // HDR-Fotos im Betrachter (lib/hdr.dart, #669).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HdrBild") {
      HdrBildKanal.richteEin(registrar)
    }
    // Das Recht für Mitteilungen (lib/benachrichtigungen.dart, #731).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Benachrichtigungen") {
      Benachrichtigungskanal.richteEin(registrar)
    }
    // Ort und Datum für „Aufs Gerät“ (lib/seiten/auswahl.dart, #706).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Geraeteablage") {
      Geraeteablagekanal.richteEin(registrar)
    }
    // Ein Tipp auf das Widget „Fotos aus …“ öffnet das Foto (#701).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Widgetziel") {
      Widgetziel.richteEin(registrar)
    }
    // Erinnerungen und Kamera der Fotorituale (#725).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Rituale") {
      Rituale.richteEin(registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Zusatzfotos") {
      Zusatzfotokanal.richteEin(registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Netz") {
      Netzkanal.richteEin(registrar)
    }
    // Nur hier, nicht in der Engine der Hintergrundaufgabe: Weiterlaufen
    // begleitet einen Lauf der offenen App.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Weiterlaufen") {
      Weiterlaufkanal.richteEin(registrar)
    }
    // Die Verbindung für Widget und Teilen-Erweiterung (lib/gemeinsam.dart).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Gemeinsam") {
      let kanal = FlutterMethodChannel(
        name: "de.dasevo.photovault/gemeinsam", binaryMessenger: registrar.messenger())
      kanal.setMethodCallHandler { aufruf, antwort in
        switch aufruf.method {
        case "setze":
          guard let w = aufruf.arguments as? [String: Any],
            let server = w["server"] as? String, let token = w["token"] as? String
          else {
            antwort(FlutterError(code: "werte", message: nil, details: nil))
            return
          }
          let ok = GemeinsameVerbindung.schreibe(
            GemeinsameVerbindung(
              server: server, token: token, heim: w["heim"] as? String,
              fingerabdruck: w["fingerabdruck"] as? String))
          WidgetCenter.shared.reloadAllTimelines()
          antwort(ok ? nil : FlutterError(code: "schluesselbund", message: nil, details: nil))
        case "loesche":
          GemeinsameVerbindung.schreibe(nil)
          WidgetCenter.shared.reloadAllTimelines()
          antwort(nil)
        case "sprache":
          // Die Wahl aus den Einstellungen für Widget und Teilen (#733).
          if Sprache.schreibe(aufruf.arguments as? String) {
            WidgetCenter.shared.reloadAllTimelines()
          }
          antwort(nil)
        case "sofort":
          guard let w = aufruf.arguments as? [String: Any],
            let an = w["an"] as? Bool, let videos = w["videos"] as? Bool,
            let nurWlan = w["nurWlan"] as? Bool, let alben = w["alben"] as? [String]
          else {
            antwort(FlutterError(code: "werte", message: nil, details: nil))
            return
          }
          Sofortsteuerung.reihe.async {
            let stand = Sofortsteuerung.setze(
              an: an, videos: videos, nurWlan: nurWlan, alben: alben)
            DispatchQueue.main.async { antwort(stand) }
          }
        case "abdeckung":
          Abdeckung.an = (aufruf.arguments as? Bool) ?? false
          antwort(nil)
        case "appSperre":
          guard let an = aufruf.arguments as? Bool else {
            antwort(FlutterError(code: "werte", message: nil, details: nil))
            return
          }
          antwort(
            GemeinsameAppSperre.gleiche(an)
              ? nil : FlutterError(code: "schluesselbund", message: nil, details: nil))
        case "laufzeit":
          // Die Frist der App-Sperre (#382): CLOCK_MONOTONIC zählt auch,
          // während das Gerät schläft, und lässt sich anders als die
          // Uhrzeit nicht zurückstellen.
          antwort(Int64(clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1_000_000))
        case "sperrt":
          Abdeckung.schliesseBlaetter()
          Ritualkamera.schliesse()
          antwort(nil)
        case "ohneBackup":
          // #595: Kopie, Token und Geräteschlüssel nicht in iCloud- und
          // Rechner-Backups. Gilt für den Ordner samt Inhalt.
          guard let pfad = aufruf.arguments as? String else {
            antwort(FlutterError(code: "werte", message: nil, details: nil))
            return
          }
          var url = URL(fileURLWithPath: pfad, isDirectory: true)
          var werte = URLResourceValues()
          werte.isExcludedFromBackup = true
          do {
            try url.setResourceValues(werte)
            antwort(nil)
          } catch {
            antwort(FlutterError(code: "backup", message: "\(error)", details: nil))
          }
        case "sofortbericht":
          antwort(Sofortsteuerung.bericht)
        case "sofortGeschafft":
          let ms = aufruf.arguments as? Int64
          Sofortsteuerung.reihe.async {
            if let ms {
              Sofortsteuerung.geschafft(bis: Date(timeIntervalSince1970: Double(ms) / 1000))
            }
            DispatchQueue.main.async { antwort(nil) }
          }
        default:
          antwort(FlutterMethodNotImplemented)
        }
      }
    }
  }
}

extension GemeinsameAppSperre {
  /// Merkt sich den Zustand der App-Sperre für das Widget (#467). Hat er
  /// sich geändert, zeichnet es sofort neu: Ein Foto, das es noch zeigt,
  /// weicht dem Schloss. `false`, wenn der Schlüsselbund nicht schreibt.
  @discardableResult
  static func gleiche(_ an: Bool) -> Bool {
    guard self.an != an else { return true }
    let ok = schreibe(an)
    WidgetCenter.shared.reloadAllTimelines()
    return ok
  }
}

/// Das Recht für Mitteilungen (#731, lib/benachrichtigungen.dart). Die
/// Sicherung braucht es unter iOS nicht; die Dart-Seite fragt nur, wenn
/// ein Aufrufer Mitteilungen auch unter iOS zeigen will.
enum Benachrichtigungskanal {
  static func richteEin(_ registrar: FlutterPluginRegistrar) {
    let kanal = FlutterMethodChannel(
      name: "de.dasevo.photovault/benachrichtigungen", binaryMessenger: registrar.messenger())
    kanal.setMethodCallHandler { aufruf, antwort in
      let zentrale = UNUserNotificationCenter.current()
      switch aufruf.method {
      case "erlaubt":
        zentrale.getNotificationSettings { e in
          let erlaubt: [UNAuthorizationStatus] = [.authorized, .provisional, .ephemeral]
          let an = erlaubt.contains(e.authorizationStatus)
          DispatchQueue.main.async { antwort(an) }
        }
      case "frage":
        // Einmal entschieden, fragt iOS nicht noch einmal und sagt nur, wie.
        zentrale.requestAuthorization(options: [.alert, .sound, .badge]) { an, _ in
          DispatchQueue.main.async { antwort(an) }
        }
      case "einstellungen":
        let ziel: String
        if #available(iOS 16.0, *) {
          ziel = UIApplication.openNotificationSettingsURLString
        } else {
          ziel = UIApplication.openSettingsURLString
        }
        if let url = URL(string: ziel) {
          UIApplication.shared.open(url)
        }
        antwort(nil)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
  }
}

/// Serienbilder (#314), Bearbeitungen aus der Fotos-App (#704) und
/// Zeitlupen (#750) für die Sicherung, in der App und in der Engine der
/// Hintergrundaufgabe.
enum Zusatzfotokanal {
  private static let reihe = DispatchQueue(
    label: "de.dasevo.photovault.zusatzfotos", qos: .userInitiated)

  static func richteEin(_ registrar: FlutterPluginRegistrar) {
    let kanal = FlutterMethodChannel(
      name: "de.dasevo.photovault/zusatzfotos", binaryMessenger: registrar.messenger())
    kanal.setMethodCallHandler { aufruf, antwort in
      let w = aufruf.arguments as? [String: Any] ?? [:]
      let melde: (Any?) -> Void = { wert in DispatchQueue.main.async { antwort(wert) } }
      reihe.async {
        switch aufruf.method {
        case "liste":
          melde(Zusatzfotos.liste(alben: w["alben"] as? [String] ?? []))
        case "serienglieder":
          melde(Zusatzfotos.serienglieder(w["kennungen"] as? [String] ?? []))
        case "dateien":
          guard let kennung = w["kennung"] as? String else {
            melde(nil)
            return
          }
          Zusatzfotos.dateien(kennung: kennung, fertig: melde)
        case "bearbeitung":
          // In Fotos bearbeitete Bilder mit ihren Aufnahmedaten (#704).
          guard let kennung = w["kennung"] as? String else {
            melde(nil)
            return
          }
          Zusatzfotos.bearbeitung(kennung: kennung, fertig: melde)
        case "videofassung":
          // Zeitlupen und in Fotos bearbeitete Videos, wie Fotos sie
          // abspielt (#750).
          guard let kennung = w["kennung"] as? String else {
            melde(nil)
            return
          }
          Zusatzfotos.videofassung(
            kennung: kennung, bekannt: w["bekannt"] as? String,
            fortschritt: { anteil in
              // Wie weit Download und Rendern sind (#770), an dieselbe
              // Engine, die gefragt hat.
              DispatchQueue.main.async {
                kanal.invokeMethod(
                  "videofassungFortschritt", arguments: ["kennung": kennung, "anteil": anteil])
              }
            }, fertig: melde)
        case "kennzeichen":
          // Nur das Kennzeichen der Bearbeitung, ohne Original (#772).
          guard let kennung = w["kennung"] as? String else {
            melde(nil)
            return
          }
          Zusatzfotos.kennzeichen(kennung: kennung, fertig: melde)
        case "videofassungAbbrechen":
          // Der Lauf hört auf oder wartet nicht länger (#768).
          if let kennung = w["kennung"] as? String {
            Zusatzfotos.videofassungAbbrechen(kennung: kennung)
          }
          melde(nil)
        case "videofassungErledigt":
          // Die Fassung ist sicher; die aufgehobene Datei kann weg (#768).
          if let kennung = w["kennung"] as? String {
            Zusatzfotos.videofassungErledigt(kennung: kennung)
          }
          melde(nil)
        case "aufraeumen":
          Zusatzfotos.aufraeumen()
          melde(nil)
        default:
          melde(FlutterMethodNotImplemented)
        }
      }
    }
  }
}

/// Ob das Netz teuer ist (#705, lib/sicherung/netz.dart), in der App und
/// in der Engine der Hintergrundaufgabe.
enum Netzkanal {
  private static let reihe = DispatchQueue(
    label: "de.dasevo.photovault.netzkanal", qos: .utility)

  static func richteEin(_ registrar: FlutterPluginRegistrar) {
    let kanal = FlutterMethodChannel(
      name: "de.dasevo.photovault/netz", binaryMessenger: registrar.messenger())
    kanal.setMethodCallHandler { aufruf, antwort in
      guard aufruf.method == "teuer" else {
        antwort(FlutterMethodNotImplemented)
        return
      }
      reihe.async {
        let teuer = Netzpruefung.teuer()
        DispatchQueue.main.async { antwort(teuer) }
      }
    }
  }
}

/// Eine Sicherung, die der Nutzer angestossen hat, läuft ausserhalb der
/// App weiter (#707, lib/sicherung/weiterlaufen.dart).
///
/// Ab iOS 26 über eine BGContinuedProcessingTask: Das System zeigt ihren
/// Stand, auch auf dem gesperrten Bildschirm, und lässt die App laufen,
/// bis die Sicherung fertig ist, der Nutzer sie dort beendet oder es die
/// Zeit braucht. Sonst, und solange die Aufgabe nicht begonnen hat, die
/// kurze Hintergrundzeit jeder App (beginBackgroundTask). Endet die Zeit,
/// hört der Lauf auf („abgelaufen“); der nächste macht dort weiter.
///
/// Alles auf dem Hauptthread.
enum Weiterlaufkanal {
  private struct Stand {
    let erledigt: Int64
    let gesamt: Int64
    let titel: String
    let untertitel: String
  }

  private static var kanal: FlutterMethodChannel?
  /// Die Aufgabe, sobald das System sie begonnen hat.
  private static var aufgabe: BGTask?
  /// Eingereicht, aber noch nicht begonnen.
  private static var eingereicht: String?
  private static var stand: Stand?
  private static var frist = UIBackgroundTaskIdentifier.invalid

  static func richteEin(_ registrar: FlutterPluginRegistrar) {
    let k = FlutterMethodChannel(
      name: "de.dasevo.photovault/weiterlaufen", binaryMessenger: registrar.messenger())
    kanal = k
    k.setMethodCallHandler { aufruf, antwort in
      let w = aufruf.arguments as? [String: Any] ?? [:]
      switch aufruf.method {
      case "beginne":
        antwort(
          beginne(
            titel: w["titel"] as? String ?? "", untertitel: w["untertitel"] as? String ?? ""))
      case "melde":
        melde(
          Stand(
            erledigt: (w["erledigt"] as? NSNumber)?.int64Value ?? 0,
            gesamt: (w["gesamt"] as? NSNumber)?.int64Value ?? 0,
            titel: w["titel"] as? String ?? "",
            untertitel: w["untertitel"] as? String ?? ""))
        antwort(nil)
      case "verlassen":
        // Die Aufgabe des Systems hält die App ohnehin wach.
        if aufgabe == nil { nimmFrist() }
        antwort(nil)
      case "zurueck":
        endeFrist()
        antwort(nil)
      case "ende":
        ende()
        antwort(nil)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
  }

  /// Reicht die Aufgabe ein; `false` vor iOS 26 oder wenn das System sie
  /// gerade nicht annimmt.
  private static func beginne(titel: String, untertitel: String) -> Bool {
    guard #available(iOS 26.0, *) else { return false }
    if aufgabe != nil || eingereicht != nil { return true }
    guard let app = Bundle.main.bundleIdentifier else { return false }
    // Die Kennung muss mit der der App beginnen und zum Muster in
    // BGTaskSchedulerPermittedIdentifiers passen (Info.plist); je Lauf
    // eine eigene, denn zweimal anmelden beendet die App.
    let kennung = "\(app).sicherung.\(UUID().uuidString)"
    let angemeldet = BGTaskScheduler.shared.register(forTaskWithIdentifier: kennung, using: .main) {
      gestartet($0, kennung: kennung)
    }
    guard angemeldet else { return false }
    let anfrage = BGContinuedProcessingTaskRequest(
      identifier: kennung, title: titel, subtitle: untertitel)
    // Gleich oder gar nicht: Aus der Warteschlange begänne sie womöglich
    // erst, wenn der Lauf längst vorbei ist.
    anfrage.strategy = .fail
    do {
      try BGTaskScheduler.shared.submit(anfrage)
    } catch {
      NSLog("Weiterlaufen: nicht eingereicht: %@", error.localizedDescription)
      return false
    }
    eingereicht = kennung
    return true
  }

  @available(iOS 26.0, *)
  private static func gestartet(_ task: BGTask, kennung: String) {
    // Der Lauf ist schon vorbei.
    guard eingereicht == kennung, let task = task as? BGContinuedProcessingTask else {
      task.setTaskCompleted(success: true)
      return
    }
    eingereicht = nil
    aufgabe = task
    task.expirationHandler = {
      DispatchQueue.main.async { abgelaufen(task) }
    }
    if let s = stand {
      zeige(s, in: task)
    } else {
      task.progress.totalUnitCount = 1
      task.progress.completedUnitCount = 0
    }
    endeFrist()
  }

  /// Das System braucht die Zeit, oder der Nutzer hat die Sicherung in
  /// der Anzeige beendet.
  private static func abgelaufen(_ task: BGTask) {
    guard aufgabe === task else { return }
    aufgabe = nil
    // Ein paar Sekunden, damit der Lauf aufhört und den Stand schreibt.
    nimmFrist()
    kanal?.invokeMethod("abgelaufen", arguments: nil)
    task.setTaskCompleted(success: false)
  }

  private static func melde(_ s: Stand) {
    stand = s
    if #available(iOS 26.0, *), let task = aufgabe as? BGContinuedProcessingTask {
      zeige(s, in: task)
    }
  }

  @available(iOS 26.0, *)
  private static func zeige(_ s: Stand, in task: BGContinuedProcessingTask) {
    // Der Fortschritt muss weiterrücken, sonst hält iOS die Aufgabe für
    // hängengeblieben; Dart meldet ihn in Tausendsteln je Eintrag.
    task.progress.totalUnitCount = max(s.gesamt, 1)
    task.progress.completedUnitCount = min(s.erledigt, max(s.gesamt, 1))
    task.updateTitle(s.titel, subtitle: s.untertitel)
  }

  private static func ende() {
    if let kennung = eingereicht {
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: kennung)
      eingereicht = nil
    }
    if let task = aufgabe {
      aufgabe = nil
      task.setTaskCompleted(success: true)
    }
    stand = nil
    endeFrist()
  }

  private static func nimmFrist() {
    guard frist == .invalid else { return }
    frist = UIApplication.shared.beginBackgroundTask(withName: "Sicherung") {
      // Gleich vorbei: Der Lauf soll aufhören, der nächste macht an
      // derselben Stelle weiter.
      kanal?.invokeMethod("abgelaufen", arguments: nil)
      endeFrist()
    }
  }

  private static func endeFrist() {
    guard frist != .invalid else { return }
    UIApplication.shared.endBackgroundTask(frist)
    frist = .invalid
  }
}

/// Die Abdeckung im App-Umschalter (#376): iOS macht beim Verlassen ein
/// Bild der App und zeigt es im Umschalter. Ist die App-Sperre an, liegt
/// davor eine leere Fläche – sonst sähe man dort die Fotos, auch wenn die
/// App beim Zurückkommen nach Face ID fragt. Über die Benachrichtigungen
/// der Szenen statt im SceneDelegate: FlutterSceneDelegate gibt dafür keine
/// überschreibbaren Methoden her und braucht seine eigenen.
enum Abdeckung {
  private static let schluessel = "appSperreAbdecken"
  private static var flaechen: [ObjectIdentifier: UIView] = [:]

  static var an: Bool {
    get { UserDefaults.standard.bool(forKey: schluessel) }
    set { UserDefaults.standard.set(newValue, forKey: schluessel) }
  }

  static func richteEin() {
    let mitte = NotificationCenter.default
    mitte.addObserver(forName: UIScene.willDeactivateNotification, object: nil, queue: .main) {
      zeige(auf: $0.object as? UIWindowScene)
    }
    mitte.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) {
      guard let szene = $0.object as? UIWindowScene else { return }
      flaechen.removeValue(forKey: ObjectIdentifier(szene))?.removeFromSuperview()
    }
  }

  /// Die App-Sperre greift (#382): Das Teilen-Blatt zeigt eine Vorschau
  /// der Fotos und läge sonst über der Sperre, die Flutter zeichnet. Nur
  /// dieses Blatt – die Auswahl der Fotomediathek oder der Browser zeigen
  /// nichts aus der App, und ihre Plugins warteten nach einem fremden
  /// Schliessen vergeblich auf ihre Antwort.
  ///
  /// share_plus wartet auf `completionWithItemsHandler`. Ob iOS ihn beim
  /// Schliessen von aussen noch ruft, ist nicht zugesagt; zweimal darf er
  /// nicht kommen. Darum nehmen wir ihn vorher an uns und rufen ihn genau
  /// einmal selbst: abgebrochen.
  static func schliesseBlaetter() {
    for szene in UIApplication.shared.connectedScenes {
      guard let szene = szene as? UIWindowScene else { continue }
      for fenster in szene.windows {
        var oben = fenster.rootViewController?.presentedViewController
        while let blatt = oben {
          if let teilen = blatt as? UIActivityViewController {
            // Blendet es gerade erst ein, ginge ein dismiss jetzt unter, und
            // das Blatt stünde danach über der Sperre: dann erst, wenn es
            // steht (#396).
            if teilen.isBeingPresented, let lauf = teilen.transitionCoordinator,
              lauf.animate(alongsideTransition: nil, completion: { _ in schliesse(teilen) })
            {
              break
            }
            schliesse(teilen)
            break
          }
          oben = blatt.presentedViewController
        }
      }
    }
  }

  private static func schliesse(_ teilen: UIActivityViewController) {
    let fertig = teilen.completionWithItemsHandler
    teilen.completionWithItemsHandler = nil
    // Über den, der es zeigt: Hat das Blatt selbst schon etwas geöffnet
    // (Mail, Nachrichten, „In Dateien sichern“), schlösse ein dismiss am
    // Blatt nur dieses – das Blatt bliebe mit Vorschau und Aktionen über
    // der Sperre stehen (#382).
    (teilen.presentingViewController ?? teilen).dismiss(animated: false)
    fertig?(nil, false, nil, nil)
  }

  private static func zeige(auf szene: UIWindowScene?) {
    guard an, let szene, flaechen[ObjectIdentifier(szene)] == nil,
      let fenster = szene.windows.first(where: { $0.isKeyWindow }) ?? szene.windows.first
    else { return }
    let flaeche = UIView(frame: fenster.bounds)
    flaeche.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    flaeche.backgroundColor = .systemBackground
    let schloss = UIImageView(image: UIImage(systemName: "lock.fill"))
    schloss.tintColor = .secondaryLabel
    schloss.translatesAutoresizingMaskIntoConstraints = false
    flaeche.addSubview(schloss)
    NSLayoutConstraint.activate([
      schloss.centerXAnchor.constraint(equalTo: flaeche.centerXAnchor),
      schloss.centerYAnchor.constraint(equalTo: flaeche.centerYAnchor),
    ])
    fenster.addSubview(flaeche)
    flaechen[ObjectIdentifier(szene)] = flaeche
  }
}
