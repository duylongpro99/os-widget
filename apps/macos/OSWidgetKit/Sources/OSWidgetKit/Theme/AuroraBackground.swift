import SwiftUI
import WidgetKit

/// The soft Aurora gradient of a palette: the first stop glows from the top left, the third from the
/// bottom right, and the middle stop blends into the light or dark base. Light or dark stops follow
/// `colorScheme`.
///
/// In the dimmed and accented widget modes the system tints or desaturates the content, so the
/// gradient is left out and the system's own plain widget background shows through.
public struct AuroraBackground: View {
    private let palette: Palette

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    public init(palette: Palette) {
        self.palette = palette
    }

    public var body: some View {
        if renderingMode == .fullColor {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.5, 0.5], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: Self.meshColors(palette: palette, dark: colorScheme == .dark).map(\.color)
            )
        } else {
            Color.clear
        }
    }

    /// The nine mesh colours, row by row from the top left.
    static func meshColors(palette: Palette, dark: Bool) -> [PaletteColor] {
        let stops = palette.stops(dark: dark)
        let first = stops[0], middle = stops[1], last = stops[2]
        let centre = middle.mixed(with: Palette.base(dark: dark), fraction: 0.55)
        return [
            first, first.mixed(with: middle, fraction: 0.5), middle,
            first.mixed(with: centre, fraction: 0.5), centre, middle.mixed(with: last, fraction: 0.5),
            centre, centre.mixed(with: last, fraction: 0.5), last,
        ]
    }
}

#Preview("Aurora palettes") {
    VStack(spacing: 8) {
        ForEach(Palette.allCases, id: \.self) { palette in
            AuroraBackground(palette: palette)
                .frame(width: 170, height: 80)
                .clipShape(.rect(cornerRadius: 20))
                .overlay(Text(palette.displayName).font(.headline))
        }
    }
    .padding()
}
