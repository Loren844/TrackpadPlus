import AppKit
import GestureCore

/// Traduit les gestes en actions.
final class Controller {
    private let hud = HUD()
    private let volume = VolumeWriter()
    let clicks = ClickFilter()
    var travelForFullRange = 60.0 // mm à parcourir pour aller de 0 à 100 %

    private var level: Float?
    private var muted = false
    private var bluetooth = false
    private var cursorAtTouch = CGPoint.zero

    init() {
        clicks.claimClick = { Trackpad.shared.claimClick() }
        clicks.onCorner = { [weak self] in self?.corner($0) }
    }

    func handle(_ event: GestureEvent) {
        switch event {
        case .touchBegan:
            clicks.cancelExpectation()
            cursorAtTouch = CGEvent(source: nil)?.location ?? .zero
        case .slideBegan(let edge):
            level = edge == .left ? Brightness.level : volume.pending ?? Volume.level
            muted = edge == .right && Volume.isMuted
            bluetooth = edge == .right && Volume.isBluetooth
            CGAssociateMouseAndMouseCursorPosition(0)
            CGWarpMouseCursorPosition(cursorAtTouch)
            haptic()
            show(edge)
        case .slideMoved(let edge, let mm):
            // Certaines versions de macOS ignorent la dissociation en arrière-plan.
            CGWarpMouseCursorPosition(cursorAtTouch)
            slide(edge, by: Float(mm / travelForFullRange))
        case .slideEnded:
            CGAssociateMouseAndMouseCursorPosition(1)
            level = nil
        case .cornerTapped(let c):
            clicks.expectClick()
            corner(c)
        case .topSwiped(let direction):
            // Le pointeur a suivi le doigt : on le ramène et on le fige jusqu'au lever.
            CGAssociateMouseAndMouseCursorPosition(0)
            CGWarpMouseCursorPosition(cursorAtTouch)
            haptic()
            if direction == .left { media(.previous, symbol: "backward.fill", at: .topLeft) }
            else { media(.next, symbol: "forward.fill", at: .topRight) }
        case .topSwipeEnded:
            CGAssociateMouseAndMouseCursorPosition(1)
        }
    }

    private func slide(_ edge: Edge, by delta: Float) {
        guard let old = level else { return }
        let new = min(max(old + delta, 0), 1)
        guard new != old else { return }
        level = new
        switch edge {
        case .left:
            Brightness.set(new)
        case .right:
            if delta > 0 { muted = false }
            volume.set(new, unmute: delta > 0)
        }
        if new == 0 || new == 1 { haptic() }
        show(edge)
    }

    private func show(_ edge: Edge) {
        switch edge {
        case .left:
            guard let level else { return hud.show("sun.max.trianglebadge.exclamationmark", at: .left) }
            hud.show("sun.max.fill", level: level, at: .left)
        case .right:
            guard let level else { return hud.show("speaker.badge.exclamationmark.fill", bluetooth: bluetooth, at: .right) }
            hud.show(muted || level == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill", level: level,
                     bluetooth: bluetooth, at: .right)
        }
    }

    private func corner(_ corner: Corner) {
        haptic()
        switch corner {
        case .topRight:
            let ok = Volume.setMuted(!Volume.isMuted)
            hud.show(!ok ? "speaker.badge.exclamationmark.fill" : Volume.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                     bluetooth: Volume.isBluetooth, at: .topRight)
        case .topLeft:
            media(.playPause, symbol: "playpause.fill", at: .topLeft)
        }
    }

    private func media(_ command: Media.Command, symbol: String, at place: HUD.Place) {
        Media.send(command) { [hud] outcome in
            switch outcome {
            case .sent: hud.show(symbol, at: place)
            case .skipped: hud.show(command == .next ? "goforward.10" : "gobackward.10", at: place)
            case nil: hud.show("play.slash.fill", at: place)
            }
        }
    }

    private func haptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }
}
