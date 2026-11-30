import SwiftUI

/// How old an item is, in one unit and without a sign: "43 phút", "3 giờ", "2 ngày".
///
/// The widgets draw it with `Text(.currentDate, format:)`, so the system keeps it current without
/// extra timeline entries or reloads.
public enum WidgetAge {
    public static func format(since date: Date) -> SystemFormatStyle.DateOffset {
        .offset(to: date, allowedFields: [.year, .month, .day, .hour, .minute, .second], maxFieldCount: 1, sign: .never)
    }
}

extension Text {
    /// The live age of something created at `date`, as `WidgetAge` formats it.
    public init(ageSince date: Date) {
        self.init(.currentDate, format: WidgetAge.format(since: date))
    }
}
