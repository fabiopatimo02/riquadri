import Foundation

/// Il limite di ricarica di macOS (quello di Impostazioni > Batteria), acceso e spento da qui: lo tiene macOS, quindi vale anche a Mac in stop o con l'app chiusa.
/// Non serve la password. Sui Mac dove non c'è (macOS vecchi o processori Intel) `leggi` dà nil e l'opzione non compare.
enum Limite {
    /// Tempo Batteria e i Riquadri si avvisano, così il tasto è giusto in tutti e due.
    static let cambiato = Notification.Name("com.tempobatteria.limite")
    static let scelto = 80, coda = DispatchQueue(label: "limite", qos: .utility)
    private static let cliente: NSObject? = {
        guard dlopen("/System/Library/PrivateFrameworks/PowerUI.framework/PowerUI", RTLD_LAZY) != nil, let c = NSClassFromString("PowerUISmartChargeClient") as? NSObject.Type,
              let v = (c as AnyObject).perform(NSSelectorFromString("alloc"))?.takeUnretainedValue().perform(NSSelectorFromString("initWithClientName:"), with: "Tempo Batteria")?.takeRetainedValue() as? NSObject,
              ["isMCLSupported", "isMCLCurrentlyEnabled:", "getMCLLimitWithError:", "setMCLLimit:error:"].allSatisfy({ v.responds(to: NSSelectorFromString($0)) }) else { return nil }
        typealias F = @convention(c) (NSObject, Selector) -> Bool; let s = NSSelectorFromString("isMCLSupported")
        return unsafeBitCast(v.method(for: s), to: F.self)(v, s) ? v : nil
    }()
    /// 100 = nessun limite, 80 = si ferma all'80%, nil = questo Mac non lo permette. Aspetta la risposta di macOS: si chiama fuori dal filo principale.
    static func leggi() -> Int? {
        guard let c = cliente else { return nil }; var e: NSError?
        typealias S = @convention(c) (NSObject, Selector, UnsafeMutablePointer<NSError?>) -> UInt64; typealias L = @convention(c) (NSObject, Selector, UnsafeMutablePointer<NSError?>) -> UInt8
        let s = NSSelectorFromString("isMCLCurrentlyEnabled:"), l = NSSelectorFromString("getMCLLimitWithError:")
        let stato = unsafeBitCast(c.method(for: s), to: S.self)(c, s, &e); guard e == nil else { return nil }
        let q = Int(unsafeBitCast(c.method(for: l), to: L.self)(c, l, &e)); guard e == nil else { return nil }
        return stato == 1 && (50..<100).contains(q) ? q : 100
    }
    @discardableResult static func metti(_ q: Int) -> Bool {
        guard let c = cliente else { return false }; var e: NSError?; typealias F = @convention(c) (NSObject, Selector, UInt8, UnsafeMutablePointer<NSError?>) -> Bool
        let s = NSSelectorFromString("setMCLLimit:error:"); let ok = unsafeBitCast(c.method(for: s), to: F.self)(c, s, UInt8(q), &e) && e == nil
        DistributedNotificationCenter.default().postNotificationName(cambiato, object: nil, userInfo: nil, deliverImmediately: true); return ok
    }
}
