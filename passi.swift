// Gli step del lavoro sotto la barra della dashboard: una sottobarra per step, con nome e percentuale.
import SwiftUI

/// stima = la percentuale viene dal tempo passato, non da un'operazione che conta davvero.
struct Step: Equatable { var t = "", f = 0.0, inCorso = false, stima = false }
struct StepLetto { var t = "", stato = "", dal: Double?, fatto: Double? }

extension Dati {
    /// Gli step della chat mostrata: li scrive il Semaforo nel file della sessione, qui si rilegge solo quando cambia.
    func leggiStep() {
        guard c.lavora, c.piano != nil, !c.id.isEmpty, !c.id.contains("/") else { if !stepLetti.isEmpty { stepLetti = [] }; stepDi = ""; return }
        let f = "sessioni/" + c.id + ".json"; if stepDi != c.id { stepDi = c.id; letto[f] = nil }
        guard cambiato(f), let d = FileManager.default.contents(atPath: casa + f), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return }
        stepLetti = (o["passi"] as? [[String: Any]] ?? []).map { StepLetto(t: $0["testo"] as? String ?? "", stato: $0["stato"] as? String ?? "", dal: ($0["dal"] as? NSNumber)?.doubleValue, fatto: ($0["fatto"] as? NSNumber)?.doubleValue) }
    }
    var step: [Step] {
        let v = stepLetti, n = v.count; guard n > 1 else { return [] }
        let fatti = v.filter { $0.stato == "completed" }.count, durate = v.compactMap { p -> Double? in guard let a = p.dal, let b = p.fatto, b > a else { return nil }; return b - a }
        let media = durate.isEmpty ? nil : durate.reduce(0, +) / Double(durate.count)
        // se un'operazione in corso dà lo stesso avanzamento che il Semaforo usa per il totale, la percentuale è vera
        let resto = (c.piano?.f).map { $0 * Double(n) - Double(fatti) }, vera = resto.flatMap { r in c.lavori.compactMap { $0.f }.first { abs($0 - r) <= 0.006 * Double(n) + 0.01 } }
        return v.map { p in
            if p.stato == "completed" { return Step(t: p.t, f: 1) }; guard p.stato == "in_progress" else { return Step(t: p.t) }
            if let vera { return Step(t: p.t, f: min(0.99, vera), inCorso: true) }
            let t = max(0, Date().timeIntervalSince1970 - (p.dal ?? ora)); return Step(t: p.t, f: min(0.99, media.map { t / max($0, t * 1.3, 1) } ?? t / (t + 90)), inCorso: true, stima: true) }
    }
}

/// Le righe che ci stanno. Con più step si vedono quelli attorno a quello in corso, gli altri sono riassunti in cima e in fondo.
func righeStep(_ p: [Step], _ posti: Int) -> [Step] {
    let n = p.count; if n <= posti { return p }
    let c = p.firstIndex { $0.inCorso } ?? min(n - 1, p.filter { $0.f >= 1 }.count)
    func gruppo(_ g: ArraySlice<Step>, _ t: String) -> Step { Step(t: t, f: g.reduce(0) { $0 + $1.f } / Double(max(1, g.count))) }
    func prima(_ k: Int) -> Step { gruppo(p[0..<k], k == 1 ? p[0].t : "\(k) step finiti") }
    func dopo(_ k: Int) -> Step { gruppo(p[(n - k)...], k == 1 ? p[n - 1].t : "e altri \(k) in corso…") }
    if c < posti - 2 { return Array(p[0..<(posti - 1)]) + [dopo(n - posti + 1)] }
    if c >= n - posti + 2 { return [prima(n - posti + 1)] + p[(n - posti + 1)...] }
    let i = max(1, min(c - (posti > 4 ? 1 : 0), n - posti + 1)); return [prima(i)] + p[i..<(i + posti - 2)] + [dopo(n - i - posti + 2)]
}

/// Una riga per step: nome, sottobarra e percentuale.
struct ElencoStep: View { let v: [Step]; var posti = 6
    var body: some View { let r = righeStep(v, posti); VStack(spacing: 0) { ForEach(r.indices, id: \.self) { i in let s = r[i], c: Color = s.inCorso ? .white : tenue
        HStack(spacing: 9) { Text(s.t).font(.t(11.5, s.inCorso ? .semibold : .regular)).foregroundStyle(c).lineLimit(1).truncationMode(.tail); Spacer(minLength: 4); Barra(v: s.f, c: bianco.opacity(s.f <= 0 ? 0 : s.inCorso ? 1 : 0.5), h: 4).frame(width: 84); Text((s.stima ? "~" : "") + "\(Int((s.f * 100).rounded()))%").font(.n(12, s.inCorso ? .semibold : .medium)).foregroundStyle(c).frame(width: 36, alignment: .trailing) }.frame(height: 18) } } } }

/// La stessa cosa in fila, dove lo spazio è poco. Se gli step sono troppi per vedersi, ogni pezzetto ne raccoglie più di uno.
struct FilaStep: View { let v: [Step]; var largo: CGFloat
    static func pezzi(_ v: [Step], _ largo: CGFloat) -> [Double] { let k = max(1, min(v.count, Int((largo + 3) / 11))); return (0..<k).map { i in let g = v[(i * v.count / k)..<((i + 1) * v.count / k)]; return g.reduce(0) { $0 + $1.f } / Double(max(1, g.count)) } }
    var body: some View { let p = Self.pezzi(v, largo); HStack(spacing: 3) { ForEach(p.indices, id: \.self) { i in Barra(v: p[i], c: bianco.opacity(p[i] <= 0 ? 0 : 1), h: 3.5) } }.frame(width: largo, height: 4) } }
