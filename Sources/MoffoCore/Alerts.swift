import Foundation

/// What Moffo can warn you about. The rules live here, next to the game; the app picks the words.
public enum PetAlert: String, CaseIterable, Codable {
    case hungry, dirty, tired, bored, sickSoon, sick, critical, dead
}

extension Pet {
    /// While sick and under this health, the notification says how long Moffo has left.
    public static let criticalHealth = 30.0
    /// How long before getting sick (Moffo time) the warning comes.
    public static let sickWarningMinutes = 60

    /// Alerts true right now, without looking ahead.
    var plainAlerts: Set<PetAlert> {
        guard hatched else { return [] }
        if dead { return [.dead] }
        var a: Set<PetAlert> = []
        if fullness < 25 { a.insert(.hungry) }
        if hygiene < 25 || poops >= 2 { a.insert(.dirty) }
        if energy < 15 { a.insert(.tired) }
        if fun < 20 { a.insert(.bored) }
        if sick { a.insert(.sick) }
        if sick && health < Self.criticalHealth { a.insert(.critical) }
        return a
    }

    /// Alerts true right now, `sickSoon` included: it gets sick within the hour if nobody steps in.
    public var alerts: Set<PetAlert> {
        var a = plainAlerts
        if hatched && !dead && !sick && minutesUntil(within: Self.sickWarningMinutes, { $0.sick }) != nil {
            a.insert(.sickSoon)
        }
        return a
    }

    /// Moffo left alone for `minutes` (Moffo time).
    public func projected(minutes: Int) -> Pet {
        var p = self
        p.advance(to: lastUpdate.addingTimeInterval(Double(minutes) * 60))
        return p
    }

    /// Minutes of Moffo time until `condition` holds if nobody touches it; nil if not within `limit`.
    public func minutesUntil(within limit: Int, _ condition: (Pet) -> Bool) -> Int? {
        var p = self
        for m in 0...limit {
            if condition(p) { return m }
            if p.dead { return nil }
            p.advance(to: p.lastUpdate.addingTimeInterval(60))
        }
        return nil
    }

    /// When each alert that is off now would go off if nobody touches Moffo, in minutes of Moffo time,
    /// looking `limit` minutes ahead. Used to schedule notifications that arrive while the app is closed.
    public func forecast(within limit: Int) -> [PetAlert: Int] {
        let current = alerts
        var p = self, found: [PetAlert: Int] = [:]
        for m in 1...max(1, limit) {
            p.advance(to: p.lastUpdate.addingTimeInterval(60))
            for a in p.plainAlerts where !current.contains(a) && found[a] == nil { found[a] = m }
            if p.dead { break }
        }
        if !current.contains(.sickSoon), let sick = found[.sick], sick > Self.sickWarningMinutes {
            found[.sickSoon] = sick - Self.sickWarningMinutes
        }
        return found
    }

    /// Minutes (Moffo time) to wait before repeating an alert already sent `count` times, nil when it stops.
    /// Every need nags again after 60, 30 and 15 minutes; a critical Moffo every 15 minutes until it's better.
    /// Asleep, it nags no more: only a critical Moffo calls again, at most once an hour.
    public static func repeatDelay(alert: PetAlert, sent count: Int, asleep: Bool = false) -> Int? {
        switch alert {
        case .sickSoon, .dead: return nil
        case .critical: return asleep ? 60 : count == 1 ? 30 : 15
        default: return asleep ? nil : [60, 30, 15].indices.contains(count - 1) ? [60, 30, 15][count - 1] : nil
        }
    }

    /// Asleep, Moffo only wakes you for its life: the other alerts wait until it wakes up.
    public static func speaksWhileAsleep(_ alert: PetAlert) -> Bool {
        alert == .critical || alert == .dead
    }
}
