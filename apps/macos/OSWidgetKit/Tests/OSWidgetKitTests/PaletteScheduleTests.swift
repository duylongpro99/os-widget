import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Palette schedule")
struct PaletteScheduleTests {
    private func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    private var saigon: Calendar { calendar("Asia/Saigon") }
    private var newYork: Calendar { calendar("America/New_York") }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// The palette of each slot of a day, in slot order (05, 09, 13, 17, 20).
    private func slotPalettes(_ year: Int, _ month: Int, _ day: Int, in calendar: Calendar) -> [Palette] {
        PaletteSchedule.slotStartHours.map {
            PaletteSchedule.palette(at: date(year, month, day, $0, 30, in: calendar), calendar: calendar)
        }
    }

    @Test func eachDayUsesAllFivePalettesOnce() {
        let cal = saigon
        for day in 1...60 {
            let start = date(2026, 11, 1, 12, in: cal)
            let noon = cal.date(byAdding: .day, value: day, to: start)!
            let parts = cal.dateComponents([.year, .month, .day], from: noon)
            let palettes = slotPalettes(parts.year!, parts.month!, parts.day!, in: cal)
            #expect(Set(palettes) == Set(Palette.allCases))
            #expect(palettes.count == 5)
        }
    }

    @Test func sameDayGivesSameOrder() {
        let cal = saigon
        let first = slotPalettes(2026, 11, 30, in: cal)
        let second = slotPalettes(2026, 11, 30, in: cal)
        #expect(first == second)
        #expect(PaletteSchedule.order(forDayOf: date(2026, 11, 30, 6, in: cal), calendar: cal)
            == PaletteSchedule.order(forDayOf: date(2026, 11, 30, 23, in: cal), calendar: cal))
    }

    @Test func orderChangesAcrossDays() {
        let cal = saigon
        let orders = Set((1...30).map { slotPalettes(2026, 11, $0, in: cal) })
        #expect(orders.count > 1)
    }

    @Test func orderIsFixedForAKnownDay() {
        // The app and the widget extension are separate processes; a pinned order catches any change to
        // the seed or the generator that would make them, or two releases, disagree.
        let cal = saigon
        #expect(PaletteSchedule.order(forDayOf: date(2026, 11, 30, 12, in: cal), calendar: cal)
            == [.dusty, .mist, .ocean, .lavender, .matcha])
        #expect(PaletteSchedule.order(forDayOf: date(2027, 1, 1, 12, in: cal), calendar: cal)
            == [.matcha, .mist, .ocean, .dusty, .lavender])
    }

    @Test func consecutiveDaysDoNotRepeatTheSameSlotPalette() {
        // A weak shuffle keeps a slot on the same palette day after day; across a year each slot should
        // repeat the previous day's palette about one day in five.
        let cal = saigon
        let start = date(2026, 1, 1, 12, in: cal)
        let orders = (0..<365).map {
            PaletteSchedule.order(forDayOf: cal.date(byAdding: .day, value: $0, to: start)!, calendar: cal)
        }
        for slot in PaletteSchedule.slotStartHours.indices {
            let repeats = zip(orders, orders.dropFirst()).filter { $0[slot] == $1[slot] }.count
            #expect(repeats < 120, "slot \(slot) repeats on \(repeats) of 364 days")
        }
        #expect(Set(orders).count > 60)
    }

    @Test func orderDependsOnTheLocalDayNotTheInstant() {
        let order = PaletteSchedule.order(forDayOf: date(2026, 11, 30, 10, in: saigon), calendar: saigon)
        let sameLocalDay = PaletteSchedule.order(forDayOf: date(2026, 11, 30, 10, in: newYork), calendar: newYork)
        #expect(order == sameLocalDay)
    }

    @Test func slotsFollowTheDayOrder() {
        let cal = saigon
        let order = PaletteSchedule.order(forDayOf: date(2026, 11, 30, 12, in: cal), calendar: cal)
        #expect(slotPalettes(2026, 11, 30, in: cal) == order)
    }

    @Test func morningBoundaryAtFive() {
        let cal = saigon
        let order = PaletteSchedule.order(forDayOf: date(2026, 11, 30, 12, in: cal), calendar: cal)
        let previousOrder = PaletteSchedule.order(forDayOf: date(2026, 11, 29, 12, in: cal), calendar: cal)
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 4, 59, in: cal), calendar: cal) == previousOrder[4])
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 5, 0, in: cal), calendar: cal) == order[0])
    }

    @Test func eveningBoundaryAtTwenty() {
        let cal = saigon
        let order = PaletteSchedule.order(forDayOf: date(2026, 11, 30, 12, in: cal), calendar: cal)
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 19, 59, in: cal), calendar: cal) == order[3])
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 20, 0, in: cal), calendar: cal) == order[4])
    }

    @Test func innerBoundaries() {
        let cal = saigon
        let order = PaletteSchedule.order(forDayOf: date(2026, 11, 30, 12, in: cal), calendar: cal)
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 8, 59, in: cal), calendar: cal) == order[0])
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 9, 0, in: cal), calendar: cal) == order[1])
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 13, 0, in: cal), calendar: cal) == order[2])
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 17, 0, in: cal), calendar: cal) == order[3])
    }

    @Test func afterMidnightKeepsThePreviousEveningPalette() {
        let cal = saigon
        let evening = PaletteSchedule.palette(at: date(2026, 11, 29, 20, 0, in: cal), calendar: cal)
        #expect(PaletteSchedule.palette(at: date(2026, 11, 30, 0, 30, in: cal), calendar: cal) == evening)
        #expect(PaletteSchedule.palette(at: date(2026, 11, 29, 23, 59, in: cal), calendar: cal) == evening)
    }

    @Test func afterMidnightAcrossAMonthAndYear() {
        let cal = saigon
        let evening = PaletteSchedule.palette(at: date(2026, 12, 31, 20, 0, in: cal), calendar: cal)
        #expect(PaletteSchedule.palette(at: date(2027, 1, 1, 0, 30, in: cal), calendar: cal) == evening)
    }

    @Test func nextChangeIsTheNextSlotStart() {
        let cal = saigon
        #expect(PaletteSchedule.nextChange(after: date(2026, 11, 30, 10, 15, in: cal), calendar: cal)
            == date(2026, 11, 30, 13, in: cal))
        #expect(PaletteSchedule.nextChange(after: date(2026, 11, 30, 17, 0, in: cal), calendar: cal)
            == date(2026, 11, 30, 20, in: cal))
    }

    @Test func nextChangeAcrossMidnight() {
        let cal = saigon
        #expect(PaletteSchedule.nextChange(after: date(2026, 11, 30, 20, 0, in: cal), calendar: cal)
            == date(2026, 12, 1, 5, in: cal))
        #expect(PaletteSchedule.nextChange(after: date(2026, 12, 31, 22, 45, in: cal), calendar: cal)
            == date(2027, 1, 1, 5, in: cal))
        #expect(PaletteSchedule.nextChange(after: date(2026, 12, 1, 0, 30, in: cal), calendar: cal)
            == date(2026, 12, 1, 5, in: cal))
    }

    @Test func nextChangeOnSpringForwardDay() {
        let cal = newYork
        let start = date(2026, 3, 8, 0, 30, in: cal)
        let next = PaletteSchedule.nextChange(after: start, calendar: cal)
        #expect(next == date(2026, 3, 8, 5, in: cal))
        #expect(next.timeIntervalSince(start) == 3.5 * 3600)
        #expect(cal.component(.hour, from: next) == 5)
    }

    @Test func nextChangeOnFallBackDay() {
        let cal = newYork
        let start = date(2026, 11, 1, 0, 30, in: cal)
        let next = PaletteSchedule.nextChange(after: start, calendar: cal)
        #expect(next == date(2026, 11, 1, 5, in: cal))
        #expect(next.timeIntervalSince(start) == 5.5 * 3600)
    }

    @Test func paletteOnSpringForwardDayFollowsLocalHours() {
        let cal = newYork
        let order = PaletteSchedule.order(forDayOf: date(2026, 3, 8, 12, in: cal), calendar: cal)
        let previousOrder = PaletteSchedule.order(forDayOf: date(2026, 3, 7, 12, in: cal), calendar: cal)
        #expect(PaletteSchedule.palette(at: date(2026, 3, 8, 3, 30, in: cal), calendar: cal) == previousOrder[4])
        #expect(PaletteSchedule.palette(at: date(2026, 3, 8, 5, 0, in: cal), calendar: cal) == order[0])
    }

    @Test func everyPaletteHasThreeStopsPerAppearanceAndAName() {
        for palette in Palette.allCases {
            #expect(palette.lightStops.count == 3)
            #expect(palette.darkStops.count == 3)
            #expect(!palette.displayName.isEmpty)
        }
    }

    @Test func paletteColoursMatchTheApprovedDesign() {
        #expect(Palette.mist.lightStops == [PaletteColor(hex: 0xb8d4c8), PaletteColor(hex: 0xa9c1dc), PaletteColor(hex: 0xc7bfe0)])
        #expect(Palette.lavender.darkStops == [PaletteColor(hex: 0x4d4366), PaletteColor(hex: 0x424a6e), PaletteColor(hex: 0x384f6c)])
        #expect(Palette.ink(dark: false) == PaletteColor(hex: 0x1f2430))
        #expect(Palette.ink(dark: true) == PaletteColor(hex: 0xeef0f4))
    }
}
