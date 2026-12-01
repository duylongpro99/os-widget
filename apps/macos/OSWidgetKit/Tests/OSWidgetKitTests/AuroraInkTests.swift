import SwiftUI
import Testing
import WidgetKit

@testable import OSWidgetKit

/// The controls' ink in each widget rendering mode.
struct AuroraInkTests {
    private let tintedModes: [WidgetRenderingMode] = [.accented, .vibrant]

    @Test func strongPillDiffersFromSoftPillWhenTinted() {
        for mode in tintedModes {
            let ink = AuroraInk(colorScheme: .dark, renderingMode: mode)
            #expect(ink.strongFill != ink.softFill)
            #expect(ink.strongPillAccentable)
            #expect(ink.strongPillCutsOutLabel)
            #expect(!ink.softPillAccentable)
        }
    }

    @Test func checkMarkIsNotSecondaryWhenTinted() {
        for mode in tintedModes {
            let ink = AuroraInk(colorScheme: .light, renderingMode: mode)
            #expect(ink.checkEmphasis == .primary)
            #expect(ink.checkSymbol == "checkmark.circle.fill")
        }
    }

    @Test func fullColorKeepsItsValues() {
        for scheme in [ColorScheme.light, .dark] {
            let ink = AuroraInk(colorScheme: scheme, renderingMode: .fullColor)
            let text = Palette.ink(for: scheme).color
            let base = Palette.base(for: scheme).color
            #expect(ink.text == text)
            #expect(ink.softFill == text.opacity(0.12))
            #expect(ink.strongFill == text)
            #expect(ink.onStrongFill == base)
            #expect(ink.rowFill == base.opacity(0.38))
            #expect(!ink.strongPillAccentable)
            #expect(!ink.strongPillCutsOutLabel)
            #expect(ink.checkEmphasis == .secondary)
            #expect(ink.checkSymbol == "checkmark.circle")
        }
    }
}
