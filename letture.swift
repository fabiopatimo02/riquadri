// Letture del Mac: le stesse di Risorse Mac, Velocità Rete e Tempo Batteria. Solo contatori del sistema.
import Cocoa
import IOKit
import IOKit.ps
import Darwin

let pagina = Double(vm_kernel_page_size)
let ramTotale = Double(ProcessInfo.processInfo.physicalMemory)

func tacche() -> (attive: UInt32, tutte: UInt32) {
    var i = host_cpu_load_info(), n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
    let ok = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(porta, HOST_CPU_LOAD_INFO, $0, &n) } }
    guard ok == KERN_SUCCESS else { return (0, 0) }
    let a = i.cpu_ticks.0 &+ i.cpu_ticks.1 &+ i.cpu_ticks.3; return (a, a &+ i.cpu_ticks.2)      // 2 = a riposo
}
let porta = mach_host_self()

/// RAM usata come la conta Monitoraggio Attività (app + di sistema + compressa), e pagine scambiate con l'SSD dall'accensione.
func memoria() -> (usata: Double, versoSSD: Double, versoRAM: Double) {
    var m = vm_statistics64(), n = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
    let ok = withUnsafeMutablePointer(to: &m) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics64(porta, HOST_VM_INFO64, $0, &n) } }
    guard ok == KERN_SUCCESS else { return (0, 0, 0) }
    let p = Double(m.internal_page_count) - Double(m.purgeable_count) + Double(m.wire_count) + Double(m.compressor_page_count)
    return (p * pagina, Double(m.swapouts) * pagina, Double(m.swapins) * pagina)
}
func scambioUsato() -> Double { var s = xsw_usage(), n = MemoryLayout<xsw_usage>.size; return sysctlbyname("vm.swapusage", &s, &n, nil, 0) == 0 ? Double(s.xsu_used) : 0 }

let schedaGrafica: io_service_t = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
func gpu() -> Double? {
    guard schedaGrafica != 0, let o = IORegistryEntryCreateCFProperty(schedaGrafica, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] else { return nil }
    return (o["Device Utilization %"] as? NSNumber).map { min(1, $0.doubleValue / 100) }
}

/// Il disco fisico su cui sta macOS: si risale dal volume al suo SSD.
let ssdInterno: io_service_t = {
    var s = statfs(); guard statfs("/System/Volumes/Data", &s) == 0 else { return 0 }
    let dev = withUnsafeBytes(of: s.f_mntfromname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }.replacingOccurrences(of: "/dev/", with: "")
    guard let m = IOBSDNameMatching(kIOMainPortDefault, 0, dev) else { return 0 }
    let v = IOServiceGetMatchingService(kIOMainPortDefault, m); guard v != 0 else { return 0 }
    defer { IOObjectRelease(v) }
    var it: io_iterator_t = 0
    guard IORegistryEntryCreateIterator(v, kIOServicePlane, IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents), &it) == KERN_SUCCESS else { return 0 }
    defer { IOObjectRelease(it) }
    while case let o = IOIteratorNext(it), o != 0 { if IOObjectConformsTo(o, "IOBlockStorageDriver") != 0 { return o }; IOObjectRelease(o) }
    return 0
}()
func passatiSSD() -> (letti: Double, scritti: Double)? {
    guard ssdInterno != 0, let o = IORegistryEntryCreateCFProperty(ssdInterno, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] else { return nil }
    func v(_ k: String) -> Double { (o[k] as? NSNumber)?.doubleValue ?? 0 }
    return (v("Bytes (Read)"), v("Bytes (Write)"))
}
func spazio() -> (libero: Double, totale: Double) {
    var s = statfs(); guard statfs("/System/Volumes/Data", &s) == 0 else { return (0, 1) }
    return (Double(s.f_bavail) * Double(s.f_bsize), max(1, Double(s.f_blocks) * Double(s.f_bsize)))
}

/// Byte ricevuti e inviati dalle schede di rete vere (Wi-Fi, cavo, telefono). Niente VPN o rete interna: conterebbero doppio.
var nomiSchede: [UInt16: String] = [:]
func contatori() -> [String: (giu: UInt64, su: UInt64)] {
    var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0], n = 0
    guard sysctl(&mib, 6, nil, &n, nil, 0) == 0, n > 0 else { return [:] }
    var buf = [UInt8](repeating: 0, count: n + 2048); n = buf.count
    guard sysctl(&mib, 6, &buf, &n, nil, 0) == 0 else { return [:] }
    var out: [String: (UInt64, UInt64)] = [:], i = 0
    buf.withUnsafeBytes { p in
        while i + MemoryLayout<if_msghdr>.size <= n {
            let h = p.loadUnaligned(fromByteOffset: i, as: if_msghdr.self)
            if h.ifm_msglen == 0 { break }
            if Int32(h.ifm_type) == RTM_IFINFO2, i + MemoryLayout<if_msghdr2>.size <= n {
                let m = p.loadUnaligned(fromByteOffset: i, as: if_msghdr2.self)
                // il nome di una scheda non cambia: chiederlo ogni volta era la parte più pesante
                if nomiSchede[m.ifm_index] == nil {
                    var nome = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                    if if_indextoname(UInt32(m.ifm_index), &nome) != nil { nomiSchede[m.ifm_index] = String(cString: nome) }
                }
                if let s = nomiSchede[m.ifm_index] {
                    if s.hasPrefix("en") { out[s] = (m.ifm_data.ifi_ibytes, m.ifm_data.ifi_obytes) }
                }
            }
            i += Int(h.ifm_msglen)
        }
    }
    return out
}
final class Consumatori {
    typealias Foto = (quando: TimeInterval, energia: [pid_t: UInt64])
    var vecchia: Foto?, nuova: Foto?
    static func energia(_ p: pid_t) -> UInt64? {
        var u = rusage_info_v6()
        let e = withUnsafeMutablePointer(to: &u) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(p, RUSAGE_INFO_V6, $0) } }
        return e == 0 ? u.ri_energy_nj : nil
    }
    static func foto() -> Foto {
        var v = [pid_t](repeating: 0, count: 4096); let n = proc_listallpids(&v, Int32(v.count * MemoryLayout<pid_t>.size))
        var e: [pid_t: UInt64] = [:]; for p in v.prefix(Int(max(0, n))) { if let x = energia(p) { e[p] = x } }
        return (ProcessInfo.processInfo.systemUptime, e)
    }
    /// Una volta al minuto, dal timer che c'è già.
    func segna() { if let n = nuova, ProcessInfo.processInfo.systemUptime - n.quando < 60 { return }; vecchia = nuova; nuova = Self.foto() }

    // Le pagine di Safari e i comandi lanciati da un'app sono processi a parte: macOS sa di chi sono.
    static let padrone: (pid_t) -> pid_t = {
        guard let s = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else { return { $0 } }
        let f = unsafeBitCast(s, to: (@convention(c) (pid_t) -> pid_t).self); return { let q = f($0); return q > 0 ? q : $0 }
    }()
    static func app(_ p: pid_t) -> String? {
        var b = [CChar](repeating: 0, count: 4096); guard proc_pidpath(p, &b, 4096) > 0 else { return nil }
        let q = String(cString: b); return q.range(of: ".app/").map { String(q[..<$0.lowerBound]) + ".app" }
    }
    static func somma(_ a: Foto, _ b: Foto, app: (pid_t) -> String?) -> [(app: String, watt: Double)] {
        let s = b.quando - a.quando; guard s > 0.5 else { return [] }
        var t: [String: Double] = [:]
        for (p, y) in b.energia { let x = a.energia[p] ?? 0; if y > x, let n = app(p) { t[n, default: 0] += Double(y - x) / 1e9 / s } }
        return t.map { ($0.key, $0.value) }.sorted { $0.watt > $1.watt }
    }
    /// La prima, se consuma davvero qualcosa: sotto 0,05 W il Mac è tranquillo e la riga non serve.
    func prima() -> (nome: String, percorso: String, watt: Double)? {
        guard let a = vecchia ?? nuova, let x = Self.somma(a, Self.foto(), app: { Self.app(Self.padrone($0)) ?? Self.app($0) }).first, x.watt >= 0.05 else { return nil }
        let n = FileManager.default.displayName(atPath: x.app); return (n.hasSuffix(".app") ? String(n.dropLast(4)) : n, x.app, x.watt)
    }
}
