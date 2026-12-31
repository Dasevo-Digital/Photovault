import AVFoundation
import CryptoKit
import Foundation
import ImageIO
import Photos
import UniformTypeIdentifiers

/// Was die Sicherung über `photo_manager` nicht erreicht (#314): die übrigen
/// Bilder einer Serie. Das Plugin setzt `includeAllBurstAssets` nie; in der
/// Rolle stand von einer Serie deshalb nur das Titelbild, und die übrigen
/// Bilder lagen nirgends sonst.
///
/// Ausgeblendete Fotos gehören nicht dazu: Gemessen unter iOS 26.5 mit vollem
/// Zugriff liefert PhotoKit sie auch mit `includeHiddenAssets` nicht, weder
/// in Listen noch über ihre Kennung, obwohl sie in der Mediathek liegen.
enum Zusatzfotos {
  private static var ohneFilter: PHFetchOptions {
    let o = PHFetchOptions()
    o.includeAllBurstAssets = true
    return o
  }

  /// Hier liegen die Kopien, bis die Sicherung sie hochgeladen hat.
  private static var ordner: URL {
    URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
      .appendingPathComponent("zusatzfotos", isDirectory: true)
  }

  /// Die Fassungen von Videos (#768), je Video und Kennzeichen, bis die
  /// Sicherung sie hochgeladen hat ([videofassungErledigt]) – auch über
  /// [aufraeumen] und das Ende eines Laufs hinaus. Rendern gibt jedes Mal
  /// andere Bytes; ein Upload, der abbrach, ging über tus nur weiter, wenn
  /// es dieselbe Datei ist. Im Caches-Ordner: Braucht iOS den Platz, wird
  /// eben neu gerendert.
  private static var fassungen: URL {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("videofassungen", isDirectory: true)
  }

  /// So lange bleibt eine Fassung höchstens liegen, die nie fertig hochging
  /// (das Video ist weg, die Sicherung aus).
  private static let fassungsfrist: TimeInterval = 7 * 24 * 3600

  private static func streuwert(_ text: String) -> String {
    SHA256.hash(data: Data(text.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
  }

  private static func fassungsordner(_ kennung: String) -> URL {
    fassungen.appendingPathComponent(streuwert(kennung), isDirectory: true)
  }

  /// Ein Export, der gerade läuft – je Video einer (#768), damit ein
  /// Abbruch der Sicherung ihn beendet ([videofassungAbbrechen]). Bis dahin
  /// lief er weiter, auch wenn niemand mehr auf ihn wartete.
  private final class Export {
    init(fortschritt: @escaping (Double) -> Void) { self.fortschritt = fortschritt }

    private let sperre = NSLock()
    private var anfrage: PHImageRequestID?
    private var sitzung: AVAssetExportSession?
    private var abgebrochen = false
    private var takt: DispatchSourceTimer?

    /// Wie weit es ist (#770): erst der Download aus iCloud, dann das
    /// Rendern. Unter iOS 26 läuft „Jetzt sichern“ bei gesperrtem
    /// Bildschirm als BGContinuedProcessingTask; rückt deren Fortschritt
    /// nicht weiter, hält iOS sie für hängengeblieben. Und Dart erkennt so
    /// einen Export, der wirklich hängt.
    private let fortschritt: (Double) -> Void
    private var geladen = false
    private var gemeldet = 0.0
    private var zuletzt = Date.distantPast

    /// Der Download für das Rendern ([p] von 0 bis 1): die erste Hälfte.
    func laedt(_ p: Double) {
      sperre.lock()
      geladen = true
      sperre.unlock()
      melde(0.5 * p)
    }

    /// Das Rendern: der Rest – oder alles, wenn nichts zu laden war.
    func rendert(_ p: Double) {
      sperre.lock()
      let g = geladen
      sperre.unlock()
      melde(g ? 0.5 + 0.5 * p : p)
    }

    /// Das Kopieren einer fertigen Bearbeitung: alles.
    func kopiert(_ p: Double) { melde(p) }

    /// Nur, was weiterrückt, und höchstens einmal je Sekunde.
    private func melde(_ anteil: Double) {
      let a = min(max(anteil, 0), 1)
      sperre.lock()
      guard a > gemeldet, a >= 1 || Date().timeIntervalSince(zuletzt) >= 1 else {
        sperre.unlock()
        return
      }
      gemeldet = a
      zuletzt = Date()
      sperre.unlock()
      fortschritt(a)
    }

    /// Fragt alle zwei Sekunden, wie weit [s] ist; AVAssetExportSession
    /// meldet es nicht von selbst.
    func beobachte(_ s: AVAssetExportSession) {
      let t = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
      t.schedule(deadline: .now() + 2, repeating: 2)
      t.setEventHandler { [weak self] in self?.rendert(Double(s.progress)) }
      sperre.lock()
      takt = t
      sperre.unlock()
      t.resume()
    }

    func ende() {
      sperre.lock()
      let t = takt
      takt = nil
      sperre.unlock()
      t?.cancel()
    }

    var istAbgebrochen: Bool {
      sperre.lock()
      defer { sperre.unlock() }
      return abgebrochen
    }

    func merke(_ a: PHImageRequestID) {
      sperre.lock()
      anfrage = a
      let ab = abgebrochen
      sperre.unlock()
      if ab { PHImageManager.default().cancelImageRequest(a) }
    }

    /// `false`, wenn schon abgebrochen ist.
    func merke(_ s: AVAssetExportSession) -> Bool {
      sperre.lock()
      sitzung = s
      let ab = abgebrochen
      sperre.unlock()
      return !ab
    }

    func brichAb() {
      sperre.lock()
      abgebrochen = true
      let a = anfrage
      let s = sitzung
      sperre.unlock()
      if let a { PHImageManager.default().cancelImageRequest(a) }
      s?.cancelExport()
    }
  }

  private static let exportsperre = NSLock()
  private static var exporte: [String: Export] = [:]

  /// Beendet das Rendern der Fassung von [kennung], wenn es noch läuft
  /// (#768). Die Antwort darauf meldet dann einen Fehler.
  static func videofassungAbbrechen(kennung: String) {
    exportsperre.lock()
    let export = exporte.removeValue(forKey: kennung)
    exportsperre.unlock()
    export?.brichAb()
  }

  /// Die Fassung von [kennung] ist sicher (#768): Die aufgehobene Datei
  /// braucht es nicht mehr.
  static func videofassungErledigt(kennung: String) {
    try? FileManager.default.removeItem(at: fassungsordner(kennung))
  }

  /// Alle Bilder jeder Serie, auch ihr Titelbild. [alben] leer heisst alle
  /// Fotos; sonst zählt von einer Serie, die in einem Album liegt, die ganze
  /// Serie.
  static func liste(alben: [String]) -> [[String: Any]] {
    var gefunden: [String: PHAsset] = [:]
    func nimm(_ foto: PHAsset) {
      if foto.burstIdentifier != nil { gefunden[foto.localIdentifier] = foto }
    }
    if alben.isEmpty {
      // Nur Serienbilder: Ohne Bedingung ginge jeder Lauf durch die ganze
      // Mediathek, auch im Hintergrund mit seinen knappen Sekunden.
      let o = ohneFilter
      o.predicate = NSPredicate(format: "burstIdentifier != nil")
      autoreleasepool {
        PHAsset.fetchAssets(with: o).enumerateObjects { foto, _, _ in nimm(foto) }
      }
    } else {
      var serien = Set<String>()
      PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: alben, options: nil)
        .enumerateObjects { album, _, _ in
          PHAsset.fetchAssets(in: album, options: ohneFilter).enumerateObjects { foto, _, _ in
            nimm(foto)
            if let serie = foto.burstIdentifier { serien.insert(serie) }
          }
        }
      for serie in serien {
        PHAsset.fetchAssets(withBurstIdentifier: serie, options: ohneFilter)
          .enumerateObjects { foto, _, _ in nimm(foto) }
      }
    }
    return gefunden.values.map(wert)
  }

  /// Welche von [kennungen] zu einer Serie gehören.
  static func serienglieder(_ kennungen: [String]) -> [String] {
    var aus: [String] = []
    PHAsset.fetchAssets(withLocalIdentifiers: kennungen, options: ohneFilter)
      .enumerateObjects { foto, _, _ in
        if foto.burstIdentifier != nil { aus.append(foto.localIdentifier) }
      }
    return aus
  }

  /// Kopiert die Originale eines Fotos in den Zwischenspeicher, auch aus
  /// iCloud. Dieselben Teile wie in `PhotoManagerRolle`. `nil`, wenn das
  /// Foto weg ist oder sich nicht laden lässt.
  static func dateien(kennung: String, fertig: @escaping ([[String: String]]?) -> Void) {
    guard
      let foto = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: ohneFilter)
        .firstObject
    else {
      fertig(nil)
      return
    }
    let alle = PHAssetResource.assetResources(for: foto)
    let arten: [(PHAssetResourceType, String)] =
      foto.mediaType == .video
      ? [(.video, "video")]
      : [(.photo, "bild"), (.pairedVideo, "video"), (.fullSizePhoto, "bearbeitet")]
    let teile = arten.compactMap { art, teil in
      alle.first { $0.type == art }.map { (teil, $0) }
    }
    guard let haupt = teile.first, haupt.0 == "bild" || haupt.0 == "video" else {
      fertig(nil)
      return
    }
    let ziel = ordner.appendingPathComponent(UUID().uuidString, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: ziel, withIntermediateDirectories: true)
    } catch {
      fertig(nil)
      return
    }
    let optionen = PHAssetResourceRequestOptions()
    optionen.isNetworkAccessAllowed = true
    let stamm = (haupt.1.originalFilename as NSString).deletingPathExtension
    var aus: [[String: String]] = []
    func naechste(_ i: Int) {
      guard i < teile.count else {
        fertig(aus)
        return
      }
      let (teil, quelle) = teile[i]
      let datei = ziel.appendingPathComponent("\(i)-\(quelle.originalFilename)")
      PHAssetResourceManager.default().writeData(for: quelle, toFile: datei, options: optionen) {
        fehler in
        // Die Bearbeitung ist Beiwerk: Lässt sie sich nicht laden, geht das
        // Original trotzdem, wie bei photo_manager.
        if fehler != nil, teil == "bearbeitet" {
          naechste(i + 1)
          return
        }
        guard fehler == nil else {
          fertig(nil)
          return
        }
        if teil == "bearbeitet" {
          // Der Server nimmt als Bearbeitung nur JPEG an (#704); ein HEIC
          // käme sonst als eigene Aufnahme neben das Original.
          guard let jpeg = jpegFassung(datei, art: quelle.uniformTypeIdentifier) else {
            naechste(i + 1)
            return
          }
          // Wie in der App: Ein eigener Stamm, sonst gälte die Bearbeitung
          // ohne Original auf dem Server als Hälfte eines Live Photos.
          aus.append(["teil": teil, "name": "\(stamm)_bearbeitet.jpg", "pfad": jpeg.path])
        } else {
          aus.append(["teil": teil, "name": quelle.originalFilename, "pfad": datei.path])
        }
        naechste(i + 1)
      }
    }
    naechste(0)
  }

  /// Die Bearbeitung eines Fotos aus der Fotos-App (#704), so wie Fotos
  /// sie selbst ablegt (`.fullSizePhoto`): mit Aufnahmezeit, Ort, Kamera
  /// und HDR. photo_manager rendert sie stattdessen als UIImage in voller
  /// Grösse und schreibt sie ohne diese Angaben neu als JPEG mit Qualität
  /// 1.0 – gross und ohne Aufnahmedaten. Ist die Bearbeitung ein HEIC,
  /// wandelt [jpegFassung] sie um. `nil`, wenn es keine gibt oder sie sich
  /// nicht laden lässt; dann nimmt die App den bisherigen Weg.
  static func bearbeitung(kennung: String, fertig: @escaping (String?) -> Void) {
    guard
      let foto = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: ohneFilter)
        .firstObject,
      let quelle = PHAssetResource.assetResources(for: foto).first(where: {
        $0.type == .fullSizePhoto
      })
    else {
      fertig(nil)
      return
    }
    let ziel = ordner.appendingPathComponent(UUID().uuidString, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: ziel, withIntermediateDirectories: true)
    } catch {
      fertig(nil)
      return
    }
    let datei = ziel.appendingPathComponent(quelle.originalFilename)
    let optionen = PHAssetResourceRequestOptions()
    optionen.isNetworkAccessAllowed = true
    PHAssetResourceManager.default().writeData(for: quelle, toFile: datei, options: optionen) {
      fehler in
      guard fehler == nil else {
        fertig(nil)
        return
      }
      fertig(jpegFassung(datei, art: quelle.uniformTypeIdentifier)?.path)
    }
  }

  /// Die Fassung eines Videos, wie Fotos sie abspielt (#750): bei einer
  /// Zeitlupe der verlangsamte Film, bei einem in Fotos bearbeiteten Video
  /// die Bearbeitung. Das Original einer Zeitlupe ist ein Clip mit 120 oder
  /// 240 Bildern je Sekunde; wo er langsam läuft, steht nur in den Angaben
  /// zur Bearbeitung. Bis 3.90 ging nur der Clip zum Server, und jede
  /// Zeitlupe lief in Photo Vault in Echtzeit.
  ///
  /// Antwortet mit dem Kennzeichen der Fassung (aus den Angaben zur
  /// Bearbeitung, `.adjustmentData`) und, ist es nicht [bekannt], dem Pfad
  /// der Datei. Das Kennzeichen bleibt, bis jemand das Video in Fotos neu
  /// bearbeitet; das Rendern dagegen gibt jedes Mal andere Bytes – darum
  /// bleibt die Datei unter ihrem Kennzeichen liegen, bis sie sicher ist
  /// (#768, [fassungen]). `nil`, wenn das Video keine eigene Fassung hat;
  /// `["fehler": …]`, wenn sie sich nicht holen lässt oder das Rendern
  /// abgebrochen wurde ([videofassungAbbrechen]).
  static func videofassung(
    kennung: String, bekannt: String?, fortschritt: @escaping (Double) -> Void = { _ in },
    fertig antworte: @escaping ([String: String]?) -> Void
  ) {
    guard
      let film = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: ohneFilter)
        .firstObject,
      film.mediaType == .video
    else {
      antworte(nil)
      return
    }
    let zeitlupe = film.mediaSubtypes.contains(.videoHighFrameRate)
    let alle = PHAssetResource.assetResources(for: film)
    guard zeitlupe || film.hasAdjustments else {
      antworte(nil)
      return
    }
    // Läuft für dieses Video noch einer, wartet auf ihn niemand mehr.
    let export = Export(fortschritt: fortschritt)
    exportsperre.lock()
    let alt = exporte[kennung]
    exporte[kennung] = export
    exportsperre.unlock()
    alt?.brichAb()
    func fertig(_ w: [String: String]?) {
      export.ende()
      exportsperre.lock()
      if exporte[kennung] === export { exporte[kennung] = nil }
      exportsperre.unlock()
      antworte(w)
    }

    let stamm = ((alle.first { $0.type == .video }?.originalFilename ?? "Video") as NSString)
      .deletingPathExtension

    func weiter(_ angaben: String) {
      let kennzeichen = (zeitlupe ? "zeitlupe:" : "bearbeitet:") + angaben
      if kennzeichen == bekannt {
        fertig(["kennzeichen": kennzeichen])
        return
      }
      guard !export.istAbgebrochen else {
        fertig(["fehler": "Export abgebrochen"])
        return
      }
      // Ein bearbeitetes Video legt Fotos fertig gerendert ab; das geht
      // ohne neues Kodieren. Eine Zeitlupe rendert es nur beim Abspielen.
      let gerendert = zeitlupe ? nil : alle.first(where: { $0.type == .fullSizeVideo })
      let fm = FileManager.default
      let videoordner = fassungsordner(kennung)
      let ziel = videoordner.appendingPathComponent(streuwert(kennzeichen), isDirectory: true)
      let datei = ziel.appendingPathComponent(
        gerendert?.originalFilename ?? "\(stamm)_bearbeitet.mov")
      // Schon gerendert (#768): dieselben Bytes, der Upload geht weiter.
      // Gebraucht – die Frist in [aufraeumen] beginnt neu.
      if fm.fileExists(atPath: datei.path) {
        try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: videoordner.path)
        fertig(["kennzeichen": kennzeichen, "pfad": datei.path])
        return
      }
      // Was unter einem anderen Kennzeichen liegt, ist überholt.
      for alt in (try? fm.contentsOfDirectory(at: videoordner, includingPropertiesForKeys: nil))
        ?? [] where alt.lastPathComponent != ziel.lastPathComponent
      {
        try? fm.removeItem(at: alt)
      }
      do {
        try fm.createDirectory(at: ziel, withIntermediateDirectories: true)
        try fm.setAttributes([.modificationDate: Date()], ofItemAtPath: videoordner.path)
      } catch {
        fertig(["fehler": "Kein Zwischenspeicher"])
        return
      }
      // Erst ganz fertig unter dem endgültigen Namen: Eine halbe Datei
      // nähme der nächste Lauf sonst für die Fassung.
      let entsteht = ziel.appendingPathComponent("entsteht-\(UUID().uuidString).mov")
      func fertigGerendert(_ fehler: String?) {
        if let fehler {
          try? fm.removeItem(at: entsteht)
          fertig(["fehler": fehler])
          return
        }
        do {
          try fm.moveItem(at: entsteht, to: datei)
        } catch {
          try? fm.removeItem(at: entsteht)
          fertig(["fehler": error.localizedDescription])
          return
        }
        fertig(["kennzeichen": kennzeichen, "pfad": datei.path])
      }
      if let gerendert {
        let kopieren = PHAssetResourceRequestOptions()
        kopieren.isNetworkAccessAllowed = true
        kopieren.progressHandler = { export.kopiert($0) }
        PHAssetResourceManager.default().writeData(
          for: gerendert, toFile: entsteht, options: kopieren
        ) { fehler in
          // Lässt sich nicht abbrechen; was ganz kam, bleibt für den
          // nächsten Lauf liegen.
          fertigGerendert(fehler?.localizedDescription)
        }
        return
      }
      exportiere(film, nach: entsteht, export: export, fertig: fertigGerendert)
    }

    angabenpruefsumme(alle) { pruefsumme, fehler in
      guard let pruefsumme else {
        fertig(["fehler": fehler ?? "Angaben zur Bearbeitung fehlen"])
        return
      }
      weiter(pruefsumme)
    }
  }

  /// Die Prüfsumme der Angaben zur Bearbeitung (`.adjustmentData`) unter
  /// [alle], aus der das Kennzeichen einer Fassung wird (#750) – `"ohne"`,
  /// wenn es keine gibt: Eine Zeitlupe, an der niemand etwas änderte, hat
  /// womöglich keine. Lädt nur diese Angaben, wenige Kilobyte, unter
  /// Umständen aus iCloud. Ohne Prüfsumme der Grund, warum nicht.
  private static func angabenpruefsumme(
    _ alle: [PHAssetResource], fertig: @escaping (String?, String?) -> Void
  ) {
    guard let angaben = alle.first(where: { $0.type == .adjustmentData }) else {
      fertig("ohne", nil)
      return
    }
    let angabenordner = ordner.appendingPathComponent(UUID().uuidString, isDirectory: true)
    do {
      try FileManager.default.createDirectory(
        at: angabenordner, withIntermediateDirectories: true)
    } catch {
      fertig(nil, "Kein Zwischenspeicher")
      return
    }
    let optionen = PHAssetResourceRequestOptions()
    optionen.isNetworkAccessAllowed = true
    let datei = angabenordner.appendingPathComponent("angaben")
    PHAssetResourceManager.default().writeData(for: angaben, toFile: datei, options: optionen) {
      fehler in
      defer { try? FileManager.default.removeItem(at: angabenordner) }
      guard fehler == nil, let inhalt = try? Data(contentsOf: datei) else {
        fertig(nil, fehler?.localizedDescription ?? "Angaben zur Bearbeitung fehlen")
        return
      }
      fertig(SHA256.hash(data: inhalt).map { String(format: "%02x", $0) }.joined(), nil)
    }
  }

  /// Das Kennzeichen der Bearbeitung von [kennung], ohne ein Foto oder
  /// Video zu laden (#772): bei einem Video dasselbe wie in
  /// [videofassung], bei einem bearbeiteten Foto `bearbeitet:` und die
  /// Prüfsumme seiner Angaben. Ändert sich nur der Änderungsstand (ein
  /// Favorit, ein Album, die Analyse der Fotos-App), bleibt es gleich, und
  /// die Sicherung lädt das Original nicht wieder aus iCloud.
  ///
  /// `[:]`, wenn der Eintrag keine Bearbeitung trägt – bei einem Foto auch,
  /// wenn es keine Angaben dazu gibt; `["fehler": …]`, wenn sie sich nicht
  /// lesen lassen.
  static func kennzeichen(kennung: String, fertig: @escaping ([String: String]) -> Void) {
    guard
      let eintrag = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: ohneFilter)
        .firstObject
    else {
      fertig(["fehler": "Nicht mehr in der Mediathek"])
      return
    }
    let alle = PHAssetResource.assetResources(for: eintrag)
    let zeitlupe =
      eintrag.mediaType == .video && eintrag.mediaSubtypes.contains(.videoHighFrameRate)
    guard zeitlupe || eintrag.hasAdjustments else {
      fertig([:])
      return
    }
    if eintrag.mediaType != .video && !alle.contains(where: { $0.type == .adjustmentData }) {
      fertig([:])
      return
    }
    angabenpruefsumme(alle) { pruefsumme, fehler in
      guard let pruefsumme else {
        fertig(["fehler": fehler ?? "Angaben zur Bearbeitung fehlen"])
        return
      }
      fertig(["kennzeichen": (zeitlupe ? "zeitlupe:" : "bearbeitet:") + pruefsumme])
    }
  }

  /// Rendert [film] so, wie Fotos ihn abspielt (`.current`), samt Ton,
  /// als QuickTime in HEVC (sonst H.264), mit Aufnahmezeit und Ort. Merkt
  /// Anfrage und Sitzung in [export], damit ein Abbruch sie beendet (#768).
  private static func exportiere(
    _ film: PHAsset, nach datei: URL, export: Export, fertig: @escaping (String?) -> Void
  ) {
    let optionen = PHVideoRequestOptions()
    optionen.version = .current
    optionen.deliveryMode = .highQualityFormat
    optionen.isNetworkAccessAllowed = true
    optionen.progressHandler = { p, _, _, _ in export.laedt(p) }
    func versuche(_ vorgaben: [String]) {
      guard !export.istAbgebrochen else {
        fertig("Export abgebrochen")
        return
      }
      guard let vorgabe = vorgaben.first else {
        fertig("Keine Exportsitzung")
        return
      }
      let anfrage = PHImageManager.default().requestExportSession(
        forVideo: film, options: optionen, exportPreset: vorgabe
      ) { sitzung, _ in
        guard let sitzung, sitzung.supportedFileTypes.contains(.mov) else {
          versuche(Array(vorgaben.dropFirst()))
          return
        }
        guard export.merke(sitzung) else {
          fertig("Export abgebrochen")
          return
        }
        sitzung.outputURL = datei
        sitzung.outputFileType = .mov
        sitzung.shouldOptimizeForNetworkUse = true
        sitzung.metadata = angaben(film)
        export.beobachte(sitzung)
        sitzung.exportAsynchronously {
          export.ende()
          if sitzung.status == .completed {
            fertig(nil)
          } else {
            try? FileManager.default.removeItem(at: datei)
            fertig(sitzung.error?.localizedDescription ?? "Export abgebrochen")
          }
        }
      }
      export.merke(anfrage)
    }
    versuche([AVAssetExportPresetHEVCHighestQuality, AVAssetExportPresetHighestQuality])
  }

  /// Aufnahmezeit und Ort für den gerenderten Film: Ohne sie trüge er die
  /// Zeit des Exports, und der Server sortierte ihn falsch ein, wenn das
  /// Original dort fehlt.
  private static func angaben(_ film: PHAsset) -> [AVMetadataItem] {
    var aus: [AVMetadataItem] = []
    if let zeit = film.creationDate {
      let eintrag = AVMutableMetadataItem()
      eintrag.identifier = .quickTimeMetadataCreationDate
      eintrag.value = ISO8601DateFormatter().string(from: zeit) as NSString
      aus.append(eintrag)
    }
    if let ort = film.location {
      let eintrag = AVMutableMetadataItem()
      eintrag.identifier = .quickTimeMetadataLocationISO6709
      eintrag.value =
        String(
          format: "%+09.5f%+010.5f%+.0fCRSWGS_84/", ort.coordinate.latitude,
          ort.coordinate.longitude, ort.altitude) as NSString
      aus.append(eintrag)
    }
    return aus
  }

  /// [datei] als JPEG: ein JPEG, wie es ist; sonst (HEIC) über ImageIO
  /// gewandelt, mit allen Angaben der Quelle (EXIF, GPS, XMP) und ihrer
  /// Gain Map, in Qualität 0,9. Die Quelle wird danach gelöscht. `nil`,
  /// wenn es sich nicht wandeln lässt.
  static func jpegFassung(_ datei: URL, art: String) -> URL? {
    if UTType(art)?.conforms(to: .jpeg) == true { return datei }
    let ziel = datei.deletingLastPathComponent().appendingPathComponent(
      "\(datei.deletingPathExtension().lastPathComponent)-jpeg.jpg")
    guard alsJpeg(datei, nach: ziel) else { return nil }
    try? FileManager.default.removeItem(at: datei)
    return ziel
  }

  static func alsJpeg(_ quelle: URL, nach ziel: URL) -> Bool {
    guard
      let bild = CGImageSourceCreateWithURL(quelle as CFURL, nil),
      CGImageSourceGetCount(bild) > 0,
      let aus = CGImageDestinationCreateWithURL(
        ziel as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else { return false }
    let optionen: [CFString: Any] = [
      kCGImageDestinationLossyCompressionQuality: 0.9,
      kCGImageDestinationPreserveGainMap: true,
    ]
    // Übernimmt die Angaben der Quelle; [optionen] ändern nur das Kodieren.
    CGImageDestinationAddImageFromSource(aus, bild, 0, optionen as CFDictionary)
    guard CGImageDestinationFinalize(aus) else {
      try? FileManager.default.removeItem(at: ziel)
      return false
    }
    return true
  }

  static func aufraeumen() {
    try? FileManager.default.removeItem(at: ordner)
    // Fassungen, die nie fertig hochgingen (#768): nach einer Woche weg.
    let fm = FileManager.default
    let grenze = Date().addingTimeInterval(-fassungsfrist)
    for video in (try? fm.contentsOfDirectory(
      at: fassungen, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
    {
      let geaendert = try? video.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate
      if let geaendert, geaendert < grenze { try? fm.removeItem(at: video) }
    }
  }

  private static func wert(_ foto: PHAsset) -> [String: Any] {
    var w: [String: Any] = [
      "id": foto.localIdentifier,
      "aufgenommen": ms(foto.creationDate),
      "geaendert": ms(foto.modificationDate ?? foto.creationDate),
      "video": foto.mediaType == .video,
      "titel": foto.representsBurst,
      "auswahl": foto.burstSelectionTypes.contains(.userPick),
    ]
    if let serie = foto.burstIdentifier { w["serie"] = serie }
    return w
  }

  /// Auf ganze Sekunden, wie `photo_manager` die Zeiten liefert.
  private static func ms(_ zeit: Date?) -> Int64 {
    Int64(zeit?.timeIntervalSince1970 ?? 0) * 1000
  }
}
