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
  /// bearbeitet; das Rendern dagegen gibt jedes Mal andere Bytes. `nil`,
  /// wenn das Video keine eigene Fassung hat; `["fehler": …]`, wenn sie
  /// sich nicht holen lässt.
  static func videofassung(
    kennung: String, bekannt: String?, fertig: @escaping ([String: String]?) -> Void
  ) {
    guard
      let film = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: ohneFilter)
        .firstObject,
      film.mediaType == .video
    else {
      fertig(nil)
      return
    }
    let zeitlupe = film.mediaSubtypes.contains(.videoHighFrameRate)
    let alle = PHAssetResource.assetResources(for: film)
    guard zeitlupe || film.hasAdjustments else {
      fertig(nil)
      return
    }
    let ziel = ordner.appendingPathComponent(UUID().uuidString, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: ziel, withIntermediateDirectories: true)
    } catch {
      fertig(["fehler": "Kein Zwischenspeicher"])
      return
    }
    let optionen = PHAssetResourceRequestOptions()
    optionen.isNetworkAccessAllowed = true
    let stamm = ((alle.first { $0.type == .video }?.originalFilename ?? "Video") as NSString)
      .deletingPathExtension

    func weiter(_ angaben: String) {
      let kennzeichen = (zeitlupe ? "zeitlupe:" : "bearbeitet:") + angaben
      if kennzeichen == bekannt {
        fertig(["kennzeichen": kennzeichen])
        return
      }
      // Ein bearbeitetes Video legt Fotos fertig gerendert ab; das geht
      // ohne neues Kodieren. Eine Zeitlupe rendert es nur beim Abspielen.
      if !zeitlupe, let gerendert = alle.first(where: { $0.type == .fullSizeVideo }) {
        let datei = ziel.appendingPathComponent(gerendert.originalFilename)
        PHAssetResourceManager.default().writeData(
          for: gerendert, toFile: datei, options: optionen
        ) { fehler in
          if let fehler {
            fertig(["fehler": fehler.localizedDescription])
          } else {
            fertig(["kennzeichen": kennzeichen, "pfad": datei.path])
          }
        }
        return
      }
      exportiere(film, nach: ziel.appendingPathComponent("\(stamm)_bearbeitet.mov")) { fehler in
        if let fehler {
          fertig(["fehler": fehler])
        } else {
          fertig([
            "kennzeichen": kennzeichen,
            "pfad": ziel.appendingPathComponent("\(stamm)_bearbeitet.mov").path,
          ])
        }
      }
    }

    // Das Kennzeichen: die Prüfsumme der Angaben zur Bearbeitung. Eine
    // Zeitlupe, an der niemand etwas änderte, hat womöglich keine.
    guard let angaben = alle.first(where: { $0.type == .adjustmentData }) else {
      weiter("ohne")
      return
    }
    let datei = ziel.appendingPathComponent("angaben-\(UUID().uuidString)")
    PHAssetResourceManager.default().writeData(for: angaben, toFile: datei, options: optionen) {
      fehler in
      defer { try? FileManager.default.removeItem(at: datei) }
      guard fehler == nil, let inhalt = try? Data(contentsOf: datei) else {
        fertig(["fehler": fehler?.localizedDescription ?? "Angaben zur Bearbeitung fehlen"])
        return
      }
      weiter(SHA256.hash(data: inhalt).map { String(format: "%02x", $0) }.joined())
    }
  }

  /// Rendert [film] so, wie Fotos ihn abspielt (`.current`), samt Ton,
  /// als QuickTime in HEVC (sonst H.264), mit Aufnahmezeit und Ort.
  private static func exportiere(
    _ film: PHAsset, nach datei: URL, fertig: @escaping (String?) -> Void
  ) {
    let optionen = PHVideoRequestOptions()
    optionen.version = .current
    optionen.deliveryMode = .highQualityFormat
    optionen.isNetworkAccessAllowed = true
    func versuche(_ vorgaben: [String]) {
      guard let vorgabe = vorgaben.first else {
        fertig("Keine Exportsitzung")
        return
      }
      PHImageManager.default().requestExportSession(
        forVideo: film, options: optionen, exportPreset: vorgabe
      ) { sitzung, _ in
        guard let sitzung, sitzung.supportedFileTypes.contains(.mov) else {
          versuche(Array(vorgaben.dropFirst()))
          return
        }
        sitzung.outputURL = datei
        sitzung.outputFileType = .mov
        sitzung.shouldOptimizeForNetworkUse = true
        sitzung.metadata = angaben(film)
        sitzung.exportAsynchronously {
          if sitzung.status == .completed {
            fertig(nil)
          } else {
            try? FileManager.default.removeItem(at: datei)
            fertig(sitzung.error?.localizedDescription ?? "Export abgebrochen")
          }
        }
      }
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
