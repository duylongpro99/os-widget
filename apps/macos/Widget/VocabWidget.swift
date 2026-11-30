import OSWidgetKit
import SwiftUI
import WidgetKit

/// "Từ của giờ này": the latest vocab item on the Aurora background, in small and medium sizes.
struct VocabWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.vocab, provider: ItemsProvider(content: .vocab)) { entry in
            VocabWidgetView(entry: entry)
        }
        .configurationDisplayName("Từ của giờ này")
        .description("Từ vựng mới nhất")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

#Preview("Vocab small", as: .systemSmall) {
    VocabWidget()
} timeline: {
    ItemsEntry(date: .now, snapshot: ItemsSamples.snapshot, palette: .lavender)
    ItemsEntry(date: .now, snapshot: ItemsSamples.allRead, palette: .ocean)
    ItemsEntry(date: .now, snapshot: .empty, palette: .matcha)
    ItemsEntry(date: .now, snapshot: nil, palette: .mist)
}

#Preview("Vocab medium", as: .systemMedium) {
    VocabWidget()
} timeline: {
    ItemsEntry(date: .now, snapshot: ItemsSamples.snapshot, palette: .dusty)
    ItemsEntry(date: .now, snapshot: ItemsSamples.allRead, palette: .ocean)
    ItemsEntry(date: .now, snapshot: .empty, palette: .matcha)
    ItemsEntry(date: .now, snapshot: nil, palette: .mist)
}
