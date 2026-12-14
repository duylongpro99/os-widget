import Foundation

/// One point of a widget timeline: what to show from `date`, and in which palette.
public struct WidgetTimelineEntry: Sendable, Hashable {
    public let date: Date
    public let snapshot: WidgetSnapshot
    /// The palette showing at `date`, so the widget changes colour on time without the app reloading it.
    public let palette: Palette

    public init(date: Date, snapshot: WidgetSnapshot, palette: Palette) {
        self.date = date
        self.snapshot = snapshot
        self.palette = palette
    }
}

/// The entries a widget hands WidgetKit in one timeline.
///
/// There is one entry now, one at each item expiry before the next palette change, and one at the
/// palette change itself. Each entry's snapshot is built for its own date, so an expired item drops out
/// and the colour changes on time. The widget asks for a new timeline after the last entry, which makes
/// one timeline run per palette slot (five a day) and none for expiries.
public enum WidgetTimeline {
    /// A guard against a pathological store; each expiry entry hides at least one item, so a real store
    /// never comes near it.
    static let maxEntries = 32

    public static func entries(
        items: [Item],
        pending: [WidgetAction],
        now: Date,
        limit: Int = WidgetSnapshot.maxItems,
        translationLang: String = VocabDisplay.systemSetting,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [WidgetTimelineEntry] {
        func entry(at date: Date) -> WidgetTimelineEntry {
            WidgetTimelineEntry(
                date: date,
                snapshot: WidgetSnapshot.make(
                    items: items, pending: pending, now: date, limit: limit, translationLang: translationLang
                ),
                palette: PaletteSchedule.palette(at: date, calendar: calendar)
            )
        }

        let change = PaletteSchedule.nextChange(after: now, calendar: calendar)
        var entries = [entry(at: now)]
        while entries.count < maxEntries - 1,
              let expiry = entries[entries.count - 1].snapshot.nextExpiry,
              expiry < change {
            entries.append(entry(at: expiry))
        }
        entries.append(entry(at: change))
        return entries
    }

    /// Entries for a widget that has nothing to read: the same `nil` content now and at the next palette
    /// change, so even the "open the app" message follows the palette.
    public static func paletteDates(now: Date, calendar: Calendar = .autoupdatingCurrent) -> [(date: Date, palette: Palette)] {
        [now, PaletteSchedule.nextChange(after: now, calendar: calendar)].map {
            ($0, PaletteSchedule.palette(at: $0, calendar: calendar))
        }
    }
}
