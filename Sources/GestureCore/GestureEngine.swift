import Foundation

public enum Edge: Sendable { case left, right }
public enum Direction: Sendable { case left, right }
public enum Corner: Sendable { case topLeft, topRight }

/// Un doigt en contact. Positions en millimètres, origine en bas à gauche.
public struct Contact: Equatable, Sendable {
    public var id: Int
    public var x: Double
    public var y: Double
    public init(id: Int, x: Double, y: Double) { self.id = id; self.x = x; self.y = y }
}

public enum GestureEvent: Equatable, Sendable {
    case touchBegan
    case slideBegan(Edge)
    /// Déplacement vertical en mm depuis l'image précédente (positif vers le haut).
    case slideMoved(Edge, Double)
    case slideEnded(Edge)
    case cornerTapped(Corner)
    /// Glissement horizontal le long du bord du haut, une seule fois par geste.
    case topSwiped(Direction)
    case topSwipeEnded
}

public struct GestureConfig: Sendable {
    public var edgeWidth = 7.0
    public var cornerSize = 14.0
    /// Distance à parcourir avant qu'un toucher au bord devienne un glissement.
    public var slideThreshold = 3.0
    public var tapMaxDuration = 0.3
    public var tapMaxMovement = 2.0
    public var topSwipeEnabled = true
    /// Distance à parcourir le long du bord du haut, assez vite et sans s'en écarter,
    /// pour ne pas confondre avec un déplacement du pointeur.
    public var swipeDistance = 20.0
    public var swipeMaxDuration = 0.5
    public var swipeMaxDrift = 6.0
    public init() {}
}

/// Reconnaît les gestes à un doigt qui *commencent* au bord ou dans un coin.
/// Tout le reste (deux doigts, départ au centre, mouvement horizontal) est ignoré
/// jusqu'à ce que tous les doigts soient levés.
public final class GestureEngine {
    private struct Candidate {
        var start: Contact
        var last: Contact
        var time: Double
        var maxMovement = 0.0
        var edge: Edge?
        var top: Bool
        var corner: Corner?
    }
    private enum State {
        case idle
        case candidate(Candidate)
        case sliding(Edge, Contact)
        case swiping(start: Contact, time: Double)
        case swiped
        case ignored
    }

    public var config = GestureConfig()
    private let width: Double
    private let height: Double
    private var state = State.idle

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    /// `allowStart` est faux quand l'utilisateur tape au clavier (paume posée).
    public func process(_ contacts: [Contact], at time: Double, allowStart: Bool = true) -> [GestureEvent] {
        switch state {
        case .idle:
            guard let first = contacts.first else { return [] }
            let edge = edge(at: first), corner = corner(at: first)
            let top = config.topSwipeEnabled && first.y >= height - config.edgeWidth
            if contacts.count == 1, allowStart, edge != nil || corner != nil || top {
                state = .candidate(Candidate(start: first, last: first, time: time, edge: edge, top: top, corner: corner))
            } else {
                state = .ignored
            }
            return [.touchBegan]

        case .candidate(var c):
            guard let now = contacts.first else {
                state = .idle
                if let corner = c.corner, isTap(c, at: time) { return [.cornerTapped(corner)] }
                return []
            }
            guard contacts.count == 1, now.id == c.start.id else { state = .ignored; return [] }
            let dx = now.x - c.start.x, dy = now.y - c.start.y
            let distance = hypot(dx, dy)
            c.maxMovement = max(c.maxMovement, distance)
            c.last = now
            guard distance >= config.slideThreshold else { state = .candidate(c); return [] }
            if let edge = c.edge, abs(dy) > 2 * abs(dx) {
                state = .sliding(edge, now)
                return [.slideBegan(edge)]
            }
            state = c.top && abs(dx) > 2 * abs(dy) ? .swiping(start: c.start, time: time) : .ignored
            return []

        case .swiping(let start, let began):
            guard let now = contacts.first else { state = .idle; return [] }
            let dx = now.x - start.x
            guard contacts.count == 1, now.id == start.id, time - began <= config.swipeMaxDuration,
                  abs(now.y - start.y) <= config.swipeMaxDrift else { state = .ignored; return [] }
            guard abs(dx) >= config.swipeDistance else { return [] }
            state = .swiped
            return [.topSwiped(dx > 0 ? .right : .left)]

        case .swiped:
            guard contacts.isEmpty else { return [] }
            state = .idle
            return [.topSwipeEnded]

        case .sliding(let edge, let last):
            guard contacts.count == 1, let now = contacts.first, now.id == last.id else {
                state = contacts.isEmpty ? .idle : .ignored
                return [.slideEnded(edge)]
            }
            state = .sliding(edge, now)
            return now.y == last.y ? [] : [.slideMoved(edge, now.y - last.y)]

        case .ignored:
            if contacts.isEmpty { state = .idle }
            return []
        }
    }

    /// Clic physique pendant qu'un doigt est dans un coin : compte comme un appui
    /// sur ce coin, sans second déclenchement quand le doigt se lève.
    public func claimClick(at time: Double) -> Corner? {
        guard case .candidate(let c) = state, let corner = c.corner, isTap(c, at: time) else { return nil }
        state = .ignored
        return corner
    }

    public func reset() -> [GestureEvent] {
        defer { state = .idle }
        switch state {
        case .sliding(let edge, _): return [.slideEnded(edge)]
        case .swiped: return [.topSwipeEnded]
        default: return []
        }
    }

    private func isTap(_ c: Candidate, at time: Double) -> Bool {
        time - c.time <= config.tapMaxDuration && c.maxMovement <= config.tapMaxMovement
    }

    private func edge(at p: Contact) -> Edge? {
        if p.x <= config.edgeWidth { return .left }
        if p.x >= width - config.edgeWidth { return .right }
        return nil
    }

    private func corner(at p: Contact) -> Corner? {
        guard p.y >= height - config.cornerSize else { return nil }
        if p.x <= config.cornerSize { return .topLeft }
        if p.x >= width - config.cornerSize { return .topRight }
        return nil
    }
}
