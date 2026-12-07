// AirPlay im Betrachter der Handy-App (#542, lib/fernseher.dart): der
// Knopf des Systems (AVRoutePickerView) als Flutter-Ansicht, dazu die
// Frage, ob überhaupt ein Ziel da ist (AVRouteDetector), und ob gerade
// eines spielt.
//
// Keine neue Berechtigung: Die Geräte sucht und listet iOS selbst, und
// gespielt wird mit dem AVPlayer, den der Videospieler ohnehin benutzt.

import AVFoundation
import AVKit
import Flutter
import UIKit

/// Der Kanal `de.dasevo.photovault/fernseher` und die Ansicht
/// `de.dasevo.photovault/airplay-knopf`.
///
/// Von Flutter: `beobachten` (an/aus) → ob ein Ziel da ist; `verbunden` →
/// ob Bild und Ton gerade über AirPlay gehen. Nach Flutter: `ziele` (ob
/// eines da ist) und `waehlt` (die Kennung des Knopfes, dessen Liste
/// gerade aufgeht).
enum Fernseherkanal {
    static func richteEin(_ registrar: FlutterPluginRegistrar) {
        let kanal = FlutterMethodChannel(
            name: "de.dasevo.photovault/fernseher", binaryMessenger: registrar.messenger())
        let wache = Fernsehwache(kanal: kanal)
        kanal.setMethodCallHandler { aufruf, antwort in
            switch aufruf.method {
            case "beobachten":
                wache.beobachte(aufruf.arguments as? Bool ?? false)
                antwort(wache.ziele)
            case "verbunden":
                antwort(Fernsehwache.verbunden)
            default:
                antwort(FlutterMethodNotImplemented)
            }
        }
        registrar.register(
            AirPlayKnopfFabrik(kanal: kanal), withId: "de.dasevo.photovault/airplay-knopf")
    }
}

/// Ob iOS ein Ziel für Bild und Ton kennt. Gesucht wird nur, solange ein
/// Video offen ist – Apple rät, die Suche nicht ständig laufen zu lassen.
final class Fernsehwache: NSObject {
    init(kanal: FlutterMethodChannel) {
        self.kanal = kanal
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(zieleGeaendert),
            name: .AVRouteDetectorMultipleRoutesDetectedDidChange, object: erkenner)
    }

    private let kanal: FlutterMethodChannel
    private let erkenner = AVRouteDetector()

    var ziele: Bool { erkenner.isRouteDetectionEnabled && erkenner.multipleRoutesDetected }

    func beobachte(_ an: Bool) {
        erkenner.isRouteDetectionEnabled = an
    }

    @objc private func zieleGeaendert() {
        DispatchQueue.main.async {
            self.kanal.invokeMethod("ziele", arguments: self.ziele)
        }
    }

    /// Ob gerade über AirPlay gespielt wird.
    static var verbunden: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .airPlay }
    }
}

final class AirPlayKnopfFabrik: NSObject, FlutterPlatformViewFactory {
    init(kanal: FlutterMethodChannel) {
        self.kanal = kanal
    }

    private let kanal: FlutterMethodChannel

    func create(
        withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
    ) -> FlutterPlatformView {
        AirPlayKnopf(frame: frame, kennung: viewId, kanal: kanal)
    }
}

/// Der AirPlay-Knopf des Systems. Bevor seine Liste aufgeht, sagt er es
/// Flutter: Spielt das Video vom Server, wechselt es dann auf eine Adresse,
/// die das Apple TV ohne das Token der App abholen kann.
final class AirPlayKnopf: NSObject, FlutterPlatformView, AVRoutePickerViewDelegate {
    init(frame: CGRect, kennung: Int64, kanal: FlutterMethodChannel) {
        self.kennung = kennung
        self.kanal = kanal
        knopf = AVRoutePickerView(frame: frame)
        super.init()
        knopf.prioritizesVideoDevices = true
        knopf.tintColor = .white
        knopf.activeTintColor = .systemBlue
        knopf.backgroundColor = .clear
        knopf.delegate = self
    }

    private let kennung: Int64
    private let kanal: FlutterMethodChannel
    private let knopf: AVRoutePickerView

    func view() -> UIView { knopf }

    func routePickerViewWillBeginPresentingRoutes(_ routePickerView: AVRoutePickerView) {
        kanal.invokeMethod("waehlt", arguments: kennung)
    }
}
