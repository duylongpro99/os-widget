import AppKit
import OSWidgetKit

/// Shows Peek in the status item button and plays one short animation when the icon's state changes.
///
/// At most one timer exists at any time: the frame timer while an animation plays (never longer than two
/// seconds), or, while Peek is idle, the single timer that schedules the next blink. Under Reduce Motion
/// it shows the rest pose and schedules nothing.
@MainActor
final class MenuBarIconAnimator {
    private let button: NSStatusBarButton
    private let renderer = PeekIconRenderer()
    private let reduceMotion: () -> Bool
    private let now: () -> TimeInterval
    private var generator: any RandomNumberGenerator
    private var observer: NSObjectProtocol?

    private var state: MenuBarIconState?
    private var showsBadge = false
    private var accessibilityDescription = ""
    private var timer: Timer?

    init(
        button: NSStatusBarButton,
        reduceMotion: @escaping () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
        now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        generator: any RandomNumberGenerator = SystemRandomNumberGenerator()
    ) {
        self.button = button
        self.reduceMotion = reduceMotion
        self.now = now
        self.generator = generator
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reduceMotionChanged() }
        }
    }

    isolated deinit {
        timer?.invalidate()
        if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }

    /// Shows `state`, playing its animation when it differs from the last one shown. Calling it again
    /// with the same state only refreshes the badge and the accessibility description.
    func update(state newState: MenuBarIconState, showsBadge: Bool, accessibilityDescription: String) {
        let previous = state
        state = newState
        self.showsBadge = showsBadge
        self.accessibilityDescription = accessibilityDescription

        let rest = PeekAnimation.restPose(for: newState, showsBadge: showsBadge)
        if previous == nil {
            // The first icon shown at launch is not a change, so it does not animate.
            show(rest)
            scheduleBlinkIfIdle()
        } else if MenuBarIconState.shouldAnimate(from: previous, to: newState, reduceMotion: reduceMotion()) {
            play(PeekAnimation.animation(for: newState, showsBadge: showsBadge))
        } else if previous != newState {
            stopTimer()
            show(rest)
            scheduleBlinkIfIdle()
        } else if !isPlaying {
            show(rest)
        }
    }

    // MARK: Playing

    private var isPlaying = false

    private func play(_ animation: PeekAnimation) {
        stopTimer()
        isPlaying = true
        let start = now()
        let frameTime = 1 / Double(PeekAnimation.framesPerSecond)
        show(animation.frames[0])
        let timer = Timer(timeInterval: frameTime, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let index = Int(((self.now() - start) / frameTime).rounded(.down))
                if index >= animation.frames.count - 1 {
                    self.finish()
                } else {
                    self.show(animation.frames[index])
                }
            }
        }
        timer.tolerance = frameTime / 4
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Ends the animation on the rest pose and, while idle, schedules the next blink.
    private func finish() {
        stopTimer()
        guard let state else { return }
        show(PeekAnimation.restPose(for: state, showsBadge: showsBadge))
        scheduleBlinkIfIdle()
    }

    private func scheduleBlinkIfIdle() {
        guard state == .idle, !reduceMotion() else { return }
        let delay = IdleBlinkSchedule.nextDelay(using: &generator)
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.blink() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func blink() {
        timer = nil
        guard state == .idle, !reduceMotion() else { return }
        play(PeekAnimation.animation(for: .idle, showsBadge: showsBadge))
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        isPlaying = false
    }

    private func reduceMotionChanged() {
        guard let state else { return }
        if reduceMotion() {
            stopTimer()
            show(PeekAnimation.restPose(for: state, showsBadge: showsBadge))
        } else if !isPlaying, timer == nil {
            scheduleBlinkIfIdle()
        }
    }

    private func show(_ pose: PeekPose) {
        button.image = renderer.image(for: pose, accessibilityDescription: accessibilityDescription)
    }
}
