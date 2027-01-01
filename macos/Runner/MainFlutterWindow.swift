import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  /// Gesetzt, sobald das Schliessen freigegeben ist – siehe
  /// [windowShouldClose].
  private var darfSchliessen = false

  /// Unter diesem Schlüssel liegen Grösse und Ort des Fensters.
  ///
  /// Er darf sich nie ändern: Ein neuer Name hiesse, dass alle ihre
  /// Fenstergrösse verlieren.
  ///
  /// **Warum von Hand und nicht über `setFrameAutosaveName`.** Cocoa
  /// bringt dafür einen Merknamen mit, der eine Zeile statt zwanzig
  /// wäre. Der kann aber zweierlei nicht, was hier gebraucht wird: eine
  /// Untergrenze für die Grösse, und die Frage, ob das gemerkte Fenster
  /// auf einem noch angeschlossenen Bildschirm läge. Beides steht in
  /// [lageZurueckholen]. Ausserdem liegt es damit auf allen drei
  /// Plattformen gleich – unter Linux und Windows gibt es nichts
  /// Eingebautes.
  private static let fensterMerkschluessel = "PhotoVaultFensterlage"

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // macOS bringt eine eigene Fensterwiederherstellung mit, und die
    // greift NACH `awakeFromNib`: Gemessen setzte sie den gemerkten Stand
    // sofort wieder auf den der letzten Sitzung zurueck. Zwei Mechanismen
    // fuer dieselbe Sache streiten sich immer; abgeschaltet wird der
    // fremde, weil nur der eigene die beiden Vorbehalte kennt
    // (Untergrenze, angeschlossener Bildschirm) und weil er auf allen
    // drei Plattformen derselbe ist. Ausserdem laesst die
    // Wiederherstellung nach einem Absturz nichts uebrig - unsere Datei
    // schon.
    self.isRestorable = false
    lageZurueckholen()

    RegisterGeneratedPlugins(registry: flutterViewController)
      ImageConverterChannel.register(with: flutterViewController.registrar(forPlugin: "ImageConverter"))
      LibraryLocationChannel.register(with: flutterViewController.registrar(forPlugin: "LibraryLocation"))
      BeendenChannel.register(with: flutterViewController.registrar(forPlugin: "Beenden"))
      HdrBildKanal.register(with: flutterViewController.registrar(forPlugin: "HdrBild"))
      ZweitfensterChannel.register(
        with: flutterViewController.registrar(forPlugin: "Zweitfenster"),
        engine: flutterViewController.engine,
        hauptfenster: self)

    // Das Fenster ist sein eigener Delegierter, damit der rote Schliessknopf
    // dieselbe Rückfrage auslöst wie Cmd-Q. Über
    // `applicationShouldTerminate` allein käme sie zu spät: Das Fenster wäre
    // dann bereits zu, und ein Abbrechen liesse die App ohne Fenster
    // zurück.
    self.delegate = self

    super.awakeFromNib()
  }

  /// Holt Grösse und Ort des letzten Laufs zurück.
  ///
  /// Nichts Gemerktes, etwas Unleserliches oder ein Fenster, das auf
  /// keinem angeschlossenen Bildschirm mehr läge (ein abgezogener zweiter
  /// Monitor), bleibt ohne Wirkung – dann gilt die Vorgabe. Ein Fenster,
  /// das man nicht sieht, wäre schlimmer als ein zu kleines.
  private func lageZurueckholen() {
    guard let gemerkt = UserDefaults.standard.string(
            forKey: MainFlutterWindow.fensterMerkschluessel)
    else { return }
    let lage = NSRectFromString(gemerkt)
    guard lage.width >= 640, lage.height >= 480 else { return }
    let sichtbar = NSScreen.screens.contains { $0.visibleFrame.intersects(lage) }
    guard sichtbar else { return }
    self.setFrame(lage, display: true)
  }

  private func lageSichern() {
    UserDefaults.standard.set(NSStringFromRect(self.frame),
                              forKey: MainFlutterWindow.fensterMerkschluessel)
  }

  // Beim Ziehen kommt das dutzendfach je Sekunde; UserDefaults sammelt
  // das selbst und schreibt gebündelt auf die Platte.
  func windowDidResize(_ notification: Notification) { lageSichern() }
  func windowDidMove(_ notification: Notification) { lageSichern() }

  // Und noch einmal beim Schliessen: Wer das Fenster maximiert und sofort
  // zumacht, soll es maximiert wiederfinden.
  func windowWillClose(_ notification: Notification) { lageSichern() }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if darfSchliessen { return true }
    BeendenChannel.frage { erlaubt in
      guard erlaubt else { return }
      self.darfSchliessen = true
      // Zurückgestellt, weil `frage` auch synchron antworten kann – ein
      // `close()` mitten in `windowShouldClose` wäre ein Aufruf in sich
      // selbst hinein.
      DispatchQueue.main.async { self.close() }
    }
    return false
  }
}

/// Das zweite Fenster der Sichtung (#511): eine eigene kleine Engine in
/// einem eigenen Fenster, auf Wunsch im Vollbild auf einem anderen
/// Bildschirm.
///
/// **Warum eine zweite Engine und keine zweite Ansicht.** Eine zweite
/// Ansicht derselben Engine verlangt deren Mehrfensterbetrieb; ohne ihn
/// bricht `-[FlutterEngine addViewController:]` mit einer Zusicherung ab,
/// und einschalten lässt er sich nur über eine private Methode, die
/// Flutters noch gesperrte Fensterverwaltung benutzt. Die zweite Engine
/// läuft mit dem Einstieg `zweitfensterEinstieg` (lib/main.dart), öffnet
/// keine Datenbank und zeigt nur, was das Hauptprogramm ihr hierüber
/// schickt. Tasten gehen denselben Weg zurück.
class ZweitfensterChannel: NSObject, NSWindowDelegate {
  private static var instanz: ZweitfensterChannel?

  /// Zum Hauptprogramm.
  private let kanal: FlutterMethodChannel
  private weak var hauptfenster: NSWindow?

  private var fenster: NSWindow?
  private var engine: FlutterEngine?
  /// Zur zweiten Engine.
  private var inhalt: FlutterMethodChannel?
  /// Ob die zweite Engine schon zuhört; bis dahin wartet der letzte Inhalt.
  private var bereit = false
  private var wartend: Any?

  private init(kanal: FlutterMethodChannel, hauptfenster: NSWindow) {
    self.kanal = kanal
    self.hauptfenster = hauptfenster
  }

  static func register(
    with registrar: FlutterPluginRegistrar, engine: FlutterEngine, hauptfenster: NSWindow
  ) {
    let kanal = FlutterMethodChannel(
      name: "photo_vault/zweitfenster", binaryMessenger: registrar.messenger)
    let i = ZweitfensterChannel(kanal: kanal, hauptfenster: hauptfenster)
    instanz = i
    kanal.setMethodCallHandler { aufruf, ergebnis in i.behandle(aufruf, ergebnis) }
  }

  private func behandle(_ aufruf: FlutterMethodCall, _ ergebnis: @escaping FlutterResult) {
    switch aufruf.method {
    case "oeffne":
      let args = aufruf.arguments as? [String: Any]
      ergebnis(
        oeffne(
          titel: args?["titel"] as? String ?? "Photo Vault",
          vollbild: args?["vollbild"] as? Bool ?? true))
    case "zeige":
      wartend = aufruf.arguments
      if bereit { inhalt?.invokeMethod("zeige", arguments: aufruf.arguments) }
      ergebnis(nil)
    case "schliesse":
      fenster?.close()
      ergebnis(nil)
    default:
      ergebnis(FlutterMethodNotImplemented)
    }
  }

  private func oeffne(titel: String, vollbild: Bool) -> Bool {
    if let fenster = fenster {
      fenster.makeKeyAndOrderFront(nil)
      return true
    }
    let engine = FlutterEngine(name: "zweitfenster", project: nil, allowHeadlessExecution: false)
    // Erst die Ansicht, dann der Start: Ohne Kopflos-Betrieb lehnt die
    // Engine `run` ab, solange ihr kein ViewController zugeordnet ist.
    let steuerung = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    guard engine.run(withEntrypoint: "zweitfensterEinstieg") else { return false }

    let inhalt = FlutterMethodChannel(
      name: "photo_vault/zweitfenster/inhalt", binaryMessenger: engine.binaryMessenger)
    inhalt.setMethodCallHandler { [weak self] aufruf, ergebnis in
      guard let self = self else { return ergebnis(nil) }
      switch aufruf.method {
      case "bereit":
        self.bereit = true
        if let w = self.wartend { inhalt.invokeMethod("zeige", arguments: w) }
        self.kanal.invokeMethod("bereit", arguments: nil)
      case "taste":
        self.kanal.invokeMethod("taste", arguments: aufruf.arguments)
      case "schliessen":
        DispatchQueue.main.async { self.fenster?.close() }
      default:
        return ergebnis(FlutterMethodNotImplemented)
      }
      ergebnis(nil)
    }

    // Ein anderer Bildschirm als der des Hauptfensters, wenn es einen gibt.
    let hier = hauptfenster?.screen ?? NSScreen.main
    let anderer = NSScreen.screens.first { $0 != hier }
    guard let ziel = anderer ?? hier ?? NSScreen.screens.first else { return false }
    let rahmen: NSRect
    if anderer != nil {
      rahmen = ziel.visibleFrame
    } else {
      // Nur ein Bildschirm: ein Fenster, halb so gross, in der Mitte.
      let v = ziel.visibleFrame
      rahmen = NSRect(
        x: v.midX - v.width * 0.25, y: v.midY - v.height * 0.25,
        width: v.width * 0.5, height: v.height * 0.5)
    }
    let fenster = NSWindow(
      contentRect: rahmen,
      styleMask: [.titled, .closable, .resizable, .miniaturizable],
      backing: .buffered, defer: false)
    fenster.title = titel
    fenster.isReleasedWhenClosed = false
    fenster.isRestorable = false
    fenster.contentViewController = steuerung
    fenster.setFrame(rahmen, display: true)
    fenster.delegate = self
    fenster.makeKeyAndOrderFront(nil)
    if vollbild && anderer != nil {
      fenster.collectionBehavior.insert(.fullScreenPrimary)
      fenster.toggleFullScreen(nil)
    }
    self.fenster = fenster
    self.engine = engine
    self.inhalt = inhalt
    self.bereit = false
    return true
  }

  func windowWillClose(_ notification: Notification) {
    kanal.invokeMethod("geschlossen", arguments: nil)
    inhalt?.setMethodCallHandler(nil)
    fenster?.contentViewController = nil
    engine?.shutDownEngine()
    fenster = nil
    engine = nil
    inhalt = nil
    bereit = false
    wartend = nil
  }
}
