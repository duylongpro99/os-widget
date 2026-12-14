import AppKit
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

/// What the popup shows: a greeting band with Sẻ, an opener and a line for the item's kind over the
/// Aurora gradient of the current palette, then the card of the newest item, "Đã thuộc" for a synced vocab
/// item, a "+N" line when more items arrived, and a countdown bar. The card comes from `card` so the popup renders items the same way as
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
    /// "Đã thuộc"; `nil` hides the button, for an item that is not a synced vocab item.
    let onMarkKnown: (@MainActor () -> Void)?

    @Environment(ThemeClock.self) private var themeClock
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            card(item)
                .onCardClick(tap: onOpenItem, link: onOpenLink)
            if let onMarkKnown {
                Button("Đã thuộc", action: onMarkKnown)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .padding(.horizontal, CardMetrics.padding)
                    .padding(.bottom, CardMetrics.padding)
            }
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
            SparrowShape(pose: .new)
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
/// The motion is worked out once each time the countdown starts, pauses or resumes. A running bar is
/// one linear Core Animation on a layer, which the render server plays, so the app does no work per
/// frame while the bar empties.
private struct CountdownBar: View {
    let model: PopupCountdownModel
    let tint: Color

    @State private var motion = CountdownBarMotion.hidden

    var body: some View {
        CountdownBarLayer(motion: motion, color: NSColor(tint.opacity(0.55)))
            .frame(height: 3)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            .onAppear { motion = CountdownBarMotion(model.countdown, at: .now) }
            .onChange(of: model.countdown) { _, countdown in
                motion = CountdownBarMotion(countdown, at: .now)
            }
    }
}

/// Draws the bar as a layer scaled from its left edge. It starts a new animation only when `motion`
/// changes, so a redraw of the popup never restarts it.
private struct CountdownBarLayer: NSViewRepresentable {
    let motion: CountdownBarMotion
    let color: NSColor

    func makeNSView(context: Context) -> BarView { BarView() }

    func updateNSView(_ view: BarView, context: Context) {
        view.bar.backgroundColor = color.cgColor
        view.apply(motion)
    }

    final class BarView: NSView {
        let bar = CALayer()
        private var applied: CountdownBarMotion?

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            bar.anchorPoint = CGPoint(x: 0, y: 0.5)
            layer?.addSublayer(bar)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func layout() {
            super.layout()
            withoutImplicitActions {
                bar.bounds = CGRect(origin: .zero, size: bounds.size)
                bar.position = CGPoint(x: 0, y: bounds.midY)
            }
        }

        func apply(_ motion: CountdownBarMotion) {
            guard motion != applied else { return }
            applied = motion
            withoutImplicitActions {
                bar.removeAnimation(forKey: "empty")
                switch motion {
                case .hidden:
                    bar.transform = CATransform3DMakeScale(0, 1, 1)
                case .held(let fraction):
                    bar.transform = CATransform3DMakeScale(fraction, 1, 1)
                case .running(let fraction, let duration):
                    // The model value is the end state, so the bar stays empty when the animation ends.
                    bar.transform = CATransform3DMakeScale(0, 1, 1)
                    let animation = CABasicAnimation(keyPath: "transform.scale.x")
                    animation.fromValue = fraction
                    animation.toValue = 0
                    animation.duration = duration
                    animation.timingFunction = CAMediaTimingFunction(name: .linear)
                    // The bar moves about 11 pt a second, so 30 frames a second are smooth; left
                    // uncapped, the render server composites the popup at the display's full rate
                    // (120 Hz on ProMotion) for the whole countdown.
                    animation.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
                    bar.add(animation, forKey: "empty")
                }
            }
        }

        private func withoutImplicitActions(_ body: () -> Void) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            body()
            CATransaction.commit()
        }
    }
}
