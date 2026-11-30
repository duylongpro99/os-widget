import Foundation

/// Which palette shows at a given moment.
///
/// A day has five slots starting at 05, 09, 13, 17 and 20 local time; the 20 slot runs until 05 the
/// next morning, so the colour does not change at midnight. Each local day shuffles the five palettes
/// with a generator seeded from the date alone, so the app and the widget extension compute the same
/// order without sharing state.
public enum PaletteSchedule {
    /// Local hours at which a slot starts, in order.
    public static let slotStartHours = [5, 9, 13, 17, 20]

    /// The palettes of a local day, one per slot in `slotStartHours` order.
    public static func order(forDayOf date: Date, calendar: Calendar = .autoupdatingCurrent) -> [Palette] {
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let seed = (day.year ?? 0) * 10_000 + (day.month ?? 0) * 100 + (day.day ?? 0)
        return shuffled(Palette.allCases, seed: seed)
    }

    public static func palette(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Palette {
        let hour = calendar.component(.hour, from: date)
        guard hour >= slotStartHours[0] else {
            // Before the first slot: still the previous day's evening slot.
            let previousDay = calendar.date(byAdding: .day, value: -1, to: date) ?? date
            return order(forDayOf: previousDay, calendar: calendar)[slotStartHours.count - 1]
        }
        let slot = slotStartHours.lastIndex { $0 <= hour } ?? 0
        return order(forDayOf: date, calendar: calendar)[slot]
    }

    /// The next slot start strictly after `date`, in local time. Widget timelines and the app's timer
    /// use it to switch palettes on time.
    public static func nextChange(after date: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
        let candidates = slotStartHours.compactMap { hour in
            calendar.nextDate(
                after: date,
                matching: DateComponents(hour: hour, minute: 0, second: 0),
                matchingPolicy: .nextTime
            )
        }
        return candidates.min() ?? date.addingTimeInterval(3600)
    }

    /// Fisher–Yates with the Park–Miller generator. Integer-only, so every process gets the same order.
    private static func shuffled(_ palettes: [Palette], seed: Int) -> [Palette] {
        let modulus: Int64 = 2_147_483_647
        var state = Int64(seed) % modulus
        if state <= 0 { state = 1 }
        var result = palettes
        for i in stride(from: result.count - 1, to: 0, by: -1) {
            state = state * 16_807 % modulus
            let j = Int(state * Int64(i + 1) / modulus)
            result.swapAt(i, j)
        }
        return result
    }
}
