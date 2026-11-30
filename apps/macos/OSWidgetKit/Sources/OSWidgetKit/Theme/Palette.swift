import SwiftUI

/// An sRGB colour stored as plain numbers, so palettes can be compared in tests and mixed for gradients.
public struct PaletteColor: Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// A colour from a `0xRRGGBB` value, as written in CSS.
    public init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// `fraction` of `self` and the rest of `other`, like CSS `color-mix(in srgb, self fraction, other)`.
    public func mixed(with other: PaletteColor, fraction: Double) -> PaletteColor {
        PaletteColor(
            red: red * fraction + other.red * (1 - fraction),
            green: green * fraction + other.green * (1 - fraction),
            blue: blue * fraction + other.blue * (1 - fraction)
        )
    }

    public var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }
}

/// The five soft gradient palettes. Each has three stops for light mode and three for dark mode;
/// `PaletteSchedule` decides which one is showing.
public enum Palette: String, CaseIterable, Codable, Hashable, Sendable {
    case mist
    case matcha
    case ocean
    case dusty
    case lavender

    public var displayName: String {
        switch self {
        case .mist: "Sương sớm"
        case .matcha: "Trà xanh"
        case .ocean: "Biển lặng"
        case .dusty: "Hoàng hôn dịu"
        case .lavender: "Oải hương"
        }
    }

    public var lightStops: [PaletteColor] {
        switch self {
        case .mist: [PaletteColor(hex: 0xb8d4c8), PaletteColor(hex: 0xa9c1dc), PaletteColor(hex: 0xc7bfe0)]
        case .matcha: [PaletteColor(hex: 0xd6e2bf), PaletteColor(hex: 0xa9c8a4), PaletteColor(hex: 0x7fae9f)]
        case .ocean: [PaletteColor(hex: 0xc3dde3), PaletteColor(hex: 0x9fc1d4), PaletteColor(hex: 0x8aa6c6)]
        case .dusty: [PaletteColor(hex: 0xefcfd2), PaletteColor(hex: 0xd6c3dd), PaletteColor(hex: 0xb4c3dc)]
        case .lavender: [PaletteColor(hex: 0xe3d9ef), PaletteColor(hex: 0xc5c3e6), PaletteColor(hex: 0xa9b8dc)]
        }
    }

    public var darkStops: [PaletteColor] {
        switch self {
        case .mist: [PaletteColor(hex: 0x3d5a52), PaletteColor(hex: 0x3b5170), PaletteColor(hex: 0x4f4870)]
        case .matcha: [PaletteColor(hex: 0x4a5a3c), PaletteColor(hex: 0x3c5c4a), PaletteColor(hex: 0x2f5752)]
        case .ocean: [PaletteColor(hex: 0x2f5560), PaletteColor(hex: 0x2f4c66), PaletteColor(hex: 0x33456a)]
        case .dusty: [PaletteColor(hex: 0x6a4a55), PaletteColor(hex: 0x574a66), PaletteColor(hex: 0x3f5068)]
        case .lavender: [PaletteColor(hex: 0x4d4366), PaletteColor(hex: 0x424a6e), PaletteColor(hex: 0x384f6c)]
        }
    }

    public func stops(dark: Bool) -> [PaletteColor] {
        dark ? darkStops : lightStops
    }

    public func stops(for colorScheme: ColorScheme) -> [PaletteColor] {
        stops(dark: colorScheme == .dark)
    }

    /// Text colour on any palette.
    public static func ink(dark: Bool) -> PaletteColor {
        dark ? PaletteColor(hex: 0xeef0f4) : PaletteColor(hex: 0x1f2430)
    }

    public static func ink(for colorScheme: ColorScheme) -> PaletteColor {
        ink(dark: colorScheme == .dark)
    }

    /// The neutral base the gradient blends into: white in light mode, near black in dark mode.
    public static func base(dark: Bool) -> PaletteColor {
        dark ? PaletteColor(hex: 0x10131a) : PaletteColor(hex: 0xffffff)
    }

    public static func base(for colorScheme: ColorScheme) -> PaletteColor {
        base(dark: colorScheme == .dark)
    }
}
