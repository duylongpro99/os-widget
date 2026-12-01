import SwiftUI
import WidgetKit

/// How strongly a control stands out from the text around it.
public enum ControlEmphasis: Equatable, Sendable {
    case primary
    case secondary
}

/// The colours text and controls use. On the gradient they follow the palette's ink; in the dimmed and
/// accented modes the system tints the content, so only opacity, fill versus outline and accentable
/// groups survive. The strong pill is solid and accentable there with its label cut out of the fill, the
/// soft pill stays a faint fill, so the primary action still reads as the primary one.
public struct AuroraInk {
    public let text: Color
    public let softFill: Color
    public let strongFill: Color
    /// The strong pill's label colour where colours survive; unused where the label is cut out.
    public let onStrongFill: Color
    public let rowFill: Color
    /// Whether the strong pill joins the system's accent group.
    public let strongPillAccentable: Bool
    /// Whether the strong pill's label is cut out of its fill. Where only opacity survives, a coloured
    /// label on a solid fill would vanish into it; a cut-out label shows the background through it.
    public let strongPillCutsOutLabel: Bool
    /// Whether the soft pill joins the system's accent group.
    public let softPillAccentable: Bool
    /// How loudly the row's check mark is drawn.
    public let checkEmphasis: ControlEmphasis
    /// The SF Symbol for the row's check mark.
    public let checkSymbol: String

    public init(colorScheme: ColorScheme, renderingMode: WidgetRenderingMode) {
        if renderingMode == .fullColor {
            let ink = Palette.ink(for: colorScheme).color
            text = ink
            softFill = ink.opacity(0.12)
            strongFill = ink
            onStrongFill = Palette.base(for: colorScheme).color
            rowFill = Palette.base(for: colorScheme).color.opacity(0.38)
            strongPillAccentable = false
            strongPillCutsOutLabel = false
            softPillAccentable = false
            checkEmphasis = .secondary
            checkSymbol = "checkmark.circle"
        } else {
            text = .primary
            softFill = Color.primary.opacity(0.12)
            strongFill = Color.primary
            onStrongFill = Color.black
            rowFill = Color.primary.opacity(0.08)
            strongPillAccentable = true
            strongPillCutsOutLabel = true
            softPillAccentable = false
            checkEmphasis = .primary
            checkSymbol = "checkmark.circle.fill"
        }
    }
}
