import SwiftUI
import UserNotifications
import ServiceManagement
import MoffoCore

@Observable @MainActor
final class PetStore {
    var pet: Pet
    var squish = false
    var icon = NSImage()
    var graves: [Grave] = []
    /// A newer release on GitHub, if any.
    var update: (version: String, url: URL)?

    /// MOFFO_SPEED=60 makes one real minute last an hour. For testing only.
    private let speed = Double(ProcessInfo.processInfo.environment["MOFFO_SPEED"] ?? "") ?? 1
    private let start = Date()
    /// How many times each alert went out and when the last one did (Moffo time), to nag more often.
    private var alerted: [PetAlert: (count: Int, last: Date)] = [:]
    private var factAlerted = false
    private var lastSchedule = Date.distantPast
    private var timer: Timer?
    private var updateTimer: Timer?
    private var lastStatsHour = -1
    private static let key = "pet"
    private static let gravesKey = "graves"

    var now: Date { start.addingTimeInterval(Date().timeIntervalSince(start) * speed) }
    private var canNotify: Bool { Bundle.main.bundleIdentifier != nil }  // `swift run` has no bundle

    init() {
        let info = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        Log.write("start", "Moffo \(info) · macOS \(ProcessInfo.processInfo.operatingSystemVersionString)"
                  + " · \(Locale.preferredLanguages.first ?? "?") · speed \(speed)")
        if let data = UserDefaults.standard.data(forKey: Self.key) {
            do { pet = try JSONDecoder().decode(Pet.self, from: data) } catch {
                Log.write("error", "saved pet unreadable, starting a new egg: \(error)")
                pet = Pet()
            }
        } else {
            Log.write("egg", "no saved pet, new egg")
            pet = Pet()
        }
        if let data = UserDefaults.standard.data(forKey: Self.gravesKey) {
            graves = (try? JSONDecoder().decode([Grave].self, from: data)) ?? []
        }
        if canNotify {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
        tick()
        // leaving: hand macOS what's coming, even what's due in the next few minutes
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleAhead(soonest: 0) }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        Task { await checkForUpdate() }
        updateTimer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            Task { await self?.checkForUpdate() }
        }
    }

    func tick() {
        let old = pet
        let gap = now.timeIntervalSince(pet.lastUpdate)
        if gap > Pet.awayThreshold && !pet.dead {
            Log.write("away", "\(Self.duration(gap)) away → counted as \(Self.duration(gap / 4))")
        }
        pet.catchUp(to: now)
        logChanges(from: old)
        if old.activity != .idle && old.activity != .studying && pet.activity == .idle && !pet.dead {
            notify("done", Self.doneText[old.activity] ?? "")  // studying already notifies its fact
        }
        let hour = Int(now.timeIntervalSince1970 / 3600)
        if hour != lastStatsHour { lastStatsHour = hour; Log.write("stats", Self.stats(pet)) }
        squish.toggle()
        icon = renderIcon()
        save()
        notifyIfNeeded()
        if Date().timeIntervalSince(lastSchedule) >= 60 { lastSchedule = Date(); scheduleAhead(soonest: 5 * 60) }
    }

    func act(_ action: (inout Pet) -> Void) {
        pet.catchUp(to: now)
        let old = pet
        action(&pet)
        logChanges(from: old)
        save()
    }

    func newEgg() {
        if pet.dead, let died = pet.diedAt {
            graves.insert(Grave(born: pet.born, died: died, form: pet.form), at: 0)
            if let data = try? JSONEncoder().encode(graves) { UserDefaults.standard.set(data, forKey: Self.gravesKey) }
        }
        pet = Pet(now: now)
        Log.write("egg", "new egg (\(graves.count) in the graveyard)")
        alerted = [:]; factAlerted = false
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(pet) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    // MARK: - Updates

    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        let tag_name: String
        let html_url: URL
        let assets: [Asset]
    }

    func checkForUpdate() async {
        let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        let api = URL(string: "https://api.github.com/repos/andrearufo/moffo/releases/latest")!
        do {
            let (data, _) = try await URLSession.shared.data(from: api)
            let release = try JSONDecoder().decode(Release.self, from: data)
            let latest = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "v"))
            guard current.compare(latest, options: .numeric) == .orderedAscending else { update = nil; return }
            let dmg = release.assets.first { $0.name.hasSuffix(".dmg") }?.browser_download_url
            if update?.version != latest { Log.write("update", "\(latest) available (running \(current))") }
            update = (latest, dmg ?? release.html_url)
        } catch {
            Log.write("error", "update check: \(error.localizedDescription)")
        }
    }

    // MARK: - Log

    private func logChanges(from old: Pet) {
        let p = pet
        guard old != p else { return }
        if p.eggTaps != old.eggTaps && !p.hatched { Log.write("egg", "tap \(p.eggTaps)/\(Pet.tapsToHatch)") }
        if p.hatched && !old.hatched { Log.write("hatch", "Moffo hatched!") }
        if p.activity != old.activity {
            if old.activity != .idle { Log.write("done", "\(old.activity.rawValue) · \(Self.stats(p))") }
            if p.activity == .sleeping { Log.write("start", "sleeping") }
            else if p.activity != .idle { Log.write("start", "\(p.activity.rawValue) (−\(Int(old.energy - p.energy)) energy)") }
        }
        if p.hatched && p.stage != old.stage { Log.write("grow", "\(p.stage)") }
        if let form = p.form, old.form == nil { Log.write("grow", "adult form \(form.rawValue) (care \(Int(p.care)))") }
        if p.poops > old.poops { Log.write("poop", "\(p.poops) on the floor") }
        if p.sick != old.sick { Log.write("health", p.sick ? "got sick · \(Self.stats(p))" : "cured") }
        if p.factUnread && !old.factUnread, let fact = p.lastFact { Log.write("fact", fact) }
        if p.dead && !old.dead { Log.write("death", "died at \(Self.duration(p.age)) · \(Self.stats(p))") }
    }

    private static func stats(_ p: Pet) -> String {
        let v = [("full", p.fullness), ("hyg", p.hygiene), ("en", p.energy), ("fun", p.fun),
                 ("smart", p.smarts), ("hp", p.health)].map { "\($0) \(Int($1))" }
        return v.joined(separator: " ") + " · ♥ \(Int(p.happiness))" + (p.poops > 0 ? " · 💩\(p.poops)" : "")
    }

    private static func duration(_ s: TimeInterval) -> String {
        let m = Int(s / 60)
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
    }

    private func renderIcon() -> NSImage {
        let progress = pet.activityProgress(now: now)
        let content = HStack(spacing: 3) {
            Jelly(mood: pet.mood, squish: squish, size: 18, detailed: false, festive: Pet.isChristmas(now))
            if let progress {
                Ring(value: progress, color: pet.activity == .sleeping ? .indigo : .pink, lineWidth: 2.5)
                    .frame(width: 13, height: 13)
            }
        }
        let r = ImageRenderer(content: content)
        r.scale = 2
        return r.nsImage ?? NSImage()
    }

    private func notifyIfNeeded() {
        let active = pet.alerts, asleep = pet.activity == .sleeping
        for a in PetAlert.allCases {
            guard active.contains(a) else { alerted[a] = nil; continue }
            // asleep, only a dying Moffo calls: the rest goes out when it wakes up
            if asleep && !Pet.speaksWhileAsleep(a) { continue }
            let sent = alerted[a]
            if let sent {
                // a dying Moffo: `critical` does the nagging, with the time it has left
                if a == .sick && active.contains(.critical) { continue }
                guard let wait = Pet.repeatDelay(alert: a, sent: sent.count, asleep: asleep),
                      now.timeIntervalSince(sent.last) >= Double(wait) * 60 else { continue }
            }
            let count = (sent?.count ?? 0) + 1
            alerted[a] = (count, now)
            notify(a.rawValue, text(a, pet), urgency: count - 1)
        }
        if !pet.factUnread { factAlerted = false } else if !factAlerted {
            factAlerted = true
            notify("fact", String(localized: "Moffo learned something new! 📚"))
        }
    }

    private func text(_ a: PetAlert, _ p: Pet) -> String {
        switch a {
        case .hungry: return String(localized: "Moffo is hungry 🍓")
        case .dirty: return String(localized: "Moffo needs a bath 🫧")
        case .tired: return String(localized: "Moffo is exhausted 😴")
        case .bored: return String(localized: "Moffo is bored, play with it!")
        case .sick: return String(localized: "Moffo is sick! Give it some medicine 💊")
        case .dead: return String(localized: "Moffo has passed away… 🪦")
        case .sickSoon:
            let fix = Self.fixes(for: p.projected(minutes: Pet.sickWarningMinutes).sickCauses)
            return String(localized: "Moffo will get sick soon! It needs \(fix) ⚠️")
        case .critical:
            guard let left = p.minutesUntil(within: 72 * 60, { $0.dead }) else {
                return String(localized: "Moffo is sick! Give it some medicine 💊")
            }
            let time = Self.readable(Double(left) * 60 / speed)
            return String(localized: "Moffo's health is critical: about \(time) left! 💊")
        }
    }

    /// What fixes each cause of sickness, in words: "bath, food".
    static func fixes(for causes: [String]) -> String {
        let fixes: [String: String] = [
            "poops": String(localized: "bath"), "hygiene": String(localized: "bath"),
            "fullness": String(localized: "food"), "energy": String(localized: "sleep"), "fun": String(localized: "play"),
        ]
        return Array(Set(causes.compactMap { fixes[$0] })).sorted().joined(separator: ", ")
    }

    private static func readable(_ seconds: TimeInterval) -> String {
        let f = DateComponentsFormatter()
        f.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute]
        f.unitsStyle = .short
        f.maximumUnitCount = 2
        return f.string(from: max(60, seconds)) ?? ""
    }

    /// Hands macOS the notifications for the needs ahead, so they arrive even when Moffo is closed.
    /// While Moffo runs they're pushed back every minute and never show up: the live ones do the job.
    /// Those due sooner than `soonest` seconds are left to the live ones.
    private func scheduleAhead(soonest: TimeInterval) {
        guard canNotify else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: PetAlert.allCases.map(\.rawValue))
        guard pet.hatched, !pet.dead else { return }
        // closed, Moffo lives at ¼ speed (see Pet.catchUp): a Moffo minute lasts 4 real ones
        for (a, minutes) in pet.forecast(within: 72 * 60) where a != .critical {
            let seconds = Double(minutes) * 60 * 4 / speed
            let then = pet.projected(minutes: minutes)
            guard seconds >= max(1, soonest), then.activity != .sleeping || Pet.speaksWhileAsleep(a) else { continue }
            let content = UNMutableNotificationContent()
            content.title = "Moffo"
            content.body = text(a, then)
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            center.add(UNNotificationRequest(identifier: a.rawValue, content: content, trigger: trigger))
        }
    }

    private static let doneText: [Activity: String] = [
        .eating: String(localized: "Moffo finished eating 🍓"),
        .playing: String(localized: "Moffo finished playing ⚽️"),
        .bathing: String(localized: "Moffo is squeaky clean 🫧"),
        .healing: String(localized: "Moffo took its medicine 💊"),
        .sleeping: String(localized: "Moffo woke up full of energy ☀️"),
    ]

    /// `urgency` 0 is the first, quiet notice; then it rings, and says so louder.
    private func notify(_ id: String, _ text: String, urgency: Int = 0) {
        Log.write("notify", urgency > 0 ? "\(id) (again, \(urgency + 1))" : id)
        guard canNotify else { return }
        let content = UNMutableNotificationContent()
        content.title = urgency == 0 ? "Moffo" : urgency == 1
            ? String(localized: "Moffo is still waiting") : String(localized: "Moffo needs you now!")
        content.body = text
        if urgency > 0 { content.sound = .default }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }
}

struct Grave: Codable, Hashable {
    let born: Date
    let died: Date
    let form: AdultForm?
}

/// Thin wrapper so the view can bind a Toggle to the login item.
enum LoginItem {
    static var enabled: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do { try newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
            catch { Log.write("error", "login item: \(error)") }
        }
    }
}
