import Foundation

/// Losing-touch nudge: who has gone quiet for longer than their closeness allows. On device only, no notifications.
enum Nudges {
    static let key = "peepl.nudgeSnooze"
    static let snoozeDays = 30

    static func threshold(_ closeness: Int?) -> Int {
        switch closeness { case 3: 30; case 2: 60; default: 120 }
    }

    /// The person's own choice (nil = auto by closeness, 0 = never) before closeness; nil result = never remind.
    static func threshold(_ p: Person) -> Int? {
        switch p.remindEveryDays { case nil: threshold(p.closeness); case 0: nil; case let d?: d }
    }

    private static var formatter: DateFormatter { Capture.dayFormatter }

    /// Days since 1970-01-01 of a "yyyy-MM-dd" (first 10 characters), or nil if it is not a real date. Plain arithmetic: the
    /// DateFormatter + Calendar version cost ~0.05 ms a call, which added up to 20 ms for a 200-person list.
    static func dayNumber(_ iso: String) -> Int? {
        let u = Array(iso.utf8.prefix(10))
        guard u.count == 10, u[4] == 45, u[7] == 45 else { return nil }
        func n(_ r: Range<Int>) -> Int? { var v = 0; for i in r { guard (48...57).contains(u[i]) else { return nil }; v = v * 10 + Int(u[i] - 48) }; return v }
        guard let y = n(0..<4), let m = n(5..<7), let d = n(8..<10), (1...12).contains(m), d >= 1 else { return nil }
        let leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0
        guard d <= [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1] else { return nil }
        let yy = m <= 2 ? y - 1 : y, era = yy / 400, yoe = yy - era * 400   // days-from-civil
        let doy = (153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1, doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    /// Whole local days from `iso` to `today`; nil if either is not a date.
    static func daysSince(_ iso: String, today: String) -> Int? {
        guard let a = dayNumber(iso), let b = dayNumber(today) else { return nil }
        return b - a
    }

    /// Most overdue first. A snoozed person stays hidden through their snooze day.
    static func due(_ people: [Person], today: String, snoozed: [String: String]) -> [Person] {
        people.compactMap { p -> (Person, Int)? in
            guard let d = daysSince(p.lastContacted, today: today) else { return nil }
            guard let limit = threshold(p) else { return nil }
            let over = d - limit
            if over < 0 { return nil }
            if let until = snoozed[p.id], today <= until { return nil }
            return (p, over)
        }
        .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.name < $1.0.name }
        .map(\.0)
    }

    static func load(_ d: UserDefaults = .standard) -> [String: String] { d.dictionary(forKey: key) as? [String: String] ?? [:] }

    static func snooze(_ id: String, today: String = Capture.today(), _ d: UserDefaults = .standard) {
        let f = formatter
        guard let t = f.date(from: today), let u = Calendar.current.date(byAdding: .day, value: snoozeDays, to: t) else { return }
        var all = load(d); all[id] = f.string(from: u); d.set(all, forKey: key)
    }

    static func clearSnooze(_ id: String, _ d: UserDefaults = .standard) {
        var all = load(d)
        if all.removeValue(forKey: id) != nil { d.set(all, forKey: key) }
    }
}
