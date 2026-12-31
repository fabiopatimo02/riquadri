// Le tre misure dei riquadri. Piccola 170 × 170, Media 364 × 170, Grande 364 × 364 (la dashboard è alta 558, come tre medie): due piccole e lo spazio in mezzo fanno una media, due medie fanno una grande.
import SwiftUI

enum Taglia: String, CaseIterable { case piccola, media, grande
    var nome: String { rawValue.capitalized }
}
extension Tipo {
    /// La misura scelta. La prima volta riprende quella delle versioni precedenti, che la salvavano come numero.
    var taglia: Taglia {
        if let s = pref.string(forKey: "misura." + rawValue), let t = Taglia(rawValue: s) { return t }
        let prima = pref.object(forKey: "taglia." + rawValue) as? Int ?? 0
        switch self { case .claude: return [.grande, .media, .piccola][min(2, max(0, prima))]; case .batteria: return prima == 1 ? .piccola : .media; case .sessioni, .storico: return .grande; default: return .media }
    }
    func misura(_ t: Taglia) -> NSSize { NSSize(width: t == .piccola ? 170 : 364, height: t != .grande ? 170 : self == .claude ? 558 : 364) }
    var misura: NSSize { misura(taglia) }
    @MainActor func vista(_ t: Taglia) -> AnyView { switch (self, t) {
        case (.claude, .piccola): return AnyView(DashPiccola()); case (.claude, .media): return AnyView(DashMedia()); case (.claude, .grande): return AnyView(Dash())
        case (.sessioni, .piccola): return AnyView(SessioniPiccola()); case (.sessioni, .media): return AnyView(SessioniMedia()); case (.sessioni, .grande): return AnyView(Sessioni())
        case (.pulizia, .piccola): return AnyView(PuliziaPiccola()); case (.pulizia, .media): return AnyView(Pulizia()); case (.pulizia, .grande): return AnyView(PuliziaGrande())
        case (.storico, .piccola): return AnyView(StoricoPiccola()); case (.storico, .media): return AnyView(StoricoMedia()); case (.storico, .grande): return AnyView(Storico())
        case (.risorse, .piccola): return AnyView(RisorsePiccola()); case (.risorse, .media): return AnyView(Risorse()); case (.risorse, .grande): return AnyView(RisorseGrande())
        case (.rete, .piccola): return AnyView(RetePiccola()); case (.rete, .media): return AnyView(Rete()); case (.rete, .grande): return AnyView(ReteGrande())
        case (.batteria, .piccola): return AnyView(Batteria()); case (.batteria, .media): return AnyView(Batteria(media: true)); case (.batteria, .grande): return AnyView(BatteriaGrande()) } }
    @MainActor var vista: AnyView { vista(taglia) }
}

// MARK: - Sessioni

struct RigaSessione: View { let s: Ses, ora: Double; var alta: CGFloat = 51
    var body: some View { Button { manda("apri=" + s.id) } label: { HStack(spacing: 11) { RoundedRectangle(cornerRadius: 2).fill(Semaforo.luce(s.stato)?.1 ?? grigio).frame(width: 4, height: 30); VStack(alignment: .leading, spacing: 2) { Text(s.nome).font(.t(13, .semibold)).lineLimit(1); Text(Sessioni.parole(s)).font(.t(11.5)).foregroundStyle(["giallo", "rosso"].contains(s.stato) ? giallo : tenue).lineLimit(1) }; Spacer(minLength: 0); Text(quando(s.ts, ora)).font(.n(12, .medium)).foregroundStyle(tenue).fixedSize() }.frame(height: alta).contentShape(Rectangle()) }.buttonStyle(.plain) } }
/// Gli stessi tasti nella Media e nella Grande.
struct TastiSessioni: View { let attivi: Bool; var body: some View { HStack(spacing: 8) { Tasto(i: "magnifyingglass", t: "Cerca", attivo: attivi) { manda("cerca") }; Tasto(i: "plus.bubble", t: "Nuova chat", attivo: attivi) { manda("nuova") } } } }
/// Quando lo spazio è poco, prima le chat che aspettano te.
func primaChiAspetta(_ v: [Ses]) -> [Ses] { let a = v.filter { ["giallo", "rosso"].contains($0.stato) }; return a + v.filter { !["giallo", "rosso"].contains($0.stato) } }
struct SessioniMedia: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude
    var body: some View { let v = Array(primaChiAspetta(d.c.sessioni).prefix(2)), n = d.c.sessioni.count; Quadro { VStack(alignment: .leading, spacing: 0) { Testa(t: "Sessioni", d: v.isEmpty ? "" : n > 2 ? "altre \(n - 2)" : "\(n == 1 ? "1 chat" : "2 chat")") { Ic(n: "ritroso") }.padding(.bottom, 5)
        if v.isEmpty { Text("Nessuna chat attiva").font(.t(12.5)).foregroundStyle(tenue).padding(.top, 10) }
        ForEach(v.indices, id: \.self) { i in RigaSessione(s: v[i], ora: d.ora, alta: 41); if i < v.count - 1 { Filo() } }
        Spacer(minLength: 0); TastiSessioni(attivi: d.c.ci) } } } }
struct SessioniPiccola: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude
    var body: some View { let v = d.c.sessioni, l = v.filter { $0.stato == "lavorando" }.count, a = v.filter { ["giallo", "rosso"].contains($0.stato) }, s = a.first ?? v.first
        Quadro(w: 170) { VStack(alignment: .leading, spacing: 0) { Testa(t: "Sessioni") { Ic(n: "ritroso") }
            HStack(alignment: .firstTextBaseline, spacing: 6) { Text("\(l)").font(.n(36, .bold)); Text("al lavoro").font(.t(12)).foregroundStyle(tenue) }.padding(.top, 6)
            Spacer(minLength: 0)
            if let s { Text(a.isEmpty ? Sessioni.parole(s).components(separatedBy: " · ")[0] : a.count == 1 ? "Ti aspetta" : "\(a.count) ti aspettano").font(.t(11.5, .medium)).foregroundStyle(a.isEmpty ? tenue : giallo).lineLimit(1); Text(s.nome).font(.t(12.5, .semibold)).lineLimit(1).padding(.top, 2) } else { Text("Nessuna chat attiva").font(.t(11.5)).foregroundStyle(tenue) } } }.contentShape(Rectangle()).onTapGesture(count: 2) { if let s { manda("apri=" + s.id) } } } }

// MARK: - Pulizia

struct PuliziaPiccola: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude; @ObservedObject var k1 = Dati.io.kSpazio
    var body: some View { let e = d.c.eliminabili, c = e > 1e9 ? aranc : Color.white
        Quadro(w: 170) { VStack(alignment: .leading, spacing: 0) { Testa(t: "Pulizia") { Sf(n: "bubbles.and.sparkles", d: 14, c: c) }
            Text(e < 1e7 ? "Pulito" : gb(e)).font(.n(30, .bold)).lineLimit(1).padding(.top, 8); Text(e < 1e7 ? "\(gb(d.mac.libero)) liberi" : "da togliere").font(.t(12)).foregroundStyle(tenue)
            Spacer(minLength: 0); Tasto(i: "trash", t: "Scegli", attivo: d.c.ci) { manda("pulizia") } } } } }
struct PuliziaGrande: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude; @ObservedObject var k1 = Dati.io.kSpazio
    var body: some View { let e = d.c.eliminabili, c = e > 1e9 ? aranc : Color.white, scarso = d.mac.libero / d.mac.totale < 0.1, v = Array(d.c.pulizia.prefix(5)), mx = max(1, v.map { $0.b }.max() ?? 1), resto = e - v.reduce(0) { $0 + $1.b }
        Quadro(h: 364) { VStack(alignment: .leading, spacing: 0) { HStack(spacing: 7) { Sf(n: "bubbles.and.sparkles", d: 14, c: c).frame(width: 18, height: 16); Text("Pulizia").font(.t(13, .semibold)); Spacer(); Text(gb(d.mac.libero) + " liberi sul Mac").font(.n(12, .medium)).foregroundStyle(scarso ? aranc : tenue) }.frame(height: 16)
            HStack(alignment: .firstTextBaseline, spacing: 6) { Text(e < 1e7 ? "Tutto pulito" : gb(e)).font(.n(34, .bold)); if e >= 1e7 { Text("da togliere").font(.t(12)).foregroundStyle(tenue) } }.padding(.top, 8).padding(.bottom, 8)
            VStack(alignment: .leading, spacing: 10) { ForEach(v.indices, id: \.self) { i in VStack(spacing: 5) { HStack { Text(v[i].n).font(.t(12.5)).lineLimit(1); Spacer(); Text(gb(v[i].b)).font(.n(12.5)).fixedSize() }.frame(height: 15); Barra(v: v[i].b / mx, c: c) } }
                if resto > 1e7, d.c.pulizia.count >= 5 { HStack { Text("Tutte le altre").font(.t(12)); Spacer(); Text(gb(resto)).font(.n(12.5, .medium)) }.foregroundStyle(tenue) } }
            Spacer(minLength: 0); Tasto(i: "trash", t: "Scegli cosa togliere", attivo: d.c.ci) { manda("pulizia") } } } } }

// MARK: - Storico

/// Le operazioni degli ultimi sette giorni, un conteggio per giorno.
@MainActor struct Settimana { let g: [Date], n: [(si: Int, no: Int)]
    var tutte: Int { n.reduce(0) { $0 + $1.si } }; var errori: Int { n.reduce(0) { $0 + $1.no } }
    init(_ d: Dati) { let c = Calendar.current, oggi = c.startOfDay(for: Date(timeIntervalSince1970: d.ora)), g = (0..<7).map { c.date(byAdding: .day, value: $0 - 6, to: oggi)! }; self.g = g
        n = g.map { x in let v = d.fatti.filter { c.isDate(Date(timeIntervalSince1970: $0.fine), inSameDayAs: x) }; return (v.filter { !$0.errore }.count, v.filter { $0.errore }.count) } } }
struct Colonne: View { let s: Settimana; var alto: CGFloat = 60, spazio: CGFloat = 5, lettere = true
    var body: some View { let k = alto / CGFloat(max(12, s.n.map { $0.si + $0.no }.max() ?? 1)); HStack(alignment: .bottom, spacing: spazio) { ForEach(0..<7, id: \.self) { i in VStack(spacing: 4) { VStack(spacing: 1.5) { if s.n[i].no > 0 { RoundedRectangle(cornerRadius: 2).fill(rosso).frame(height: max(3, CGFloat(s.n[i].no) * k)) }; if s.n[i].si > 0 { RoundedRectangle(cornerRadius: 2).fill(.white.opacity(i == 6 ? 0.95 : 0.45)).frame(height: max(3, CGFloat(s.n[i].si) * k)) } }
        if lettere { Text(String(giorno.string(from: s.g[i]).prefix(1)).uppercased()).font(.n(10.5, .medium)).foregroundStyle(i == 6 ? .white : tenue) } }.frame(maxWidth: .infinity) } }.frame(height: alto + (lettere ? 18 : 2), alignment: .bottom) } }
struct StoricoPiccola: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kFatti
    var body: some View { let s = Settimana(d), o = s.n[6]; Quadro(w: 170) { VStack(alignment: .leading, spacing: 0) { Testa(t: "Storico") { Sf(n: "clock.arrow.circlepath", d: 14, c: .white) }
        HStack(alignment: .firstTextBaseline, spacing: 5) { Text("\(o.si + o.no)").font(.n(26, .bold)); Text("oggi").font(.t(12)).foregroundStyle(tenue); Spacer(minLength: 0); if o.no > 0 { Text(o.no == 1 ? "1 errore" : "\(o.no) errori").font(.n(12)).foregroundStyle(rosso) } }.padding(.top, 5)
        Spacer(minLength: 0); Colonne(s: s, alto: 54) } }.contentShape(Rectangle()).onTapGesture { manda("storico") } } }
struct StoricoMedia: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kFatti
    var body: some View { let s = Settimana(d); Quadro { VStack(alignment: .leading, spacing: 0) { Testa(t: "Storico", d: s.errori == 0 ? "ultimi 7 giorni" : s.errori == 1 ? "1 errore in 7 giorni" : "\(s.errori) errori in 7 giorni") { Sf(n: "clock.arrow.circlepath", d: 14, c: .white) }
        Spacer(minLength: 0)
        HStack(alignment: .bottom, spacing: 18) { Colonne(s: s, alto: 84).frame(width: 122); VStack(spacing: 0) { ForEach(d.fatti.prefix(4), id: \.id) { f in HStack(spacing: 7) { Sf(n: segno(f).0, d: 11, c: segno(f).1).frame(width: 14); Text(f.titolo).font(.t(12)).lineLimit(1); Spacer(minLength: 4); Text(quando(f.fine, d.ora)).font(.n(12, .medium)).foregroundStyle(tenue).fixedSize() }.frame(height: 26) }; Spacer(minLength: 0) }.frame(height: 104) } } }.contentShape(Rectangle()).onTapGesture { manda("storico") } } }

// MARK: - Risorse

struct RisorsePiccola: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kMac
    var body: some View { let m = d.mac, l = m.libero / m.totale; Quadro(w: 170) { VStack(spacing: 0) {
        r("r-cpu", m.cpu, "\(Int((m.cpu * 100).rounded()))%", m.cpu > 0.9 ? rosso : .white); Spacer(); r("r-gpu", m.gpu, "\(Int((m.gpu * 100).rounded()))%", m.gpu > 0.95 ? rosso : .white); Spacer()
        r("r-ram", m.ram / ramTotale, due(m.ram / 1_073_741_824) + " GB", m.pressione >= 4 ? rosso : m.pressione >= 2 ? aranc : .white); Spacer(); r("r-scambio", m.scambio / ramTotale, due(m.scambio / 1_073_741_824) + " GB", m.scambia ? aranc : .white); Spacer()
        r("r-ssd", 1 - l, gb(m.libero), l < 0.05 ? rosso : l < 0.1 ? aranc : .white) } } }
    func r(_ i: String, _ v: Double, _ a: String, _ c: Color) -> some View { HStack(spacing: 9) { Ic(n: i, h: 16); Barra(v: v, c: c, h: 6); Text(a).font(.n(13)).frame(width: 46, alignment: .trailing) }.frame(height: 20) } }
struct RisorseGrande: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kMac
    var body: some View { let m = d.mac; Quadro(h: 364) { VStack(spacing: 13) { Risorse.righe(m).frame(height: 138); Filo(); grafico("Processore", m.cpu, m.gCpu, m.storia.map { $0.c }, m.cpu > 0.9 ? rosso : .white); grafico("Grafica", m.gpu, m.gGpu, m.storia.map { $0.g }, m.gpu > 0.95 ? rosso : .white) } } }
    func grafico(_ t: String, _ v: Double, _ g: Float, _ s: [Double], _ c: Color) -> some View { VStack(alignment: .leading, spacing: 5) { HStack(spacing: 6) { Text(t).font(.t(12, .medium)); Text("ultimi 2 minuti").font(.t(11)).foregroundStyle(tenue); Spacer(); Text("massimo \(Int(((s.max() ?? v) * 100).rounded()))%").font(.n(12, .medium)).foregroundStyle(tenue) }.frame(height: 15); Linea(v: s, c: c, giro: d.mac.giro).frame(maxHeight: .infinity) } } }

// MARK: - Internet

func veloce(_ b: Double) -> (String, String) { b >= 1e8 ? ("\(Int(b / 1e6))", "MB/s") : b >= 1e6 ? (due(b / 1e6), "MB/s") : ("\(Int(b / 1e3))", "KB/s") }
struct RetePiccola: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kRete
    var body: some View { let l = d.connessione, m = max(1e5, (d.storiaGiu + d.storiaSu).max() ?? 1) * 1.08; Quadro(w: 170) { VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 7) { Group { if l.hotspot { Sf(n: "personalhotspot", d: 13.5, c: .white) } else { Sf(n: l.inRete ? "network" : "wifi.slash", d: 14, c: l.inRete ? .white : rosso) } }.frame(width: 18, height: 16)
            if l.hotspot { if l.senzaCampo { Text("Senza campo").font(.t(13, .semibold)).foregroundStyle(giallo) } else { Spacer(minLength: 0); if l.tacche > 0 { Tacche(n: l.tacche, c: l.roaming ? giallo : .white) }; Text(l.tipo).font(.n(13, .bold)).foregroundStyle(l.roaming ? giallo : .white) } } else { Text(l.inRete ? "Internet" : "Senza rete").font(.t(13, .semibold)) }; if !l.hotspot || l.senzaCampo { Spacer(minLength: 0) } }.frame(height: 16)
        VStack(alignment: .leading, spacing: 0) { r("arrow.down", d.giu, aranc); r("arrow.up", d.su, verde) }.opacity(l.inRete ? 1 : 0.35).padding(.top, 8)
        ZStack { Linea(v: d.storiaGiu.map { $0 / m }, c: aranc, giro: d.linee.giro); Linea(v: d.storiaSu.map { $0 / m }, c: verde, giro: d.linee.giro) }.frame(maxHeight: .infinity).padding(.top, 6) } } }
    func r(_ i: String, _ b: Double, _ c: Color) -> some View { HStack(alignment: .firstTextBaseline, spacing: 6) { Sf(n: i, d: 13, c: c).frame(width: 14); Text(veloce(b).0).font(.n(23, .bold)); Text(veloce(b).1).font(.n(12, .medium)).foregroundStyle(tenue) }.frame(height: 29) } }
struct ReteGrande: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kRete
    var body: some View { let l = d.connessione; Quadro(h: 364) { VStack(alignment: .leading, spacing: 12) { Rete.testa(l)
        parte("Download", "arrow.down", d.giu, d.storiaGiu, aranc).opacity(l.inRete ? 1 : 0.35); Filo(); parte("Upload", "arrow.up", d.su, d.storiaSu, verde).opacity(l.inRete ? 1 : 0.35)
        if l.hotspot { Filo(); Rete.piede(l) } } } }
    /// Ognuno con la sua scala: così si legge bene anche un upload piccolo accanto a un download grande.
    func parte(_ t: String, _ i: String, _ b: Double, _ s: [Double], _ c: Color) -> some View { let m = max(1e5, s.max() ?? 1), p = veloce(s.max() ?? 0); return VStack(alignment: .leading, spacing: 6) { HStack(spacing: 6) { HStack(alignment: .firstTextBaseline, spacing: 6) { Sf(n: i, d: 15, c: c); Text(veloce(b).0).font(.n(30, .bold)); Text(veloce(b).1).font(.n(12.5, .medium)).foregroundStyle(tenue) }; Spacer(); VStack(alignment: .trailing, spacing: 1) { Text(t).font(.t(12, .medium)); Text("massimo \(p.0) \(p.1)").font(.n(12, .medium)).foregroundStyle(tenue) } }.frame(height: 34); Linea(v: s.map { $0 / (m * 1.08) }, c: c, giro: d.linee.giro).frame(maxHeight: .infinity) } } }

// MARK: - Batteria

struct BatteriaGrande: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kBatt
    var body: some View { let b = Batteria(); Quadro(h: 364) { VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .center, spacing: 16) { Text("\(d.b.pct)%").font(.n(46, .bold)).foregroundStyle(b.colore).fixedSize(); VStack(alignment: .leading, spacing: 2) { Text(b.titolo).font(.t(14, .semibold)).lineLimit(1); Text(b.sotto).font(.t(12)).foregroundStyle(tenue).lineLimit(1) }; Spacer(minLength: 0); if d.b.attaccata { Sf(n: "powerplug.fill", d: 15, c: .white) } }.frame(height: 46)
        b.curva.frame(maxHeight: .infinity); Filo()
        VStack(spacing: 0) { if let s = d.b.salute { r("heart.fill", "Salute della batteria", s.normale ? "\(s.pct)%" : "\(s.pct)% · da controllare") }; r("bolt.fill", "Consumo del Mac", "\(Int(d.b.watt.rounded())) W"); r("flame", "Consuma di più", d.b.chi.isEmpty ? "–" : d.b.chi); r("arrow.triangle.2.circlepath", "Cicli di carica", "\(d.b.cicli)"); r("thermometer.medium", "Temperatura", "\(Int(d.b.gradi.rounded()))°") }; TastoLimite() } } }
    func r(_ i: String, _ t: String, _ v: String) -> some View { HStack(spacing: 9) { Sf(n: i, d: 12, c: .white).frame(width: 18); Text(t).font(.t(12.5)); Spacer(); Text(v).font(.n(13)).lineLimit(1) }.frame(height: 26) } }
