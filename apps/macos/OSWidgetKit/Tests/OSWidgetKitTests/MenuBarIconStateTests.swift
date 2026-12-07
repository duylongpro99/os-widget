import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Menu bar icon state")
struct MenuBarIconStateTests {
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)

    private static let statuses: [(name: String, status: SyncStatus?)] = [
        ("none", nil),
        ("ok", .ok(lastSuccess: now)),
        ("offline", .offline(lastSuccess: nil)),
        ("serverUnreachable", .serverUnreachable(since: now, lastSuccess: nil)),
        ("authFailed", .authFailed(code: 401)),
        ("notConfigured", .notConfigured),
    ]

    private func resolve(
        unread: Int = 0, status: SyncStatus? = nil, quiet: Bool = false, announcing: Bool = false
    ) -> MenuBarIconState {
        MenuBarIconState.resolve(unreadCount: unread, status: status, quietMode: quiet, isAnnouncing: announcing)
    }

    // MARK: Resolving

    @Test func nothingSpecialIsIdle() {
        #expect(resolve() == .idle)
        #expect(resolve(status: .ok(lastSuccess: Self.now)) == .idle)
    }

    @Test func unreadItemsShowTheUnreadPose() {
        #expect(resolve(unread: 1) == .unread)
        #expect(resolve(unread: 40, status: .ok(lastSuccess: Self.now)) == .unread)
    }

    @Test func announcingShowsNew() {
        #expect(resolve(unread: 1, announcing: true) == .new)
        #expect(resolve(announcing: true) == .new)
    }

    @Test func quietModeWinsOverUnread() {
        #expect(resolve(quiet: true) == .quiet)
        #expect(resolve(unread: 3, quiet: true) == .quiet)
    }

    @Test func newWinsOverQuiet() {
        #expect(resolve(unread: 1, quiet: true, announcing: true) == .new)
    }

    @Test(arguments: [
        SyncStatus.offline(lastSuccess: nil),
        SyncStatus.serverUnreachable(since: now, lastSuccess: nil),
    ])
    func connectionProblemsShowOffline(status: SyncStatus) {
        #expect(resolve(status: status) == .offline)
        #expect(resolve(unread: 2, status: status, quiet: true, announcing: true) == .offline)
    }

    @Test(arguments: [SyncStatus.authFailed(code: 401), SyncStatus.notConfigured])
    func settingsProblemsShowAttention(status: SyncStatus) {
        #expect(resolve(status: status) == .attention)
        #expect(resolve(unread: 2, status: status, quiet: true, announcing: true) == .attention)
    }

    @Test func okStatusNeverOverridesUnreadOrQuiet() {
        let ok = SyncStatus.ok(lastSuccess: Self.now)
        #expect(resolve(unread: 1, status: ok, quiet: true) == .quiet)
        #expect(resolve(unread: 1, status: ok, announcing: true) == .new)
    }

    @Test func everyCombinationResolvesByPriority() {
        for (name, status) in Self.statuses {
            for unread in [0, 5] {
                for quiet in [false, true] {
                    for announcing in [false, true] {
                        let expected: MenuBarIconState = switch status {
                        case .authFailed, .notConfigured: .attention
                        case .offline, .serverUnreachable: .offline
                        default:
                            if announcing { .new } else if quiet { .quiet } else if unread > 0 { .unread } else { .idle }
                        }
                        #expect(
                            resolve(unread: unread, status: status, quiet: quiet, announcing: announcing) == expected,
                            "status \(name) unread \(unread) quiet \(quiet) announcing \(announcing)"
                        )
                    }
                }
            }
        }
    }

    // MARK: Badge

    @Test func badgeFollowsUnreadCountWhateverTheState() {
        #expect(MenuBarIconState.showsBadge(unreadCount: 0) == false)
        #expect(MenuBarIconState.showsBadge(unreadCount: 1))
        #expect(MenuBarIconState.showsBadge(unreadCount: 99))
    }

    // MARK: When to animate

    @Test func animatesWhenTheStateChanges() {
        #expect(MenuBarIconState.shouldAnimate(from: .idle, to: .offline, reduceMotion: false))
        #expect(MenuBarIconState.shouldAnimate(from: nil, to: .attention, reduceMotion: false))
    }

    @Test func staysStillWhenTheStateIsUnchanged() {
        for state in MenuBarIconState.allCases {
            #expect(MenuBarIconState.shouldAnimate(from: state, to: state, reduceMotion: false) == false)
        }
    }

    @Test func newRestsAsUnreadWithoutPlayingAgain() {
        #expect(MenuBarIconState.shouldAnimate(from: .new, to: .unread, reduceMotion: false) == false)
    }

    @Test func newGreetingFinishesBeforeTheStateSettles() {
        for next in [MenuBarIconState.unread, .quiet, .idle] {
            #expect(MenuBarIconState.finishesBeforeShowing(next, whilePlaying: .new), "\(next)")
        }
    }

    @Test func problemsCutTheNewGreetingShort() {
        #expect(MenuBarIconState.finishesBeforeShowing(.attention, whilePlaying: .new) == false)
        #expect(MenuBarIconState.finishesBeforeShowing(.offline, whilePlaying: .new) == false)
    }

    @Test func otherAnimationsGiveWayToAStateChange() {
        for playing in MenuBarIconState.allCases where playing != .new {
            for next in MenuBarIconState.allCases {
                #expect(MenuBarIconState.finishesBeforeShowing(next, whilePlaying: playing) == false, "\(playing) to \(next)")
            }
        }
    }

    @Test func reduceMotionNeverAnimates() {
        for from in MenuBarIconState.allCases {
            for to in MenuBarIconState.allCases {
                #expect(MenuBarIconState.shouldAnimate(from: from, to: to, reduceMotion: true) == false)
            }
        }
    }

    // MARK: Animation data

    @Test func everyAnimationEndsInItsRestPose() {
        for state in MenuBarIconState.allCases {
            for badge in [false, true] {
                let animation = SparrowAnimation.animation(for: state, showsBadge: badge)
                #expect(animation.frames.last == SparrowAnimation.restPose(for: state, showsBadge: badge), "\(state) badge \(badge)")
            }
        }
    }

    @Test func noAnimationRunsLongerThanTwoSeconds() {
        for state in MenuBarIconState.allCases {
            let animation = SparrowAnimation.animation(for: state, showsBadge: true)
            #expect(animation.duration > 0)
            #expect(animation.duration <= SparrowAnimation.maxDuration, "\(state)")
        }
        #expect(SparrowAnimation.maxDuration == 2)
    }

    @Test func framesRunAtThirtyPerSecond() {
        #expect(SparrowAnimation.framesPerSecond == 30)
        for state in MenuBarIconState.allCases {
            let animation = SparrowAnimation.animation(for: state, showsBadge: true)
            #expect(abs(animation.duration - Double(animation.frames.count - 1) / 30) < 1e-9)
        }
    }

    @Test func idleBlinkTakesAboutThreeTenthsOfASecond() {
        let blink = SparrowAnimation.animation(for: .idle, showsBadge: false)
        #expect(abs(blink.duration - 0.3) < 0.05)
        #expect(blink.frames.contains { $0.eye == .closed })
        #expect(blink.frames.first?.eye == .open)
    }

    @Test func newHopsTwiceChirpsAndRestsAsUnread() {
        let animation = SparrowAnimation.animation(for: .new, showsBadge: true)
        var hops = 0
        var wasUp = false
        for frame in animation.frames {
            let up = frame.bodyOffset < -2
            if up && !wasUp { hops += 1 }
            wasUp = up
        }
        #expect(hops == 2)
        #expect(animation.frames.contains { $0.bodyOffset == -SparrowAnimation.hopHeight })
        #expect(animation.frames.contains { $0.chirp > 0.9 })
        #expect(animation.frames.last?.chirp == 0)
        #expect(animation.frames.allSatisfy { $0.eye == .happy })
        #expect(SparrowAnimation.restPose(for: .new, showsBadge: true) == SparrowAnimation.restPose(for: .unread, showsBadge: true))
    }

    @Test func restPosesMatchTheirStates() {
        let unread = SparrowAnimation.restPose(for: .unread, showsBadge: true)
        #expect(unread.eye == .happy)
        #expect(unread.badgeScale == 1)

        let quiet = SparrowAnimation.restPose(for: .quiet, showsBadge: false)
        #expect(quiet.bodyOffset > 0)
        #expect(quiet.eye == .closed)
        #expect(quiet.zMark == nil)
        #expect(quiet.badgeScale == 0)

        let offline = SparrowAnimation.restPose(for: .offline, showsBadge: false)
        #expect(offline.dim == 0.5)
        #expect(offline.eye == .closed)
        #expect(offline.mirror == 1)

        let attention = SparrowAnimation.restPose(for: .attention, showsBadge: false)
        #expect(attention.eye == .wide)
        #expect(attention.bang == 1)

        let idle = SparrowAnimation.restPose(for: .idle, showsBadge: false)
        #expect(idle.eye == .open)
        #expect(idle.bodyOffset == 0 && idle.badgeScale == 0 && idle.bang == 0 && idle.dim == 1)
    }

    @Test func quietAndOfflineKeepTheBadgeWhenThereAreUnreadItems() {
        for state in [MenuBarIconState.quiet, .offline, .attention] {
            #expect(SparrowAnimation.restPose(for: state, showsBadge: true).badgeScale == 1, "\(state)")
            #expect(SparrowAnimation.restPose(for: state, showsBadge: false).badgeScale == 0, "\(state)")
        }
    }

    @Test func offlineTurnsBothWaysOnceAndRestsDimmed() {
        let frames = SparrowAnimation.animation(for: .offline, showsBadge: true).frames
        let mirrors = frames.map(\.mirror)
        #expect(mirrors.first == 1)
        #expect(mirrors.contains { $0 < -0.9 })
        #expect(mirrors.last == 1)
        // It turns left once and back: the sign changes exactly twice.
        let flips = zip(mirrors, mirrors.dropFirst()).count { ($0 >= 0) != ($1 >= 0) }
        #expect(flips == 2)
        #expect(frames.first?.dim == 1)
        #expect(frames.last?.dim == 0.5)
        // The dot keeps full strength while the bird dims.
        #expect(frames.allSatisfy { $0.badgeScale == 1 })
    }

    @Test func attentionShakesBothWays() {
        let tilts = SparrowAnimation.animation(for: .attention, showsBadge: false).frames.map(\.tilt)
        #expect(tilts.contains { $0 < -5 })
        #expect(tilts.contains { $0 > 5 })
        #expect(tilts.allSatisfy { abs($0) <= 10 })
        #expect(tilts.contains(-10) && tilts.contains(9))
    }

    @Test func quietFloatsTheZOnce() {
        let frames = SparrowAnimation.animation(for: .quiet, showsBadge: false).frames
        let marks = frames.compactMap(\.zMark)
        #expect(marks.first == 0)
        #expect(marks.contains { $0 > 0.9 })
        #expect(frames.first?.bodyOffset == 0)
        #expect(frames.last?.zMark == nil)
    }

    // MARK: Idle blink schedule

    private struct FixedGenerator: RandomNumberGenerator {
        var value: UInt64
        mutating func next() -> UInt64 { value }
    }

    @Test func blinkDelayIsBetweenTwoAndThreeMinutes() {
        #expect(IdleBlinkSchedule.delayRange == 120...180)
        var low = FixedGenerator(value: 0)
        var high = FixedGenerator(value: .max)
        #expect(IdleBlinkSchedule.nextDelay(using: &low) == 120)
        #expect(IdleBlinkSchedule.nextDelay(using: &high) <= 180)
        #expect(IdleBlinkSchedule.nextDelay(using: &high) > 179.99)
    }

    @Test func blinkDelayVaries() {
        var generator = SystemRandomNumberGenerator()
        let delays = (0..<50).map { _ in IdleBlinkSchedule.nextDelay(using: &generator) }
        #expect(delays.allSatisfy { IdleBlinkSchedule.delayRange.contains($0) })
        #expect(Set(delays).count > 1)
    }
}
