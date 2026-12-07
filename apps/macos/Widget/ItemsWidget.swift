import OSWidgetKit
import SwiftUI
import WidgetKit

/// The newest items on the Aurora background, in small, medium and large sizes.
struct ItemsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.items, provider: ItemsProvider(content: .items)) { entry in
            ItemsWidgetView(entry: entry)
        }
        .configurationDisplayName("What's up")
        .description("Các mục mới nhất")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        // The views pad themselves so Sẻ can stand on the bottom edge of the small size.
        .contentMarginsDisabled()
    }
}

extension WidgetSize {
    /// The size for a widget family. Only small, medium and large are offered, so anything else is
    /// drawn as medium.
    init(family: WidgetFamily) {
        switch family {
        case .systemSmall: self = .small
        case .systemLarge: self = .large
        default: self = .medium
        }
    }
}

#Preview("Small", as: .systemSmall) {
    ItemsWidget()
} timeline: {
    ItemsEntry(date: .now, snapshot: ItemsSamples.snapshot, palette: .dusty)
    ItemsEntry(date: .now, snapshot: ItemsSamples.allRead, palette: .matcha)
    ItemsEntry(date: .now, snapshot: .empty, palette: .ocean)
    ItemsEntry(date: .now, snapshot: nil, palette: .mist)
}

#Preview("Medium", as: .systemMedium) {
    ItemsWidget()
} timeline: {
    ItemsEntry(date: .now, snapshot: ItemsSamples.snapshot, palette: .lavender)
    ItemsEntry(date: .now, snapshot: ItemsSamples.allRead, palette: .matcha)
    ItemsEntry(date: .now, snapshot: .empty, palette: .ocean)
    ItemsEntry(date: .now, snapshot: nil, palette: .mist)
}

#Preview("Large", as: .systemLarge) {
    ItemsWidget()
} timeline: {
    ItemsEntry(date: .now, snapshot: ItemsSamples.snapshot, palette: .mist)
    ItemsEntry(date: .now, snapshot: ItemsSamples.allRead, palette: .dusty)
    ItemsEntry(date: .now, snapshot: .empty, palette: .ocean)
    ItemsEntry(date: .now, snapshot: nil, palette: .lavender)
}
