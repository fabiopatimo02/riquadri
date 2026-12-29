// Movimento: le animazioni le fa il motore grafico di macOS, non l'app. Durano pochi decimi, fino a 120 Hz, poi lo schermo torna fermo (0 Hz).
import SwiftUI
import QuartzCore

@MainActor enum Moto {
    static var foto = false, fatte = 0
    static let prova = ProcessInfo.processInfo.environment["RIQUADRI_PROVA"]
    static var fermo: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    static var ritmo: CAFrameRateRange { ProcessInfo.processInfo.isLowPowerModeEnabled ? CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60) : CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120) }
    static func anima(_ l: CALayer, _ k: String, da: Any?, a: Any?, _ durata: Double = 0.4) {
        guard !fermo, prova != nil || l.window?.occlusionState.contains(.visible) == true else { l.removeAnimation(forKey: k); return }
        if prova != nil { fatte += 1 }
        let x = CABasicAnimation(keyPath: k); x.fromValue = da; x.toValue = a; x.duration = durata; x.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1, 0.36, 1); x.preferredFrameRateRange = ritmo; l.add(x, forKey: k)
    }
    static func subito(_ f: () -> Void) { CATransaction.begin(); CATransaction.setDisableActions(true); f(); CATransaction.commit() }
}
extension CALayer { @MainActor var window: NSWindow? { var l: CALayer? = self; while let x = l { if let v = x.delegate as? NSView { return v.window }; l = x.superlayer }; return nil } }

class Tela: NSView { override init(frame f: NSRect) { super.init(frame: f); wantsLayer = true; layerContentsRedrawPolicy = .never; layer?.masksToBounds = false }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }; override func hitTest(_ p: NSPoint) -> NSView? { nil }; override var mouseDownCanMoveWindow: Bool { true } }

struct BarraViva: NSViewRepresentable { let v: Double?, c: NSColor
    final class V: Tela { let pieno = CALayer(); var v: Double?, c = NSColor.white, primo = true
        override init(frame f: NSRect) { super.init(frame: f); layer?.backgroundColor = NSColor(white: 1, alpha: 0.13).cgColor; layer?.masksToBounds = true; pieno.anchorPoint = .zero; layer?.addSublayer(pieno) }
        required init?(coder: NSCoder) { nil }
        override func layout() { super.layout(); metti(false) }
        /// La parte piena scorre sotto la maschera arrotondata: si sposta un livello già pronto, non si ridisegna niente.
        func metti(_ anima: Bool) { let b = bounds; guard b.width > 0 else { return }
            let w: CGFloat = v.map { q in Swift.max(b.height, b.width * CGFloat(Swift.min(1, Swift.max(0, q)))) } ?? 0, da: CGPoint = pieno.presentation()?.position ?? pieno.position, colore = pieno.presentation()?.backgroundColor ?? pieno.backgroundColor, x = CGPoint(x: w - b.width, y: 0)
            Moto.subito { layer?.cornerRadius = b.height / 2; pieno.bounds = b; pieno.cornerRadius = b.height / 2; pieno.position = x; pieno.backgroundColor = c.cgColor; pieno.isHidden = v == nil }
            if anima { if abs(da.x - x.x) > 0.3 { Moto.anima(pieno, "position", da: NSValue(point: da), a: NSValue(point: x), 0.5) }; if let colore, colore != c.cgColor { Moto.anima(pieno, "backgroundColor", da: colore, a: c.cgColor) } } }
    }
    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ n: V, context: Context) { guard n.primo || n.v != v || n.c != c else { return }; let a = !n.primo; n.primo = false; n.v = v; n.c = c; n.metti(a) }
}

struct LuceViva: NSViewRepresentable { let accesa: Bool, c: NSColor, spenta: NSColor, raggio: CGFloat
    final class V: Tela { let luce = CALayer(); var accesa: Bool?, c = NSColor.white, spenta = NSColor.gray, raggio: CGFloat = 7
        override init(frame f: NSRect) { super.init(frame: f); luce.shadowOpacity = 0.55; luce.shadowOffset = .zero; luce.opacity = 0; layer?.addSublayer(luce) }
        required init?(coder: NSCoder) { nil }
        override func layout() { super.layout(); Moto.subito { layer?.cornerRadius = bounds.width / 2; luce.frame = bounds; luce.cornerRadius = bounds.width / 2; luce.shadowPath = CGPath(ellipseIn: bounds, transform: nil); luce.shadowRadius = raggio } } }
    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ n: V, context: Context) { guard n.accesa != accesa || (accesa && n.c != c) else { return }
        let primo = n.accesa == nil, da = n.luce.presentation()?.opacity ?? n.luce.opacity, col = n.luce.backgroundColor; n.accesa = accesa; n.raggio = raggio
        Moto.subito { n.layer?.backgroundColor = spenta.cgColor; if accesa { n.c = c; n.luce.backgroundColor = c.cgColor; n.luce.shadowColor = c.cgColor }; n.luce.opacity = accesa ? 1 : 0 }
        if !primo { Moto.anima(n.luce, "opacity", da: da, a: accesa ? 1 : 0, 0.45); if accesa, let col, da > 0.5 { Moto.anima(n.luce, "backgroundColor", da: col, a: c.cgColor) } } }
}

/// Il grafico: a ogni lettura scivola di un passo verso sinistra e si riferma.
struct LineaViva: NSViewRepresentable { let v: [Double], x: [Double]?, c: NSColor, giro: Int
    final class V: Tela { let area = CAGradientLayer(), maschera = CAShapeLayer(), riga = CAShapeLayer(), scorri = CALayer(); var v: [Double] = [], x: [Double]?, giro = -1
        override init(frame f: NSRect) { super.init(frame: f); layer?.masksToBounds = true; area.mask = maschera; area.startPoint = CGPoint(x: 0.5, y: 0); area.endPoint = CGPoint(x: 0.5, y: 1); riga.fillColor = nil; riga.lineWidth = 1.7; riga.lineCap = .round; riga.lineJoin = .round; scorri.addSublayer(area); scorri.addSublayer(riga); layer?.addSublayer(scorri) }
        required init?(coder: NSCoder) { nil }
        override func layout() { super.layout(); metti(false) }
        func metti(_ anima: Bool) { let b = bounds; guard b.width > 0 else { return }
            let p = v.enumerated().map { CGPoint(x: b.width * CGFloat(x?[$0.offset] ?? Double($0.offset + 60 - v.count) / 59), y: 1.5 + (b.height - 2.5) * CGFloat(1 - $0.element)) }, r = CGMutablePath(), a = CGMutablePath()
            if p.count > 1 { r.addLines(between: p); a.move(to: CGPoint(x: p[0].x, y: b.height)); p.forEach { a.addLine(to: $0) }; a.addLine(to: CGPoint(x: p.last!.x, y: b.height)); a.closeSubpath() }
            Moto.subito { for l in [scorri, area, maschera, riga] { l.frame = b }; riga.path = r; maschera.path = a }
            if anima { Moto.anima(scorri, "sublayerTransform.translation.x", da: b.width / 59, a: 0, 0.6) } } }
    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ n: V, context: Context) { guard n.v != v || n.x != x || n.giro != giro else { return }; let primo = n.giro < 0, nuovo = n.giro != giro; n.v = v; n.x = x; n.giro = giro
        Moto.subito { n.riga.strokeColor = c.cgColor; n.area.colors = [c.withAlphaComponent(0.3).cgColor, c.withAlphaComponent(0.02).cgColor] }; n.metti(!primo && nuovo && x == nil) }
}
