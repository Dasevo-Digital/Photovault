// HdrBild.swift
//
// HDR-Fotos mit Gain Map im Betrachter (#669). Flutter malt in eine
// SDR-Fläche; heller als Weiss kann dort nichts werden. Diese Ansicht legt
// das Foto als EDR-Inhalt einer eigenen CALayer über das Bild des
// Betrachters (lib/hdr.dart) – nur, solange es nicht vergrössert ist. Sie
// nimmt keine Berührungen an; die gehen an Flutter.
//
// Dazu der Kanal "de.dasevo.photovault/hdr": ob der Bildschirm mehr als
// SDR zeigen kann.
//
// Erst ab iOS 17: Die Gain Map auspacken (`.expandToHDR`) und eine Ebene
// auf EDR schalten kann Core Image bzw. Core Animation erst dort. Die App
// läuft ab iOS 15; darunter meldet `kannHdr` nein, und der Betrachter
// bleibt bei SDR (#794).

import CoreImage
import Flutter
import UIKit

enum HdrBildKanal {
    static let ansicht = "de.dasevo.photovault/hdr-bild"

    static func richteEin(_ registrar: FlutterPluginRegistrar) {
        let kanal = FlutterMethodChannel(
            name: "de.dasevo.photovault/hdr", binaryMessenger: registrar.messenger())
        kanal.setMethodCallHandler { aufruf, antwort in
            switch aufruf.method {
            case "kannHdr":
                guard #available(iOS 17.0, *) else {
                    antwort(false)
                    return
                }
                // Der mögliche Spielraum, nicht der gerade freie: Der
                // wächst erst, wenn etwas EDR zeigt.
                let bildschirm = UIApplication.shared.connectedScenes
                    .compactMap { ($0 as? UIWindowScene)?.screen }.first
                antwort((bildschirm?.potentialEDRHeadroom ?? 1) > 1)
            default:
                antwort(FlutterMethodNotImplemented)
            }
        }
        registrar.register(HdrBildFabrik(), withId: ansicht)
    }
}

final class HdrBildFabrik: NSObject, FlutterPlatformViewFactory {
    func create(
        withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
    ) -> FlutterPlatformView {
        let pfad = (args as? [String: Any])?["pfad"] as? String ?? ""
        return HdrBildAnsicht(pfad: pfad)
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }
}

final class HdrBildAnsicht: NSObject, FlutterPlatformView {
    private let ansicht = UIView()

    init(pfad: String) {
        ansicht.isUserInteractionEnabled = false
        ansicht.isOpaque = false
        ansicht.backgroundColor = .clear
        ansicht.layer.contentsGravity = .resizeAspect
        super.init()
        // Bis das Bild da ist, bleibt die Ansicht leer – darunter steht
        // das Bild von Flutter.
        let ebene = ansicht.layer
        DispatchQueue.global(qos: .userInitiated).async {
            guard let bild = HdrBildLader.lade(pfad: pfad, hoechstens: 3000) else { return }
            DispatchQueue.main.async { HdrBildLader.zeige(bild, in: ebene) }
        }
    }

    func view() -> UIView { ansicht }
}

enum HdrBildLader {
    /// Rechnet in Fliesskomma und ohne Begrenzung auf 0…1.
    private static let kontext = CIContext(options: [
        .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3) as Any,
        .workingFormat: CIFormat.RGBAh,
    ])

    /// Das Foto unter [pfad] mit seinem HDR-Anteil: aus der Gain Map
    /// (`.expandToHDR`), gedreht nach seiner Ausrichtung, höchstens
    /// [hoechstens] Pixel an der langen Seite, als 16-Bit-Fliesskomma in
    /// erweitertem linearem Display P3 – Werte über 1 sind heller als
    /// Weiss. Ab iOS 18 mit dem Spielraum markiert; ohne Spielraum über
    /// SDR `nil`.
    static func lade(pfad: String, hoechstens: CGFloat) -> CGImage? {
        guard #available(iOS 17.0, *) else { return nil }
        let url = URL(fileURLWithPath: pfad)
        guard
            var bild = CIImage(
                contentsOf: url, options: [.expandToHDR: true, .applyOrientationProperty: true])
        else { return nil }
        var spielraum: Float = 0
        if #available(iOS 18.0, *) {
            spielraum = bild.contentHeadroom
            guard spielraum > 1 else { return nil }
        }
        let lang = max(bild.extent.width, bild.extent.height)
        if lang > hoechstens, lang > 0 {
            let faktor = hoechstens / lang
            bild = bild.transformed(by: CGAffineTransform(scaleX: faktor, y: faktor))
        }
        guard
            let farbraum = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3),
            let gerechnet = kontext.createCGImage(
                bild, from: bild.extent.integral, format: .RGBAh, colorSpace: farbraum)
        else { return nil }
        if #available(iOS 18.0, *),
            let markiert = CGImageCreateCopyWithContentHeadroom(spielraum, gerechnet)
        {
            return markiert
        }
        return gerechnet
    }

    /// Bis iOS 18 schaltet `wantsExtendedDynamicRangeContent` die Ebene
    /// auf EDR, ab 26 `preferredDynamicRange` – das verlangt den Spielraum,
    /// den [lade] ins Bild schreibt.
    static func zeige(_ bild: CGImage, in ebene: CALayer) {
        if #available(iOS 26.0, *) {
            ebene.preferredDynamicRange = .high
        } else if #available(iOS 17.0, *) {
            ebene.wantsExtendedDynamicRangeContent = true
        } else {
            // Kommt nicht vor: [lade] liefert darunter nichts.
            return
        }
        ebene.contents = bild
    }
}
