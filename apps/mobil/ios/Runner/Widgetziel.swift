import Flutter
import UIKit

/// Ein Tipp auf das Widget „Fotos aus …“ (#701) öffnet die App mit
/// `photovault-widget://aufnahme?id=…` – bei einem Foto aus einem
/// geteilten Album dazu `&geteilt=<Teilung>` (ios/Erinnerung).
///
/// Die Szene reicht die Adresse an die Plugins weiter, bevor Flutter sie
/// als Route verstünde; hier wird sie gemerkt, und die App holt sie über
/// den Kanal ab (lib/widgetziel.dart) – beim Start und wenn sie
/// zurückkommt. Läuft die App schon, sagt `neu` Bescheid. Andere Adressen
/// gehen unberührt weiter.
final class Widgetziel: NSObject, FlutterSceneLifeCycleDelegate {
  static let schema = "photovault-widget"

  private static var offen: [String: String]?
  private static var kanal: FlutterMethodChannel?
  private static let einzig = Widgetziel()

  static func richteEin(_ registrar: FlutterPluginRegistrar) {
    let k = FlutterMethodChannel(
      name: "de.dasevo.photovault/widgetziel", binaryMessenger: registrar.messenger())
    k.setMethodCallHandler { aufruf, antwort in
      switch aufruf.method {
      case "offen":
        antwort(offen)
        offen = nil
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
    registrar.addSceneDelegate(einzig)
  }

  /// Merkt sich das Foto aus einer Adresse des Widgets; `false` bei allen
  /// anderen Adressen.
  @discardableResult
  static func merke(_ adressen: [URL]) -> Bool {
    guard let url = adressen.first(where: { $0.scheme == schema }),
      let teile = URLComponents(url: url, resolvingAgainstBaseURL: false),
      let id = teile.queryItems?.first(where: { $0.name == "id" })?.value, !id.isEmpty
    else { return false }
    var ziel = ["id": id]
    if let g = teile.queryItems?.first(where: { $0.name == "geteilt" })?.value, !g.isEmpty {
      ziel["geteilt"] = g
    }
    offen = ziel
    kanal?.invokeMethod("neu", arguments: nil)
    return true
  }

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    Widgetziel.merke(connectionOptions?.urlContexts.map(\.url) ?? [])
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    Widgetziel.merke(URLContexts.map(\.url))
  }
}
