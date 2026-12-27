import Combine
import CryptoKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// „An Photo Vault“ im Teilen-Menü (Issue #171): Fotos und Videos aus der
/// Fotos-App oder einer anderen App gehen direkt auf den Server – über
/// denselben Weg wie die Sicherung der Kamerarolle (tus,
/// `/api/v1/hochladen`, Stücke zu 8 MB) und mit der Verbindung, die die
/// App im gemeinsamen Schlüsselbund ablegt. Danach erscheinen sie über
/// den Abgleich in der Zeitleiste, auf dem Telefon wie am Rechner.
///
/// Seit #540 wie die Sicherung der App: Was der Server schon hat (nach
/// SHA-256), geht gar nicht erst hoch; nach einem Aussetzer geht es an der
/// Stelle weiter, die der Server hat, und nach einem vorübergehenden Fehler
/// gibt es neue Versuche. Vorher kostete ein Netzaussetzer die ganze Datei.
@objc(ShareViewController)
final class ShareViewController: UIViewController {
  private let uebertragung = Uebertragung()

  override func viewDidLoad() {
    super.viewDidLoad()
    let ansicht = UIHostingController(
      rootView: TeilenAnsicht(
        uebertragung: uebertragung,
        schliessen: { [weak self] in self?.schliesse() }))
    addChild(ansicht)
    ansicht.view.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(ansicht.view)
    NSLayoutConstraint.activate([
      ansicht.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      ansicht.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      ansicht.view.topAnchor.constraint(equalTo: view.topAnchor),
      ansicht.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
    ])
    ansicht.didMove(toParent: self)
    let anhaenge = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
    Task { await uebertragung.starte(anhaenge) }
  }

  private func schliesse() {
    uebertragung.abbrechen = true
    extensionContext?.completeRequest(returningItems: nil)
  }
}

// MARK: - Übertragung
// Ohne UIKit und SwiftUI: Dieser Teil lässt sich auch am Mac übersetzen und
// gegen einen Probeserver laufen lassen.

private enum Texte {
  static var d: Bool { Sprache.deutsch }
  static var titel: String { d ? "An Photo Vault" : "To Photo Vault" }
  static var anmelden: String {
    d
      ? "Erst in der App Photo Vault mit dem Server verbinden."
      : "Connect the Photo Vault app to your server first."
  }
  static var nichts: String { d ? "Hier ist nichts, was sich sichern liesse." : "Nothing here can be backed up." }
  static func stand(_ fertig: Int, _ gesamt: Int) -> String {
    d ? "\(fertig) von \(gesamt) gesichert" : "\(fertig) of \(gesamt) backed up"
  }
  static var fertig: String {
    d ? "Gesichert – erscheint gleich in der Zeitleiste." : "Backed up – it will appear in the timeline shortly."
  }
  static var schon: String { d ? "schon in der Bibliothek" : "already in the library" }
  static var format: String { d ? "Format nicht unterstützt" : "Format not supported" }
  static var voll: String { d ? "Der Speicher des Servers ist voll." : "The server is out of space." }
  static var netz: String { d ? "Server nicht erreichbar" : "Server not reachable" }
  static var fehlgeschlagen: String { d ? "Hat nicht geklappt" : "Did not work" }
  static var wartet: String {
    d ? "Verbindung unterbrochen – es geht gleich weiter." : "Connection interrupted – retrying shortly."
  }
  static var nochmal: String { d ? "Erneut versuchen" : "Try again" }
  static var schliessen: String { d ? "Schliessen" : "Close" }
  static var abbrechen: String { d ? "Abbrechen" : "Cancel" }
}

/// Warum eine Datei nicht ankam – und ob ein neuer Versuch Aussicht hat.
private struct Fehler: LocalizedError {
  enum Art {
    /// Kein neuer Versuch von selbst; „Erneut versuchen“ darf es.
    case anderer
    /// Scheitert beim nächsten Mal genauso (Format, Import gescheitert).
    case endgueltig
    /// Der Server (oder ein Proxy davor) ist gerade nicht bereit.
    case voruebergehend
    case keineVerbindung
    /// Der Speicher des Servers ist voll: Der Rest passt ebenso wenig.
    case voll
  }

  let text: String
  var art = Art.anderer
  /// Was der Server mit `Retry-After` verlangt, in Sekunden.
  var erneutNach: Double?

  var errorDescription: String? { text }
  /// Ob es von selbst einen neuen Versuch gibt.
  var aussicht: Bool { art == .voruebergehend || art == .keineVerbindung }

  static func vomServer(_ h: HTTPURLResponse, name: String) -> Fehler {
    let s = h.statusCode
    let text = "\(name): \(Texte.fehlgeschlagen) (\(s))"
    switch s {
    case 415: return Fehler(text: "\(name): \(Texte.format)", art: .endgueltig)
    case 507: return Fehler(text: Texte.voll, art: .voll)
    case 400, 413: return Fehler(text: text, art: .endgueltig)
    case 408, 425, 429, 500, 502, 503, 504:
      return Fehler(text: text, art: .voruebergehend, erneutNach: erneutNach(h))
    default: return Fehler(text: text)
    }
  }

  /// `Retry-After` in Sekunden – eine Zahl oder ein HTTP-Datum, wie
  /// `erneutNachAus` in der App.
  static func erneutNach(_ h: HTTPURLResponse) -> Double? {
    guard let w = h.value(forHTTPHeaderField: "Retry-After")?.trimmingCharacters(in: .whitespaces), !w.isEmpty
    else { return nil }
    if let s = Int(w) { return s < 0 ? nil : Double(s) }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(identifier: "GMT")
    f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
    return f.date(from: w).map { max(0, $0.timeIntervalSinceNow) }
  }
}

/// Ein Foto oder Video aus dem Teilen-Menü, mit dem Typ seines Originals.
struct Anhang {
  let anbieter: NSItemProvider
  let typ: String
}

/// Was nicht ankam. Ohne [text] gehört es zu einer Meldung davor (der
/// Server ist voll); [nochmal] sagt, ob „Erneut versuchen“ es probiert.
struct Fehlschlag {
  let anhang: Anhang
  let text: String?
  let nochmal: Bool
}

@MainActor
final class Uebertragung: ObservableObject {
  @Published var gesamt = 0
  @Published var fertig = 0
  @Published var schon = 0
  @Published var anteil = 0.0
  @Published var laeuft = true
  /// Nach einem Aussetzer: Es geht gleich von selbst weiter.
  @Published var wartet = false
  @Published var hinweis: String?
  @Published private(set) var fehlschlaege: [Fehlschlag] = []
  var abbrechen = false

  var fehler: [String] { fehlschlaege.compactMap(\.text) }
  /// Was „Erneut versuchen“ noch einmal probiert.
  var offen: [Anhang] { fehlschlaege.filter(\.nochmal).map(\.anhang) }

  /// Die Sitzung des Wegs, über den es gerade geht – im Heimnetz die der
  /// Heimadresse (#699). [wiederhole] wählt ihn neu aus der Verbindung, wie
  /// die App sie ablegte ([gelesen]), und der Sitzung von aussen
  /// ([aussen]).
  private var sitzung: URLSession
  private let aussen: URLSession
  private var gelesen: GemeinsameVerbindung?
  private let merkliste: UserDefaults
  private let stueck: Int
  private let zeitfaktor: Double

  /// Wie lange vor dem zweiten, dritten … Versuch einer Datei gewartet
  /// wird, in Sekunden – wie `TusHochladen.wiederholungsabstaende` in der
  /// App: zusammen gut eine Minute.
  private static let abstaende: [Double] = [2, 5, 10, 20, 30]
  /// Länger wartet sie auch auf ein `Retry-After` nicht.
  private static let laengstesWarten = 120.0
  /// Unter diesem Schlüssel stehen die Orte angefangener Uploads, je
  /// Server und Prüfsumme: Wer dieselbe Datei nach einem Abbruch noch
  /// einmal teilt, macht dort weiter (der Server hebt sie eine Woche auf).
  private static let merkschluessel = "angefangeneUploads"
  private static let tus = ["Tus-Resumable": "1.0.0"]

  /// [zeitfaktor] und [stueck] kürzen die Probe am Mac ab.
  init(
    sitzung: URLSession = .shared, merkliste: UserDefaults = .standard, stueck: Int = 8 << 20,
    zeitfaktor: Double = 1
  ) {
    self.sitzung = sitzung
    self.aussen = sitzung
    self.merkliste = merkliste
    self.stueck = stueck
    self.zeitfaktor = zeitfaktor
  }

  func starte(_ anhaenge: [NSItemProvider], verbindung: GemeinsameVerbindung? = GemeinsameVerbindung.lies()) async {
    defer { laeuft = false }
    guard let gelesen = verbindung else {
      hinweis = Texte.anmelden
      return
    }
    self.gelesen = gelesen
    let v = await waehleWeg(gelesen)
    let passend = anhaenge.compactMap { a -> Anhang? in
      // Das Original zuerst: HEIC vor JPEG, das Video vor einem Standbild.
      let typ = a.registeredTypeIdentifiers.first { id in
        guard let t = UTType(id) else { return false }
        return t.conforms(to: .image) || t.conforms(to: .movie)
      }
      return typ.map { Anhang(anbieter: a, typ: $0) }
    }
    gesamt = passend.count
    if passend.isEmpty {
      hinweis = Texte.nichts
      return
    }
    await uebertrage(passend, v)
  }

  /// Im Heimnetz direkt zum Server, sonst über die Adresse von aussen
  /// (#699).
  private func waehleWeg(_ gelesen: GemeinsameVerbindung) async -> GemeinsameVerbindung {
    let (v, weg) = await gelesen.gewaehlt(aussen: aussen)
    sitzung = weg
    return v
  }

  /// Versucht noch einmal, was nicht endgültig scheiterte – an der Stelle,
  /// die der Server schon hat. Der Weg wird neu gewählt: Nach dem Verlassen
  /// des WLANs ginge es sonst immer wieder an die Heimadresse.
  func wiederhole() async {
    guard let gelesen, !laeuft, !abbrechen else { return }
    let liste = offen
    guard !liste.isEmpty else { return }
    fehlschlaege.removeAll { $0.nochmal }
    laeuft = true
    defer { laeuft = false }
    let v = await waehleWeg(gelesen)
    await uebertrage(liste, v)
  }

  private func uebertrage(_ liste: [Anhang], _ v: GemeinsameVerbindung) async {
    for (i, a) in liste.enumerated() {
      if abbrechen { return }
      let vorher = Double(fertig + fehlschlaege.count)
      do {
        try await uebertrage(a, v) { teil in
          self.anteil = (vorher + teil) / Double(self.gesamt)
        }
        fertig += 1
      } catch is CancellationError {
        return
      } catch let f as Fehler where f.art == .voll {
        // Wie die Sicherung der App (#531): anhalten statt jede weitere
        // Datei gegen den vollen Speicher laufen zu lassen.
        fehlschlaege.append(Fehlschlag(anhang: a, text: f.text, nochmal: true))
        for rest in liste[(i + 1)...] {
          fehlschlaege.append(Fehlschlag(anhang: rest, text: nil, nochmal: true))
        }
        anteil = 1
        return
      } catch {
        let endgueltig = (error as? Fehler)?.art == .endgueltig
        fehlschlaege.append(Fehlschlag(anhang: a, text: error.localizedDescription, nochmal: !endgueltig))
      }
      anteil = Double(fertig + fehlschlaege.count) / Double(gesamt)
    }
  }

  /// Kopiert einen Anhang, fragt den Server nach seiner Prüfsumme und lädt
  /// ihn hoch, wenn er ihn noch nicht hat.
  private func uebertrage(
    _ a: Anhang, _ v: GemeinsameVerbindung, fortschritt: (Double) -> Void
  ) async throws {
    let datei = try await kopie(a)
    defer { try? FileManager.default.removeItem(at: datei.deletingLastPathComponent()) }
    let summe = try await Self.pruefsumme(datei)
    if abbrechen { throw CancellationError() }
    if await schonDa(summe, v) {
      schon += 1
      return
    }
    if try await ladeBeharrlich(datei, summe, v, fortschritt: fortschritt) == "duplicateSkipped" {
      schon += 1
    }
  }

  /// Die Datei des Anhangs gilt nur im Rückruf – also gleich kopieren,
  /// unter ihrem Namen und mit einer Endung, die der Server kennt.
  private func kopie(_ a: Anhang) async throws -> URL {
    let typ = a.typ
    let vorschlag = a.anbieter.suggestedName
    return try await withCheckedThrowingContinuation { (fortsetzung: CheckedContinuation<URL, Error>) in
      _ = a.anbieter.loadFileRepresentation(forTypeIdentifier: typ) { url, fehler in
        guard let url else {
          fortsetzung.resume(throwing: fehler ?? Fehler(text: Texte.fehlgeschlagen))
          return
        }
        do {
          let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
          try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
          var name = url.lastPathComponent
          if (name as NSString).pathExtension.isEmpty,
            let endung = UTType(typ)?.preferredFilenameExtension
          {
            name = (vorschlag ?? "Aufnahme") + "." + endung
          }
          let ziel = ordner.appendingPathComponent(name)
          try FileManager.default.copyItem(at: url, to: ziel)
          fortsetzung.resume(returning: ziel)
        } catch {
          fortsetzung.resume(throwing: error)
        }
      }
    }
  }

  /// SHA-256 der Datei, hexadezimal – in Stücken, damit ein Video nicht
  /// ganz in den Speicher muss (eine Erweiterung hat wenig davon), und
  /// nicht im Hauptfaden.
  nonisolated static func pruefsumme(_ datei: URL) async throws -> String {
    let griff = try FileHandle(forReadingFrom: datei)
    defer { try? griff.close() }
    var h = SHA256()
    while try autoreleasepool(invoking: { () throws -> Bool in
      guard let teil = try griff.read(upToCount: 1 << 20), !teil.isEmpty else { return false }
      h.update(data: teil)
      return true
    }) {}
    return h.finalize().map { String(format: "%02x", $0) }.joined()
  }

  /// Ob der Server die Datei schon hat (`POST api/v1/pruefsummen`), auch im
  /// Papierkorb. `false`, wenn er die Frage nicht kennt oder nicht antwortet
  /// – dann eben hochladen; doppelt nimmt der Import ohnehin nichts auf.
  private func schonDa(_ summe: String, _ v: GemeinsameVerbindung) async -> Bool {
    guard let koerper = try? JSONSerialization.data(withJSONObject: ["pruefsummen": [summe]]),
      let antwort = try? await schicke(
        "POST", "api/v1/pruefsummen", v, kopf: ["Content-Type": "application/json"], koerper: koerper),
      antwort.1.statusCode == 200,
      let j = try? JSONSerialization.jsonObject(with: antwort.0) as? [String: Any],
      let vorhanden = j["vorhanden"] as? [String: Any]
    else { return false }
    return vorhanden[summe] != nil
  }

  /// [lade], nach einem vorübergehenden Fehler noch einmal – wie
  /// `TusHochladen.ladeBeharrlich` in der App, nie früher als ein
  /// `Retry-After` verlangt.
  private func ladeBeharrlich(
    _ datei: URL, _ summe: String, _ v: GemeinsameVerbindung, fortschritt: (Double) -> Void
  ) async throws -> String? {
    var versuch = 0
    while true {
      do {
        return try await lade(datei, summe, v, fortschritt: fortschritt)
      } catch let f as Fehler where f.aussicht && versuch < Self.abstaende.count {
        wartet = true
        defer { wartet = false }
        try await warte(min(max(Self.abstaende[versuch], f.erneutNach ?? 0), Self.laengstesWarten))
        versuch += 1
      }
    }
  }

  /// tus: anlegen (oder einen angefangenen Upload derselben Datei
  /// fortsetzen), dann in Stücken anhängen. Gibt `pv-ausgang` zurück.
  private func lade(
    _ datei: URL, _ summe: String, _ v: GemeinsameVerbindung, fortschritt: (Double) -> Void
  ) async throws -> String? {
    let name = datei.lastPathComponent
    let werte = try FileManager.default.attributesOfItem(atPath: datei.path)
    let groesse = (werte[.size] as? NSNumber)?.intValue ?? 0
    // Unter der Adresse von aussen, auch über die Heimadresse: Es ist
    // derselbe Upload (`Location` ist ein Pfad), und nach einem Wechsel
    // des Wegs geht es dort weiter.
    let schluessel = (gelesen?.server ?? v.server) + " " + summe
    var ort: String?
    var versatz = 0
    if let alt = gemerkt(schluessel) {
      let (_, h) = try await schicke("HEAD", alt, v, kopf: Self.tus)
      let ist = Int(h.value(forHTTPHeaderField: "Upload-Offset") ?? "")
      if h.statusCode == 200, h.value(forHTTPHeaderField: "Upload-Length") == String(groesse), let ist {
        if ist >= groesse {
          // Kam schon ganz an; nur die Antwort fehlte.
          if let a = try await ergebnis(alt, v, name: name) {
            merke(schluessel, nil)
            return try pruefe(a, name: name)
          }
        } else {
          ort = alt
          versatz = ist
        }
      } else if ![200, 404, 410].contains(h.statusCode) {
        throw Fehler.vomServer(h, name: name)
      }
      if ort == nil { merke(schluessel, nil) }
    }
    if ort == nil {
      func b64(_ s: String) -> String { Data(s.utf8).base64EncodedString() }
      // Mit der Prüfsumme: Der Server vergleicht sie beim Import und nimmt
      // eine beim Fortsetzen verdorbene Datei nicht auf.
      var meta = "filename \(b64(name)),sha256 \(b64(summe))"
      if let geaendert = werte[.modificationDate] as? Date {
        meta += ",geaendert " + b64(String(Int(geaendert.timeIntervalSince1970 * 1000)))
      }
      let kopf = Self.tus.merging(["Upload-Length": String(groesse), "Upload-Metadata": meta]) { $1 }
      let (_, h) = try await schicke("POST", "api/v1/hochladen", v, kopf: kopf)
      guard h.statusCode == 201, let neu = h.value(forHTTPHeaderField: "Location") else {
        throw Fehler.vomServer(h, name: name)
      }
      ort = neu
      merke(schluessel, neu)
    }
    guard let ort else { throw Fehler(text: Texte.netz) }

    let griff = try FileHandle(forReadingFrom: datei)
    defer { try? griff.close() }
    var aussetzer = 0
    while true {
      if abbrechen { throw CancellationError() }
      try griff.seek(toOffset: UInt64(versatz))
      let teil = try griff.read(upToCount: stueck) ?? Data()
      let kopf = Self.tus.merging([
        "Content-Type": "application/offset+octet-stream", "Upload-Offset": String(versatz),
      ]) { $1 }
      let h: HTTPURLResponse
      do {
        (_, h) = try await schicke("PATCH", ort, v, kopf: kopf, koerper: teil)
      } catch let f as Fehler where f.art == .keineVerbindung && aussetzer < 5 {
        // Wie viel kam an? Dort geht es weiter.
        aussetzer += 1
        wartet = true
        defer { wartet = false }
        try await warte(Double(1 << aussetzer))
        let (_, s) = try await schicke("HEAD", ort, v, kopf: Self.tus)
        guard s.statusCode == 200, let ist = Int(s.value(forHTTPHeaderField: "Upload-Offset") ?? "") else {
          throw Fehler.vomServer(s, name: name)
        }
        versatz = ist
        if versatz >= groesse {
          // Das letzte Stück kam an, nur die Antwort nicht.
          guard let a = try await ergebnis(ort, v, name: name) else { throw f }
          merke(schluessel, nil)
          return try pruefe(a, name: name)
        }
        continue
      }
      switch h.statusCode {
      case 204:
        versatz = Int(h.value(forHTTPHeaderField: "Upload-Offset") ?? "") ?? versatz + teil.count
        aussetzer = 0
        fortschritt(groesse == 0 ? 1 : Double(versatz) / Double(groesse))
        if versatz >= groesse || teil.isEmpty {
          merke(schluessel, nil)
          return try pruefe(h.value(forHTTPHeaderField: "pv-ausgang"), name: name)
        }
      case 409:
        if let ist = Int(h.value(forHTTPHeaderField: "Upload-Offset") ?? "") {
          versatz = ist
          continue
        }
        // Ohne Stand: Der Upload ist fertig, ein Lauf davor hat ihn zu
        // Ende gebracht.
        guard let a = try await ergebnis(ort, v, name: name) else {
          throw Fehler(text: Texte.netz, art: .keineVerbindung)
        }
        merke(schluessel, nil)
        return try pruefe(a, name: name)
      default:
        throw Fehler.vomServer(h, name: name)
      }
    }
  }

  private func pruefe(_ ausgang: String?, name: String) throws -> String? {
    if ausgang == "failed" {
      throw Fehler(text: "\(name): \(Texte.fehlgeschlagen)", art: .endgueltig)
    }
    return ausgang
  }

  /// Das Ergebnis eines ganz angekommenen Uploads aus seinem Stand (`GET`);
  /// wartet bis zu einer Minute, falls der Server noch importiert. `nil`
  /// heisst: Es kam keins – dann beginnt der nächste Versuch neu.
  private func ergebnis(_ ort: String, _ v: GemeinsameVerbindung, name: String) async throws -> String? {
    for _ in 0..<60 {
      let (daten, h) = try await schicke("GET", ort, v)
      guard h.statusCode == 200 else { throw Fehler.vomServer(h, name: name) }
      if let j = try? JSONSerialization.jsonObject(with: daten) as? [String: Any],
        let e = j["ergebnis"] as? [String: Any], let a = e["ausgang"] as? String
      {
        return a
      }
      try await warte(1)
    }
    return nil
  }

  /// Eine Anfrage; ohne Antwort ein [Fehler] `keineVerbindung`.
  private func schicke(
    _ methode: String, _ pfad: String, _ v: GemeinsameVerbindung, kopf: [String: String] = [:],
    koerper: Data? = nil
  ) async throws -> (Data, HTTPURLResponse) {
    guard var r = v.anfrage(pfad, methode: methode) else { throw Fehler(text: Texte.netz) }
    for (k, w) in kopf { r.setValue(w, forHTTPHeaderField: k) }
    let antwort: (Data, URLResponse)
    do {
      if let koerper {
        antwort = try await sitzung.upload(for: r, from: koerper)
      } else {
        antwort = try await sitzung.data(for: r)
      }
    } catch let u as URLError where u.code == .cancelled {
      throw CancellationError()
    } catch is CancellationError {
      throw CancellationError()
    } catch {
      throw Fehler(text: Texte.netz, art: .keineVerbindung)
    }
    guard let h = antwort.1 as? HTTPURLResponse else { throw Fehler(text: Texte.netz, art: .keineVerbindung) }
    return (antwort.0, h)
  }

  /// Wartet [sekunden] – und hört auf, sobald abgebrochen wird.
  private func warte(_ sekunden: Double) async throws {
    var rest = sekunden * zeitfaktor
    while rest > 0 {
      if abbrechen { throw CancellationError() }
      let schritt = min(rest, 0.25)
      try await Task.sleep(nanoseconds: UInt64(schritt * 1_000_000_000))
      rest -= schritt
    }
  }

  private func gemerkt(_ schluessel: String) -> String? {
    merkliste.dictionary(forKey: Self.merkschluessel)?[schluessel] as? String
  }

  /// Merkt den Ort eines angefangenen Uploads – oder vergisst ihn mit `nil`.
  private func merke(_ schluessel: String, _ ort: String?) {
    var d = merkliste.dictionary(forKey: Self.merkschluessel) ?? [:]
    if let ort {
      d[schluessel] = ort
    } else {
      d.removeValue(forKey: schluessel)
    }
    // Mehr als ein paar Dutzend angefangene braucht es nicht.
    for k in d.keys where d.count > 100 && k != schluessel { d.removeValue(forKey: k) }
    merkliste.set(d, forKey: Self.merkschluessel)
  }
}

// MARK: - Ansicht

struct TeilenAnsicht: View {
  @ObservedObject var uebertragung: Uebertragung
  let schliessen: () -> Void

  var body: some View {
    NavigationStack {
      VStack(spacing: 16) {
        Spacer()
        if let hinweis = uebertragung.hinweis {
          Image(systemName: "exclamationmark.circle").font(.system(size: 44)).foregroundStyle(.secondary)
          Text(hinweis).multilineTextAlignment(.center)
        } else if uebertragung.laeuft {
          ProgressView(value: uebertragung.anteil).progressViewStyle(.linear).frame(maxWidth: 280)
          Text(Texte.stand(uebertragung.fertig, uebertragung.gesamt)).monospacedDigit()
          if uebertragung.wartet {
            Text(Texte.wartet).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
          }
        } else {
          Image(systemName: uebertragung.fehler.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .font(.system(size: 44))
            .foregroundStyle(uebertragung.fehler.isEmpty ? Color.green : Color.orange)
          Text(Texte.stand(uebertragung.fertig, uebertragung.gesamt)).font(.headline)
          if uebertragung.fertig > 0 { Text(Texte.fertig).font(.subheadline).foregroundStyle(.secondary) }
          if uebertragung.schon > 0 {
            Text("\(uebertragung.schon) \(Texte.schon)").font(.footnote).foregroundStyle(.secondary)
          }
          ForEach(Array(uebertragung.fehler.prefix(5).enumerated()), id: \.offset) { _, f in
            Text(f).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
          }
          if !uebertragung.offen.isEmpty {
            Button(Texte.nochmal) { Task { await uebertragung.wiederhole() } }
              .buttonStyle(.borderedProminent)
          }
        }
        Spacer()
      }
      .padding(24)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .navigationTitle(Texte.titel)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: uebertragung.laeuft ? .cancellationAction : .confirmationAction) {
          Button(uebertragung.laeuft ? Texte.abbrechen : Texte.schliessen, action: schliessen)
        }
      }
    }
  }
}
