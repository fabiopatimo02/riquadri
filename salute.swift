import Foundation

/// La salute della batteria: la capacità massima ufficiale di macOS, la stessa di Impostazioni > Batteria. Cambia in mesi, quindi si legge una volta al giorno.
struct Salute: Equatable { var pct = 0, normale = true
    static let coda = DispatchQueue(label: "salute", qos: .utility), pref = UserDefaults.standard
    static func ricordata() -> Salute? { let p = pref.integer(forKey: "salute"); return p > 0 ? Salute(pct: p, normale: !pref.bool(forKey: "saluteDaVedere")) : nil }
    static func vecchia(_ ora: Date = Date()) -> Bool { let t = pref.double(forKey: "saluteAlle"); return ora.timeIntervalSince1970 - t > 86400 || ora.timeIntervalSince1970 < t }
    static func capisci(_ d: Data) -> Salute? {
        func cerca(_ v: Any) -> [String: Any]? { if let m = v as? [String: Any] { if let x = m["sppower_battery_health_info"] as? [String: Any] { return x }; for y in m.values { if let x = cerca(y) { return x } } }; if let a = v as? [Any] { for y in a { if let x = cerca(y) { return x } } }; return nil }
        guard let j = try? JSONSerialization.jsonObject(with: d), let m = cerca(j), let c = m["sppower_battery_health_maximum_capacity"] as? String, let p = Int(c.filter(\.isNumber)), (1...100).contains(p) else { return nil }
        let s = (m["sppower_battery_health"] as? String ?? "").lowercased(); return Salute(pct: p, normale: s.isEmpty || s.contains("good") || s.contains("normal"))
    }
    /// Un controllo leggero: chiede a macOS solo se l'ultimo valore ha più di un giorno.
    static func aggiorna(_ fatto: @escaping (Salute) -> Void) {
        guard vecchia() else { return }; pref.set(Date().timeIntervalSince1970, forKey: "saluteAlle")
        coda.async { let c = Process(), t = Pipe(); c.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler"); c.arguments = ["SPPowerDataType", "-json"]; c.standardOutput = t; c.standardError = FileHandle.nullDevice
            guard (try? c.run()) != nil else { return }; let d = t.fileHandleForReading.readDataToEndOfFile(); c.waitUntilExit(); guard let s = capisci(d) else { return }
            pref.set(s.pct, forKey: "salute"); pref.set(!s.normale, forKey: "saluteDaVedere"); DispatchQueue.main.async { fatto(s) } }
    }
}
