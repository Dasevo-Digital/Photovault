import AVFoundation
import Flutter
import UIKit
import UserNotifications

/// Die Fotorituale (#725, lib/rituale/ritualkanal.dart): die Erinnerungen
/// zur Uhrzeit und die Kamera mit dem letzten Foto als Vorlage.
///
/// **Einzelne Mitteilungen.** Dart plant jeden Termin für sich
/// (`plane`): Ein wiederholter Auslöser liesse sich nicht für den Tag
/// aussetzen, an dem schon ein Foto im Album liegt. Die Kennungen beginnen
/// mit `ritual-`; was sonst ansteht, bleibt unberührt.
///
/// **Der Tipp.** Die Mitteilung trägt das Album; ein Tipp merkt es sich,
/// Dart holt es mit `offen` ab – beim Start, beim Zurückkommen und nach
/// `neu`, wenn die App schon läuft. Die Kamera öffnet erst Dart, und nur,
/// wenn weder die App-Sperre noch die Gastansicht davor steht.
final class Rituale: NSObject, UNUserNotificationCenterDelegate {
  private static let praefix = "ritual-"
  private static let schluessel = "ritualAlbum"
  private static let einzig = Rituale()
  private static var kanal: FlutterMethodChannel?
  private static var offen: String?

  /// Wer vor uns die Mitteilungen bekam; alles, was kein Ritual ist, geht
  /// an ihn weiter.
  private weak var vorher: UNUserNotificationCenterDelegate?

  /// In didFinishLaunching: Startet ein Tipp die App, kommt er gleich
  /// danach und muss uns schon finden.
  static func richteMitteilungenEin() {
    let mitte = UNUserNotificationCenter.current()
    guard mitte.delegate !== einzig else { return }
    einzig.vorher = mitte.delegate
    mitte.delegate = einzig
  }

  static func richteEin(_ registrar: FlutterPluginRegistrar) {
    let k = FlutterMethodChannel(
      name: "de.dasevo.photovault/rituale", binaryMessenger: registrar.messenger())
    k.setMethodCallHandler { aufruf, antwort in
      let w = aufruf.arguments as? [String: Any] ?? [:]
      switch aufruf.method {
      case "plane":
        plane(
          w["erinnerungen"] as? [[String: Any]] ?? [],
          zurueck: w["zurueck"] as? [[String: Any]] ?? [], fertig: antwort)
      case "erlaubt":
        UNUserNotificationCenter.current().getNotificationSettings { s in
          let ja = s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
          DispatchQueue.main.async { antwort(ja) }
        }
      case "erlaube":
        erlaube(einstellungen: w["einstellungen"] as? Bool ?? false, fertig: antwort)
      case "offen":
        antwort(offen)
        offen = nil
      case "aufnehmen":
        Ritualkamera.oeffne(
          vorlage: w["vorlage"] as? String,
          texte: w["texte"] as? [String: String] ?? [:], fertig: antwort)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  /// Ohne Erlaubnis für Mitteilungen – auch solange die Frage danach noch
  /// offen ist – lehnt iOS jede Mitteilung ab. Das geht als Fehler an Dart:
  /// Der Planer merkt sich den Plan dann nicht und plant beim nächsten
  /// Anlass neu (lib/rituale/ritualplan.dart).
  private static func plane(
    _ erinnerungen: [[String: Any]], zurueck: [[String: Any]], fertig: @escaping FlutterResult
  ) {
    let mitte = UNUserNotificationCenter.current()
    let neu = Set(erinnerungen.compactMap { $0["kennung"] as? String })
    mitte.getPendingNotificationRequests { anstehend in
      // Eine Mitteilung mit derselben Kennung ersetzt die alte; wegnehmen
      // nur, was nicht mehr geplant ist.
      let weg = anstehend.map(\.identifier).filter { $0.hasPrefix(praefix) && !neu.contains($0) }
      mitte.removePendingNotificationRequests(withIdentifiers: weg)
      let gruppe = DispatchGroup()
      let fehler = Ersterfehler()
      for e in erinnerungen {
        guard let kennung = e["kennung"] as? String, kennung.hasPrefix(praefix),
          let ms = (e["zeit"] as? NSNumber)?.doubleValue, let album = e["album"] as? String
        else { continue }
        let inhalt = UNMutableNotificationContent()
        inhalt.title = e["titel"] as? String ?? ""
        inhalt.body = e["text"] as? String ?? ""
        inhalt.sound = .default
        inhalt.threadIdentifier = "rituale"
        inhalt.userInfo = [schluessel: album]
        // Ohne Zeitzone: Die Uhrzeit gilt dort, wo das Telefon gerade ist.
        let teile = Calendar.current.dateComponents(
          [.year, .month, .day, .hour, .minute],
          from: Date(timeIntervalSince1970: ms / 1000))
        let ausloeser = UNCalendarNotificationTrigger(dateMatching: teile, repeats: false)
        gruppe.enter()
        mitte.add(UNNotificationRequest(identifier: kennung, content: inhalt, trigger: ausloeser)) {
          f in
          if let f { fehler.merke(f) }
          gruppe.leave()
        }
      }
      // Vom Tag ist schon ein Foto da: Die gezeigte Mitteilung verschwindet.
      let erledigt = zurueck.compactMap { $0["kennung"] as? String }.filter {
        $0.hasPrefix(praefix)
      }
      if !erledigt.isEmpty { mitte.removeDeliveredNotifications(withIdentifiers: erledigt) }
      gruppe.notify(queue: .main) {
        if let f = fehler.wert {
          fertig(FlutterError(code: "abgelehnt", message: f.localizedDescription, details: nil))
        } else {
          fertig(nil)
        }
      }
    }
  }

  /// Der erste Fehler von `add`; die Antworten kommen auf beliebigen
  /// Threads.
  private final class Ersterfehler: @unchecked Sendable {
    private let schloss = NSLock()
    private var erster: Error?

    func merke(_ f: Error) {
      schloss.lock()
      if erster == nil { erster = f }
      schloss.unlock()
    }

    var wert: Error? {
      schloss.lock()
      defer { schloss.unlock() }
      return erster
    }
  }

  /// Die kleinste eigene Frage nach den Mitteilungen: Banner und Ton, kein
  /// Kennzeichen am Symbol. Hat der Nutzer schon abgelehnt, fragt iOS nicht
  /// noch einmal; mit [einstellungen] öffnen dann die Einstellungen.
  private static func erlaube(einstellungen: Bool, fertig: @escaping FlutterResult) {
    let mitte = UNUserNotificationCenter.current()
    mitte.getNotificationSettings { s in
      DispatchQueue.main.async {
        switch s.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
          fertig(true)
        case .denied:
          if einstellungen {
            let adresse: String
            if #available(iOS 16.0, *) {
              adresse = UIApplication.openNotificationSettingsURLString
            } else {
              adresse = UIApplication.openSettingsURLString
            }
            if let url = URL(string: adresse) { UIApplication.shared.open(url) }
          }
          fertig(false)
        default:
          mitte.requestAuthorization(options: [.alert, .sound]) { ja, _ in
            DispatchQueue.main.async { fertig(ja) }
          }
        }
      }
    }
  }

  private static func istRitual(_ n: UNNotification) -> Bool {
    n.request.identifier.hasPrefix(praefix)
  }

  // Auch in der offenen App ein Banner: Wer gerade Fotos ansieht, soll das
  // Ritual nicht verpassen.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler:
      @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if Rituale.istRitual(notification) {
      completionHandler([.banner, .list, .sound])
    } else if let v = vorher,
      v.responds(
        to: #selector(
          UNUserNotificationCenterDelegate.userNotificationCenter(_:willPresent:withCompletionHandler:)
        ))
    {
      v.userNotificationCenter?(
        center, willPresent: notification, withCompletionHandler: completionHandler)
    } else {
      completionHandler([])
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if Rituale.istRitual(response.notification) {
      if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
        let album = response.notification.request.content.userInfo[Rituale.schluessel] as? String,
        !album.isEmpty
      {
        Rituale.offen = album
        Rituale.kanal?.invokeMethod("neu", arguments: nil)
      }
      completionHandler()
    } else if let v = vorher,
      v.responds(
        to: #selector(
          UNUserNotificationCenterDelegate.userNotificationCenter(
            _:didReceive:withCompletionHandler:)))
    {
      v.userNotificationCenter?(
        center, didReceive: response, withCompletionHandler: completionHandler)
    } else {
      completionHandler()
    }
  }
}

/// Die Kamera eines Rituals: der Sucher, darüber halb durchsichtig das
/// letzte Foto des Rituals, damit Blickwinkel und Abstand gleich bleiben.
///
/// UIImagePickerController ohne eigene Knöpfe: Nur so liegt der Sucher an
/// einer bekannten Stelle – oben, im Format 4:3, so breit wie der
/// Bildschirm –, und die Vorlage deckt sich mit ihm. Wir rücken ihn unter
/// die Statusleiste und legen Auslöser, Abbrechen, Kamerawechsel und den
/// Schalter für die Vorlage selbst darunter.
///
/// **App-Sperre.** Die Kamera liegt über der Ansicht von Flutter, nicht an
/// ihrer Stelle (`overFullScreen`): Bei `fullScreen` nimmt UIKit die
/// Ansicht aus dem Fenster, Flutter meldet dann „paused“, und danach
/// keinen Wechsel mehr (FlutterViewController.goToApplicationLifecycle
/// fragt nach `viewIfLoaded.window`). Das Öffnen zählte als „weg“ – bei der
/// Frist „Sofort“ sperrte jedes Foto –, ein echter Wechsel in den
/// Hintergrund dagegen gar nicht, und die Kamera stand samt Vorlage noch
/// nach Stunden ohne Face ID da. Geht die App bei eingeschalteter Sperre in
/// den Hintergrund, schliesst die Kamera hier selbst; über die Sperre
/// entscheidet beim Zurückkommen wie sonst Dart.
final class Ritualkamera: NSObject, UIImagePickerControllerDelegate,
  UINavigationControllerDelegate
{
  private static var offen: Ritualkamera?

  /// Zählt jedes Schliessen von aussen. Eine Kamera, die beim Schliessen
  /// noch auf die Frage nach dem Kamerazugriff wartet, geht danach nicht
  /// mehr auf – sie stünde sonst über der Sperre.
  private static var geschlossen = 0
  private static var beobachtet = false

  private let fertig: FlutterResult
  private let texte: [String: String]
  private let vorlage: UIImage?
  private weak var waehler: UIImagePickerController?
  private weak var vorlagebild: UIImageView?
  private var beantwortet = false

  private init(vorlage: UIImage?, texte: [String: String], fertig: @escaping FlutterResult) {
    self.vorlage = vorlage
    self.texte = texte
    self.fertig = fertig
  }

  static func oeffne(vorlage: String?, texte: [String: String], fertig: @escaping FlutterResult) {
    guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
      fertig(FlutterError(code: "keineKamera", message: nil, details: nil))
      return
    }
    beobachteHintergrund()
    let bild = vorlage.flatMap { UIImage(contentsOfFile: $0) }
    let stand = geschlossen
    let zeige = {
      // Inzwischen gesperrt oder bei eingeschalteter Sperre im Hintergrund
      // gewesen, während iOS nach der Kamera fragte.
      guard stand == geschlossen else {
        fertig(nil)
        return
      }
      // Ein zweiter Tipp, solange sie offen ist: Die erste bleibt.
      guard offen == nil else {
        fertig(nil)
        return
      }
      let k = Ritualkamera(vorlage: bild, texte: texte, fertig: fertig)
      guard k.zeige() else {
        fertig(FlutterError(code: "keineKamera", message: nil, details: nil))
        return
      }
      offen = k
    }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      zeige()
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { ja in
        DispatchQueue.main.async {
          if ja {
            zeige()
          } else {
            fertig(FlutterError(code: "keinZugriff", message: nil, details: nil))
          }
        }
      }
    default:
      fertig(FlutterError(code: "keinZugriff", message: nil, details: nil))
    }
  }

  /// Die App-Sperre greift: Die Vorlage ist ein Foto aus der Bibliothek und
  /// gehört nicht über die Sperre.
  static func schliesse() {
    geschlossen += 1
    guard let k = offen else { return }
    k.antworte(nil)
    guard let w = k.waehler else { return }
    // Blendet sie gerade erst ein, ginge ein dismiss jetzt unter, und die
    // Kamera stünde danach über der Sperre: dann erst, wenn sie steht
    // (wie das Teilen-Blatt, #396).
    if w.isBeingPresented, let lauf = w.transitionCoordinator,
      lauf.animate(
        alongsideTransition: nil,
        completion: { _ in w.presentingViewController?.dismiss(animated: false) })
    {
      return
    }
    w.presentingViewController?.dismiss(animated: false)
  }

  /// Einmal: Geht die App bei eingeschalteter App-Sperre in den
  /// Hintergrund, schliesst die Kamera. Beim Zurückkommen läge sie sonst
  /// mit der Vorlage da, bis Dart von der Rückkehr erfährt und sperrt –
  /// oder, wenn die Frist noch läuft, für jeden, der das Telefon hat.
  /// Ohne Sperre bleibt sie offen.
  private static func beobachteHintergrund() {
    guard !beobachtet else { return }
    beobachtet = true
    NotificationCenter.default.addObserver(
      forName: UIScene.didEnterBackgroundNotification, object: nil, queue: .main
    ) { _ in
      if Abdeckung.an { schliesse() }
    }
  }

  private func antworte(_ wert: Any?) {
    guard !beantwortet else { return }
    beantwortet = true
    Ritualkamera.offen = nil
    fertig(wert)
  }

  private static func oberste() -> UIViewController? {
    let fenster = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    var oben = (fenster.first(where: \.isKeyWindow) ?? fenster.first)?.rootViewController
    while let weiter = oben?.presentedViewController { oben = weiter }
    return oben
  }

  private func zeige() -> Bool {
    guard let ueber = Ritualkamera.oberste() else { return false }
    let w = UIImagePickerController()
    w.sourceType = .camera
    w.cameraCaptureMode = .photo
    w.showsCameraControls = false
    w.delegate = self
    // Über Flutter statt an seiner Stelle: Dann bleibt dessen Ansicht im
    // Fenster, und die App-Sperre erfährt vom Hintergrund (siehe oben).
    // Die Statusleiste bestimmt trotzdem die Kamera, wie bei fullScreen.
    w.modalPresentationStyle = .overFullScreen
    w.modalPresentationCapturesStatusBarAppearance = true
    waehler = w
    let flaeche = UIView(frame: ueber.view.bounds)
    flaeche.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    w.cameraOverlayView = flaeche
    ueber.present(w, animated: true) { [weak self] in self?.richteAus(w, auf: flaeche) }
    return true
  }

  /// Erst, wenn die Kamera steht: Vorher kennt sie die sicheren Ränder nicht.
  private func richteAus(_ w: UIImagePickerController, auf flaeche: UIView) {
    // Flutter liegt darunter: VoiceOver bleibt in der Kamera.
    w.view.accessibilityViewIsModal = true
    flaeche.frame = w.view.bounds
    let rand = w.view.safeAreaInsets
    let breite = flaeche.bounds.width
    let sucher = CGRect(x: 0, y: rand.top, width: breite, height: breite * 4 / 3)
    w.cameraViewTransform = CGAffineTransform(translationX: 0, y: rand.top)

    if let vorlage {
      let v = UIImageView(image: vorlage)
      v.frame = sucher
      v.contentMode = .scaleAspectFill
      v.clipsToBounds = true
      v.alpha = 0.4
      v.isUserInteractionEnabled = false
      flaeche.addSubview(v)
      vorlagebild = v
    }

    let leiste = UIView()
    leiste.translatesAutoresizingMaskIntoConstraints = false
    flaeche.addSubview(leiste)
    let unten = max(sucher.maxY, flaeche.bounds.height - rand.bottom - 120)
    NSLayoutConstraint.activate([
      leiste.leadingAnchor.constraint(equalTo: flaeche.leadingAnchor),
      leiste.trailingAnchor.constraint(equalTo: flaeche.trailingAnchor),
      leiste.topAnchor.constraint(equalTo: flaeche.topAnchor, constant: unten),
      leiste.bottomAnchor.constraint(equalTo: flaeche.safeAreaLayoutGuide.bottomAnchor),
    ])

    let ausloeser = UIButton(type: .system)
    ausloeser.translatesAutoresizingMaskIntoConstraints = false
    ausloeser.setImage(
      UIImage(
        systemName: "circle.inset.filled",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 64)),
      for: .normal)
    ausloeser.tintColor = .white
    ausloeser.accessibilityLabel = texte["ausloesen"]
    ausloeser.addAction(UIAction { [weak w] _ in w?.takePicture() }, for: .touchUpInside)

    let abbrechen = UIButton(type: .system)
    abbrechen.translatesAutoresizingMaskIntoConstraints = false
    abbrechen.setTitle(texte["abbrechen"], for: .normal)
    abbrechen.tintColor = .white
    abbrechen.titleLabel?.font = .preferredFont(forTextStyle: .body)
    abbrechen.addAction(
      UIAction { [weak self, weak w] _ in
        w?.presentingViewController?.dismiss(animated: true)
        self?.antworte(nil)
      }, for: .touchUpInside)

    let wechseln = UIButton(type: .system)
    wechseln.translatesAutoresizingMaskIntoConstraints = false
    wechseln.setImage(
      UIImage(
        systemName: "arrow.triangle.2.circlepath.camera",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 26)),
      for: .normal)
    wechseln.tintColor = .white
    wechseln.accessibilityLabel = texte["wechseln"]
    wechseln.isHidden = !UIImagePickerController.isCameraDeviceAvailable(.front)
    wechseln.addAction(
      UIAction { [weak w] _ in
        guard let w else { return }
        w.cameraDevice = w.cameraDevice == .rear ? .front : .rear
      }, for: .touchUpInside)

    for knopf in [ausloeser, abbrechen, wechseln] { leiste.addSubview(knopf) }
    NSLayoutConstraint.activate([
      ausloeser.centerXAnchor.constraint(equalTo: leiste.centerXAnchor),
      ausloeser.centerYAnchor.constraint(equalTo: leiste.centerYAnchor),
      abbrechen.leadingAnchor.constraint(equalTo: leiste.leadingAnchor, constant: 20),
      abbrechen.centerYAnchor.constraint(equalTo: leiste.centerYAnchor),
      wechseln.trailingAnchor.constraint(equalTo: leiste.trailingAnchor, constant: -20),
      wechseln.centerYAnchor.constraint(equalTo: leiste.centerYAnchor),
    ])

    if vorlage != nil {
      let schalter = UIButton(type: .system)
      schalter.translatesAutoresizingMaskIntoConstraints = false
      schalter.setImage(
        UIImage(
          systemName: "square.on.square",
          withConfiguration: UIImage.SymbolConfiguration(pointSize: 22)),
        for: .normal)
      schalter.tintColor = .white
      schalter.backgroundColor = UIColor.black.withAlphaComponent(0.35)
      schalter.layer.cornerRadius = 20
      schalter.accessibilityLabel = texte["vorlage"]
      schalter.accessibilityTraits.insert(.selected)
      schalter.addAction(
        UIAction { [weak self, weak schalter] _ in
          guard let v = self?.vorlagebild else { return }
          v.isHidden.toggle()
          if v.isHidden {
            schalter?.accessibilityTraits.remove(.selected)
          } else {
            schalter?.accessibilityTraits.insert(.selected)
          }
        }, for: .touchUpInside)
      flaeche.addSubview(schalter)
      NSLayoutConstraint.activate([
        schalter.widthAnchor.constraint(equalToConstant: 40),
        schalter.heightAnchor.constraint(equalToConstant: 40),
        schalter.trailingAnchor.constraint(equalTo: flaeche.trailingAnchor, constant: -12),
        schalter.topAnchor.constraint(equalTo: flaeche.topAnchor, constant: sucher.minY + 12),
      ])
    }
  }

  func imagePickerController(
    _ picker: UIImagePickerController,
    didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
  ) {
    picker.presentingViewController?.dismiss(animated: true)
    // Schon von aussen geschlossen (Sperre, Hintergrund): keine Datei mehr.
    guard !beantwortet else { return }
    guard let bild = info[.originalImage] as? UIImage, let daten = bild.jpegData(compressionQuality: 0.92)
    else {
      antworte(nil)
      return
    }
    let datei = FileManager.default.temporaryDirectory
      .appendingPathComponent("ritual-\(UUID().uuidString).jpg")
    do {
      try daten.write(to: datei, options: .atomic)
      antworte(datei.path)
    } catch {
      antworte(FlutterError(code: "schreiben", message: "\(error)", details: nil))
    }
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    picker.presentingViewController?.dismiss(animated: true)
    antworte(nil)
  }
}
