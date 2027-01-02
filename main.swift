// Riquadri: i widget dal vivo sulla scrivania. Una sola app per tutti; si ferma quando non si vedono.
import SwiftUI
import AppKit
import Darwin
import IOKit.ps
import ServiceManagement

let pref = UserDefaults.standard
let casa = ProcessInfo.processInfo.environment["RIQUADRI_DATI"] ?? NSHomeDirectory() + "/.claude/semaforo/"      // la variabile serve solo alle prove
let rosso = Color(red: 1, green: 0.23, blue: 0.19), giallo = Color(red: 1, green: 0.8, blue: 0), verde = Color(red: 0.2, green: 0.84, blue: 0.35), blu = Color(red: 0.14, green: 0.45, blue: 1), bianco = Color(red: 0.84, green: 0.87, blue: 0.92), aranc = Color(red: 1, green: 0.58, blue: 0.2), celeste = Color(red: 0.25, green: 0.77, blue: 0.95), viola = Color(red: 0.6, green: 0.52, blue: 1), grigio = Color(white: 0.5)
let tenue = Color.white.opacity(0.58)

// MARK: - Dati

struct Opera: Identifiable { var controllo = false, scarica = false; var id: Int, t = "", nota = "", dett = "", manca = "", f: Double? }
struct Icona: Identifiable { var id: Int, i = "", t = "", d = "" }
struct Ses: Identifiable { var id = "", nome = "", stato = "", dett = "", ts = 0.0, f: Double?, manca = "", dal = 0.0, passo = 0, passi = 0 }
struct Claude {
    /// Nessuna chat al lavoro e hai già visto quella finita: semaforo spento, senza titolo della sessione.
    var fermo: Bool { stato == "fermo" }
    /// Sotto alla frase c'è sempre il titolo della sessione; lo step sta nella barra di avanzamento.
    var sotto: String { fermo ? "" : chat }
    /// Perché aspetta te o si è fermata: solo se dice qualcosa in più della frase e del titolo.
    var motivo: String { ["giallo", "rosso", "errore", "crediti"].contains(stato) && azione != frase && azione != chat ? azione : "" }
    static let livelli = ["leaf.fill", "fiamma", "bolt.fill", "atomo"]
    /// Il Mac va in stop da solo appena la sessione finisce (si accende dal menu del Semaforo).
    /// La stessa scheda per un'altra sessione attiva: nel riquadro medio si danno il cambio.
    func di(_ s: Ses) -> Claude { var c = self; c.id = s.id; c.stato = s.stato; c.chat = s.nome; c.azione = s.dett; c.dal = s.dal; c.passo = s.passo; c.passi = s.passi; c.lavori = []
        c.piano = s.f.map { Opera(id: -1, t: s.dett, manca: s.manca, f: $0) }; return c }
    /// Quella mostrata adesso: ne cambia una ogni 5 secondi, sempre nello stesso ordine.
    static let giro = 5.0
    func aTurno(_ ora: Double) -> (c: Claude, i: Int, n: Int) { let a = altre.sorted { $0.id < $1.id }; guard !a.isEmpty, !fermo, stato != "finito" else { return (self, 0, 1) }
        let i = Int(ora / Self.giro) % (a.count + 1); return (i == 0 ? self : di(a[i - 1]), i, a.count + 1) }
    /// Gli step di una sessione di cui si sa solo a che punto è.
    var stepCirca: [Step] { guard passi > 1, let f = piano?.f else { return [] }; return (0..<passi).map { k in Step(t: "", f: k < passo - 1 ? 1 : k == passo - 1 ? min(1, max(0, f * Double(passi) - Double(passo - 1))) : 0, inCorso: k == passo - 1) } }
    /// Le altre sessioni attive (al lavoro o che aspettano te), oltre a quella mostrata.
    var altre: [Ses] { sessioni.filter { $0.id != id && $0.stato != "finito" && $0.stato != "fermo" } }
    var stop: Icona? { icone.first { $0.i == "luna" } }
    /// Le icone senza l'impegno, che nella dashboard grande sta sotto il titolo della sessione.
    var strumenti: [Icona] { icone.filter { !Self.livelli.contains($0.i) && $0.i != "luna" }.enumerated().map { Icona(id: $0.offset, i: $0.element.i, t: $0.element.t, d: $0.element.d) } }
    var ci = false, stato = "fermo", frase = "Sono fermo", id = "", chat = "", azione = "", dal = 0.0
    var piano: Opera?, passo = 0, passi = 0, lavori: [Opera] = [], icone: [Icona] = [], impegno: Icona?, sessioni: [Ses] = []
    var ore5: Int?, sett: Int?, contesto: Int?, ore5R: Double?, settR: Double?
    var eliminabili = 0.0, pulizia: [(n: String, b: Double)] = []
    var lavora: Bool { stato == "lavorando" }
    init() {}
    init?(_ d: Data) {
        guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
        func s(_ v: [String: Any], _ k: String) -> String { v[k] as? String ?? "" }
        func n(_ v: [String: Any], _ k: String) -> Double? { (v[k] as? NSNumber)?.doubleValue }
        func op(_ i: Int, _ v: [String: Any]) -> Opera { Opera(controllo: v["c"] as? Bool ?? false, scarica: v["s"] as? Bool ?? false, id: i, t: s(v, "t"), nota: s(v, "n"), dett: s(v, "d"), manca: s(v, "m"), f: n(v, "f")) }
        ci = true; stato = s(o, "stato"); frase = s(o, "frase"); id = s(o, "id"); chat = s(o, "chat"); azione = s(o, "azione"); dal = n(o, "dal") ?? 0
        if let p = o["piano"] as? [String: Any] { piano = op(-1, p); passo = Int(n(p, "passo") ?? 0); passi = Int(n(p, "passi") ?? 0) }
        lavori = (o["lavori"] as? [[String: Any]] ?? []).enumerated().map { op($0.offset, $0.element) }
        icone = (o["icone"] as? [[String: Any]] ?? []).enumerated().map { Icona(id: $0.offset, i: s($0.element, "i"), t: s($0.element, "t"), d: s($0.element, "d")) }
        if let p = o["impegno"] as? [String: Any] { impegno = Icona(id: -1, i: s(p, "i"), t: s(p, "t")) } else { impegno = icone.first { Self.livelli.contains($0.i) } }
        sessioni = (o["sessioni"] as? [[String: Any]] ?? []).map { Ses(id: s($0, "id"), nome: s($0, "n"), stato: s($0, "s"), dett: s($0, "d"), ts: n($0, "ts") ?? 0, f: n($0, "f"), manca: s($0, "m"), dal: n($0, "dal") ?? 0, passo: Int(n($0, "passo") ?? 0), passi: Int(n($0, "passi") ?? 0)) }
        ore5 = n(o, "ore5").map { Int($0) }; sett = n(o, "sett").map { Int($0) }; contesto = n(o, "contesto").map { Int($0) }; ore5R = n(o, "ore5R"); settR = n(o, "settR")
        eliminabili = n(o, "eliminabili") ?? 0; pulizia = (o["pulizia"] as? [[String: Any]] ?? []).map { (s($0, "n"), n($0, "b") ?? 0) }
    }
}
struct Fatto: Decodable { let id, titolo, esito: String; let inizio, fine: Double; var coda: String?; var ripresa: Bool?
    var durata: Double { fine - inizio }
    var fermata: Bool { esito == "interrotto" || (esito == "errore" && ["130", "137", "143", "144"].contains { (coda ?? "").contains("exited with code " + $0) }) }
    var errore: Bool { esito == "errore" && !fermata }
}
struct Mac { var cpu = 0.0, gpu = 0.0, ram = 0.0, pressione = 1, scambio = 0.0, scambia = false, libero = 0.0, totale = 1.0, gCpu: Float = 0, gGpu: Float = 0, storia: [(c: Double, g: Double)] = [], giro = 0 }
struct Traffico { var giu = 0.0, su = 0.0, g: [Double] = [], s: [Double] = [], giro = 0 }
struct Batt { var pct = 0, attaccata = false, carica = false, piena = false, minuti = 0, cicli = 0, gradi = 0.0, watt = 0.0, dal = 0.0, chi = "", limitata = false, risparmio = false, scende: Int? = nil, limite: Int? = nil, salute: Salute? = Salute.ricordata() }

func due(_ v: Double, _ d: Int = 1) -> String { String(format: "%.\(d)f", v).replacingOccurrences(of: ".", with: ",") }
func gb(_ b: Double) -> String { b >= 1e10 ? "\(Int((b / 1e9).rounded())) GB" : b >= 1e9 ? due(b / 1e9) + " GB" : "\(Int((b / 1e6).rounded())) MB" }
func tempo(_ s: Double) -> String { let m = Int(s / 60); return m < 1 ? "\(max(0, Int(s))) s" : m < 60 ? "\(m) min" : m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min" }
func formato(_ f: String) -> DateFormatter { let d = DateFormatter(); d.locale = Locale(identifier: "it_IT"); d.dateFormat = f; return d }
let oraMin = formato("HH:mm"), giornoOra = formato("EEE HH:mm"), giorno = formato("EEE"), giornoMese = formato("d MMM")
func quando(_ ts: Double, _ ora: Double) -> String {
    let d = Date(timeIntervalSince1970: ts), c = Calendar.current
    return ora - ts < 60 ? "ora" : c.isDateInToday(d) ? oraMin.string(from: d) : c.isDateInYesterday(d) ? "ieri" : giornoMese.string(from: d)
}

/// Un canale per argomento: quando cambia un numero si ridisegnano solo i riquadri che lo mostrano, non tutti.
final class Canale: ObservableObject { func via() { objectWillChange.send() } }

@MainActor final class Dati {
    static let io = Dati()
    let kClaude = Canale(), kFatti = Canale(), kMac = Canale(), kSpazio = Canale(), kRete = Canale(), kBatt = Canale()
    var c = Claude() { didSet { kClaude.via() } }
    var ora = Date().timeIntervalSince1970 { didSet { kClaude.via(); if Int(ora / 60) != Int(oldValue / 60) { kFatti.via(); kBatt.via() } } }
    var fatti: [Fatto] = [] { didSet { kFatti.via() } }
    var mac = Mac() { didSet { kMac.via(); if abs(mac.libero - oldValue.libero) > 5e7 { kSpazio.via() } } }
    var b = Batt() { didSet { kBatt.via() } }
    var curva: [(t: Double, p: Double)] = [] { didSet { kBatt.via() } }
    var linee = Traffico() { didSet { kRete.via() } }
    var connessione = Linea4G() { didSet { kRete.via() } }
    var giu: Double { linee.giu }
    var su: Double { linee.su }
    var storiaGiu: [Double] { linee.g }
    var storiaSu: [Double] { linee.s }
    var stepLetti: [StepLetto] = [] { didSet { kClaude.via() } }
    var stepDi = ""
    var letto: [String: Double] = [:], cpuPrima = tacche(), retePrima: (v: [String: (giu: UInt64, su: UInt64)], t: Double)?, memPrima: (Double, Double)?
    let consumatori = Consumatori(); var batteriaAlle = 0.0, gradiAlle = 0.0, vivoAlle = 0.0, chiAlle = 0.0
    var campioni: [(a: Double, c: Double)] = []

    /// Vero se il file è cambiato dall'ultima volta: guardare la data costa pochissimo.
    func cambiato(_ f: String) -> Bool { var s = stat(); guard stat(casa + f, &s) == 0 else { return false }
        let t = Double(s.st_mtimespec.tv_sec) + Double(s.st_mtimespec.tv_nsec) / 1e9; if letto[f] == t { return false }; letto[f] = t; return true }
    func claude() {
        let t = Date().timeIntervalSince1970
        if t - vivoAlle > 5 { vivoAlle = t; if !Strumento.semaforo.acceso { if c.ci { c = Claude(); letto["riquadri.json"] = nil }; return } }
        if cambiato("riquadri.json"), let d = FileManager.default.contents(atPath: casa + "riquadri.json"), let n = Claude(d) { c = n }
        leggiStep()
    }
    func storico() { if cambiato("storico.json"), let d = FileManager.default.contents(atPath: casa + "storico.json"), let v = try? JSONDecoder().decode([Fatto].self, from: d) {
        fatti = v.filter { $0.durata > 60 || $0.esito == "errore" || $0.esito == "interrotto" }.sorted { $0.fine > $1.fine } } }
    func risorse() {
        var m = mac; let a = tacche(), n = a.tutte &- cpuPrima.tutte, t = ProcessInfo.processInfo.systemUptime
        if n > 0 { m.cpu = Double(a.attive &- cpuPrima.attive) / Double(n) }; cpuPrima = a; m.gpu = gpu() ?? 0
        let r = memoria(); m.ram = r.usata; m.scambio = scambioUsato(); if let p = memPrima { m.scambia = r.versoSSD + r.versoRAM - p.0 > 1e6 * max(0.5, t - p.1) }; memPrima = (r.versoSSD + r.versoRAM, t)
        var v: Int32 = 1, z = 4; if sysctlbyname("kern.memorystatus_vm_pressure_level", &v, &z, nil, 0) == 0 { m.pressione = Int(v) }
        if t - gradiAlle > 4 { gradiAlle = t; m.gCpu = temperatura(0); m.gGpu = temperatura(1); let s = spazio(); m.libero = s.libero; m.totale = s.totale }
        m.storia = (m.storia + [(m.cpu, m.gpu)]).suffix(60); m.giro += 1; mac = m
    }
    func leggiRete() {
        let v = contatori(), t = ProcessInfo.processInfo.systemUptime; defer { retePrima = (v, t) }
        guard let p = retePrima, t - p.t > 0.4 else { return }
        if t - p.t > 10 { linee = Traffico(); return }      // il riquadro era coperto: il grafico riparte
        let q = differenza(p.v, v, t - p.t); var l = linee; l.giu = q[0] / (t - p.t); l.su = q[1] / (t - p.t); l.g = (l.g + [l.giu]).suffix(60); l.s = (l.s + [l.su]).suffix(60); l.giro += 1; linea(l)
    }
    func linea(_ l: Traffico) { linee = l }
    static let curvaFile = NSHomeDirectory() + "/Library/Application Support/Riquadri/batteria.json"
    func apriCurva() { if let d = FileManager.default.contents(atPath: Self.curvaFile), let v = try? JSONDecoder().decode([[Double]].self, from: d) { curva = v.filter { $0.count == 2 }.map { ($0[0], $0[1]) } } }
    /// macOS avvisa da solo quando la batteria cambia: qui non c'è nessun controllo a tempo.
    /// Il limite di ricarica lo tiene macOS: qui si legge soltanto, fuori dal filo principale.
    func leggiLimite() { Limite.coda.async { let q = Limite.leggi(); DispatchQueue.main.async { MainActor.assumeIsolated { if Dati.io.b.limite != q { Dati.io.b.limite = q } } } } }
    func cambiaLimite() { guard let q = b.limite else { return }; let n = q < 100 ? 100 : Limite.scelto; b.limite = n; Limite.coda.async { Limite.metti(n) }; leggiLimite() }
    func segnaBatteria() {
        batteria(); leggiLimite(); Salute.aggiorna { s in MainActor.assumeIsolated { Dati.io.b.salute = s } }; let t = Date().timeIntervalSince1970
        guard b.pct > 0, curva.last.map({ $0.p != Double(b.pct) || t - $0.t > 1800 }) ?? true else { return }
        curva = (curva + [(t, Double(b.pct))]).filter { t - $0.t < 43200 }
        try? FileManager.default.createDirectory(atPath: (Self.curvaFile as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        try? JSONEncoder().encode(curva.map { [$0.t, $0.p] }).write(to: URL(fileURLWithPath: Self.curvaFile), options: .atomic)
    }
    func batteria() {
        let s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery")); guard s != 0 else { return }; defer { IOObjectRelease(s) }
        var u: Unmanaged<CFMutableDictionary>?; guard IORegistryEntryCreateCFProperties(s, &u, kCFAllocatorDefault, 0) == KERN_SUCCESS, let p = u?.takeRetainedValue() as? [String: Any] else { return }
        func n(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
        let d = p["BatteryData"] as? [String: Any] ?? [:], tele = p["PowerTelemetryData"] as? [String: Any] ?? [:]; var x = b
        x.pct = Int(n(p["CurrentCapacity"]) ?? 0); let att = p["ExternalConnected"] as? Bool ?? false; if att != x.attaccata || x.dal == 0 { x.dal = Date().timeIntervalSince1970 }; x.attaccata = att
        x.carica = p["IsCharging"] as? Bool ?? false; x.piena = p["FullyCharged"] as? Bool ?? false; x.risparmio = ProcessInfo.processInfo.isLowPowerModeEnabled; x.cicli = Int(n(p["CycleCount"]) ?? 0)
        x.limitata = ((p["ChargerData"] as? [String: Any])?["NotChargingReason"] as? NSNumber).map { $0.uint64Value & 0x1000000 != 0 } ?? false
        for nome in ["AppleSmartBatteryPack", "AppleSmartBattery"] { let q = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(nome)); guard q != 0 else { continue }; defer { IOObjectRelease(q) }
            func l(_ k: String) -> Any? { IORegistryEntryCreateCFProperty(q, k as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
            if let t = n((l("BatteryData") as? [String: Any])?["Temperature"]) ?? n(l("Temperature")), t > 0 { x.gradi = t / 100; break } }
        if let a = n(tele["AccumulatedSystemLoad"]), let k = n(tele["SystemLoadAccumulatorCount"]) { if let l = campioni.last, a < l.a || k < l.c { campioni = [] }; campioni = (campioni + [(a, k)]).suffix(20) }
        var mW = n(tele["SystemLoad"]) ?? 0; if let f = campioni.first, let l = campioni.last, l.c > f.c { mW = (l.a - f.a) / (l.c - f.c) }; x.watt = mW / 1000
        let e = (n(d["RemainingCapacity"]) ?? n(d["AppleRawCurrentCapacity"]) ?? n(p["AppleRawCurrentCapacity"]) ?? 0) * (n(p["Voltage"]) ?? 0) / 1000
        if att { let v = n(p["AvgTimeToFull"]) ?? 0; x.minuti = v > 0 && v < 65535 ? Int(v) : 0 } else { x.minuti = mW > 300 && e > 0 ? min(5999, Int(e / mW * 60)) : 0 }
        x.scende = Limite.discesa(pct: x.pct, limite: x.limite, attaccato: att, inCarica: x.carica, corrente: (p["Amperage"] as? NSNumber).map { Double(Int64(bitPattern: $0.uint64Value)) } ?? 0, capacita: n(d["FullChargeCapacity"]) ?? n(d["AppleRawMaxCapacity"]) ?? n(p["AppleRawMaxCapacity"]) ?? 0)
        b = x
    }
    func chiConsuma() { let t = ProcessInfo.processInfo.systemUptime; guard t - chiAlle > 60 || (b.chi.isEmpty && t - chiAlle > 5) else { return }; chiAlle = t
        DispatchQueue.global(qos: .utility).async { [consumatori] in consumatori.segna(); let v = consumatori.prima(); DispatchQueue.main.async { if let v { Dati.io.b.chi = v.nome } } } }

    /// Un giro al secondo, solo per i riquadri che si vedono in questo momento.
    var giri = 0
    func giro(_ v: Set<Tipo>) {
        giri += 1
        if !v.isDisjoint(with: [.claude, .sessioni, .pulizia]) { claude(); let t = Date().timeIntervalSince1970; if Int(t / 10) != Int(ora / 10) || c.lavora && t - c.dal < 60 || !c.altre.isEmpty && Int(t / Claude.giro) != Int(ora / Claude.giro) { ora = t } }
        if giri % 2 == 0 { if v.contains(.risorse) { risorse() }; if v.contains(.rete) { leggiRete(); Iphone.io.giro() } }
        if v.contains(.pulizia), giri % 30 == 1, !v.contains(.risorse) { let s = spazio(); if abs(s.libero - mac.libero) > 5e7 { mac.libero = s.libero; mac.totale = s.totale } }
        if v.contains(.storico) { storico() }
        if v.contains(.batteria), giri % 30 == 1 { batteria(); chiConsuma() }
    }
}
func manda(_ s: String) { if ProcessInfo.processInfo.environment["RIQUADRI_PROVA"] != nil { print("manda", s); fflush(stdout); return }
    DistributedNotificationCenter.default().postNotificationName(Notification.Name("com.semaforo.semaforo.riquadri"), object: s, userInfo: nil, deliverImmediately: true) }

// MARK: - Pezzi

extension Font { static func n(_ d: CGFloat, _ p: Font.Weight = .semibold) -> Font { .system(size: d, weight: p).width(.condensed).monospacedDigit() }; static func t(_ d: CGFloat, _ p: Font.Weight = .regular) -> Font { .system(size: d, weight: p) } }
@MainActor var iconePronte: [String: NSImage] = [:]
@MainActor func icona(_ n: String) -> NSImage? { if let i = iconePronte[n] { return i }; let d = Bundle.main.resourcePath ?? "."
    let i = NSImage(contentsOfFile: d + "/ic/" + n + ".png") ?? NSImage(contentsOfFile: FileManager.default.currentDirectoryPath + "/ic/" + n + ".png"); iconePronte[n] = i; return i }
struct Ic: View { let n: String; var h: CGFloat = 16; var body: some View { if let i = icona(n) { Image(nsImage: i).resizable().interpolation(.high).scaledToFit().frame(width: h * 1.18, height: h) } else { Sf(n: n == "giu" ? "arrow.down.to.line" : n == "su" ? "arrow.up.to.line" : n.hasPrefix("gauge") ? n : "questionmark", d: h * 0.85, c: .white).frame(width: h * 1.18, height: h) } } }
/// Icona di stato: tutte con lo stesso peso alla vista. I disegni larghi (occhio) si abbassano, quelli stretti (telefono) si alzano, sempre al centro della stessa cella.
struct IcStato: View { let n: String; var h: CGFloat = 13
    static func misura(_ s: CGSize, _ h: CGFloat) -> CGSize { let k = min(h * 0.9 / sqrt(max(1, s.width * s.height)), h / max(1, s.height), h * 1.2 / max(1, s.width)); return CGSize(width: s.width * k, height: s.height * k) }
    var body: some View { Group { if let i = icona(n) { let m = Self.misura(i.size, h); Image(nsImage: i).resizable().interpolation(.high).frame(width: m.width, height: m.height) } else { Ic(n: n, h: h) } }.frame(width: (h * 1.3).rounded(), height: h, alignment: .center) } }
struct Sf: View { let n: String; var d: CGFloat = 13; var c = tenue; var body: some View { Image(systemName: n).font(.system(size: d, weight: .semibold)).foregroundStyle(c) } }
struct Quadro<C: View>: View { var w: CGFloat = 364, h: CGFloat = 170; @ViewBuilder var c: C
    var body: some View { c.padding(16).frame(width: w, height: h, alignment: .topLeading).background(LinearGradient(colors: [Color(white: 0.17), Color(white: 0.115)], startPoint: .top, endPoint: .bottom)).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.13), lineWidth: 0.7)).foregroundStyle(.white) } }
struct Barra: View { let v: Double?; var c = Color.white; var h: CGFloat = 5; var body: some View { if Moto.foto { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.13)); if let v { Capsule().fill(c).frame(width: max(h, g.size.width * min(1, max(0, v)))) } } }.frame(height: h) } else { BarraViva(v: v, c: NSColor(c)).frame(height: h) } } }
struct Semaforo: View { let stato: String; var h: CGFloat = 104
    static func luce(_ s: String) -> (Int, Color)? { switch s { case "rosso", "errore": return (0, rosso); case "giallo", "crediti": return (1, giallo); case "lavorando": return (1, bianco); case "finito": return (2, verde); case "operazione": return (2, blu); default: return nil } }
    static func ritmo(_ s: String, _ i: Int) -> Ritmo { switch s { case "lavorando": return .sale(i); case "giallo": return i == 1 ? .lampeggia : .fisso; case "rosso": return i == 0 ? .lampeggia : .fisso; case "pausa": return .lampeggia; default: return .fisso } }
    var body: some View { let k = h / 104, l = stato == "pausa" ? (1, bianco) : Self.luce(stato); VStack(spacing: 6 * k) { ForEach(0..<3, id: \.self) { i in Group { if Moto.foto { Circle().fill(l?.0 == i ? l!.1 : [rosso, giallo, verde][i].opacity(0.2)).shadow(color: l?.0 == i ? l!.1.opacity(0.55) : .clear, radius: 7 * k) } else { LuceViva(accesa: l?.0 == i || stato == "pausa", c: NSColor(l?.1 ?? .white), spenta: NSColor([rosso, giallo, verde][i].opacity(0.2)), raggio: 7 * k, ritmo: Self.ritmo(stato, i)) } }.frame(width: 26 * k, height: 26 * k) } }.frame(width: 44 * k, height: h).background(RoundedRectangle(cornerRadius: 15 * k, style: .continuous).fill(Color(white: 0.08))).overlay(RoundedRectangle(cornerRadius: 15 * k, style: .continuous).strokeBorder(Color(white: 0.5), lineWidth: 3.2 * k)) } }
struct Testa<I: View>: View { let t: String; var d = ""; @ViewBuilder var i: I; var body: some View { HStack(spacing: 7) { i.frame(width: 18, height: 16); Text(t).font(.t(13, .semibold)); Spacer(); Text(d).font(.n(12, .medium)).foregroundStyle(tenue).lineLimit(1) }.frame(height: 16) } }
struct Tasto: View { let i: String, t: String; var attivo = true, forte = false; let fa: () -> Void
    var body: some View { Button(action: fa) { HStack(spacing: 5) { Sf(n: i, d: 10.5, c: forte ? .black : .white); Text(t).font(.t(11.5, forte ? .semibold : .medium)).foregroundStyle(forte ? .black : .white) }.frame(maxWidth: .infinity).frame(height: 26).contentShape(Rectangle()) }.buttonStyle(Premi(forte: forte)).disabled(!attivo).opacity(attivo ? 1 : 0.4) } }
struct Premi: ButtonStyle { var forte = false; func makeBody(configuration c: Configuration) -> some View { c.label.background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(forte ? giallo.opacity(c.isPressed ? 0.7 : 1) : .white.opacity(c.isPressed ? 0.24 : 0.11))) } }
struct Quanto: View { let t: Consumo, v: Int?, s: String
    var body: some View { let c = t.colore(v); VStack(alignment: .leading, spacing: 4) { HStack(spacing: 4) { Sf(n: t.icona, d: 10.5, c: c).frame(width: 13); Text(t.rawValue).font(.n(12, .medium)).foregroundStyle(tenue); Spacer(minLength: 0); Text(v.map { "\($0)%" } ?? "–").font(.n(14)).foregroundStyle(c) }.frame(height: 17); Barra(v: v.map { Double($0) / 100 }, c: c); Text(s).font(.n(10.5, .medium)).foregroundStyle(tenue).lineLimit(1).frame(height: 13) } } }
struct Filo: View { var body: some View { Rectangle().fill(.white.opacity(0.1)).frame(height: 1) } }
struct Voce: View { let v: Icona; var stretta = false; var body: some View { HStack(spacing: 8) { IcStato(n: v.i); Text(v.t).font(.t(11.5, .medium)).fixedSize(); Text(v.d).font(stretta ? .n(11.5, .medium) : .t(11)).foregroundStyle(tenue).lineLimit(1).truncationMode(.tail); Spacer(minLength: 0) }.frame(height: 19) } }
/// Tutte le icone in uno spazio che non cambia mai: più sono, più colonne. Con più colonne resta l'azione, il tipo lo dice già l'icona.
struct Strumenti: View { let v: [Icona]; var alto: CGFloat = 78, righe = 4, solo = false
    static func colonne(_ n: Int, _ righe: Int) -> Int { n <= righe ? 1 : n <= righe * 2 ? 2 : 3 }
    static func breve(_ v: Icona) -> String { if v.i == "skill" { return v.d.components(separatedBy: " · ").last ?? v.d }; return v.d.isEmpty || ["leaf.fill", "fiamma", "bolt.fill", "atomo", "eye.fill", "telefono"].contains(v.i) ? v.t : v.d }
    var body: some View { let n = v.count, soloIcone = solo && n > righe * 2, k = soloIcone ? 9 : Self.colonne(n, righe), f = max(righe, (n + k - 1) / k), h = alto / CGFloat(f)
        VStack(alignment: .leading, spacing: 0) { ForEach(0..<max(1, (n + k - 1) / k), id: \.self) { y in HStack(spacing: k == 1 ? 0 : soloIcone ? 0 : 10) { ForEach(0..<k, id: \.self) { x in let i = y * k + x
            Group { if i >= n { Color.clear } else if k == 1 { Voce(v: v[i], stretta: solo) } else if soloIcone { IcStato(n: v[i].i) } else { HStack(spacing: 8) { IcStato(n: v[i].i, h: min(13, h - 3)).frame(width: 17); Text(Self.breve(v[i])).font(.n(11.5, .medium)).lineLimit(1).truncationMode(.tail); Spacer(minLength: 0) } } }.frame(maxWidth: .infinity, alignment: .leading).help(i < n ? v[i].t + (v[i].d.isEmpty ? "" : ": " + v[i].d) : "") } }.frame(height: h) } }.frame(height: alto, alignment: .top) } }
struct Linea: View { let v: [Double], c: Color; var x: [Double]? = nil; var giro = 0; var body: some View { if !Moto.foto { LineaViva(v: v, x: x, c: NSColor(c), giro: giro) } else { ferma } }
    var ferma: some View { GeometryReader { g in let p = v.enumerated().map { CGPoint(x: g.size.width * CGFloat(x?[$0.offset] ?? Double($0.offset + 60 - v.count) / 59), y: g.size.height * (1 - $0.element)) }
    if p.count > 1 { Path { q in q.move(to: CGPoint(x: p[0].x, y: g.size.height)); p.forEach { q.addLine(to: $0) }; q.addLine(to: CGPoint(x: p.last!.x, y: g.size.height)) }.fill(LinearGradient(colors: [c.opacity(0.3), c.opacity(0.02)], startPoint: .top, endPoint: .bottom)); Path { q in q.addLines(p) }.stroke(c, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)) } } } }
/// Crediti e contesto hanno le icone e i colori del Semaforo: 5 ore bianco, settimana verde, contesto blu; sotto il 20% diventano rossi (il contesto giallo).
enum Consumo: String { case ore5 = "5 ore", sett = "Settimana", contesto = "Contesto"
    var icona: String { self == .contesto ? "bubble.left.fill" : "circle.circle.fill" }
    func colore(_ v: Int?) -> Color { let poco = (v ?? 100) < 20; return self == .contesto ? (poco ? giallo : Color(red: 0.35, green: 0.68, blue: 1)) : poco ? rosso : self == .sett ? verde : .white } }

// MARK: - Riquadri

struct Dash: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude
    var titolo: String { Self.titolo(d.c) }
    static func titolo(_ c: Claude) -> String { !c.ci ? (Strumento.semaforo.acceso && !FileManager.default.fileExists(atPath: casa + "riquadri.json") ? "Aggiorna il Semaforo" : "Semaforo spento") : c.stato == "operazione" ? "Puoi scrivermi" : c.stato == "crediti" ? "Crediti finiti" : c.stato == "errore" ? "Fermo per un errore" : c.stato == "giallo" ? "Mi serve un permesso" : c.stato == "rosso" ? "Mi serve il Mac" : c.fermo ? "Inattivo" : c.frase }
    var tempoStato: String { d.c.dal == 0 ? "" : d.c.lavora ? "da " + tempo(d.ora - d.c.dal) : d.ora - d.c.dal < 60 ? "adesso" : d.ora - d.c.dal < 86400 ? tempo(d.ora - d.c.dal) + " fa" : quando(d.c.dal, d.ora) }
    /// Quanto manca alla fine di tutto il lavoro, non solo dello step. Lo stima il Semaforo.
    static func resta(_ c: Claude, breve: Bool = false) -> String {
        guard c.lavora, let p = c.piano else { return "" }; let m = p.manca; if m.isEmpty { return breve ? "" : "calcolo quanto manca" }
        let uno = m == "1 min" || m == "1 h" || m.hasPrefix("meno"); return (uno ? "manca " : "mancano ") + (breve || m.hasPrefix("meno") ? "" : "circa ") + m }
    /// A che ora finisce tutto: "fine 00:25". Non balla di un minuto avanti e indietro a ogni aggiornamento.
    static var ultimaFine: [String: Double] = [:]
    static func fine(_ c: Claude, _ ora: Double) -> String {
        guard c.lavora, let m = c.piano?.manca, !m.isEmpty else { return "" }; let s = secondi(m), f = ora + s
        let t = ultimaFine[c.id].map { abs($0 - f) > 75 ? f : $0 } ?? f; if ultimaFine.count > 20 { ultimaFine = [:] }; ultimaFine[c.id] = t
        let d = Date(timeIntervalSince1970: t); return "fine " + (s >= 86400 ? giornoOra.string(from: d) : oraMin.string(from: d)) }
    static func secondi(_ m: String) -> Double { if m.hasPrefix("meno") { return 30 }; let p = m.split(separator: " ").map(String.init); return zip(p, p.dropFirst()).reduce(0) { $0 + (Double($1.0) ?? 0) * ($1.1 == "h" ? 3600 : $1.1 == "min" ? 60 : $1.1.hasPrefix("giorn") ? 86400 : 0) } }
    var barre: [Opera] { var v: [Opera] = []; if let p = d.c.piano { var q = p; q.t = "Passo \(d.c.passo) di \(d.c.passi)" + (p.t.isEmpty ? "" : ": " + p.t); v.append(q) }; return Array((v + d.c.lavori).prefix(2)) }
    var tasti: some View { HStack(spacing: 8) {
        if d.c.lavora { Tasto(i: "pause.fill", t: "Pausa") { manda("pausa=" + d.c.id) } } else if d.c.stato == "pausa" { Tasto(i: "play.fill", t: "Riprendi") { manda("riprendi=" + d.c.id) } } else if ["giallo", "rosso"].contains(d.c.stato) { Tasto(i: "arrowshape.turn.up.left.fill", t: "Rispondi", attivo: !d.c.id.isEmpty, forte: true) { manda("apri=" + d.c.id) } } else { Tasto(i: "arrow.up.forward.app", t: "Apri la chat", attivo: !d.c.id.isEmpty) { manda("apri=" + d.c.id) } }
        Tasto(i: "plus.bubble", t: "Nuova chat", attivo: d.c.ci) { manda("nuova") }
        Tasto(i: "puzzlepiece.extension", t: "Crea skill", attivo: d.c.ci) { manda("skill") }.help("Apre una nuova chat: descrivi il lavoro da ripetere e Claude scrive la skill") } }
    @ViewBuilder var impegno: some View { if let i = d.c.impegno { HStack(spacing: 6) { IcStato(n: i.i, h: 12).padding(.leading, -2); Text(i.t).font(.n(12, .medium)).lineLimit(1) }.frame(height: 15).padding(.top, d.c.motivo.isEmpty ? 5 : 3) } }
    var body: some View { Quadro(h: 558) { VStack(alignment: .leading, spacing: 14) {
        HStack(alignment: .center, spacing: 15) { Semaforo(stato: d.c.ci ? d.c.stato : "", h: 118)
            // le scritte stanno dentro l'altezza del semaforo: prima riga in cima, ultima in fondo
            VStack(alignment: .leading, spacing: 3) { Text(titolo).font(.t(19, .bold)).lineLimit(1).minimumScaleFactor(0.8).frame(height: 21)
                if !d.c.fermo {
                    let m = d.c.motivo; Text(d.c.sotto).font(.t(13, .medium)).lineLimit(m.isEmpty ? 2 : 1).fixedSize(horizontal: false, vertical: true); impegno
                    Spacer(minLength: 0); if !m.isEmpty { Text(m).font(.t(12)).foregroundStyle(tenue).lineLimit(d.c.stop == nil ? 2 : 1).fixedSize(horizontal: false, vertical: true) }
                    if let l = d.c.stop { HStack(spacing: 6) { IcStato(n: l.i, h: 12).padding(.leading, -2); Text(l.t).font(.n(12, .medium)).lineLimit(1) }.frame(height: 15).help(l.d) }
                    HStack(spacing: 5) { Text(tempoStato).foregroundStyle(tenue); let q = Self.resta(d.c); if !q.isEmpty { Text("·").foregroundStyle(tenue); Text(q).foregroundStyle(d.c.piano?.manca.isEmpty == true ? tenue : .white); let f = Self.fine(d.c, d.ora); if !f.isEmpty { Text("·").foregroundStyle(tenue); Text(f) } } }.font(.n(12, .medium)).lineLimit(1).frame(height: 14) } }.frame(height: 114); Spacer(minLength: 0) }.frame(height: 118).contentShape(Rectangle()).onTapGesture(count: 2) { manda("apri=" + d.c.id) }
        Filo()
        VStack(alignment: .leading, spacing: 11) { let altre = d.c.altre; if barre.isEmpty && altre.isEmpty { Text(d.c.lavora ? "Nessuno step per questo lavoro" : "Nessun lavoro in corso").font(.t(12)).foregroundStyle(tenue) } else {
            let s = d.c.piano == nil ? [] : d.step
            ForEach(barre) { o in av(o); if o.id < 0, !s.isEmpty, altre.isEmpty { ElencoStep(v: s, posti: barre.count > 1 ? 4 : 6).padding(.top, -4) } }
                // più sessioni attive: gli step lasciano il posto alle altre
                if !altre.isEmpty { AltreSessioni(v: altre, alto: 146 - CGFloat(barre.count) * 37) } } }.frame(height: 146, alignment: .top)
        Filo()
        if strumenti.isEmpty { Text("Nessuno strumento in uso").font(.t(12)).foregroundStyle(tenue).frame(height: 78, alignment: .top) } else { Strumenti(v: strumenti) }
        Filo()
        HStack(spacing: 16) { Quanto(t: .ore5, v: d.c.ore5, s: d.c.ore5R.map { "fino alle " + oraMin.string(from: Date(timeIntervalSince1970: $0)) } ?? (d.c.ore5 == 100 ? "pieni" : "")); Quanto(t: .sett, v: d.c.sett, s: d.c.settR.map { "fino a " + giornoOra.string(from: Date(timeIntervalSince1970: $0)) } ?? ""); Quanto(t: .contesto, v: d.c.contesto, s: "prima del riassunto") }
        Spacer(minLength: 0); tasti } } }
    /// Claude tiene d'occhio il Mac: l'icona sta accanto al nome dell'operazione, quindi sotto, tra gli strumenti, non si ripete.
    static let battito = "waveform.path.ecg"
    var strumenti: [Icona] { let v = d.c.strumenti; let b = barre, mon = b.contains { $0.controllo }, giu = b.contains { $0.scarica }; return v.filter { !(mon && $0.i == Self.battito || giu && $0.i == "giu") } }
    func av(_ o: Opera) -> some View { VStack(alignment: .leading, spacing: 6) { HStack(spacing: 8) { if o.controllo || o.scarica { IcStato(n: o.controllo ? Self.battito : "giu") }; Text(o.id < 0 || o.nota.isEmpty ? o.t : o.t + ": " + o.nota).font(.t(12.5)).lineLimit(1).allowsTightening(true); Spacer(minLength: 0); Text([o.id < 0 || o.dett.isEmpty ? o.f.map { "\(Int(($0 * 100).rounded()))%" } ?? "" : o.dett, o.id < 0 ? "" : o.manca].filter { !$0.isEmpty }.joined(separator: " · ")).font(.n(12.5)).lineLimit(1).layoutPriority(1) }.frame(height: 15); Barra(v: o.f, c: o.id < 0 ? bianco : celeste, h: 6) } }
}
func segno(_ f: Fatto) -> (String, Color) { f.errore ? ("xmark", rosso) : f.fermata ? ("minus", grigio) : ("checkmark", .white) }
/// Il nome dello step si accorcia, il tempo che manca resta intero.
struct ConResta: ViewModifier { let q: String; func body(content: Content) -> some View { HStack(spacing: 8) { content.font(.t(12)).foregroundStyle(tenue).lineLimit(1); Spacer(minLength: 0); if !q.isEmpty { Text(q).font(.n(12.5)).fixedSize() } } } }
struct DashMedia: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude; var body: some View { let (c, turno, quante) = d.c.aTurno(d.ora), mia = turno == 0, b = mia ? Dash().barre.first : c.piano, passi = mia ? d.step : c.stepCirca; Quadro { HStack(spacing: 15) { Semaforo(stato: c.ci ? c.stato : "", h: 138)
    VStack(alignment: .leading, spacing: 5) { HStack { Text(Dash.titolo(c)).font(.t(15, .bold)).lineLimit(1); if quante > 1 { HStack(spacing: 3) { ForEach(0..<min(quante, 9), id: \.self) { i in Circle().fill(Color.white.opacity(i == min(turno, 8) ? 0.9 : 0.28)).frame(width: 4.5, height: 4.5) } }.padding(.leading, 3) }; Spacer(); if c.piano != nil, c.passi > 0 { Text("\(c.passo) di \(c.passi)").font(.n(13, .medium)).foregroundStyle(tenue) }; Text(b?.f.map { "\(Int(($0 * 100).rounded()))%" } ?? "").font(.n(15)) }; let q = Dash.resta(c, breve: true); Text(c.motivo.isEmpty ? c.sotto : c.motivo).modifier(ConResta(q: q)); VStack(alignment: .leading, spacing: 5) { if let b { Barra(v: b.f, c: b.id < 0 ? bianco : celeste, h: 6).padding(.vertical, 2); if b.id < 0, passi.count > 1 { FilaStep(v: passi, largo: 258) } } }.frame(height: quante > 1 ? 19 : nil, alignment: .top); if !d.c.icone.isEmpty { Strumenti(v: d.c.icone, alto: 48, righe: 2, solo: true) }; Spacer(minLength: 0); HStack(spacing: 18) { mini(.ore5, d.c.ore5); mini(.sett, d.c.sett); mini(.contesto, d.c.contesto); Spacer(minLength: 0); Text(Dash.fine(c, d.ora)).font(.n(12.5)).lineLimit(1).fixedSize() } } } }.contentShape(Rectangle()).onTapGesture(count: 2) { manda("apri=" + c.id) } }
    func mini(_ t: Consumo, _ v: Int?) -> some View { HStack(spacing: 4) { Sf(n: t.icona, d: 10.5, c: t.colore(v)); Text(v.map { "\($0)%" } ?? "–").font(.n(13)).foregroundStyle(t.colore(v)).fixedSize() } } }
struct DashPiccola: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude; var crediti: Int? { [d.c.ore5, d.c.sett].compactMap { $0 }.min() }
    var body: some View { Quadro(w: 170) { HStack(alignment: .top, spacing: 12) { Semaforo(stato: d.c.ci ? d.c.stato : "", h: 138); VStack(alignment: .leading, spacing: 5) { Text(["lavorando": "Lavoro", "finito": "Finito", "giallo": "Tocca a te", "rosso": "Tocca a te", "operazione": "Scrivimi", "errore": "Errore", "crediti": "Crediti finiti", "pausa": "In pausa"][d.c.stato] ?? "Inattivo").font(.t(14, .bold)).lineLimit(2); let r = Dash.resta(d.c, breve: true); Text(d.c.motivo.isEmpty ? d.c.sotto : d.c.motivo).font(.t(11)).foregroundStyle(tenue).lineLimit(r.isEmpty ? 3 : 2); if !r.isEmpty { Text(r).font(.n(12)).lineLimit(1).minimumScaleFactor(0.8) }; Spacer(minLength: 0); let q: Consumo = crediti == d.c.ore5 ? .ore5 : .sett; HStack(spacing: 5) { Sf(n: q.icona, d: 13, c: q.colore(crediti)); Text(crediti.map { "\($0)%" } ?? "–").font(.n(20)).foregroundStyle(q.colore(crediti)) }; Text(q == .ore5 ? "delle 5 ore" : "settimana").font(.t(11)).foregroundStyle(tenue) } } }.contentShape(Rectangle()).onTapGesture(count: 2) { manda("apri=" + d.c.id) } } }

/// Le altre sessioni attive nella dashboard: due righe ciascuna se ci stanno, altrimenti una; quelle che non entrano si contano.
struct AltreSessioni: View { let v: [Ses]; let alto: CGFloat
    static func posti(_ n: Int, _ alto: CGFloat) -> (Int, Bool) { if CGFloat(n) * 35 <= alto { return (n, true) }; let k = Int(alto / 18); return (n <= k ? n : k - 1, false) }
    var body: some View { let (k, larga) = Self.posti(v.count, alto); VStack(spacing: 0) {
        ForEach(v.prefix(k)) { s in VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 8) { Circle().fill(Semaforo.luce(s.stato)?.1 ?? grigio).frame(width: 8, height: 8).frame(width: 12); Text(s.nome).font(.t(11.5, .semibold)).lineLimit(1); Spacer(minLength: 4)
                if s.stato == "lavorando", let f = s.f { Barra(v: f, c: bianco, h: 4).frame(width: 84); Text("\(Int((f * 100).rounded()))%").font(.n(12)).frame(width: 36, alignment: .trailing) } else if !larga { Text(Sessioni.breve(s)).font(.t(11)).foregroundStyle(tenue).fixedSize() } }.frame(height: 18)
            if larga { Text(Sessioni.parole(s)).font(.t(11)).foregroundStyle(tenue).lineLimit(1).padding(.leading, 20).frame(height: 14) } }.frame(height: larga ? 35 : 18, alignment: .top).contentShape(Rectangle()).onTapGesture { manda("apri=" + s.id) } }
        if k < v.count { Text("e altre \(v.count - k) in corso…").font(.t(11.5)).foregroundStyle(tenue).padding(.leading, 20).frame(maxWidth: .infinity, alignment: .leading).frame(height: 18) } } } }

struct Sessioni: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude
    static func breve(_ s: Ses) -> String { ["lavorando": "Al lavoro", "giallo": "Ti aspetta", "rosso": "Le serve il Mac", "operazione": "Operazione in corso", "errore": "Errore", "crediti": "Crediti finiti", "pausa": "In pausa"][s.stato] ?? "" }
    static func parole(_ s: Ses) -> String { let p = ["lavorando": "Al lavoro", "finito": "Finita", "giallo": "Ti chiede un permesso", "rosso": "Le serve il Mac", "operazione": "Finita, un'operazione continua", "errore": "Ferma per un errore", "crediti": "Crediti finiti", "pausa": "In pausa"][s.stato] ?? "Ferma"; return s.stato == "lavorando" && !s.dett.isEmpty ? p + " · " + s.dett : p }
    var body: some View { let v = Array(d.c.sessioni.prefix(5)); Quadro(h: 364) { VStack(alignment: .leading, spacing: 0) { Testa(t: "Sessioni", d: v.isEmpty ? "" : "\(d.c.sessioni.filter { $0.stato == "lavorando" }.count) al lavoro") { Ic(n: "ritroso") }.padding(.bottom, 10)
        if v.isEmpty { Text("Nessuna chat attiva").font(.t(12.5)).foregroundStyle(tenue).padding(.top, 14) }
        ForEach(v.indices, id: \.self) { i in RigaSessione(s: v[i], ora: d.ora); if i < v.count - 1 { Filo() } }
        Spacer(minLength: 0); TastiSessioni(attivi: d.c.ci) } } } }

struct Pulizia: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kClaude; @ObservedObject var k1 = Dati.io.kSpazio
    var parti: [(String, Double, Double)] { let p = d.c.pulizia, a = p.prefix(2), r = max(0, d.c.eliminabili - a.reduce(0) { $0 + $1.b }), altre = max(1, p.count - 2); return zip(a, [1, 0.6]).map { ($0.n, $0.b, $1) } + (r > 1e7 ? [(altre == 1 ? "altra" : "altre \(altre)", r, 0.32)] : []) }
    var body: some View { let e = d.c.eliminabili, c = e > 1e9 ? aranc : Color.white, scarso = d.mac.libero / d.mac.totale < 0.1
        Quadro { VStack(alignment: .leading, spacing: 9) { HStack(spacing: 7) { Sf(n: "bubbles.and.sparkles", d: 14, c: c).frame(width: 18, height: 16); Text("Pulizia").font(.t(13, .semibold)); Spacer(); Text(gb(d.mac.libero) + " liberi sul Mac").font(.n(12, .medium)).foregroundStyle(scarso ? aranc : tenue) }.frame(height: 16)
            HStack(alignment: .firstTextBaseline, spacing: 6) { Text(e < 1e7 ? "Tutto pulito" : gb(e)).font(.n(30, .bold)); if e >= 1e7 { Text("da togliere").font(.t(12)).foregroundStyle(tenue) } }
            GeometryReader { g in HStack(spacing: 3) { ForEach(parti.indices, id: \.self) { i in Capsule().fill(c.opacity(parti[i].2)).frame(width: max(7, (g.size.width - 6) * parti[i].1 / max(1, parti.reduce(0) { $0 + $1.1 }))) } } }.frame(height: 7)
            HStack(spacing: 12) { ForEach(parti.indices, id: \.self) { i in HStack(spacing: 5) { RoundedRectangle(cornerRadius: 2).fill(c.opacity(parti[i].2)).frame(width: 8, height: 8); Text(parti[i].0).font(.t(11)).foregroundStyle(tenue).lineLimit(1); Text(gb(parti[i].1)).font(.n(12)).fixedSize() } } }.frame(height: 14)
            Spacer(minLength: 0); Tasto(i: "trash", t: "Scegli cosa togliere", attivo: d.c.ci) { manda("pulizia") } } } } }

struct Storico: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kFatti
    var body: some View { let c = Calendar.current, oggi = c.startOfDay(for: Date(timeIntervalSince1970: d.ora)), g = (0..<7).map { c.date(byAdding: .day, value: $0 - 6, to: oggi)! }
        let sett = d.fatti.filter { $0.fine >= g[0].timeIntervalSince1970 }, n = g.map { x in let v = sett.filter { c.isDate(Date(timeIntervalSince1970: $0.fine), inSameDayAs: x) }; return (v.filter { !$0.errore }.count, v.filter { $0.errore }.count) }, k = 60 / CGFloat(max(12, n.map { $0.0 + $0.1 }.max() ?? 1)), err = sett.filter { $0.errore }.count
        Quadro(h: 364) { VStack(alignment: .leading, spacing: 10) { Testa(t: "Storico", d: "ultimi 7 giorni") { Sf(n: "clock.arrow.circlepath", d: 14, c: .white) }
            HStack(alignment: .bottom, spacing: 12) { ForEach(0..<7, id: \.self) { i in VStack(spacing: 5) { VStack(spacing: 2) { if n[i].1 > 0 { RoundedRectangle(cornerRadius: 3).fill(rosso).frame(height: max(3, CGFloat(n[i].1) * k)) }; if n[i].0 > 0 { RoundedRectangle(cornerRadius: 3).fill(.white.opacity(i == 6 ? 0.95 : 0.45)).frame(height: max(3, CGFloat(n[i].0) * k)) } }; Text(i == 6 ? "oggi" : giorno.string(from: g[i])).font(.n(11, .medium)).foregroundStyle(i == 6 ? .white : tenue) }.frame(maxWidth: .infinity) } }.frame(height: 92, alignment: .bottom)
            Text("\(sett.count - err) riuscite o fermate, " + (err == 0 ? "nessun errore" : err == 1 ? "1 con errori" : "\(err) con errori")).font(.t(11.5)).foregroundStyle(tenue); Filo()
            ForEach(d.fatti.prefix(4), id: \.id) { f in HStack(spacing: 9) { Sf(n: segno(f).0, d: 12, c: segno(f).1).frame(width: 16); Text(f.titolo).font(.t(12.5)).lineLimit(1); Spacer(); Text(tempo(f.durata)).font(.n(12, .medium)).foregroundStyle(tenue).fixedSize(); Text(quando(f.fine, d.ora)).font(.n(12)).frame(width: 38, alignment: .trailing) }.frame(height: 21) }; Spacer(minLength: 0); Tasto(i: "list.bullet", t: "Apri lo storico", attivo: Strumento.semaforo.acceso) { manda("storico") } } } } }

struct Risorse: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kMac
    static func caldo(_ g: Float) -> Color { g >= 100 ? rosso : g >= 85 ? aranc : tenue }
    var body: some View { Quadro { Self.righe(d.mac) } }
    static func righe(_ m: Mac) -> some View { let l = m.libero / m.totale; return VStack(spacing: 0) {
        r("r-cpu", "CPU", m.cpu, "\(Int((m.cpu * 100).rounded()))%", m.gCpu > 0 ? "\(Int(m.gCpu))°" : "", m.cpu > 0.9 ? rosso : .white, caldo(m.gCpu)); Spacer(); r("r-gpu", "GPU", m.gpu, "\(Int((m.gpu * 100).rounded()))%", m.gGpu > 0 ? "\(Int(m.gGpu))°" : "", m.gpu > 0.95 ? rosso : .white, caldo(m.gGpu)); Spacer()
        r("r-ram", "RAM", m.ram / ramTotale, due(m.ram / 1_073_741_824) + " GB", "di \(Int(ramTotale / 1_073_741_824))", m.pressione >= 4 ? rosso : m.pressione >= 2 ? aranc : .white, tenue); Spacer(); r("r-scambio", "Scambio", m.scambio / ramTotale, due(m.scambio / 1_073_741_824) + " GB", m.scambia ? "attivo" : "fermo", m.scambia ? aranc : .white, tenue); Spacer()
        r("r-ssd", "SSD", 1 - l, gb(m.libero), "liberi", l < 0.05 ? rosso : l < 0.1 ? aranc : .white, tenue) } }
    static func r(_ i: String, _ t: String, _ v: Double, _ a: String, _ b: String, _ c: Color, _ cb: Color) -> some View { HStack(spacing: 10) { Ic(n: i, h: 16); Text(t).font(.t(12, .medium)).frame(width: 52, alignment: .leading); Barra(v: v, c: c, h: 6); Text(a).font(.n(13.5)).frame(width: 48, alignment: .trailing); Text(b).font(.n(12, .medium)).foregroundStyle(cb).frame(width: 30, alignment: .leading) }.frame(height: 20) } }

/// Accende e spegne il limite di ricarica di macOS. Acceso o spento occupa lo stesso spazio; dove il limite non c'è, non compare.
struct TastoLimite: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kBatt; var h: CGFloat = 26, corto = false
    var body: some View { if let q = d.b.limite { let si = q < 100, n = si ? q : Limite.scelto; Button { d.cambiaLimite() } label: { HStack(spacing: 6) { Sf(n: "arrow.up.to.line", d: 10.5, c: .white); Text((corto ? "Limite " : "Limite di ricarica ") + "\(n)%").font(.n(12.5, .medium)).lineLimit(1).fixedSize(); Spacer(minLength: 4)
        Capsule().fill(si ? verde : .white.opacity(0.22)).frame(width: 25, height: 14).overlay(alignment: si ? .trailing : .leading) { Capsule().fill(.white).frame(width: 13, height: 10).padding(2) }.animation(.easeOut(duration: 0.18), value: si) }.padding(.horizontal, corto ? 8 : 10).frame(maxWidth: .infinity).frame(height: h).contentShape(Rectangle()) }.buttonStyle(Premi())
        .help(si ? "La batteria resta \(Limite.al(n)): se è sopra, scende anche col caricatore attaccato. Clicca per caricare fino al 100%." : "Clicca per tenere la batteria all'80%: se è sopra, scende anche col caricatore attaccato.") } } }

struct Batteria: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kBatt; var media = false
    var titolo: String { let b = d.b; return b.scende != nil ? "Scende " + Limite.al(b.limite ?? 80) : b.attaccata ? b.piena || b.pct >= 100 ? "Carica completa" : b.carica ? (b.minuti > 0 ? tempo(Double(b.minuti) * 60) : "In carica") : b.limitata ? "Ferma " + Limite.al(b.pct) : "Non si carica" : b.minuti > 0 ? tempo(Double(b.minuti) * 60) : "A batteria" }
    var sotto: String { let b = d.b; return b.scende.map { $0 > 0 ? "tra " + Limite.circa($0) : "poi resta lì" } ?? (b.attaccata ? b.carica && b.minuti > 0 ? "alla carica completa" : "con l'alimentatore" : b.minuti > 0 ? "rimaste" : "calcolo l'autonomia") }
    /// Col risparmio energetico è gialla, come l'icona della batteria di macOS: vale anche in carica e quando è quasi scarica.
    var colore: Color { d.b.risparmio ? giallo : d.b.attaccata ? .white : d.b.pct <= 10 ? rosso : d.b.pct <= 20 ? aranc : .white }
    var saluteColore: Color { d.b.salute?.normale == false ? aranc : tenue }
    var coda: String { "\(d.b.cicli) cicli · \(Int(d.b.gradi.rounded()))°" }
    var body: some View { if media { Quadro { HStack(spacing: 18) { VStack(alignment: .leading, spacing: 4) { Text("\(d.b.pct)%").font(.n(36, .bold)).foregroundStyle(colore); Text(titolo).font(.t(13, .semibold)).lineLimit(2); Text(sotto).font(.t(11)).foregroundStyle(tenue).lineLimit(2); Spacer(minLength: 0); if let s = d.b.salute { HStack(spacing: 4) { Sf(n: "heart.fill", d: 9.5, c: saluteColore); Text("Salute \(s.pct)%").font(.n(12)).foregroundStyle(saluteColore) }.frame(height: 14) }; Text(coda).font(.n(12)).foregroundStyle(tenue).frame(height: 14) }.frame(width: 96, alignment: .leading)
        VStack(alignment: .leading, spacing: 6) { curva; HStack(spacing: 6) { Sf(n: "bolt.fill", d: 11, c: tenue); Text(d.b.chi.isEmpty ? "Consumo del Mac" : d.b.chi + " consuma di più").font(.t(11.5)).lineLimit(1); Spacer(minLength: 0); Text("\(Int(d.b.watt.rounded())) W").font(.n(13)) }.frame(height: 16); TastoLimite() } } } }
        else { Quadro(w: 170) { VStack(alignment: .leading, spacing: 5) { HStack(alignment: .firstTextBaseline, spacing: 6) { Text("\(d.b.pct)%").font(.n(36, .bold)); Spacer(); if d.b.attaccata { Sf(n: "powerplug.fill", d: 14, c: .white) } }
            HStack(spacing: 2) { RoundedRectangle(cornerRadius: 6).strokeBorder(.white.opacity(0.35), lineWidth: 1.4).overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 3.5).fill(colore).frame(width: max(4, 126 * CGFloat(d.b.pct) / 100)).padding(3.5) }; Capsule().fill(.white.opacity(0.35)).frame(width: 3, height: 9) }.frame(height: 24)
            Spacer(minLength: 0); HStack(spacing: 3) { Text(titolo).font(.t(12, .semibold)).lineLimit(1).minimumScaleFactor(0.85); Spacer(minLength: 2); if let s = d.b.salute { Sf(n: "heart.fill", d: 9.5, c: saluteColore); Text("\(s.pct)%").font(.n(12)).foregroundStyle(saluteColore).fixedSize() } }; Text(sotto).font(.t(11)).foregroundStyle(tenue).lineLimit(1); if d.b.limite == nil { Text(coda).font(.n(12)).foregroundStyle(tenue) } else { TastoLimite(h: 22, corto: true).padding(.top, 1) } } } } }
    var curva: some View { let v = d.curva + [(t: d.ora, p: Double(d.b.pct))], a = v.first!.t, z = max(a + 60, v.last!.t); return VStack(alignment: .leading, spacing: 3) { Linea(v: v.map { $0.p / 100 }, c: colore, x: v.map { ($0.t - a) / (z - a) }); if z - a > 3600 { Text(Int(((z - a) / 3600).rounded()) == 1 ? "ultima ora" : "ultime \(Int(((z - a) / 3600).rounded())) ore").font(.t(10)).foregroundStyle(tenue) } } } }

// MARK: - App

/// Ogni riquadro è la finestra di uno strumento: se lo strumento non è installato, il riquadro non esiste (nemmeno nel menu).
enum Strumento: CaseIterable { case semaforo, risorse, rete, batteria
    var id: [String] { switch self { case .semaforo: return ["com.semaforo.semaforo-claude"]; case .risorse: return ["com.risorsemac.app"]; case .rete: return ["com.velocitarete.app"]; case .batteria: return ["com.tempobatteria.app"] } }
    var nome: String { switch self { case .semaforo: return "Semaforo Claude"; case .risorse: return "Risorse Mac"; case .rete: return "Velocità Rete"; case .batteria: return "Tempo Batteria" } }
    /// Solo per le prove: finge che ne manchi qualcuno.
    static let finti = ProcessInfo.processInfo.environment["RIQUADRI_SENZA"]?.components(separatedBy: ",") ?? []
    var installato: Bool { !Self.finti.contains(nome) && id.contains { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0).map { FileManager.default.fileExists(atPath: $0.path) && !$0.path.contains("/.Trash/") } ?? false } }
    var acceso: Bool { id.contains { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty } }
}
enum Tipo: String, CaseIterable { case claude, sessioni, pulizia, storico, risorse, rete, batteria
    var strumento: Strumento { switch self { case .risorse: return .risorse; case .rete: return .rete; case .batteria: return .batteria; default: return .semaforo } }
    var nome: String { ["claude": "Dashboard di Claude", "sessioni": "Sessioni", "pulizia": "Pulizia", "storico": "Storico", "risorse": "Risorse del Mac", "rete": "Internet", "batteria": "Batteria"][rawValue]! }
}
final class Riquadro: NSPanel { var tipo = Tipo.claude
    /// Si trascina da qualsiasi punto, anche partendo da un pulsante: dopo 4 punti il clic si annulla e si sposta il riquadro.
    var preso: (mouse: NSPoint, origine: NSPoint)?, sposta = false
    override func sendEvent(_ e: NSEvent) {
        let qui = convertPoint(toScreen: e.locationInWindow)
        switch e.type {
        case .leftMouseDown: preso = pref.bool(forKey: "fermi") ? nil : (qui, frame.origin); sposta = false
        case .leftMouseDragged:
            guard let p = preso else { break }
            if !sposta, hypot(qui.x - p.mouse.x, qui.y - p.mouse.y) < 4 { break }
            if !sposta { sposta = true; if let su = NSEvent.mouseEvent(with: .leftMouseUp, location: NSPoint(x: -500, y: -500), modifierFlags: [], timestamp: e.timestamp, windowNumber: windowNumber, context: nil, eventNumber: e.eventNumber, clickCount: 1, pressure: 0) { super.sendEvent(su) } }
            setFrameOrigin(NSPoint(x: p.origine.x + qui.x - p.mouse.x, y: p.origine.y + qui.y - p.mouse.y)); return
        case .leftMouseUp: preso = nil; if sposta { sposta = false; App.io.dentro(self); return }
        default: break
        }
        super.sendEvent(e)
    }
    override var canBecomeKey: Bool { false }; override var canBecomeMain: Bool { false } }
final class Ospite: NSHostingView<AnyView> { override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func menu(for e: NSEvent) -> NSMenu? { (window as? Riquadro).map { App.io.menu($0.tipo) } }
    override var mouseDownCanMoveWindow: Bool { true } }

@MainActor final class App: NSObject, NSApplicationDelegate {
    static let io = App(); var finestre: [Tipo: Riquadro] = [:], orologio: Timer?, spento = false
    var accesi: [Tipo] { get { (pref.stringArray(forKey: "accesi") ?? ["claude", "risorse", "rete"]).compactMap(Tipo.init) } set { pref.set(newValue.map { $0.rawValue }, forKey: "accesi") } }
    func applicationDidFinishLaunching(_ n: Notification) {
        if pref.bool(forKey: "login"), SMAppService.mainApp.status != .enabled { try? SMAppService.mainApp.register() }
        Dati.io.apriCurva(); Dati.io.segnaBatteria()
        if let s = IOPSNotificationCreateRunLoopSource({ _ in MainActor.assumeIsolated { Dati.io.segnaBatteria() } }, nil)?.takeRetainedValue() { CFRunLoopAddSource(CFRunLoopGetMain(), s, .defaultMode) }
        DistributedNotificationCenter.default().addObserver(forName: Limite.cambiato, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Dati.io.leggiLimite() } }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Dati.io.segnaBatteria() } }
        Iphone.io.osserva(); allinea()
        let nc = NSWorkspace.shared.notificationCenter
        for (k, s) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false)] { nc.addObserver(forName: k, object: nil, queue: .main) { _ in MainActor.assumeIsolated { App.io.spento = s; App.io.regola() } } }
        NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { App.io.regola() } }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { App.io.finestre.values.forEach { App.io.dentro($0) } } }
        if finestre.isEmpty, Strumento.allCases.allSatisfy({ !$0.installato }), Moto.prova == nil { nessuno(); NSApp.terminate(nil) }
        regola(); if Moto.prova != nil { print("riquadri:", finestre.keys.map { $0.rawValue }.sorted().joined(separator: " "), "| menu:", menu(.claude).items.map { $0.title }.filter { !$0.isEmpty }.joined(separator: ", ")); fflush(stdout) }
        if let dove = Moto.prova { var n = 0; let t = Timer(timeInterval: 8, repeats: true) { _ in MainActor.assumeIsolated { n += 1; App.io.scatta(dove, n); if n == 1 { App.io.premi(); App.io.trascina() }; if n == 2 { App.io.premiSessioni() }; if n == 3 { App.io.provaMisure() }; print("scatto \(n): animazioni \(Moto.fatte)"); fflush(stdout) } }; RunLoop.main.add(t, forMode: .common) }
    }
    /// Solo per le prove: trascina di (60, -40) partendo dal testo, dalla barra e da un pulsante; poi con la posizione bloccata.
    func trascina() { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { MainActor.assumeIsolated { guard let w = self.finestre[.claude] else { return }
        for (n, x, y, fermi) in [("testo", 200.0, 440.0, false), ("barra", 150, 300, false), ("pulsante", 182, 29, false), ("bloccato", 200, 440, true)] { pref.set(fermi, forKey: "fermi"); w.setFrameOrigin(NSPoint(x: 300, y: 200)); let a = w.frame.origin
            for (t, d) in [(NSEvent.EventType.leftMouseDown, 0.0), (.leftMouseDragged, 0.05), (.leftMouseDragged, 0.5), (.leftMouseDragged, 1), (.leftMouseUp, 1)] { let s = NSPoint(x: a.x + x + 60 * d, y: a.y + y - 40 * d)
                if let e = NSEvent.mouseEvent(with: t, location: w.convertPoint(fromScreen: s), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1) { w.sendEvent(e) } }
            print("trascina \(n): \(w.frame.minX - a.x), \(w.frame.minY - a.y)") }; pref.removeObject(forKey: "fermi"); fflush(stdout) } } }
    /// Solo per le prove: cambia misura a tutti, uno per volta, e controlla che nessuno ne copra un altro o esca dallo schermo.
    func provaMisure() {
        func ok() -> String { let v = Array(finestre); var male = 0, fuori = 0; for (i, a) in v.enumerated() { for b in v[(i + 1)...] where a.value.frame.insetBy(dx: 1, dy: 1).intersects(b.value.frame) { male += 1 }; if !NSScreen.screens.contains(where: { $0.visibleFrame.contains(a.value.frame) }) { fuori += 1 }; if a.value.frame.size != a.key.misura { fuori += 100 } }; return "sovrapposti \(male) fuori \(fuori)" }
        for insieme in [[Tipo.claude, .risorse, .rete], [.claude, .risorse, .rete, .batteria, .storico]] {
            for w in finestre.values { w.orderOut(nil) }; finestre = [:]; for t in Tipo.allCases { pref.removeObject(forKey: "misura." + t.rawValue); pref.removeObject(forKey: "posto." + t.rawValue) }; for t in insieme { mostra(t) }; print("misure \(insieme.count): partenza", ok())
            for g in [Taglia.piccola, .grande, .media, .piccola, .media, .grande] { for t in insieme { ridimensiona(t, g) }; print("  \(g.rawValue):", ok()) }
            for t in insieme { pref.set("piccola", forKey: "misura." + t.rawValue) }; ordina(); print("  tutti piccoli in ordine:", ok(), insieme.map { "\(Int(finestre[$0]!.frame.minX)),\(Int(finestre[$0]!.frame.maxY))" }) }
        for t in Tipo.allCases { print("menu:", menu(t).items.prefix(5).map { $0.title + ($0.state == .on ? " ✓" : "") }.joined(separator: " | ")) }; fflush(stdout) }
    func premiSessioni() { pref.set("media", forKey: "misura.sessioni"); mostra(.sessioni); guard let w = finestre[.sessioni] else { return }; print("sessioni media", w.frame.size); for x in [90.0, 270] { for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        if let e = NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: 29), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) } } } }
    /// Solo per le prove: clic finti sui tre pulsanti della dashboard.
    func premi() { guard let w = finestre[.claude] else { return }; for x in [70.0, 182, 294] { for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        if let e = NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: 29), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) } } } }
    /// Solo per le prove: i riquadri veri, coi livelli animati, salvati in immagini.
    func scatta(_ dove: String, _ n: Int) { for (t, w) in finestre { guard let v = w.contentView, let l = v.layer else { continue }; let b = v.bounds
        guard let c = CGContext(data: nil, width: Int(b.width * 2), height: Int(b.height * 2), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
        c.scaleBy(x: 2, y: 2); if v.isFlipped { c.translateBy(x: 0, y: b.height); c.scaleBy(x: 1, y: -1) }; l.render(in: c)
        if let g = c.makeImage() { try? NSBitmapImageRep(cgImage: g).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dove)/\(t.rawValue)-\(n).png")) } } }
    /// Riaprire l'app quando non c'è più niente sulla scrivania rimette la dashboard.
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows v: Bool) -> Bool { allinea(); if finestre.isEmpty { if let t = Tipo.allCases.first(where: { $0.strumento.installato }) { accendi(t) } else { nessuno() } }; return false }
    /// Compaiono solo i riquadri degli strumenti installati; se uno viene tolto o aggiunto, il suo riquadro va o viene.
    func allinea() { let ci = Set(Strumento.allCases.filter { $0.installato })
        for t in Tipo.allCases { if let w = finestre[t], !ci.contains(t.strumento) { w.orderOut(nil); finestre[t] = nil } else if finestre[t] == nil, accesi.contains(t), ci.contains(t.strumento) { mostra(t) } } }
    func nessuno() { let a = NSAlert(); a.messageText = "Nessun riquadro da mostrare"; a.informativeText = "I riquadri compaiono per gli strumenti installati: " + Strumento.allCases.map { $0.nome }.joined(separator: ", ") + ". Installane almeno uno e riapri Riquadri."; NSApp.activate(ignoringOtherApps: true); a.runModal() }
    var visti: Set<Tipo> { Moto.prova != nil ? Set(finestre.keys) : spento ? [] : Set(finestre.filter { $0.value.occlusionState.contains(.visible) }.keys) }
    /// Niente in vista = nessun giro. Quando si torna alla scrivania i numeri si rileggono subito.
    func regola() { avvisa()
        if visti.isEmpty { orologio?.invalidate(); orologio = nil; Iphone.io.riposa(); return }
        guard orologio == nil else { return }; allinea()
        let d = Dati.io; d.giri = 0; d.ora = Date().timeIntervalSince1970; d.giro(visti); d.giri = 1; d.giro(visti); d.giri = 0
        let t = Timer(timeInterval: 1, repeats: true) { _ in MainActor.assumeIsolated { Dati.io.giro(App.io.visti); App.io.avvisa() } }; t.tolerance = 0.2; RunLoop.main.add(t, forMode: .common); orologio = t
    }
    /// Il Semaforo prepara i dati solo finché i suoi riquadri si vedono.
    var detto = (si: false, alle: 0.0)
    func avvisa() { let si = visti.contains { $0.strumento == .semaforo }, t = ProcessInfo.processInfo.systemUptime; if si != detto.si || si && t - detto.alle > 30 { detto = (si, t); manda("vede=" + (si ? "1" : "0")) } }
    func mostra(_ t: Tipo) {
        finestre[t]?.orderOut(nil); let m = t.misura
        let w = Riquadro(contentRect: NSRect(origin: .zero, size: m), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.tipo = t; w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = true; w.isReleasedWhenClosed = false; w.hidesOnDeactivate = false; w.isMovableByWindowBackground = false; w.animationBehavior = .none
        w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1); w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        w.appearance = NSAppearance(named: .darkAqua); w.contentView = Ospite(rootView: t.vista); w.setContentSize(m)
        if let p = pref.array(forKey: "posto." + t.rawValue) as? [Double], p.count == 2 { w.setFrameTopLeftPoint(NSPoint(x: p[0], y: p[1])) } else { w.setFrameTopLeftPoint(posto(m)) }
        dentro(w); finestre[t] = w; w.orderFront(nil)
        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: w, queue: .main) { [weak w] _ in MainActor.assumeIsolated { if let w { pref.set([Double(w.frame.minX), Double(w.frame.maxY)], forKey: "posto." + w.tipo.rawValue) } } }
    }
    /// Il primo posto libero, dall'alto a sinistra, a colonne.
    func posto(_ m: NSSize) -> NSPoint {
        let s = (NSScreen.screens.first ?? NSScreen.main!).visibleFrame.insetBy(dx: 20, dy: 20), altri = finestre.values.map { $0.frame.insetBy(dx: -23, dy: -23) }
        var x = s.minX; while x + m.width <= s.maxX { var y = s.maxY; while y - m.height >= s.minY { let r = NSRect(x: x, y: y - m.height, width: m.width, height: m.height); if let o = altri.first(where: { $0.intersects(r) }) { y = o.minY - 1 } else { return NSPoint(x: x, y: y) } }; x += 194 }
        return NSPoint(x: s.minX, y: s.maxY)
    }
    func dentro(_ w: NSWindow) { guard !NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: -8, dy: -8).contains(w.frame) }), let s = (w.screen ?? NSScreen.main)?.visibleFrame else { return }
        w.setFrameOrigin(NSPoint(x: min(max(w.frame.minX, s.minX + 8), s.maxX - w.frame.width - 8), y: min(max(w.frame.minY, s.minY + 8), s.maxY - w.frame.height - 8))) }
    func accendi(_ t: Tipo) { if !accesi.contains(t) { accesi.append(t) }; mostra(t); regola() }
    func menu(_ t: Tipo) -> NSMenu {
        let m = NSMenu(); func v(_ n: String, _ s: Selector, _ o: Any? = nil, _ on: Bool = false) { let i = NSMenuItem(title: n, action: s, keyEquivalent: ""); i.target = self; i.representedObject = o; i.state = on ? .on : .off; m.addItem(i) }
        m.addItem(.sectionHeader(title: "Dimensione: " + t.nome)); for g in Taglia.allCases { v(g.nome, #selector(taglia), [t.rawValue, g.rawValue], t.taglia == g) }
        let tutti = NSMenuItem(title: "Tutti i riquadri", action: nil, keyEquivalent: ""), s = NSMenu(); for g in Taglia.allCases { let i = NSMenuItem(title: g.nome, action: #selector(taglia), keyEquivalent: ""); i.target = self; i.representedObject = ["", g.rawValue]; i.state = finestre.keys.allSatisfy { $0.taglia == g } ? .on : .off; s.addItem(i) }; tutti.submenu = s; m.addItem(tutti); m.addItem(.separator())
        m.addItem(.sectionHeader(title: "Riquadri sulla scrivania")); allinea(); for x in Tipo.allCases where x.strumento.installato { v(x.nome, #selector(cambia), x.rawValue, finestre[x] != nil) }
        m.addItem(.separator()); v("Blocca la posizione", #selector(blocca), nil, pref.bool(forKey: "fermi")); v("Rimetti in ordine", #selector(ordina)); v("Apri all'accensione del Mac", #selector(login), nil, SMAppService.mainApp.status == .enabled); m.addItem(.separator()); v("Chiudi i riquadri", #selector(esci)); return m
    }
    @objc func taglia(_ i: NSMenuItem) { guard let v = i.representedObject as? [String], let g = Taglia(rawValue: v[1]) else { return }
        if let t = Tipo(rawValue: v[0]) { ridimensiona(t, g) } else { for t in Tipo.allCases where t.strumento.installato { pref.set(g.rawValue, forKey: "misura." + t.rawValue) }; ordina() } }
    /// Cambia misura restando fermo in alto a sinistra; se così coprirebbe un altro riquadro, si sposta nel posto libero più vicino.
    func ridimensiona(_ t: Tipo, _ g: Taglia) {
        let prima = finestre[t]?.frame; pref.set(g.rawValue, forKey: "misura." + t.rawValue); mostra(t)
        if let w = finestre[t], let p = prima { let m = w.frame.size; w.setFrameTopLeftPoint(vicino(m, NSPoint(x: p.minX, y: p.maxY), finestre.filter { $0.key != t }.values.map { $0.frame }, (w.screen ?? NSScreen.main)?.visibleFrame)) }
        regola() }
    func vicino(_ m: NSSize, _ p: NSPoint, _ altri: [NSRect], _ schermo: NSRect?) -> NSPoint {
        guard let s = schermo?.insetBy(dx: 8, dy: 8) else { return p }
        func va(_ q: NSPoint) -> Bool { let r = NSRect(x: q.x, y: q.y - m.height, width: m.width, height: m.height); return s.contains(r) && !altri.contains { $0.intersects(r) } }
        let bordo = NSPoint(x: min(max(p.x, s.minX), s.maxX - m.width), y: max(min(p.y, s.maxY), s.minY + m.height)); if va(bordo) { return bordo }
        let xs = [bordo.x, s.minX + 12] + altri.flatMap { [$0.minX, $0.maxX + 24, $0.minX - 24 - m.width] }, ys = [bordo.y, s.maxY - 12] + altri.flatMap { [$0.maxY, $0.minY - 24, $0.maxY + 24 + m.height] }
        return xs.flatMap { x in ys.map { NSPoint(x: x, y: $0) } }.filter(va).min { hypot($0.x - p.x, $0.y - p.y) < hypot($1.x - p.x, $1.y - p.y) } ?? bordo }
    @objc func cambia(_ i: NSMenuItem) { guard let k = i.representedObject as? String, let t = Tipo(rawValue: k) else { return }; if let w = finestre[t] { w.orderOut(nil); finestre[t] = nil; accesi.removeAll { $0 == t }; regola() } else { accendi(t) } }
    @objc func blocca() { let f = !pref.bool(forKey: "fermi"); pref.set(f, forKey: "fermi") }
    @objc func ordina() { let v = Tipo.allCases.filter { finestre[$0] != nil }; for t in v { pref.removeObject(forKey: "posto." + t.rawValue); finestre[t]?.orderOut(nil); finestre[t] = nil }; for t in v { mostra(t) }; regola() }
    @objc func login() { let su = SMAppService.mainApp.status != .enabled; pref.set(su, forKey: "login"); if su { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() } }
    @objc func esci() { NSApp.terminate(nil) }
}

@main struct Avvio { @MainActor static func main() {
    let a = CommandLine.arguments, app = NSApplication.shared
    if CommandLine.arguments.contains("--luci") { provaLuci(); exit(0) }
    if a.count >= 3, a[1] == "--foto" { Foto.fai(a[2], a.count > 3 ? a[3] : nil); exit(0) }
    app.setActivationPolicy(.accessory); app.delegate = App.io; app.run()
} }

/// Per i controlli: tutti i riquadri con i dati veri di questo momento, in un'immagine.
@MainActor enum Foto {
    static func fai(_ dove: String, _ dati: String?) {
        Moto.foto = true; let d = Dati.io; d.apriCurva(); if let dati, let x = FileManager.default.contents(atPath: dati), let c = Claude(x) { d.c = c } else { d.claude() }
        d.storico(); d.risorse(); d.leggiRete(); d.batteria(); d.b.limite = Limite.leggi(); Salute.aggiorna { s in MainActor.assumeIsolated { Dati.io.b.salute = s } }; RunLoop.main.run(until: Date().addingTimeInterval(1.5)); d.consumatori.segna()
        for _ in 0..<14 { usleep(500_000); d.risorse(); d.leggiRete() }; d.batteria(); if let v = d.consumatori.prima() { d.b.chi = v.nome }; d.ora = Date().timeIntervalSince1970
        func s<V: View>(_ n: String, _ v: V) { let r = ImageRenderer(content: v.padding(28).background(LinearGradient(colors: [Color(red: 0.13, green: 0.17, blue: 0.27), Color(red: 0.27, green: 0.2, blue: 0.33), Color(red: 0.42, green: 0.27, blue: 0.3)], startPoint: .topLeading, endPoint: .bottomTrailing)).environment(\.colorScheme, .dark)); r.scale = 2
            if let g = r.cgImage { try? NSBitmapImageRep(cgImage: g).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dove + "/" + n + ".png")) } }
        s("riquadri-1", HStack(alignment: .top, spacing: 20) { Dash(); VStack(alignment: .leading, spacing: 20) { Risorse(); Rete() }; VStack(alignment: .leading, spacing: 20) { DashMedia(); HStack(spacing: 20) { DashPiccola(); Batteria() } } })
        s("riquadri-2", HStack(alignment: .top, spacing: 20) { Sessioni(); Storico(); VStack(spacing: 20) { Pulizia(); Batteria(media: true) } })
        for (n, v) in [("misure-1", [Tipo.sessioni, .pulizia, .storico]), ("misure-2", [.risorse, .rete, .batteria])] { s(n, HStack(alignment: .top, spacing: 48) { ForEach(v, id: \.self) { t in HStack(alignment: .top, spacing: 24) { t.vista(.grande); VStack(alignment: .leading, spacing: 24) { t.vista(.media); t.vista(.piccola) } } } }) }
        do { let t = d.b; func r(_ q: Int?, _ risp: Bool) -> some View { d.b.limite = q; d.b.risparmio = risp; if CommandLine.arguments.contains("piena") { d.b.pct = 100; d.b.attaccata = true; d.b.piena = true; d.b.salute = Salute(pct: 100, normale: false) }; let i = [Taglia.grande, .media, .piccola].map { g in let r = ImageRenderer(content: Tipo.batteria.vista(g).environment(\.colorScheme, .dark)); r.scale = 2; return NSImage(cgImage: r.cgImage!, size: NSSize(width: r.cgImage!.width / 2, height: r.cgImage!.height / 2)) }; return HStack(alignment: .top, spacing: 20) { Image(nsImage: i[0]); VStack(alignment: .leading, spacing: 24) { Image(nsImage: i[1]); Image(nsImage: i[2]) } } }
            let a = r(80, false), b = r(100, false); s("limite", HStack(alignment: .top, spacing: 56) { a; b }); d.b = t }
        do { let nomi = ["Leggere il copione", "Sincronizzare le camere", "Montare la prima bozza", "Correggere i livelli dell'audio della seconda camera", "Mettere i titoli", "Esportare", "Controllare l'export", "Preparare i capitoli", "Caricare sul Drive"], t0 = Date().timeIntervalSince1970, tieni = d.c
            func finti(_ n: Int, _ k: Int) { d.stepLetti = (0..<n).map { StepLetto(t: nomi[$0 % nomi.count], stato: $0 < k ? "completed" : $0 == k ? "in_progress" : "pending", dal: $0 < k ? t0 - 4000 : $0 == k ? t0 - 60 : nil, fatto: $0 < k ? t0 - 3900 : nil) }; d.c.piano = Opera(id: -1, t: nomi[k % nomi.count], f: (Double(k) + 0.46) / Double(n)); d.c.passo = k + 1; d.c.passi = n; d.c.azione = nomi[k % nomi.count] }
            for (n, k, lav) in [(3, 1, false), (6, 3, false), (14, 8, false), (5, 2, true), (30, 17, true)] { finti(n, k); d.c.lavori = lav ? tieni.lavori : []; s("step-\(n)", HStack(alignment: .top, spacing: 24) { Dash(); DashMedia() }) }
            d.c = tieni; d.stepLetti = []
            for n in 2...40 { for posti in [4, 6] { for k in 0..<n { finti(n, k); let r = righeStep(d.step, posti); if r.count != min(n, posti) || r.filter({ $0.inCorso }).count != 1 { print("SBAGLIATO", n, posti, k, r.count) } } } }; d.c = tieni; d.stepLetti = [] }
        if d.c.altre.count > 1 { let o = d.ora; for k in 0..<3 { d.ora = (o / Claude.giro / Double(d.c.altre.count + 1)).rounded(.down) * Claude.giro * Double(d.c.altre.count + 1) + Double(k) * Claude.giro; s("turno-\(k)", DashMedia()) }; d.ora = o }
        let ve = d.c.icone; for n in [3, 6, 10, 17] { if ve.count >= 17 { d.c.icone = Array(ve.prefix(n)); s("icone-\(n)", HStack(alignment: .top, spacing: 20) { Dash(); DashMedia() }) } }; d.c.icone = ve
        func onda(_ b: Double, _ a: Double, _ f: Double) -> [Double] { (0..<60).map { let x = Double($0); return max(0, b + a * (0.5 * sin(x * 0.37 + f) + 0.32 * sin(x * 0.93 + f * 2.3) + 0.18 * sin(x * 2.1 + f))) } }
        let vero = d.linee, g = onda(5e6, 4.5e6, 1.2), su = onda(1.2e6, 1.1e6, 4), finto = Traffico(giu: g.last!, su: su.last!, g: g, s: su), ora = d.ora; var c = [Rete]()
        for (n, l, t) in [("wifi", Linea4G(), vero), ("hotspot", Linea4G(hotspot: true, tipo: "5G", tacche: 3, operatore: "ho.", batteria: 64, usati: 1.24e9, dal: ora - 5400), finto), ("roaming", Linea4G(hotspot: true, tipo: "4G", tacche: 2, operatore: "Orange", batteria: 17, roaming: true, usati: 3.4e8, dal: ora - 1800), finto), ("campo", Linea4G(hotspot: true, operatore: "ho.", batteria: 58, inCarica: true, senzaCampo: true, usati: 1.3e9, dal: ora - 7200), Traffico(g: g.map { _ in 0 }, s: g.map { _ in 0 })), ("senza", Linea4G(inRete: false), Traffico(g: g.map { _ in 0 }, s: g.map { _ in 0 }))] { d.connessione = l; d.linee = t; s("rete-" + n, Rete()); if n != "wifi" { s("misure-rete-" + n, HStack(alignment: .top, spacing: 24) { ReteGrande(); VStack(alignment: .leading, spacing: 24) { Rete(); RetePiccola() } }) }; c.append(Rete()) }
        print("cpu \(d.mac.cpu) gradi \(d.mac.gCpu) ram \(d.mac.ram / 1e9) rete \(d.giu) \(d.su) batt \(d.b) fatti \(d.fatti.count)")
    }
}
