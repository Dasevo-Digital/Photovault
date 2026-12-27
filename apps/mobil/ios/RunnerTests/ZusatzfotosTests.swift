import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers
import XCTest

/// Was die Sicherung neben `photo_manager` holt (#314), gegen die echte
/// Mediathek des Simulators. Eine echte Serie lässt sich dort nicht anlegen;
/// geprüft wird der Weg der Dateien an einem gewöhnlichen Foto.
///
/// Braucht dieselben Voraussetzungen wie [SofortauswahlTests].
final class ZusatzfotosTests: XCTestCase {
  override func setUp() async throws {
    let zugriff = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    try XCTSkipUnless(zugriff == .authorized, "Braucht vollen Zugriff auf die Mediathek")
  }

  private func legeFotoAn(ausgeblendet: Bool = false) async throws -> String {
    let bild = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).jpegData(
      withCompressionQuality: 0.9
    ) { kontext in
      UIColor.systemTeal.setFill()
      kontext.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
    }
    var kennung = ""
    try await PHPhotoLibrary.shared().performChanges {
      let neu = PHAssetCreationRequest.forAsset()
      neu.addResource(with: .photo, data: bild, options: nil)
      neu.isHidden = ausgeblendet
      kennung = neu.placeholderForCreatedAsset!.localIdentifier
    }
    return kennung
  }

  func testGewoehnlicheFotosGehoerenNichtDazu() async throws {
    let kennung = try await legeFotoAn()
    XCTAssertFalse(Zusatzfotos.liste(alben: []).contains { $0["id"] as? String == kennung })
    XCTAssertEqual(Zusatzfotos.serienglieder([kennung]), [])
  }

  /// Festgehalten, weil es überrascht: Das Foto liegt in der Mediathek, aber
  /// auch `includeHiddenAssets` bringt es nicht zum Vorschein. Scheitert
  /// dieser Test, gibt iOS sie inzwischen heraus.
  func testAusgeblendeteGibtIOSNichtHeraus() async throws {
    let kennung = try await legeFotoAn(ausgeblendet: true)
    let o = PHFetchOptions()
    o.includeHiddenAssets = true
    XCTAssertEqual(PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: o).count, 0)
  }

  func testDateienEinesFotos() async throws {
    let kennung = try await legeFotoAn()
    let dateien = await withCheckedContinuation { fortsetzung in
      Zusatzfotos.dateien(kennung: kennung) { fortsetzung.resume(returning: $0) }
    }
    let liste = try XCTUnwrap(dateien)
    XCTAssertEqual(liste.map { $0["teil"] }, ["bild"])
    let pfad = try XCTUnwrap(liste[0]["pfad"])
    XCTAssertGreaterThan(try Data(contentsOf: URL(fileURLWithPath: pfad)).count, 0)
    Zusatzfotos.aufraeumen()
    XCTAssertFalse(FileManager.default.fileExists(atPath: pfad))
  }

  func testUnbekannteKennung() async {
    let dateien = await withCheckedContinuation { fortsetzung in
      Zusatzfotos.dateien(kennung: "gibt-es-nicht") { fortsetzung.resume(returning: $0) }
    }
    XCTAssertNil(dateien)
  }
}

/// Die Bearbeitung aus der Fotos-App als JPEG (#704): Ein HEIC wird
/// gewandelt und behält Aufnahmezeit, Ort, Kamera und Ausrichtung. Ohne
/// Zugriff auf die Mediathek.
final class JpegFassungTests: XCTestCase {
  private var ordner: URL!

  override func setUpWithError() throws {
    ordner = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try? FileManager.default.removeItem(at: ordner)
  }

  private func heicMitAngaben() throws -> URL {
    let datei = ordner.appendingPathComponent("FullSizeRender.heic")
    let bild = try XCTUnwrap(
      CGContext(
        data: nil, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage())
    let ziel = try XCTUnwrap(
      CGImageDestinationCreateWithURL(
        datei as CFURL, UTType.heic.identifier as CFString, 1, nil))
    let angaben: [CFString: Any] = [
      kCGImagePropertyExifDictionary: [
        kCGImagePropertyExifDateTimeOriginal: "2026:06:01 12:34:56"
      ],
      kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "Apple"],
      kCGImagePropertyGPSDictionary: [
        kCGImagePropertyGPSLatitude: 48.137, kCGImagePropertyGPSLatitudeRef: "N",
      ],
      kCGImagePropertyOrientation: 6,
    ]
    CGImageDestinationAddImage(ziel, bild, angaben as CFDictionary)
    XCTAssertTrue(CGImageDestinationFinalize(ziel))
    return datei
  }

  func testHeicWirdJpegMitAngaben() throws {
    let heic = try heicMitAngaben()
    let jpeg = try XCTUnwrap(Zusatzfotos.jpegFassung(heic, art: UTType.heic.identifier))
    XCTAssertFalse(FileManager.default.fileExists(atPath: heic.path))
    let quelle = try XCTUnwrap(CGImageSourceCreateWithURL(jpeg as CFURL, nil))
    XCTAssertEqual(CGImageSourceGetType(quelle) as String?, UTType.jpeg.identifier)
    let p = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(quelle, 0, nil) as? [CFString: Any])
    let exif = p[kCGImagePropertyExifDictionary] as? [CFString: Any]
    let gps = p[kCGImagePropertyGPSDictionary] as? [CFString: Any]
    let tiff = p[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
    XCTAssertEqual(exif?[kCGImagePropertyExifDateTimeOriginal] as? String, "2026:06:01 12:34:56")
    XCTAssertEqual(gps?[kCGImagePropertyGPSLatitude] as? Double, 48.137)
    XCTAssertEqual(tiff?[kCGImagePropertyTIFFMake] as? String, "Apple")
    XCTAssertEqual(p[kCGImagePropertyOrientation] as? Int, 6)
  }

  func testJpegBleibtWieEsIst() throws {
    let datei = ordner.appendingPathComponent("FullSizeRender.jpg")
    try Data([0xFF, 0xD8, 0xFF, 0xD9]).write(to: datei)
    XCTAssertEqual(Zusatzfotos.jpegFassung(datei, art: UTType.jpeg.identifier), datei)
  }

  func testUnlesbaresGibtNil() throws {
    let datei = ordner.appendingPathComponent("kaputt.heic")
    try Data("kein Bild".utf8).write(to: datei)
    XCTAssertNil(Zusatzfotos.jpegFassung(datei, art: UTType.heic.identifier))
  }
}
