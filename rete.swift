// Hotspot dell'iPhone: le stesse letture di Velocità Rete. Si ascolta solo se il riquadro si vede e il Mac è collegato a un iPhone.
import Cocoa
import SwiftUI
import SystemConfiguration
import IOKit

/// Internet passa dall'iPhone? (gli iPhone danno sempre 172.20.10.1 come indirizzo del router)
func viaHotspot() -> Bool {
    guard let d = SCDynamicStoreCopyValue(nil, "State:/Network/Global/IPv4" as CFString) as? [String: Any] else { return false }
    return d["Router"] as? String == "172.20.10.1"
}
/// Il Mac è collegato a una rete qualsiasi (Wi-Fi, cavo, iPhone)?
func connesso() -> Bool {
    ["State:/Network/Global/IPv4", "State:/Network/Global/IPv6"].contains { SCDynamicStoreCopyValue(nil, $0 as CFString) != nil }
}
/// Il mio indirizzo sull'hotspot, anche se intanto è attaccato il cavo. nil = non sono collegato a un iPhone.
func indirizzoHotspot() -> String? {
    var p: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&p) == 0 else { return nil }; defer { freeifaddrs(p) }
    var i = p
    while let x = i {
        i = x.pointee.ifa_next
        guard let a = x.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET), String(cString: x.pointee.ifa_name).hasPrefix("en") else { continue }
        var h = [CChar](repeating: 0, count: 64)
        if getnameinfo(a, socklen_t(a.pointee.sa_len), &h, 64, nil, 0, NI_NUMERICHOST) == 0 { let s = String(cString: h); if s.hasPrefix("172.20.10.") { return s } }
    }
    return nil
}
/// Codici del sistema (dalla descrizione di SFRemoteHotspotDevice).
let tipiRete = [1: "2G", 2: "GPRS", 3: "EDGE", 4: "3G", 5: "3G", 6: "4G", 7: "LTE", 8: "5G"]

/// Ascolta via Bluetooth il segnale e il tipo di rete che l'iPhone annuncia, come fa il menu Wi-Fi. Non accende né collega niente.
final class AscoltoIPhone: NSObject {
    var sessione: NSObject?, novita: ((_ tipo: String, _ tacche: Int, _ batteria: Int) -> Void)?
    func parti() {
        guard sessione == nil, dlopen("/System/Library/PrivateFrameworks/Sharing.framework/Sharing", RTLD_NOW) != nil,
              let c = NSClassFromString("SFRemoteHotspotSession") as? NSObject.Type else { return }
        let s = c.init(); guard s.responds(to: Selector(("startBrowsing"))), s.responds(to: Selector(("setDelegate:"))) else { return }
        s.perform(Selector(("setDelegate:")), with: self); s.perform(Selector(("startBrowsing"))); sessione = s
    }
    func ferma() { sessione?.perform(Selector(("stopBrowsing"))); sessione = nil }
    @objc(session:updatedFoundDevices:) func trovati(_ s: AnyObject, _ d: AnyObject) {
        let l = (d as? [NSObject]) ?? (d as? NSSet)?.allObjects as? [NSObject] ?? []
        func n(_ o: NSObject, _ k: String) -> Int { o.responds(to: Selector((k))) ? (o.value(forKey: k) as? NSNumber)?.intValue ?? 0 : 0 }
        // di solito ce n'è uno solo; se sono di più prendo quello che ha rete
        guard let i = l.max(by: { (n($0, "networkType") > 0 ? 10 : 0) + n($0, "signalStrength") < (n($1, "networkType") > 0 ? 10 : 0) + n($1, "signalStrength") }) else { return }
        let t = tipiRete[n(i, "networkType")] ?? "", k = n(i, "signalStrength"), b = n(i, "batteryLife")
        DispatchQueue.main.async { self.novita?(t, k, b) }
    }
}
/// iPhone attaccato al Mac col cavo USB: allora è in carica.
func iPhoneColCavo() -> Bool {
    var it: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"), &it) == KERN_SUCCESS else { return false }
    defer { IOObjectRelease(it) }
    while case let d = IOIteratorNext(it), d != 0 {
        defer { IOObjectRelease(d) }
        if let n = IORegistryEntryCreateCFProperty(d, "USB Product Name" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String, n.contains("iPhone") { return true }
    }
    return false
}
/// L'iPhone comunica al Mac solo la percentuale, non se è in carica: lo deduco se la percentuale sale (vale 20 minuti, o finché scende).
struct Carica {
    var ultima = 0, salitaAlle: Double?
    mutating func leggi(_ b: Int, _ t: Double) { if ultima > 0, b > ultima { salitaAlle = t } else if b < ultima { salitaAlle = nil }; if b > 0 { ultima = b } }
    func inCarica(_ t: Double, cavo: Bool) -> Bool { cavo || (salitaAlle.map { t - $0 < 1200 } ?? false) }
}
func dig(_ a: [String]) -> String {
    let p = Process(), o = Pipe(); p.executableURL = URL(fileURLWithPath: "/usr/bin/dig")
    p.arguments = ["+short", "+time=3", "+tries=2"] + a; p.standardOutput = o; p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return "" }
    let d = o.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    return String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}
let noti = ["3269": "TIM", "16232": "TIM", "30722": "Vodafone", "1267": "W3", "24608": "W3", "29447": "iliad", "12874": "Fastweb"]
func nomeOperatore(_ asn: String, _ esteso: String) -> String {
    if let n = noti[asn] { return n }
    let e = esteso.lowercased()
    for (k, v) in [("iliad", "iliad"), ("telecom italia", "TIM"), ("vodafone", "Vodafone"), ("wind", "W3"), ("fastweb", "Fastweb")] where e.contains(k) { return v }
    let nome = esteso.components(separatedBy: " - ").last?.components(separatedBy: ",").first ?? ""
    return String(nome.prefix(9)).trimmingCharacters(in: .whitespaces)
}
/// L'operatore si ricava da chi possiede l'indirizzo Internet: due domande DNS, al collegamento, ogni 5 minuti e quando cambia il tipo di rete.
func cercaOperatore() -> (nome: String, paese: String) {
    // la domanda deve uscire dall'hotspot, non dal cavo
    let ip = dig((indirizzoHotspot().map { ["-b", $0] } ?? []) + ["myip.opendns.com", "@resolver1.opendns.com"]).split(separator: ".").map(String.init)
    guard ip.count == 4, ip.allSatisfy({ Int($0) != nil }) else { return ("", "") }
    let a = dig(["TXT", ip.reversed().joined(separator: ".") + ".origin.asn.cymru.com"]).replacingOccurrences(of: "\"", with: "")
    guard let asn = a.split(whereSeparator: { $0 == " " || $0 == "|" }).first.map(String.init), Int(asn) != nil else { return ("", "") }
    let d = dig(["TXT", "AS\(asn).asn.cymru.com"]).replacingOccurrences(of: "\"", with: "")
    let c = a.components(separatedBy: " | "), paese = noti[asn] != nil ? "IT" : c.count > 2 ? c[2] : ""
    return (nomeOperatore(asn, d.components(separatedBy: " | ").last ?? ""), paese)
}

/// Paese in cui si trova il Mac, dal fuso orario (che macOS imposta da solo in base alla posizione). nil = non si sa.
func paeseDalFuso(_ fuso: String) -> String? {
    guard let t = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8) else { return nil }
    return t.components(separatedBy: "\n").first { !$0.hasPrefix("#") && $0.components(separatedBy: "\t").dropFirst(2).first == fuso }.map { String($0.prefix(2)) }
}
/// L'iPhone non dice al Mac se è in roaming: lo deduco. Le SIM sono italiane, quindi è roaming se sono all'estero,
/// o se l'indirizzo Internet è di una rete straniera.
func inRoaming(paeseMac: String?, paeseRete: String) -> Bool {
    if let m = paeseMac, !["IT", "SM", "VA"].contains(m) { return true }
    return !paeseRete.isEmpty && !["IT", "SM", "VA"].contains(paeseRete)
}

/// Come va la connessione in questo momento. macOS avvisa da solo quando cambia: nessun controllo a tempo.
struct Linea4G: Equatable { var inRete = true, hotspot = false, tipo = "", tacche = 0, operatore = "", batteria = 0, inCarica = false, roaming = false, senzaCampo = false, usati = 0.0, dal = 0.0 }
@MainActor final class Iphone {
    static let io = Iphone(); var ascolto = AscoltoIPhone(), carica = Carica(), perso: Double?, ascoltato = -999.0, cercato = -999.0, paese = "", prima: [String: (giu: UInt64, su: UInt64)] = [:], store: SCDynamicStore?, conta: Timer?
    var l: Linea4G { get { Dati.io.connessione } set { if newValue != Dati.io.connessione { Dati.io.connessione = newValue } } }
    func osserva() {
        store = SCDynamicStoreCreate(nil, "Riquadri" as CFString, { _, _, _ in MainActor.assumeIsolated { Iphone.io.guarda() } }, nil); guard let store else { return }
        SCDynamicStoreSetNotificationKeys(store, ["State:/Network/Global/IPv4", "State:/Network/Global/IPv6"] as CFArray, nil); SCDynamicStoreSetDispatchQueue(store, .main); guarda()
        ascolto.novita = { t, k, b in MainActor.assumeIsolated { Iphone.io.novita(t, k, b) } }
    }
    func guarda() {
        var x = l; x.inRete = connesso(); let h = viaHotspot()
        if h != x.hotspot { x = Linea4G(inRete: x.inRete, hotspot: h, dal: Date().timeIntervalSince1970); perso = nil; carica = Carica(); ascoltato = -999; cercato = -999; paese = ""; prima = contatori(); if !h { ascolto.ferma() }
            conta?.invalidate(); conta = nil; if h { let t = Timer(timeInterval: 60, repeats: true) { _ in MainActor.assumeIsolated { Iphone.io.usati() } }; t.tolerance = 20; RunLoop.main.add(t, forMode: .common); conta = t } }
        l = x
    }
    /// I giga dell'iPhone si contano anche a riquadro coperto: una lettura al minuto, solo con l'hotspot.
    func usati() { guard l.hotspot else { return }; let n = contatori(); l.usati += differenza(prima, n, 120).reduce(0, +); prima = n }
    func novita(_ t: String, _ k: Int, _ b: Int) {
        guard l.hotspot else { return }; let ora = ProcessInfo.processInfo.systemUptime; var x = l
        if t.isEmpty, k == 0, b > 0 { if perso == nil { perso = ora } } else { perso = nil; if !t.isEmpty { if t != x.tipo, !x.tipo.isEmpty { cercato = -999 }; x.tipo = t } }
        carica.leggi(b, ora); x.inCarica = carica.inCarica(ora, cavo: iPhoneColCavo()); x.tacche = k; x.batteria = b; x.senzaCampo = perso.map { ora - $0 >= 5 } ?? false; l = x
    }
    /// A ogni giro del riquadro: ascolta l'iPhone 12 secondi al minuto, l'operatore ogni 5 minuti.
    func giro() {
        guard l.hotspot else { return }; let t = ProcessInfo.processInfo.systemUptime; usati(); if let perso, t - perso >= 5, !l.senzaCampo { l.senzaCampo = true }
        if t - ascoltato >= 60 { ascoltato = t; ascolto.parti() } else if t - ascoltato >= 12 { ascolto.ferma() }
        if t - cercato >= (l.operatore.isEmpty ? 30 : 300) { cercato = t
            DispatchQueue.global(qos: .utility).async { let o = cercaOperatore(); let r = inRoaming(paeseMac: paeseDalFuso(TimeZone.autoupdatingCurrent.identifier), paeseRete: o.paese)
                DispatchQueue.main.async { MainActor.assumeIsolated { let i = Iphone.io; guard i.l.hotspot, !o.nome.isEmpty else { return }; i.l.operatore = o.nome == "Vodafone" && pref.bool(forKey: "ho") ? "ho." : o.nome; i.l.roaming = r } } } }
    }
    func riposa() { ascolto.ferma() }
}
/// macOS dà alle app contatori che ripartono da zero ogni 4 GB: la differenza va presa "a giro".
func differenza(_ p: [String: (giu: UInt64, su: UInt64)], _ n: [String: (giu: UInt64, su: UInt64)], _ dt: Double) -> [Double] {
    var g = 0.0, s = 0.0; for (k, v) in n { guard let q = p[k] else { continue }; let a = Double((v.giu &- q.giu) & 0xFFFF_FFFF), b = Double((v.su &- q.su) & 0xFFFF_FFFF); if a / dt < 1.3e9, b / dt < 1.3e9 { g += a; s += b } }; return [g, s] }

struct Tacche: View { let n: Int, c: Color; var body: some View { HStack(alignment: .bottom, spacing: 1.8) { ForEach(0..<4, id: \.self) { i in RoundedRectangle(cornerRadius: 1.2).fill(c.opacity(i < n ? 1 : 0.28)).frame(width: 3.1, height: [4, 6.3, 9, 11.8][i]) } } } }
struct Rete: View { let d = Dati.io; @ObservedObject var k0 = Dati.io.kRete
    var body: some View { let l = d.connessione, m = max(1e5, (d.storiaGiu + d.storiaSu).max() ?? 1) * 1.08; Quadro { VStack(alignment: .leading, spacing: 8) {
        Self.testa(l)
        HStack(alignment: .firstTextBaseline, spacing: 22) { v("arrow.down", d.giu, aranc); v("arrow.up", d.su, verde) }.opacity(l.inRete ? 1 : 0.35)
        ZStack { Linea(v: d.storiaGiu.map { $0 / m }, c: aranc, giro: d.linee.giro); Linea(v: d.storiaSu.map { $0 / m }, c: verde, giro: d.linee.giro) }.frame(maxHeight: .infinity)
        if l.hotspot { Self.piede(l) } } } }
    static func testa(_ l: Linea4G) -> some View {
        HStack(spacing: 7) { Group { if l.hotspot { Sf(n: "personalhotspot", d: 13.5, c: .white) } else { Sf(n: l.inRete ? "network" : "wifi.slash", d: 14, c: l.inRete ? .white : rosso) } }.frame(width: 18, height: 16); Text(!l.inRete ? "Nessuna connessione" : l.hotspot ? "Hotspot iPhone" : "Internet").font(.t(13, .semibold)); Spacer()
            if l.hotspot { if l.senzaCampo { Text("senza campo").font(.n(12.5)).foregroundStyle(giallo) } else { if l.roaming { Text("Roaming").font(.n(12.5)).foregroundStyle(giallo) }; if l.tacche > 0 { Tacche(n: l.tacche, c: l.roaming ? giallo : .white) }; if !l.tipo.isEmpty { Text(l.tipo).font(.n(13, .bold)) }; Text(l.operatore.isEmpty && l.tipo.isEmpty ? "leggo la rete" : l.operatore).font(.n(12.5, .medium)).foregroundStyle(tenue) } } else if l.inRete { Text("ultimi 2 minuti").font(.n(12, .medium)).foregroundStyle(tenue) } }.frame(height: 16) }
    static func piede(_ l: Linea4G) -> some View { HStack(spacing: 5) { Text(gb(l.usati)).font(.n(13)); Text("usati dalle " + oraMin.string(from: Date(timeIntervalSince1970: l.dal))).font(.t(11.5)).foregroundStyle(tenue); Spacer(); if l.batteria > 0 { let c = l.inCarica || l.batteria > 20 ? Color.white : l.batteria > 10 ? aranc : rosso
            Text("iPhone").font(.t(11.5)).foregroundStyle(tenue); if l.inCarica { Sf(n: "bolt.fill", d: 9.5, c: .white) }; Text("\(l.batteria)%").font(.n(13)).foregroundStyle(c) } }.frame(height: 14) }
    func v(_ i: String, _ b: Double, _ c: Color) -> some View { HStack(alignment: .firstTextBaseline, spacing: 5) { Sf(n: i, d: 14, c: c); Text(b >= 1e8 ? "\(Int(b / 1e6))" : b >= 1e6 ? due(b / 1e6) : "\(Int(b / 1e3))").font(.n(27, .bold)); Text(b >= 1e6 ? "MB/s" : "KB/s").font(.n(12, .medium)).foregroundStyle(tenue) }.frame(width: 118, alignment: .leading) } }
