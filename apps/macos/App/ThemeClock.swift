import AppKit
import Observation
import OSWidgetKit

/// Publishes the palette showing right now, so the popup, the list and the window change colour together
/// at slot boundaries. Views read it with `@Environment(ThemeClock.self)` after a host injects it with
/// `.environment(themeClock)`.
///
/// It sets one timer for the next slot start and also refreshes when the Mac wakes or the clock or time
/// zone changes, since a sleeping Mac or a clock jump can skip the timer.
@MainActor
@Observable
final class ThemeClock {
    private(set) var palette: Palette

    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    init(calendar: Calendar = .autoupdatingCurrent, now: @escaping () -> Date = Date.init) {
        self.calendar = calendar
        self.now = now
        palette = PaletteSchedule.palette(at: now(), calendar: calendar)
    }

    isolated deinit {
        timer?.invalidate()
        for observer in observers {
            observer.center.removeObserver(observer.token)
        }
    }

    /// Starts the timer and the wake and clock observers. Calling it again does nothing.
    func start() {
        guard observers.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.didWakeNotification)
        observe(.default, .NSSystemClockDidChange)
        observe(.default, .NSSystemTimeZoneDidChange)
        refresh()
    }

    /// Recomputes the palette and reschedules the timer for the next slot start.
    func refresh() {
        let date = now()
        let current = PaletteSchedule.palette(at: date, calendar: calendar)
        if current != palette { palette = current }
        timer?.invalidate()
        let fireDate = PaletteSchedule.nextChange(after: date, calendar: calendar)
        let timer = Timer(fire: fireDate, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        observers.append((center, token))
    }
}
