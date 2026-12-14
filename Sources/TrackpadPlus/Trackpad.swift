import CMultitouch
import Foundation
import GestureCore

/// Lit les doigts posés sur chaque trackpad et transmet les gestes reconnus,
/// sur le fil principal.
final class Trackpad {
    static let shared = Trackpad()

    var onEvent: ((GestureEvent) -> Void)?
    var allowStart: () -> Bool = { true }
    var config = GestureConfig() { didSet { engines.values.forEach { $0.config = config } } }
    private(set) var frameCount = 0
    var deviceCount: Int { engines.count }

    private struct Surface { var width: Double, height: Double }
    private var devices: CFArray?
    private var active: [TPDeviceRef] = []
    private var engines: [UInt: GestureEngine] = [:]
    private var surfaces: [UInt: Surface] = [:]

    static var now: Double { ProcessInfo.processInfo.systemUptime }

    private let callback: TPContactCallback = { device, touches, count, _, _ in
        guard let device else { return 0 }
        let time = Trackpad.now
        var raw: [(id: Int, x: Double, y: Double)] = []
        if let touches {
            for touch in UnsafeBufferPointer(start: touches, count: Int(count)) where touch.state == 4 || touch.state == 5 {
                raw.append((Int(touch.identifier), Double(touch.position.x), Double(touch.position.y)))
            }
        }
        let key = UInt(bitPattern: device), fingers = raw
        DispatchQueue.main.async { Trackpad.shared.receive(fingers, from: key, at: time) }
        return 0
    }

    func start() {
        stop()
        guard TPLoad() else { return }
        let list = TPCopyDevices()
        devices = list // garde les périphériques en vie
        for i in 0..<CFArrayGetCount(list) {
            guard let raw = CFArrayGetValueAtIndex(list, i) else { continue }
            let device = UnsafeMutableRawPointer(mutating: raw)
            var w: Int32 = 0, h: Int32 = 0
            // Une Magic Mouse est aussi tactile, mais plus haute que large.
            guard TPGetSurface(device, &w, &h), w > h else { continue }
            let key = UInt(bitPattern: device)
            let surface = Surface(width: Double(w) / 100, height: Double(h) / 100)
            let engine = GestureEngine(width: surface.width, height: surface.height)
            engine.config = config
            surfaces[key] = surface
            engines[key] = engine
            active.append(device)
            TPStart(device, callback)
        }
    }

    func stop() {
        active.forEach { TPStop($0, callback) }
        engines.values.flatMap { $0.reset() }.forEach { onEvent?($0) }
        active = []
        engines = [:]
        surfaces = [:]
        devices = nil
    }

    func claimClick() -> Corner? {
        for engine in engines.values {
            if let corner = engine.claimClick(at: Trackpad.now) { return corner }
        }
        return nil
    }

    private func receive(_ fingers: [(id: Int, x: Double, y: Double)], from key: UInt, at time: Double) {
        guard let engine = engines[key], let surface = surfaces[key] else { return }
        frameCount += 1
        let contacts = fingers.map { Contact(id: $0.id, x: $0.x * surface.width, y: $0.y * surface.height) }
        engine.process(contacts, at: time, allowStart: allowStart()).forEach { onEvent?($0) }
    }
}
