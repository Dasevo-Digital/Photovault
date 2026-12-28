import CryptoKit
import Foundation
import Security

/// Die Verbindung zum Server, geteilt zwischen der App und ihren
/// Erweiterungen (Widget „Vor x Jahren“, Teilen „An Photo Vault“).
///
/// **Warum der Schlüsselbund und keine App Group.** Eine App Group gibt es
/// nur mit bezahlter Mitgliedschaft; die App wird kostenlos signiert. Eine
/// gemeinsame Schlüsselbund-Gruppe dagegen deckt das Profil ab, das Xcode
/// dafür anlegt (`<Team>.*`). Darin steht nur, was die Erweiterungen
/// brauchen: die Adresse des Servers und das Token dieses Telefons, dazu
/// ob die App-Sperre an ist (GemeinsameAppSperre). Die App schreibt die
/// Verbindung beim Anmelden und löscht sie beim Abmelden.
struct GemeinsameVerbindung: Codable {
  let server: String
  let token: String

  /// Wo der Server im Heimnetz antwortet und der SHA-256 seines
  /// Zertifikats dort (#699); fehlt, solange er keine Heimadresse meldet.
  var heim: String? = nil
  var fingerabdruck: String? = nil

  private static let konto = "server"

  static func lies() -> GemeinsameVerbindung? {
    guard let daten = GemeinsamerSpeicher.lies(konto) else { return nil }
    return try? JSONDecoder().decode(GemeinsameVerbindung.self, from: daten)
  }

  /// Schreibt die Verbindung – oder löscht sie mit `nil`.
  @discardableResult
  static func schreibe(_ v: GemeinsameVerbindung?) -> Bool {
    GemeinsamerSpeicher.schreibe(konto, v.flatMap { try? JSONEncoder().encode($0) })
  }

  /// Der Weg zum Server (#699): im Heimnetz die Heimadresse, wenn der
  /// Server dort binnen [frist] mit dem Zertifikat antwortet, dessen
  /// Fingerabdruck die App über die Adresse von aussen gelernt hat – sonst
  /// diese Verbindung über [aussen]. Die Prüfung trägt kein Token; über die
  /// Heimadresse geht es erst, wenn sich der Server dort ausgewiesen hat,
  /// und nur mit dieser Sitzung, die kein anderes Zertifikat annimmt. So
  /// bekommt ein fremdes Gerät unter derselben Adresse in einem fremden
  /// WLAN nie ein Token.
  ///
  /// Die Sitzung für die Heimadresse gehört [Heimsitzungen]; der Aufrufer
  /// gibt sie nicht frei.
  func gewaehlt(aussen: URLSession = .shared, frist: TimeInterval = 1) async -> (
    GemeinsameVerbindung, URLSession
  ) {
    guard let heim, let fingerabdruck, let basis = URL(string: heim), basis.scheme == "https",
      let host = basis.host
    else { return (self, aussen) }
    let sitzung = Heimsitzungen.sitzung(
      host: host, port: basis.port ?? 443, fingerabdruck: fingerabdruck.lowercased())
    let zuHause = GemeinsameVerbindung(server: heim, token: token)
    guard var probe = zuHause.anfrage("api/v1/zustand") else { return (self, aussen) }
    probe.setValue(nil, forHTTPHeaderField: "Authorization")
    probe.timeoutInterval = frist
    if let (_, antwort) = try? await sitzung.data(for: probe),
      (antwort as? HTTPURLResponse)?.statusCode == 200
    {
      return (zuHause, sitzung)
    }
    return (self, aussen)
  }

  /// Eine Anfrage an den Server mit dem Token dieses Telefons.
  func anfrage(_ pfad: String, methode: String = "GET") -> URLRequest? {
    let basis = server.hasSuffix("/") ? server : server + "/"
    let rest = pfad.hasPrefix("/") ? String(pfad.dropFirst()) : pfad
    guard let url = URL(string: basis + rest) else { return nil }
    var r = URLRequest(url: url)
    r.httpMethod = methode
    r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    return r
  }
}

/// Je Heimadresse und Fingerabdruck eine Sitzung, solange der Prozess
/// lebt (#699).
///
/// Eine URLSession hält ihren Delegate, bis jemand sie invalidiert. Das
/// Widget legte bei jedem Neuladen im Heimnetz eine neue an, und keiner gab
/// sie frei – eine Erweiterung hat aber wenig Speicher. Freigeben müsste
/// jeder Aufrufer selbst und dürfte es erst, wenn keine Anfrage mehr
/// kommt; eine Anfrage an eine invalidierte Sitzung beendet den Prozess.
/// So bleibt es bei einer je Ziel, und ihre Verbindungen werden auch beim
/// nächsten Mal wieder genutzt.
enum Heimsitzungen {
  private static let schloss = NSLock()
  private static var sitzungen: [String: URLSession] = [:]

  static func sitzung(host: String, port: Int, fingerabdruck: String) -> URLSession {
    let schluessel = "\(host.lowercased()):\(port) \(fingerabdruck)"
    schloss.lock()
    defer { schloss.unlock() }
    if let s = sitzungen[schluessel] { return s }
    let konfiguration = URLSessionConfiguration.ephemeral
    konfiguration.connectionProxyDictionary = [:]
    let s = URLSession(
      configuration: konfiguration,
      delegate: Heimnetzpruefung(host: host, port: port, fingerabdruck: fingerabdruck),
      delegateQueue: nil)
    sitzungen[schluessel] = s
    return s
  }
}

/// Lässt für die Heimadresse nur das Zertifikat mit dem gelernten
/// Fingerabdruck zu (#699) – ohne die Zertifizierungsstellen des Systems,
/// denn der Server stellt es selbst aus.
final class Heimnetzpruefung: NSObject, URLSessionDelegate {
  let host: String
  let port: Int
  let fingerabdruck: String

  init(host: String, port: Int, fingerabdruck: String) {
    self.host = host
    self.port = port
    self.fingerabdruck = fingerabdruck
  }

  func urlSession(
    _ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    let raum = challenge.protectionSpace
    guard raum.authenticationMethod == NSURLAuthenticationMethodServerTrust else {
      completionHandler(.cancelAuthenticationChallenge, nil)
      return
    }
    guard raum.host.lowercased() == host.lowercased(), raum.port == port,
      let vertrauen = raum.serverTrust,
      let kette = SecTrustCopyCertificateChain(vertrauen) as? [SecCertificate],
      let blatt = kette.first,
      Self.fingerabdruck(SecCertificateCopyData(blatt) as Data) == fingerabdruck
    else {
      completionHandler(.cancelAuthenticationChallenge, nil)
      return
    }
    completionHandler(.useCredential, URLCredential(trust: vertrauen))
  }

  static func fingerabdruck(_ der: Data) -> String {
    SHA256.hash(data: der).map { String(format: "%02x", $0) }.joined()
  }
}

/// Ob die App-Sperre an ist (#467). Dann zeigt das Widget „Vor x Jahren“
/// nur ein Schloss, kein Foto und kein Datum – sonst stünden die Fotos auf
/// dem Home-Bildschirm, in der Heute-Ansicht und in StandBy, auch auf dem
/// gesperrten iPhone. Die App schreibt es beim Start und bei jedem
/// Umschalten (lib/app_sperre.dart); ein Eintrag heisst an.
enum GemeinsameAppSperre {
  private static let konto = "appSperre"

  /// Auch an, solange sich der Eintrag nicht lesen lässt: lieber ein
  /// Schloss zu viel als ein Foto.
  static var an: Bool {
    !GemeinsamerSpeicher.lesbar(konto) || GemeinsamerSpeicher.lies(konto) != nil
  }

  @discardableResult
  static func schreibe(_ an: Bool) -> Bool {
    GemeinsamerSpeicher.schreibe(konto, an ? Data("an".utf8) : nil)
  }
}

/// Der gemeinsame Schlüsselbund, in dem die App und ihre Erweiterungen sich
/// kleine Einträge teilen.
enum GemeinsamerSpeicher {
  private static let dienst = "de.dasevo.photovault.verbindung"

  /// `<Team>.<Kennung der App>.gemeinsam` – Präfix und Kennung trägt jedes
  /// Ziel in seiner Info.plist (`AppIdentifierPrefix`, `PVAppKennung`).
  static var gruppe: String? {
    guard
      let praefix = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String,
      let kennung = Bundle.main.object(forInfoDictionaryKey: "PVAppKennung") as? String,
      !praefix.isEmpty, !kennung.isEmpty
    else { return nil }
    return "\(praefix)\(kennung).gemeinsam"
  }

  private static func anfrage(_ konto: String) -> [String: Any]? {
    guard let gruppe else { return nil }
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: dienst,
      kSecAttrAccount as String: konto,
      kSecAttrAccessGroup as String: gruppe,
    ]
  }

  static func lies(_ konto: String) -> Data? {
    guard var a = anfrage(konto) else { return nil }
    a[kSecReturnData as String] = true
    a[kSecMatchLimit as String] = kSecMatchLimitOne
    var ergebnis: CFTypeRef?
    guard SecItemCopyMatching(a as CFDictionary, &ergebnis) == errSecSuccess else { return nil }
    return ergebnis as? Data
  }

  /// Ob sich der Eintrag gerade lesen lässt, ob es ihn gibt oder nicht. Vor
  /// dem ersten Entsperren nach dem Start geht das nicht; [lies] sagt dann
  /// `nil`, als gäbe es ihn nicht.
  static func lesbar(_ konto: String) -> Bool {
    guard var a = anfrage(konto) else { return false }
    a[kSecMatchLimit as String] = kSecMatchLimitOne
    let s = SecItemCopyMatching(a as CFDictionary, nil)
    return s == errSecSuccess || s == errSecItemNotFound
  }

  /// Schreibt den Eintrag – oder löscht ihn mit `nil`.
  @discardableResult
  static func schreibe(_ konto: String, _ daten: Data?) -> Bool {
    guard let a = anfrage(konto) else { return false }
    SecItemDelete(a as CFDictionary)
    guard let daten else { return true }
    var neu = a
    neu[kSecValueData as String] = daten
    // Auch Erweiterungen im gesperrten Telefon brauchen ihn – nach dem
    // ersten Entsperren seit dem Start.
    neu[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(neu as CFDictionary, nil) == errSecSuccess
  }
}

/// Deutsch oder Englisch, wie das Telefon – wie die App.
/// Die Sprache der Erweiterungen (#733) – dieselbe Regel wie in der App
/// (lib/sprache.dart): die Wahl aus den Einstellungen der App, sonst die
/// erste Sprache des iPhones, die die App kann, sonst Englisch. Vorher galt
/// Deutsch nur bei deutscher erster Sprache, und die Wahl der App galt hier
/// nicht.
enum Sprache {
  static var deutsch: Bool { code == "de" }

  static var code: String { regel(gewaehlt: gewaehlt, telefon: Locale.preferredLanguages) }

  static let bekannt: Set<String> = ["de", "en"]

  static func regel(gewaehlt: String?, telefon: [String]) -> String {
    if let gewaehlt, bekannt.contains(gewaehlt) { return gewaehlt }
    for s in telefon {
      // „de-CH“, „en-GB“, „zh-Hans-CN“: nur die Sprache.
      let c = String(s.prefix { $0 != "-" && $0 != "_" }).lowercased()
      if bekannt.contains(c) { return c }
    }
    return "en"
  }

  private static let konto = "sprache"

  /// Schreibt die App (AppDelegate, Kanal „gemeinsam“); `nil`: automatisch.
  /// Sagt, ob sich etwas geändert hat.
  static func schreibe(_ s: String?) -> Bool {
    guard s != gelesen() else { return false }
    _ = GemeinsamerSpeicher.schreibe(konto, s.map { Data($0.utf8) })
    schloss.lock()
    zuletzt = nil
    schloss.unlock()
    return true
  }

  private static let schloss = NSLock()
  private static var zuletzt: (wann: Date, wert: String?)?

  /// Die Texte fragen oft hintereinander; der Schlüsselbund wird darum
  /// höchstens alle zwei Sekunden gelesen.
  private static var gewaehlt: String? {
    schloss.lock()
    defer { schloss.unlock() }
    if let z = zuletzt, Date().timeIntervalSince(z.wann) < 2 { return z.wert }
    let wert = gelesen()
    zuletzt = (Date(), wert)
    return wert
  }

  private static func gelesen() -> String? {
    GemeinsamerSpeicher.lies(konto).flatMap { String(data: $0, encoding: .utf8) }
  }
}
