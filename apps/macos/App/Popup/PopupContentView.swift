import Observation
import OSWidgetKit
import SwiftUI

/// The countdown the popup's bar draws. The controller owns the `PopupCountdown` and updates this when
/// it starts, pauses or resumes, so the bar redraws without rebuilding the popup's content.
@MainActor
@Observable
final class PopupCountdownModel {
    var countdown: PopupCountdown?
}

/// What the popup shows: a greeting band with Peek, an opener and a line for the item's kind over the
/// Aurora gradient of the current palette, then the card of the newest item, a "+N" line when more items
/// arrived, and a countdown bar. The card comes from `card` so the popup renders items the same way as
/// the list.
struct PopupContentView<Card: View>: View {
    let item: Item
    let opener: String
    let othersCount: Int
    let countdown: PopupCountdownModel
    let card: (Item) -> Card
    /// A click on the card outside its links.
    let onOpenItem: @MainActor () -> Void
    /// A click on a link inside the card; the URL has passed `URLPolicy` already.
    let onOpenLink: @MainActor (URL) -> Void
    let onShowList: () -> Void
    let onClose: () -> Void

    @Environment(ThemeClock.self) private var themeClock
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            card(item)
                .onCardClick(tap: onOpenItem, link: onOpenLink)
            if othersCount > 0 {
                Button("+\(othersCount) mục khác", action: onShowList)
                    .buttonStyle(.link)
                    .padding(.horizontal, CardMetrics.padding)
                    .padding(.bottom, CardMetrics.padding)
            }
            CountdownBar(model: countdown, tint: Palette.ink(for: colorScheme).color)
        }
        .frame(width: PopupPanel.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        let ink = Palette.ink(for: colorScheme).color
        return HStack(spacing: 10) {
            PeekShape(pose: .new, faceStyle: .gradient(themeClock.palette))
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(opener)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                Text(Greeting.line(for: item))
                    .font(.subheadline)
                    .opacity(0.8)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .opacity(0.6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng")
        }
        .foregroundStyle(ink)
        .padding(.horizontal, CardMetrics.padding)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { AuroraBackground(palette: themeClock.palette) }
    }
}

/// A thin bar that empties over the popup's countdown and holds still while the countdown is paused.
private struct CountdownBar: View {
    let model: PopupCountdownModel
    let tint: Color

    var body: some View {
        let countdown = model.countdown
        TimelineView(.animation(paused: countdown?.isPaused ?? true)) { timeline in
            GeometryReader { proxy in
                let fraction = countdown.map { $0.remaining(at: timeline.date) / $0.duration } ?? 0
                tint.opacity(0.55)
                    .frame(width: proxy.size.width * max(0, min(1, fraction)))
            }
        }
        .frame(height: 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }
}
