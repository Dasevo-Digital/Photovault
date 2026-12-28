import AppIntents
import ImageIO
import SwiftUI
import UIKit
import WidgetKit

/// Das Widget „Fotos aus …“ (#701, vorher „Vor x Jahren“, #172): ein Foto
/// aus einer Quelle, die man beim Bearbeiten des Widgets wählt – von heute
/// vor ein paar Jahren (wie die Erinnerungen oben in der Zeitleiste,
/// `/api/v1/erinnerungen`), aus einem Album, einem geteilten Album oder
/// von einer Person. Ohne Wahl, auch bei Widgets von vor #701, ist es
/// „Vor x Jahren“; die Art des Widgets („Erinnerung“) bleibt darum gleich.
///
/// Es holt sich das Bild selbst vom Server, mit der Verbindung, die die
/// App im gemeinsamen Schlüsselbund ablegt (GemeinsameVerbindung).
/// Gesperrte Fotos liefert der Server in keiner dieser Listen. Ohne Netz
/// bleibt das zuletzt geladene stehen (Ablage).
///
/// Ist die App-Sperre an, zeigt es nur ein Schloss und fragt den Server gar
/// nicht erst (#467); auch die Wahl der Quelle bietet dann nur „Vor x
/// Jahren“ an, sonst stünden Namen von Alben und Personen dort. Schaltet
/// die App die Sperre ein, lädt sie das Widget neu; das zuletzt gezeigte
/// Foto weicht damit sofort.
///
/// Ein Tipp öffnet das Foto in der App (ios/Runner/Widgetziel.swift).

struct Erinnerungseintrag: TimelineEntry {
  let date: Date
  let bild: UIImage?
  let titel: String
  let unterzeile: String?
  var gesperrt = false
  /// Was ein Tipp öffnet; ohne öffnet er nur die App.
  var ziel: URL?

  static var mitSperre: Erinnerungseintrag {
    Erinnerungseintrag(date: .now, bild: nil, titel: Texte.gesperrt, unterzeile: nil, gesperrt: true)
  }
}

// MARK: - Die Quelle

/// Woher die Fotos kommen: `jahre`, `album:<id>`, `geteilt:<id>` (die
/// Kennung der Teilung) oder `person:<id>`.
struct Fotoquelle: AppEntity {
  let id: String
  let name: String
  var unterzeile: String?

  static var typeDisplayRepresentation: TypeDisplayRepresentation { "Source" }
  static var defaultQuery: Quellenabfrage { Quellenabfrage() }

  var displayRepresentation: DisplayRepresentation {
    if let u = unterzeile {
      return DisplayRepresentation(title: "\(name)", subtitle: "\(u)")
    }
    return DisplayRepresentation(title: "\(name)")
  }

  static var jahre: Fotoquelle { Fotoquelle(id: "jahre", name: Texte.name) }

  enum Art {
    case jahre
    case album(String)
    case geteilt(String)
    case person(String)
  }

  var art: Art {
    let teile = id.split(separator: ":", maxSplits: 1).map(String.init)
    guard teile.count == 2, !teile[1].isEmpty else { return .jahre }
    switch teile[0] {
    case "album": return .album(teile[1])
    case "geteilt": return .geteilt(teile[1])
    case "person": return .person(teile[1])
    default: return .jahre
    }
  }
}

struct Quellenabfrage: EntityQuery {
  /// Für jede gewählte Quelle, auch vor jedem Neuladen des Widgets: die
  /// Namen aus der letzten Liste, nur unbekannte fragen beim Server nach.
  func entities(for identifiers: [String]) async throws -> [Fotoquelle] {
    let bekannt = Quellen.gemerkte()
    var alle: [Fotoquelle]?
    var liste: [Fotoquelle] = []
    for id in identifiers {
      if id == Fotoquelle.jahre.id {
        liste.append(.jahre)
      } else if let q = bekannt[id] {
        liste.append(q)
      } else {
        if alle == nil { alle = await Quellen.alle() }
        liste.append(alle?.first { $0.id == id } ?? Fotoquelle(id: id, name: Texte.unbekannteQuelle))
      }
    }
    return liste
  }

  func suggestedEntities() async throws -> [Fotoquelle] { await Quellen.alle() }

  func defaultResult() async -> Fotoquelle? { .jahre }
}

struct FotoquelleWahl: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Photos from"
  static var description = IntentDescription(
    "A photo from an album, a shared album, a person or from this day in earlier years.")

  @Parameter(title: "Source")
  var quelle: Fotoquelle?

  init() {}
}

private struct Liste: Decodable {
  struct Eintrag: Decodable {
    let id: String
    let name: String?
    let anzahl: Int?
    let besitzer: String?
    let zeitkapsel: Bool?
  }
  let alben: [Eintrag]?
  let personen: [Eintrag]?
}

/// Was sich als Quelle wählen lässt – vom Server, ohne leere Alben,
/// verschlossene Zeitkapseln (#612) und Personen ohne Namen.
enum Quellen {
  static func alle() async -> [Fotoquelle] {
    guard let gelesen = GemeinsameVerbindung.lies(), !GemeinsameAppSperre.an else { return [.jahre] }
    // Im Heimnetz direkt zum Server (#699), wie beim Laden des Fotos –
    // sonst blieb die Liste dort leer, wo die Adresse von aussen nicht geht.
    let (v, sitzung) = await gelesen.gewaehlt()
    async let alben = hole(v, sitzung, "api/v1/alben")
    async let geteilt = hole(v, sitzung, "api/v1/geteilt")
    async let personen = hole(v, sitzung, "api/v1/personen")
    var liste = [Fotoquelle.jahre]
    for a in await alben?.alben ?? [] where (a.anzahl ?? 0) > 0 {
      liste.append(Fotoquelle(id: "album:\(a.id)", name: a.name ?? "", unterzeile: Texte.album))
    }
    for a in await geteilt?.alben ?? [] where a.zeitkapsel != true && (a.anzahl ?? 0) > 0 {
      liste.append(
        Fotoquelle(id: "geteilt:\(a.id)", name: a.name ?? "", unterzeile: Texte.geteilt(a.besitzer)))
    }
    for p in await personen?.personen ?? [] where (p.anzahl ?? 0) > 0 {
      guard let name = p.name?.trimmingCharacters(in: .whitespaces), !name.isEmpty else { continue }
      liste.append(Fotoquelle(id: "person:\(p.id)", name: name, unterzeile: Texte.person))
    }
    // Sperrte die App während des Ladens, keine Namen zeigen.
    if GemeinsameAppSperre.an { return [.jahre] }
    merke(liste)
    return liste
  }

  private static let schluessel = "quellen"

  /// Die Namen der Quellen, zuletzt vom Server gelesen – nur in der
  /// Erweiterung; App-Sperre und Abmelden leeren sie (Ablage.leere).
  static func gemerkte() -> [String: Fotoquelle] {
    guard let d = UserDefaults.standard.dictionary(forKey: schluessel) as? [String: [String]] else { return [:] }
    return d.reduce(into: [:]) { r, e in
      guard let name = e.value.first else { return }
      r[e.key] = Fotoquelle(id: e.key, name: name, unterzeile: e.value.dropFirst().first)
    }
  }

  private static func merke(_ liste: [Fotoquelle]) {
    var d: [String: [String]] = [:]
    for q in liste where q.id != Fotoquelle.jahre.id {
      d[q.id] = [q.name] + (q.unterzeile.map { [$0] } ?? [])
    }
    UserDefaults.standard.set(d, forKey: schluessel)
  }

  static func vergiss() { UserDefaults.standard.removeObject(forKey: schluessel) }

  private static func hole(
    _ v: GemeinsameVerbindung, _ sitzung: URLSession, _ pfad: String
  ) async -> Liste? {
    guard let r = v.anfrage(pfad),
      let (daten, antwort) = try? await sitzung.data(for: r),
      (antwort as? HTTPURLResponse)?.statusCode == 200
    else { return nil }
    return try? JSONDecoder().decode(Liste.self, from: daten)
  }
}

// MARK: - Laden

private struct Aufnahme: Decodable {
  let id: String
  let art: String
  let aufgenommen: String
}

private struct Erinnerungen: Decodable {
  struct Gruppe: Decodable {
    let jahreHer: Int
    let aufnahmen: [Aufnahme]
  }
  let gruppen: [Gruppe]
}

/// `api/v1/alben/<id>`, `api/v1/geteilt/<id>` und `api/v1/personen/<id>`.
private struct Inhalt: Decodable {
  struct Kopf: Decodable { let name: String? }
  let album: Kopf?
  let person: Kopf?
  let aufnahmen: [Aufnahme]
}

/// Ein Foto mit dem, was darüber steht.
private struct Wahl {
  let foto: Aufnahme
  let titel: String
  /// Die Teilung, wenn das Foto aus einem geteilten Album kommt.
  var geteilt: String?
}

private enum Ladefehler: Error {
  /// Kein Netz, Server weg: das letzte Bild bleibt stehen.
  case nichtErreichbar
  /// Die Quelle gibt es nicht mehr, oder sie ist leer.
  case leer(String)
}

struct Erinnerungsanbieter: AppIntentTimelineProvider {
  /// Wie oft das Foto wechselt.
  static let wechsel: TimeInterval = 3 * 3600

  func placeholder(in context: Context) -> Erinnerungseintrag {
    Erinnerungseintrag(date: .now, bild: nil, titel: Texte.vorJahren(3), unterzeile: nil)
  }

  func snapshot(for configuration: FotoquelleWahl, in context: Context) async -> Erinnerungseintrag {
    await lade(configuration.quelle ?? .jahre, groesse: context.displaySize)
  }

  func timeline(for configuration: FotoquelleWahl, in context: Context) async -> Timeline<Erinnerungseintrag> {
    let eintrag = await lade(configuration.quelle ?? .jahre, groesse: context.displaySize)
    // Am nächsten Morgen ist ein anderer Tag – spätestens dann neu, sonst
    // nach drei Stunden (ein anderes Foto).
    let morgen = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400)).addingTimeInterval(300)
    let naechste = min(morgen, .now.addingTimeInterval(Self.wechsel))
    return Timeline(entries: [eintrag], policy: .after(naechste))
  }

  private func lade(_ quelle: Fotoquelle, groesse: CGSize) async -> Erinnerungseintrag {
    guard let gelesen = GemeinsameVerbindung.lies() else {
      Ablage.leere()
      return Erinnerungseintrag(date: .now, bild: nil, titel: "Photo Vault", unterzeile: Texte.anmelden)
    }
    if GemeinsameAppSperre.an {
      Ablage.leere()
      return .mitSperre
    }
    // Im Heimnetz direkt zum Server (#699).
    let (v, sitzung) = await gelesen.gewaehlt()
    let wahl: Wahl
    do {
      wahl = try await waehle(v, sitzung, quelle)
    } catch Ladefehler.leer(let text) {
      return Erinnerungseintrag(date: .now, bild: nil, titel: text, unterzeile: nil)
    } catch {
      return Ablage.letztes(quelle.id)
        ?? Erinnerungseintrag(date: .now, bild: nil, titel: "Photo Vault", unterzeile: Texte.keinServer)
    }
    let pfad =
      wahl.geteilt.map { "api/v1/geteilt/\(Self.kodiert($0))/aufnahmen/\(Self.kodiert(wahl.foto.id))" }
      ?? "api/v1/aufnahmen/\(Self.kodiert(wahl.foto.id))"
    guard let bild = await ladeBild(v, sitzung, pfad, groesse: groesse) else {
      return Ablage.letztes(quelle.id)
        ?? Erinnerungseintrag(date: .now, bild: nil, titel: "Photo Vault", unterzeile: Texte.keinServer)
    }
    // Während des Ladens eingeschaltet: Der neue Lauf, den die App
    // angestossen hat, könnte vor diesem fertig sein.
    if GemeinsameAppSperre.an {
      Ablage.leere()
      return .mitSperre
    }
    let eintrag = Erinnerungseintrag(
      date: .now, bild: bild, titel: wahl.titel, unterzeile: Texte.datum(wahl.foto.aufgenommen),
      ziel: Self.ziel(wahl))
    Ablage.merke(eintrag, fuer: quelle.id)
    return eintrag
  }

  /// Ein Foto der Quelle: alle drei Stunden ein anderes, aber nicht bei
  /// jedem Neuzeichnen.
  private func waehle(
    _ v: GemeinsameVerbindung, _ sitzung: URLSession, _ quelle: Fotoquelle
  ) async throws -> Wahl {
    let stunde = Calendar.current.ordinality(of: .hour, in: .year, for: .now) ?? 0
    let fach = stunde / Int(Self.wechsel / 3600)
    func an<T>(_ liste: [T]) -> T {
      // Gestreut statt der Reihe nach: Nachbarn im Album sehen sich oft ähnlich.
      liste[Int((UInt64(fach) &* 2_654_435_761) % UInt64(liste.count))]
    }
    switch quelle.art {
    case .jahre:
      let e: Erinnerungen = try await hole(v, sitzung, "api/v1/erinnerungen")
      let fotos = e.gruppen.flatMap { g in g.aufnahmen.filter { $0.art == "bild" }.map { (g.jahreHer, $0) } }
      guard !fotos.isEmpty else { throw Ladefehler.leer(Texte.keineErinnerung) }
      let (jahre, foto) = an(fotos)
      return Wahl(foto: foto, titel: Texte.vorJahren(jahre))
    case .album(let id):
      let i: Inhalt = try await hole(v, sitzung, "api/v1/alben/\(Self.kodiert(id))")
      let fotos = i.aufnahmen.filter { $0.art == "bild" }
      guard !fotos.isEmpty else { throw Ladefehler.leer(i.album?.name ?? quelle.name) }
      return Wahl(foto: an(fotos), titel: i.album?.name ?? quelle.name)
    case .geteilt(let id):
      let i: Inhalt = try await hole(v, sitzung, "api/v1/geteilt/\(Self.kodiert(id))")
      let fotos = i.aufnahmen.filter { $0.art == "bild" }
      guard !fotos.isEmpty else { throw Ladefehler.leer(i.album?.name ?? quelle.name) }
      return Wahl(foto: an(fotos), titel: i.album?.name ?? quelle.name, geteilt: id)
    case .person(let id):
      let i: Inhalt = try await hole(v, sitzung, "api/v1/personen/\(Self.kodiert(id))")
      let fotos = i.aufnahmen.filter { $0.art == "bild" }
      guard !fotos.isEmpty else { throw Ladefehler.leer(i.person?.name ?? quelle.name) }
      return Wahl(foto: an(fotos), titel: i.person?.name ?? quelle.name)
    }
  }

  private func hole<T: Decodable>(
    _ v: GemeinsameVerbindung, _ sitzung: URLSession, _ pfad: String
  ) async throws -> T {
    guard let r = v.anfrage(pfad),
      let (daten, antwort) = try? await sitzung.data(for: r),
      let status = (antwort as? HTTPURLResponse)?.statusCode
    else { throw Ladefehler.nichtErreichbar }
    // Album gelöscht, Teilung beendet, Person zusammengelegt.
    if status == 404 { throw Ladefehler.leer(Texte.quelleWeg) }
    guard status == 200, let wert = try? JSONDecoder().decode(T.self, from: daten) else {
      throw Ladefehler.nichtErreichbar
    }
    return wert
  }

  private static func kodiert(_ s: String) -> String {
    s.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/")))
      ?? s
  }

  private static func ziel(_ w: Wahl) -> URL? {
    var u = URLComponents()
    u.scheme = "photovault-widget"
    u.host = "aufnahme"
    u.queryItems = [URLQueryItem(name: "id", value: w.foto.id)]
    if let g = w.geteilt { u.queryItems?.append(URLQueryItem(name: "geteilt", value: g)) }
    return u.url
  }

  /// Die Ansicht, gleich beim Lesen auf die Grösse des Widgets
  /// verkleinert – ein Widget darf nur wenige Megabyte belegen, und ein
  /// Foto vom Telefon hat 48 Megapixel.
  private func ladeBild(
    _ v: GemeinsameVerbindung, _ sitzung: URLSession, _ pfad: String, groesse: CGSize
  ) async -> UIImage? {
    let kante = max(groesse.width, groesse.height) * 3
    for art in ["ansicht", "miniatur"] {
      guard let r = v.anfrage("\(pfad)/\(art)"),
        let (datei, antwort) = try? await sitzung.download(for: r),
        (antwort as? HTTPURLResponse)?.statusCode == 200,
        let quelle = CGImageSourceCreateWithURL(datei as CFURL, nil)
      else { continue }
      defer { try? FileManager.default.removeItem(at: datei) }
      let optionen: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: max(kante, 300),
      ]
      if let cg = CGImageSourceCreateThumbnailAtIndex(quelle, 0, optionen as CFDictionary) {
        return UIImage(cgImage: cg)
      }
    }
    return nil
  }
}

/// Das zuletzt gezeigte Foto je Quelle, damit es ohne Netz stehen bleibt.
/// Liegt im eigenen Speicher der Erweiterung, nicht im Backup (#732, wie
/// unter Android `noBackupFilesDir`, #595); App-Sperre und Abmelden leeren
/// ihn.
enum Ablage {
  private struct Angaben: Codable {
    let titel: String
    let unterzeile: String?
    let ziel: URL?
  }

  private static var ordner: URL? {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
      .appendingPathComponent("Fotowidget", isDirectory: true)
  }

  private static func name(_ quelle: String) -> String {
    quelle.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "jahre"
  }

  static func merke(_ e: Erinnerungseintrag, fuer quelle: String) {
    guard let ordner, let bild = e.bild?.jpegData(compressionQuality: 0.85),
      let angaben = try? JSONEncoder().encode(Angaben(titel: e.titel, unterzeile: e.unterzeile, ziel: e.ziel))
    else { return }
    try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
    ohneBackup(ordner)
    try? bild.write(to: ordner.appendingPathComponent("\(name(quelle)).jpg"), options: .atomic)
    try? angaben.write(to: ordner.appendingPathComponent("\(name(quelle)).json"), options: .atomic)
  }

  /// Foto, Titel (Album- und Personennamen) und Datum gehören nicht in
  /// iCloud- und Rechner-Backups: Sie lassen sich jederzeit neu laden, und
  /// ein unverschlüsseltes Backup ist lesbar. Gilt für den Ordner samt
  /// Inhalt; ein schon bestehender Ordner wird beim nächsten Merken mit
  /// ausgenommen.
  private static func ohneBackup(_ ordner: URL) {
    var url = ordner
    var werte = URLResourceValues()
    werte.isExcludedFromBackup = true
    try? url.setResourceValues(werte)
  }

  static func letztes(_ quelle: String) -> Erinnerungseintrag? {
    guard let ordner,
      let daten = try? Data(contentsOf: ordner.appendingPathComponent("\(name(quelle)).jpg")),
      let bild = UIImage(data: daten),
      let json = try? Data(contentsOf: ordner.appendingPathComponent("\(name(quelle)).json")),
      let a = try? JSONDecoder().decode(Angaben.self, from: json)
    else { return nil }
    return Erinnerungseintrag(date: .now, bild: bild, titel: a.titel, unterzeile: a.unterzeile, ziel: a.ziel)
  }

  static func leere() {
    Quellen.vergiss()
    guard let ordner else { return }
    try? FileManager.default.removeItem(at: ordner)
  }
}

enum Texte {
  static func vorJahren(_ n: Int) -> String {
    Sprache.deutsch
      ? (n == 1 ? "Vor einem Jahr" : "Vor \(n) Jahren")
      : (n == 1 ? "One year ago" : "\(n) years ago")
  }
  static var anmelden: String { Sprache.deutsch ? "In der App anmelden" : "Sign in in the app" }
  static var keinServer: String { Sprache.deutsch ? "Server nicht erreichbar" : "Server not reachable" }
  static var keineErinnerung: String { Sprache.deutsch ? "Heute keine Erinnerung" : "No memory today" }
  static var quelleWeg: String { Sprache.deutsch ? "Nicht mehr vorhanden" : "No longer available" }
  static var unbekannteQuelle: String { Sprache.deutsch ? "Unbekannte Quelle" : "Unknown source" }
  /// Wie die App über ihrer Sperre (appSperreGesperrt).
  static var gesperrt: String { Sprache.deutsch ? "Photo Vault ist gesperrt" : "Photo Vault is locked" }
  /// Die Quelle ohne Wahl – und ihr Name in der Liste der Quellen.
  static var name: String { Sprache.deutsch ? "Vor x Jahren" : "Years ago" }
  static var widgetname: String { Sprache.deutsch ? "Fotos aus …" : "Photos from …" }
  static var album: String { "Album" }
  static var person: String { "Person" }
  static func geteilt(_ von: String?) -> String {
    guard let von, !von.isEmpty else { return Sprache.deutsch ? "Geteiltes Album" : "Shared album" }
    return Sprache.deutsch ? "Geteilt von \(von)" : "Shared by \(von)"
  }
  static var beschreibung: String {
    Sprache.deutsch
      ? "Fotos aus einem Album, einem geteilten Album, von einer Person oder von heute vor ein paar Jahren."
      : "Photos from an album, a shared album, a person or from this day a few years ago."
  }
  /// Der Server schreibt die Ortszeit der Aufnahme ohne Zone
  /// („2023-10-19T14:30:00.000“) – die ersten 19 Zeichen genügen.
  static func datum(_ iso: String) -> String? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
    guard let d = f.date(from: String(iso.prefix(19))) else { return nil }
    // In der Sprache der Texte (#733), nicht in der des iPhones.
    return d.formatted(
      Date.FormatStyle(date: .long, time: .omitted, locale: Locale(identifier: Sprache.code)))
  }
}

struct ErinnerungAnsicht: View {
  var eintrag: Erinnerungseintrag

  var body: some View {
    ZStack(alignment: .bottomLeading) {
      if let bild = eintrag.bild {
        // Ist das iPhone gesperrt, blendet iOS es je nach Einstellung aus
        // (Heute-Ansicht, StandBy; #467).
        Color.clear.overlay(Image(uiImage: bild).resizable().scaledToFill().privacySensitive())
          .clipped()
        LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
      } else {
        LinearGradient(
          colors: [Color(red: 0.13, green: 0.63, blue: 0.58), Color(red: 0.05, green: 0.42, blue: 0.38)],
          startPoint: .top, endPoint: .bottom)
      }
      if eintrag.gesperrt {
        VStack(spacing: 8) {
          Image(systemName: "lock.fill").font(.title)
          Text(eintrag.titel).font(.caption).bold().multilineTextAlignment(.center).lineLimit(2)
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        VStack(alignment: .leading, spacing: 2) {
          // Ein Album- oder Personenname ist so privat wie das Foto.
          Text(eintrag.titel).font(.headline).bold().lineLimit(2).privacySensitive(eintrag.bild != nil)
          if let u = eintrag.unterzeile {
            Text(u).font(.caption).lineLimit(1).opacity(0.9).privacySensitive(eintrag.bild != nil)
          }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 2)
        .padding(12)
      }
    }
    .widgetURL(eintrag.gesperrt ? nil : eintrag.ziel)
    .containerBackground(for: .widget) { Color.black }
  }
}

@main
struct ErinnerungWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "Erinnerung", intent: FotoquelleWahl.self, provider: Erinnerungsanbieter()) {
      eintrag in
      ErinnerungAnsicht(eintrag: eintrag)
    }
    .configurationDisplayName(Texte.widgetname)
    .description(Texte.beschreibung)
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    .contentMarginsDisabled()
  }
}
