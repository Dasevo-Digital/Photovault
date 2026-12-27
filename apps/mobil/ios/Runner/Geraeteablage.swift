import CoreLocation
import Flutter
import Photos

/// „Aufs Gerät“ (#706, lib/seiten/auswahl.dart): Ort und Aufnahmedatum aus
/// Photo Vault an einer Aufnahme, die photo_manager gerade in die
/// Fotomediathek gelegt hat.
///
/// photo_manager nimmt unter iOS beim Ablegen keinen Ort an (es bindet
/// CoreLocation nicht mehr ein) und beim Live Photo kein Datum. Ohne
/// beides stand ein Scan ohne EXIF beim heutigen Tag und ohne Ort in der
/// Fotos-App. CLLocation braucht keinen Standortzugriff; es trägt hier nur
/// die Koordinate.
enum Geraeteablagekanal {
  static func richteEin(_ registrar: FlutterPluginRegistrar) {
    let kanal = FlutterMethodChannel(
      name: "de.dasevo.photovault/geraeteablage", binaryMessenger: registrar.messenger())
    kanal.setMethodCallHandler { aufruf, antwort in
      guard aufruf.method == "ergaenze" else {
        antwort(FlutterMethodNotImplemented)
        return
      }
      guard let w = aufruf.arguments as? [String: Any], let kennung = w["kennung"] as? String
      else {
        antwort(FlutterError(code: "werte", message: nil, details: nil))
        return
      }
      let datum = (w["datum"] as? NSNumber).map {
        Date(timeIntervalSince1970: $0.doubleValue / 1000)
      }
      let breite = (w["breite"] as? NSNumber)?.doubleValue
      let laenge = (w["laenge"] as? NSNumber)?.doubleValue
      guard
        let aufnahme = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: nil)
          .firstObject
      else {
        antwort(FlutterError(code: "fehlt", message: nil, details: nil))
        return
      }
      PHPhotoLibrary.shared().performChanges({
        let aenderung = PHAssetChangeRequest(for: aufnahme)
        if let datum { aenderung.creationDate = datum }
        if let breite, let laenge {
          aenderung.location = CLLocation(latitude: breite, longitude: laenge)
        }
      }) { ok, fehler in
        DispatchQueue.main.async {
          antwort(
            ok
              ? nil
              : FlutterError(
                code: "aenderung", message: fehler.map { "\($0)" }, details: nil))
        }
      }
    }
  }
}
