import Foundation

/// Applique le volume en arrière-plan. En Bluetooth, chaque réglage peut prendre
/// 10 ms : on n'envoie que la valeur la plus récente, sans bloquer l'affichage.
/// À utiliser depuis le fil principal.
final class VolumeWriter {
    private let queue = DispatchQueue(label: "local.trackpadplus.volume", qos: .userInteractive)
    private let interval = 0.03
    private var next: (level: Float, unmute: Bool)?
    private var busy = false
    /// Dernière valeur demandée, tant qu'elle n'est pas entièrement appliquée.
    private(set) var pending: Float?

    func set(_ level: Float, unmute: Bool) {
        next = (level, unmute || next?.unmute == true)
        pending = level
        if !busy { writeNext() }
    }

    private func writeNext() {
        guard let value = next else {
            busy = false
            pending = nil
            return
        }
        next = nil
        busy = true
        queue.async { [self] in
            if value.level > 0, value.unmute, Volume.isMuted { Volume.setMuted(false) }
            Volume.set(value.level)
            // Au niveau 0, certains casques laissent encore passer un filet de son.
            if value.level == 0 { Volume.setMuted(true) }
            DispatchQueue.main.asyncAfter(deadline: .now() + interval) { self.writeNext() }
        }
    }
}
