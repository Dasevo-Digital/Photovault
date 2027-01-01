// HdrBild.swift
//
// HDR-Fotos mit Gain Map im Vollbild (#669). Flutter malt in eine
// SDR-Fläche; heller als Weiss kann dort nichts werden. Diese Ansicht legt
// das Foto als EDR-Inhalt einer eigenen CALayer über das Bild des
// Betrachters (lib/widgets/hdr_bild.dart) – nur, solange es nicht
// vergrössert ist. Sie nimmt keine Maus- und keine Tastenereignisse an;
// die gehen an Flutter darunter.
//
// Dazu der Kanal "photo_vault/hdr": ob der Bildschirm mehr als SDR zeigen
// kann.

import Cocoa
import CoreImage
import FlutterMacOS

class HdrBildKanal: NSObject {
    static let ansicht = "photo_vault/hdr_bild"

    static func register(with registrar: FlutterPluginRegistrar) {
        let kanal = FlutterMethodChannel(name: "photo_vault/hdr", binaryMessenger: registrar.messenger)
        kanal.setMethodCallHandler { aufruf, antwort in
            switch aufruf.method {
            case "kannHdr":
                // Der mögliche Spielraum, nicht der gerade freie: Der
                // wächst erst, wenn etwas EDR zeigt.
                let bildschirm = NSApp.mainWindow?.screen ?? NSScreen.main
                antwort((bildschirm?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1) > 1)
            default:
                antwort(FlutterMethodNotImplemented)
            }
        }
        registrar.register(HdrBildFabrik(), withId: ansicht)
    }
}

final class HdrBildFabrik: NSObject, FlutterPlatformViewFactory {
    func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
        let pfad = (args as? [String: Any])?["pfad"] as? String ?? ""
        return HdrBildAnsicht(pfad: pfad)
    }

    func createArgsCodec() -> (NSObjectProtocol & FlutterMessageCodec)? {
        FlutterStandardMessageCodec.sharedInstance()
    }
}

/// Eine Ansicht, die eine eigene Ebene trägt (layer-hosting): AppKit malt
/// dann nichts in sie hinein und lässt `contents` in Ruhe.
final class HdrBildAnsicht: NSView {
    private let ebene = CALayer()

    init(pfad: String) {
        super.init(frame: .zero)
        ebene.contentsGravity = .resizeAspect
        ebene.backgroundColor = NSColor.clear.cgColor
        layer = ebene
        wantsLayer = true
        // Bis das Bild da ist, bleibt die Ansicht leer – darunter steht
        // das Bild von Flutter.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let bild = HdrBildLader.lade(pfad: pfad, hoechstens: 3000) else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                HdrBildLader.zeige(bild, in: self.ebene)
            }
        }
    }

    required init?(coder: NSCoder) { nil }

    // Klicks, Ziehen, Rad und Zoomgesten gehen an Flutter darunter.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override var acceptsFirstResponder: Bool { false }
    override var isOpaque: Bool { false }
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
    /// Weiss. Ab macOS 15 mit dem Spielraum markiert; ohne Spielraum über
    /// SDR `nil`.
    static func lade(pfad: String, hoechstens: CGFloat) -> CGImage? {
        let url = URL(fileURLWithPath: pfad)
        guard
            var bild = CIImage(
                contentsOf: url, options: [.expandToHDR: true, .applyOrientationProperty: true])
        else { return nil }
        var spielraum: Float = 0
        if #available(macOS 15.0, *) {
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
        if #available(macOS 15.0, *),
            let markiert = CGImageCreateCopyWithContentHeadroom(spielraum, gerechnet)
        {
            return markiert
        }
        return gerechnet
    }

    /// Bis macOS 15 schaltet `wantsExtendedDynamicRangeContent` die Ebene
    /// auf EDR, ab 26 `preferredDynamicRange` – das verlangt den Spielraum,
    /// den [lade] ins Bild schreibt.
    static func zeige(_ bild: CGImage, in ebene: CALayer) {
        if #available(macOS 26.0, *) {
            ebene.preferredDynamicRange = .high
        } else {
            ebene.wantsExtendedDynamicRangeContent = true
        }
        ebene.contents = bild
    }
}
