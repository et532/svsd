import Foundation

/// Important dates (birthdays etc.): when one next falls, and which are coming up. Pure; `today` is injected.
enum KeyDates {
    static let window = 14, maxShown = 5

    struct Upcoming: Equatable { var date: KeyDate; var on: Date; var days: Int }

    /// Next day (today included) this month / day is shown, or nil if it is not a real date. The year is ignored.
    /// 29 Feb is shown on 28 Feb in years without one.
    static func nextOccurrence(month: Int, day: Int, from today: Date, cal: Calendar = .current) -> Date? {
        let start = cal.startOfDay(for: today)
        let y = cal.component(.year, from: start)
        for year in [y, y + 1, y + 4] {
            var c = DateComponents(year: year, month: month, day: day)
            if let d = cal.date(from: c), cal.component(.month, from: d) == month, cal.component(.day, from: d) == day {
                if d >= start { return d }
            } else if month == 2, day == 29 {
                c.day = 28
                if let d = cal.date(from: c), d >= start { return d }
            } else { return nil }
        }
        return nil
    }

    /// Dates within the next 14 days, soonest first (ties by label), at most 5.
    static func comingUp(_ dates: [KeyDate], today: Date, cal: Calendar = .current) -> [Upcoming] {
        let start = cal.startOfDay(for: today)
        return dates.compactMap { k -> Upcoming? in
            guard let on = nextOccurrence(month: k.month, day: k.day, from: today, cal: cal),
                  let n = cal.dateComponents([.day], from: start, to: on).day, n <= window else { return nil }
            return Upcoming(date: k, on: on, days: n)
        }
        .sorted { ($0.days, $0.date.label, $0.date.id) < ($1.days, $1.date.label, $1.date.id) }
        .prefix(maxShown).map { $0 }
    }
}
