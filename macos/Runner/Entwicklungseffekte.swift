import CoreImage
import Foundation

/// Regler des Entwickelns, die Core Image nicht als fertigen Filter hat:
/// Dunst und Struktur (#663), Körnung (#616), Farbsaum (#670).
///
/// Bewusst ohne Flutter, nur Core Image und Foundation: So lässt sich die
/// Datei für sich übersetzen und an der Prüftafel gegen den Shader-Weg
/// von Linux und Windows messen, ohne die App zu starten.
///
/// Jede Rechnung steht Zeile für Zeile auch in den Shadern
/// (shaders/develop_nachbarn.frag, shaders/develop_dunst.frag) und im
/// Browser (packages/server/web/entwickeln.js). Core Image rechnet im
/// linearen Arbeitsraum; wo die Shader sRGB-Werte nehmen, rechnen die
/// Kerne hier vorher um.
enum Entwicklungseffekte {
    /// Die Umrechnungen zwischen linearem Licht und sRGB, wie in den
    /// Shadern – als Vorspann jedes Kerns.
    private static let farbraum = """
        vec3 zuLinear(vec3 c) {
          vec3 unten = c / 12.92;
          vec3 oben = pow((c + 0.055) / 1.055, vec3(2.4));
          return mix(unten, oben, step(vec3(0.04045), c));
        }
        vec3 zuSrgb(vec3 c) {
          c = max(c, vec3(0.0));
          vec3 unten = c * 12.92;
          vec3 oben = 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055;
          return mix(unten, oben, step(vec3(0.0031308), c));
        }
        float helligkeit(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
        """

    // MARK: Struktur

    /// Radius bei 1600 Punkten Kante, wie strukturRadiusBei1600 in
    /// packages/zierbild/lib/entwickeln_nachbarn.dart.
    static let strukturRadiusBei1600 = 5.0

    static func strukturStaerke(_ s: Float) -> Float { s > 0 ? 1.5 * s : 0.75 * s }

    private static let strukturKern = CIColorKernel(source: farbraum + """
        kernel vec4 struktur(__sample s, __sample w, float k) {
          vec3 xs = zuSrgb(clamp(s.rgb, 0.0, 1.0));
          float d = helligkeit(xs) - helligkeit(zuSrgb(w.rgb));
          d = d / (1.0 + 4.0 * abs(d));
          return vec4(zuLinear(clamp(xs + vec3(k * d), 0.0, 1.0)), s.a);
        }
        """)

    /// Struktur (#663): feiner Kontrast der Helligkeit zwischen Schärfe und
    /// Klarheit. Bei 0 oder ohne übersetzbaren Kern bleibt das Bild, wie es
    /// ist – ein Kern, der nicht geht, darf die Entwicklung nicht scheitern
    /// lassen.
    static func struktur(_ bild: CIImage, _ s: Float) -> CIImage {
        guard s != 0, let kern = strukturKern else { return bild }
        let e = bild.extent
        let sigma = strukturRadiusBei1600 * Double(max(e.width, e.height)) / 1600
        let weich = bild.clampedToExtent().applyingGaussianBlur(sigma: sigma).cropped(to: e)
        return kern.apply(extent: e, arguments: [bild, weich, strukturStaerke(s)]) ?? bild
    }

    // MARK: Farbsaum

    /// Wie der Block „Farbsaum entfernen“ in shaders/develop_nachbarn.frag,
    /// in sRGB-Werten. Ein allgemeiner Kern, weil er die Nachbarn im
    /// Abstand r liest.
    private static let saumKern = CIKernel(source: farbraum + """
        kernel vec4 saum(sampler bild, float violett, float gruen, float r) {
          vec2 d = destCoord();
          vec4 q = sample(bild, samplerTransform(bild, d));
          vec3 s = zuSrgb(clamp(q.rgb, 0.0, 1.0));
          float l0 = helligkeit(s);
          float l1 = helligkeit(zuSrgb(clamp(sample(bild, samplerTransform(bild, d + vec2(r, 0.0))).rgb, 0.0, 1.0)));
          float l2 = helligkeit(zuSrgb(clamp(sample(bild, samplerTransform(bild, d - vec2(r, 0.0))).rgb, 0.0, 1.0)));
          float l3 = helligkeit(zuSrgb(clamp(sample(bild, samplerTransform(bild, d + vec2(0.0, r))).rgb, 0.0, 1.0)));
          float l4 = helligkeit(zuSrgb(clamp(sample(bild, samplerTransform(bild, d - vec2(0.0, r))).rgb, 0.0, 1.0)));
          float hoch = max(max(max(l1, l2), max(l3, l4)), l0);
          float tief = min(min(min(l1, l2), min(l3, l4)), l0);
          float kante = smoothstep(0.08, 0.3, hoch - tief);
          float v = smoothstep(0.02, 0.15, min(s.r, s.b) - s.g);
          float g = smoothstep(0.02, 0.15, s.g - max(s.r, s.b));
          float anteil = kante * clamp(violett * v + gruen * g, 0.0, 1.0);
          return vec4(zuLinear(mix(s, vec3(l0), anteil)), q.a);
        }
        """)

    /// Farbsaum entfernen (#670): violette ([violett]) und grüne ([gruen])
    /// Säume an harten Kanten verlieren ihre Farbe. Der Abstand der
    /// Nachbarn ist saumAbstand in entwicklungswerte.dart.
    static func saum(_ bild: CIImage, violett: Float, gruen: Float) -> CIImage {
        guard violett > 0 || gruen > 0, let kern = saumKern else { return bild }
        let e = bild.extent
        let r = max(1, (1.5 * Double(max(e.width, e.height)) / 1600).rounded())
        return kern.apply(
            extent: e,
            roiCallback: { _, rect in rect.insetBy(dx: -CGFloat(r) - 1, dy: -CGFloat(r) - 1) },
            arguments: [bild.clampedToExtent(), violett, gruen, Float(r)]
        ) ?? bild
    }

    // MARK: Körnung

    /// Das Korn als Wertrauschen aus zwei Lagen, wie kornWert und korn in
    /// shaders/develop_nachbarn.frag. Die Zufallszahl ist „hash without
    /// sine“: nur fract und Produkte, damit GPU und Core Image dieselben
    /// Zahlen bekommen.
    private static let kornKern = CIColorKernel(source: """
        float kornZufall(vec2 p) {
          vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
          p3 += dot(p3, p3.yzx + 33.33);
          return fract((p3.x + p3.y) * p3.z);
        }
        float kornWert(vec2 p) {
          vec2 i = floor(p);
          vec2 f = p - i;
          vec2 u = f * f * (3.0 - 2.0 * f);
          float a = kornZufall(i);
          float b = kornZufall(i + vec2(1.0, 0.0));
          float c = kornZufall(i + vec2(0.0, 1.0));
          float d = kornZufall(i + vec2(1.0, 1.0));
          return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
        }
        kernel vec4 korn(__sample s, float staerke, float zelle, float oben, float links) {
          vec2 d = destCoord();
          vec2 pos = vec2(d.x - links, oben - d.y);
          vec2 p = pos / zelle;
          float n = 0.65 * kornWert(p) + 0.35 * kornWert(p * 2.0 + vec2(17.0, 31.0));
          n = 2.0 * n - 1.0;
          vec3 c = clamp(s.rgb, 0.0, 1.0);
          vec3 unten = c * 12.92;
          vec3 hoch = 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055;
          vec3 xs = mix(unten, hoch, step(vec3(0.0031308), c));
          float y = dot(xs, vec3(0.2126, 0.7152, 0.0722));
          float gewicht = 0.25 + 3.0 * y * (1.0 - y);
          xs = clamp(xs + vec3(staerke * min(zelle, 1.0) * gewicht * n), 0.0, 1.0);
          vec3 lu = xs / 12.92;
          vec3 lo = pow((xs + 0.055) / 1.055, vec3(2.4));
          return vec4(mix(lu, lo, step(vec3(0.04045), xs)), s.a);
        }
        """)

    /// Höchste Auslenkung des Korns in sRGB-Werten bei Körnung 1.
    static let kornHub: Float = 0.15

    /// Körnung (#616) über [bild]: ein Korn misst max(Breite, Höhe)/1600
    /// Punkte (kornZelle in entwicklungswerte.dart), gezählt von der
    /// linken oberen Ecke wie im Shader. Unter einem Punkt je Korn wird
    /// der Ausschlag kleiner, wie beim Verkleinern eines Filmscans.
    static func korn(_ bild: CIImage, _ staerke: Float) -> CIImage {
        guard staerke != 0, let kern = kornKern else { return bild }
        let e = bild.extent
        let zelle = Float(max(e.width, e.height)) / 1600
        guard zelle > 0 else { return bild }
        return kern.apply(
            extent: e,
            arguments: [bild, staerke * kornHub, zelle, Float(e.maxY), Float(e.minX)]
        ) ?? bild
    }

    // MARK: Dunst

    /// Wie dunstKartenKante, dunstAnteil und dunstMindestDurchlass in
    /// packages/kern/lib/services/dunstkarte.dart.
    static let dunstKartenKante = 256
    static let dunstAnteil = 0.95

    private static let dunstKern = CIColorKernel(source: farbraum + """
        kernel vec4 dunst(__sample s, __sample karte, vec3 licht, float staerke) {
          vec3 x = s.rgb;
          float g = helligkeit(zuSrgb(clamp(x, 0.0, 1.0)));
          float t = clamp(karte.r * g + karte.g, 0.0, 1.0);
          vec3 weg = (x - licht) / max(1.0 - staerke * (1.0 - t), 0.1) + licht;
          vec3 nebel = mix(x, licht, -staerke * (0.3 + 0.6 * (1.0 - t)));
          vec3 ergebnis = staerke > 0.0 ? weg : nebel;
          return vec4(clamp(ergebnis, 0.0, 1.0), s.a);
        }
        """)

    /// Die Karte: Dunstlicht und die Beiwerte a, b des Führungsfilters je
    /// Punkt der kleinen Fassung (Zeile 0 oben).
    struct Dunstkarte {
        let breite: Int
        let hoehe: Int
        let licht: (Double, Double, Double)
        let a: [Float]
        let b: [Float]
    }

    static func kartenGroesse(_ breite: Int, _ hoehe: Int) -> (Int, Int) {
        let lang = max(breite, hoehe)
        if lang <= dunstKartenKante { return (breite, hoehe) }
        let f = Double(dunstKartenKante) / Double(lang)
        return (max(1, Int((Double(breite) * f).rounded())), max(1, Int((Double(hoehe) * f).rounded())))
    }

    private static func zuLinear(_ c: Double) -> Double {
        c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    /// Dieselbe Rechnung wie dunstkarte() in dunstkarte.dart: Dunkelkanal,
    /// Dunstlicht aus den hellsten 0,1 %, Durchlässigkeit, Führungsfilter.
    static func rechneKarte(_ rgba: [UInt8], _ breite: Int, _ hoehe: Int) -> Dunstkarte {
        let n = breite * hoehe
        let tabelle = (0..<256).map { zuLinear(Double($0) / 255) }
        var r = [Double](repeating: 0, count: n), g = r, bl = r, fuehrung = r, dunkel = r
        for i in 0..<n {
            let r8 = Int(rgba[4 * i]), g8 = Int(rgba[4 * i + 1]), b8 = Int(rgba[4 * i + 2])
            r[i] = tabelle[r8]
            g[i] = tabelle[g8]
            bl[i] = tabelle[b8]
            fuehrung[i] = (0.2126 * Double(r8) + 0.7152 * Double(g8) + 0.0722 * Double(b8)) / 255
            dunkel[i] = min(r[i], min(g[i], bl[i]))
        }
        let lang = max(breite, hoehe)
        let fenster = max(1, Int((Double(lang) * 0.02).rounded()))
        let dk = minimum(dunkel, breite, hoehe, fenster)

        let anzahl = max(1, Int((Double(n) * 0.001).rounded(.up)))
        let schwelle = dk.sorted()[n - anzahl]
        var sr = 0.0, sg = 0.0, sb = 0.0, k = 0.0
        for i in 0..<n where dk[i] >= schwelle {
            sr += r[i]
            sg += g[i]
            sb += bl[i]
            k += 1
        }
        // Dunst ist hell: ohne helle Stelle bis zur Helligkeit 0,6 anheben,
        // im selben Farbton (dunstMindestLicht in dunstkarte.dart).
        var ar = sr / k, ag = sg / k, ab = sb / k
        let hell = 0.2126 * ar + 0.7152 * ag + 0.0722 * ab
        if hell < 0.6 {
            let f = 0.6 / max(hell, 1e-6)
            ar *= f
            ag *= f
            ab *= f
        }
        func begrenzt(_ v: Double) -> Double { min(max(v, 0.05), 1) }
        ar = begrenzt(ar)
        ag = begrenzt(ag)
        ab = begrenzt(ab)

        var normiert = [Double](repeating: 0, count: n)
        for i in 0..<n {
            normiert[i] = min(r[i] / ar, min(g[i] / ag, bl[i] / ab))
        }
        // Öffnung: Minimum, dann Maximum, damit über Kanten kein Saum
        // stehen bleibt (wie in dunstkarte.dart).
        let dn = minimum(minimum(normiert, breite, hoehe, fenster), breite, hoehe, fenster, groesstes: true)
        var t = [Double](repeating: 0, count: n)
        for i in 0..<n {
            t[i] = min(max(1 - dunstAnteil * dn[i], 0), 1)
        }

        let radius = max(1, Int((Double(lang) * 0.06).rounded()))
        let eps = 1e-3
        var gt = [Double](repeating: 0, count: n), gg = gt
        for i in 0..<n {
            gt[i] = fuehrung[i] * t[i]
            gg[i] = fuehrung[i] * fuehrung[i]
        }
        let mg = kasten(fuehrung, breite, hoehe, radius)
        let mt = kasten(t, breite, hoehe, radius)
        let mgt = kasten(gt, breite, hoehe, radius)
        let mgg = kasten(gg, breite, hoehe, radius)
        var ka = [Double](repeating: 0, count: n), kb = ka
        for i in 0..<n {
            let varianz = mgg[i] - mg[i] * mg[i]
            let kovarianz = mgt[i] - mg[i] * mt[i]
            ka[i] = kovarianz / (varianz + eps)
            kb[i] = mt[i] - ka[i] * mg[i]
        }
        let ma = kasten(ka, breite, hoehe, radius)
        let mb = kasten(kb, breite, hoehe, radius)
        return Dunstkarte(
            breite: breite, hoehe: hoehe, licht: (ar, ag, ab),
            a: ma.map { Float($0) }, b: mb.map { Float($0) }
        )
    }

    private static func minimum(
        _ q: [Double], _ breite: Int, _ hoehe: Int, _ r: Int, groesstes: Bool = false
    ) -> [Double] {
        let vorne: (Double, Double) -> Bool = groesstes ? { $0 > $1 } : { $0 < $1 }
        let start = groesstes ? -Double.infinity : Double.infinity
        var zeilen = [Double](repeating: 0, count: q.count)
        for y in 0..<hoehe {
            let o = y * breite
            for x in 0..<breite {
                var m = start
                for i in max(0, x - r)...min(breite - 1, x + r) where vorne(q[o + i], m) { m = q[o + i] }
                zeilen[o + x] = m
            }
        }
        var aus = [Double](repeating: 0, count: q.count)
        for x in 0..<breite {
            for y in 0..<hoehe {
                var m = start
                for i in max(0, y - r)...min(hoehe - 1, y + r) where vorne(zeilen[i * breite + x], m) {
                    m = zeilen[i * breite + x]
                }
                aus[y * breite + x] = m
            }
        }
        return aus
    }

    private static func kasten(_ q: [Double], _ breite: Int, _ hoehe: Int, _ r: Int) -> [Double] {
        var zeilen = [Double](repeating: 0, count: q.count)
        var summe = [Double](repeating: 0, count: max(breite, hoehe) + 1)
        for y in 0..<hoehe {
            let o = y * breite
            for x in 0..<breite { summe[x + 1] = summe[x] + q[o + x] }
            for x in 0..<breite {
                let von = max(0, x - r), bis = min(breite - 1, x + r)
                zeilen[o + x] = (summe[bis + 1] - summe[von]) / Double(bis - von + 1)
            }
        }
        var aus = [Double](repeating: 0, count: q.count)
        for x in 0..<breite {
            for y in 0..<hoehe { summe[y + 1] = summe[y] + zeilen[y * breite + x] }
            for y in 0..<hoehe {
                let von = max(0, y - r), bis = min(hoehe - 1, y + r)
                aus[y * breite + x] = (summe[bis + 1] - summe[von]) / Double(bis - von + 1)
            }
        }
        return aus
    }

    /// Verkleinert [bild] wie verkleinereFuerDunst im Shader-Weg: erst in
    /// Halbierungen, dann in einem Schritt auf das Ziel – und rendert es
    /// als sRGB mit 8 Bit, Zeile 0 oben. So sieht die Karte dieselben
    /// Zahlen wie unter Linux und Windows.
    static func kleineFassung(_ bild: CIImage, _ zb: Int, _ zh: Int, _ context: CIContext) -> [UInt8]? {
        let e = bild.extent
        var b = Int(e.width.rounded()), h = Int(e.height.rounded())
        guard b > 0, h > 0, let srgb = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var x = bild.transformed(by: CGAffineTransform(translationX: -e.minX, y: -e.minY))
        func schritt(_ nb: Int, _ nh: Int) {
            x = x.transformed(by: CGAffineTransform(
                scaleX: CGFloat(nb) / CGFloat(b), y: CGFloat(nh) / CGFloat(h)
            )).cropped(to: CGRect(x: 0, y: 0, width: nb, height: nh))
            b = nb
            h = nh
        }
        while max(b, h) > 2 * max(zb, zh) {
            schritt(max(1, Int((Double(b) / 2).rounded())), max(1, Int((Double(h) / 2).rounded())))
        }
        if b != zb || h != zh { schritt(zb, zh) }
        var pixel = [UInt8](repeating: 0, count: zb * zh * 4)
        context.render(
            x, toBitmap: &pixel, rowBytes: zb * 4,
            bounds: CGRect(x: 0, y: 0, width: zb, height: zh),
            format: .RGBA8, colorSpace: srgb
        )
        return pixel
    }

    /// Dunst entfernen (#663), positiv entfernen, negativ Nebel. Die Karte
    /// entsteht aus [bild] an dieser Stelle der Kette, wie im Shader-Weg.
    ///
    /// Die Beiwerte gehen als Fliesskommabild an den Kern, nicht in 16 Bit
    /// zerlegt wie für die Shader: Core Image rechnet Zwischenbilder in
    /// halber Genauigkeit, und die zerlegte Fassung verlöre dort das untere
    /// Byte.
    static func dunst(_ bild: CIImage, _ staerke: Float, context: CIContext) -> CIImage {
        guard staerke != 0, let kern = dunstKern else { return bild }
        let e = bild.extent
        let breite = Int(e.width.rounded()), hoehe = Int(e.height.rounded())
        guard breite > 0, hoehe > 0 else { return bild }
        let (kb, kh) = kartenGroesse(breite, hoehe)
        guard let klein = kleineFassung(bild, kb, kh, context) else { return bild }
        let karte = rechneKarte(klein, kb, kh)
        var werte = [Float](repeating: 0, count: kb * kh * 4)
        for i in 0..<(kb * kh) {
            werte[4 * i] = karte.a[i]
            werte[4 * i + 1] = karte.b[i]
            werte[4 * i + 3] = 1
        }
        let daten = werte.withUnsafeBufferPointer { Data(buffer: $0) }
        let kartenbild = CIImage(
            bitmapData: daten, bytesPerRow: kb * 16,
            size: CGSize(width: kb, height: kh), format: .RGBAf, colorSpace: nil
        )
        .clampedToExtent()
        .transformed(by: CGAffineTransform(
            scaleX: CGFloat(breite) / CGFloat(kb), y: CGFloat(hoehe) / CGFloat(kh)
        ))
        .transformed(by: CGAffineTransform(translationX: e.minX, y: e.minY))
        .cropped(to: e)
        let licht = CIVector(x: CGFloat(karte.licht.0), y: CGFloat(karte.licht.1), z: CGFloat(karte.licht.2))
        return kern.apply(extent: e, arguments: [bild, kartenbild, licht, staerke]) ?? bild
    }

    // MARK: Objektivkorrektur

    /// Verzeichnung, Farbquerfehler und Randabdunklung (#792): ein Profil
    /// aus Lensfun und die Handregler. Die Zahlen kommen fertig aus Dart
    /// (Objektivprofil.alsKanalwerte in
    /// packages/kern/lib/services/objektivprofil.dart, dort die Formeln und
    /// ihre Tests); der Kern setzt sie nur ein, Zeile für Zeile wie der
    /// Block „Objektivkorrektur“ in shaders/develop_adjustments.frag.
    struct Objektivwerte {
        var verzeichnung: [Float] = [1, 0, 0, 0, 0]
        var rot: [Float] = [1, 0, 0]
        var blau: [Float] = [1, 0, 0]
        var randabdunklung: [Float] = [0, 0, 0]
        var verzeichnungsmass: Float = 1
        var farbquerfehlermass: Float = 1
        var randabdunklungsmass: Float = 1
        var handVerzeichnung: Float = 0
        var handRandabdunklung: Float = 0
        var handRot: Float = 1
        var handBlau: Float = 1
        var hoechsteAufhellung: Float = 8

        /// Aus der Karte über den Kanal; `nil`, wenn sie fehlt oder nicht
        /// vollständig ist – dann bleibt das Bild, wie es ist.
        static func aus(_ wert: Any?) -> Objektivwerte? {
            guard let m = wert as? [String: Any] else { return nil }
            func liste(_ k: String, _ n: Int) -> [Float]? {
                guard let l = m[k] as? [Any], l.count == n else { return nil }
                let z = l.compactMap { ($0 as? NSNumber)?.floatValue }
                return z.count == n ? z : nil
            }
            func zahl(_ k: String) -> Float? { (m[k] as? NSNumber)?.floatValue }
            guard let v = liste("verzeichnung", 5), let r = liste("rot", 3),
                  let b = liste("blau", 3), let k = liste("randabdunklung", 3),
                  let mv = zahl("verzeichnungsmass"), let mt = zahl("farbquerfehlermass"),
                  let mr = zahl("randabdunklungsmass"), let hv = zahl("handVerzeichnung"),
                  let hr = zahl("handRandabdunklung"), let hrot = zahl("handRot"),
                  let hblau = zahl("handBlau"), let hoechste = zahl("hoechsteAufhellung")
            else { return nil }
            return Objektivwerte(
                verzeichnung: v, rot: r, blau: b, randabdunklung: k,
                verzeichnungsmass: mv, farbquerfehlermass: mt, randabdunklungsmass: mr,
                handVerzeichnung: hv, handRandabdunklung: hr, handRot: hrot, handBlau: hblau,
                hoechsteAufhellung: hoechste
            )
        }

        /// Wie Objektivprofil.faktor: um diesen Faktor liegt Grün im
        /// Abstand r (halbe Diagonalen) weiter aussen.
        func faktor(_ r: Double) -> Double {
            let x = r * Double(verzeichnungsmass)
            let v = verzeichnung.map(Double.init)
            let profil = v[0] + x * (v[1] + x * (v[2] + x * (v[3] + x * v[4])))
            return profil * (1 - Double(handVerzeichnung) * r * r)
        }

        func farbe(_ k: [Float], _ hand: Float, _ rg: Double) -> Double {
            let t = rg * Double(farbquerfehlermass)
            return (Double(k[0]) + t * (Double(k[1]) + t * Double(k[2]))) * Double(hand)
        }

        /// Ob Punkte verschoben werden; sonst wird nur aufgehellt.
        var verschiebt: Bool {
            verzeichnung != [1, 0, 0, 0, 0] || rot != [1, 0, 0] || blau != [1, 0, 0]
                || handVerzeichnung != 0 || handRot != 1 || handBlau != 1
        }

        /// Wie Objektivprofil.massstab: der Massstab, mit dem das Ergebnis
        /// den Rahmen ohne leere Ränder füllt.
        func massstab(_ breite: Double, _ hoehe: Double) -> Double {
            guard verschiebt, breite > 0, hoehe > 0 else { return 1 }
            let innen = min(breite, hoehe) / (breite * breite + hoehe * hoehe).squareRoot()
            var s = 1.0
            for _ in 0..<30 {
                var groesster = 0.0
                for k in 0...64 {
                    let r = s * (innen + (1 - innen) * Double(k) / 64)
                    let g = faktor(r)
                    let rg = r * g
                    let m = g * max(1, max(farbe(rot, handRot, rg), farbe(blau, handBlau, rg)))
                    if m > groesster { groesster = m }
                }
                if groesster <= 0 { return 1 }
                let neu = min(2, max(0.5, 1 / groesster))
                if abs(neu - s) < 1e-12 { return neu }
                s = neu
            }
            return s
        }
    }

    private static let objektivKern = CIKernel(source: """
        kernel vec4 objektiv(sampler bild, vec2 mitte, float halbeDiagonale, float s,
                             vec4 v, float v4, vec3 rot, vec3 blau, vec3 rand,
                             vec3 masse, vec4 hand, float hoechste) {
          vec2 d = (destCoord() - mitte) * s;
          float r = length(d) / halbeDiagonale;
          float x = r * masse.x;
          float g = (v.x + x * (v.y + x * (v.z + x * (v.w + x * v4)))) * (1.0 - hand.x * r * r);
          vec2 dg = d * g;
          float rg = r * g;
          float t = rg * masse.y;
          float fr = (rot.x + t * (rot.y + t * rot.z)) * hand.z;
          float fb = (blau.x + t * (blau.y + t * blau.z)) * hand.w;
          vec4 q = sample(bild, samplerTransform(bild, mitte + dg));
          float cr = sample(bild, samplerTransform(bild, mitte + dg * fr)).r;
          float cb = sample(bild, samplerTransform(bild, mitte + dg * fb)).b;
          float y = rg * masse.z;
          float y2 = y * y;
          float durchlass = (1.0 + y2 * (rand.x + y2 * (rand.y + y2 * rand.z))) * (1.0 - hand.y * rg * rg);
          return vec4(vec3(cr, q.g, cb) / max(durchlass, 1.0 / hoechste), q.a);
        }
        """)

    /// Wendet [w] auf [bild] an. Core Image rechnet linear, die Aufhellung
    /// braucht also keine Umrechnung. Ohne übersetzbaren Kern bleibt das
    /// Bild, wie es ist.
    static func objektiv(_ bild: CIImage, _ w: Objektivwerte) -> CIImage {
        guard let kern = objektivKern else { return bild }
        let e = bild.extent
        guard e.width > 0, e.height > 0, !e.isInfinite else { return bild }
        let s = w.massstab(Double(e.width), Double(e.height))
        let halbeDiagonale = (e.width * e.width + e.height * e.height).squareRoot() / 2
        let v = w.verzeichnung.map { CGFloat($0) }
        func vek3(_ l: [Float]) -> CIVector {
            CIVector(x: CGFloat(l[0]), y: CGFloat(l[1]), z: CGFloat(l[2]))
        }
        return kern.apply(
            extent: e,
            // Jeder Punkt kann von überall her kommen; das ganze Bild genügt
            // immer, weil der Massstab innerhalb des Rahmens bleibt.
            roiCallback: { _, _ in e },
            arguments: [
                bild.clampedToExtent(),
                CIVector(x: e.midX, y: e.midY),
                Float(halbeDiagonale),
                Float(s),
                CIVector(x: v[0], y: v[1], z: v[2], w: v[3]),
                Float(v[4]),
                vek3(w.rot),
                vek3(w.blau),
                vek3(w.randabdunklung),
                CIVector(x: CGFloat(w.verzeichnungsmass), y: CGFloat(w.farbquerfehlermass), z: CGFloat(w.randabdunklungsmass)),
                CIVector(x: CGFloat(w.handVerzeichnung), y: CGFloat(w.handRandabdunklung), z: CGFloat(w.handRot), w: CGFloat(w.handBlau)),
                w.hoechsteAufhellung,
            ]
        )?.cropped(to: e) ?? bild
    }
}
