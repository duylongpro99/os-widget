// Draws the What's up app icon, Sẻ on the "Trà xanh" Aurora gradient, and writes the ten PNGs of the
// macOS app icon set with their Contents.json. The bird comes from the app's own SparrowGeometry, so the
// icon can be redrawn whenever the geometry changes.
//
// Usage (from the repository root):
//   K=apps/macos/OSWidgetKit/Sources/OSWidgetKit
//   swiftc -parse-as-library -O -o "$TMPDIR/render-app-icon" scripts/render-app-icon.swift \
//     "$K/Theme/SparrowGeometry.swift" "$K/MenuBar/SparrowPose.swift"
//   "$TMPDIR/render-app-icon" apps/macos/App/Assets.xcassets/AppIcon.appiconset
//
// An app icon cannot change with the time of day, so it keeps one palette: "Trà xanh" (#d6e2bf,
// #a9c8a4, #7fae9f), the palette of the Sẻ card in the approved design.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
struct RenderAppIcon {
    static func main() throws {
        let arguments = CommandLine.arguments
        guard arguments.count == 2 else {
            FileHandle.standardError.write(Data("usage: render-app-icon <AppIcon.appiconset directory>\n".utf8))
            exit(2)
        }
        let folder = URL(fileURLWithPath: arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var images: [[String: String]] = []
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
                try write(icon(pixels: points * scale), to: folder.appendingPathComponent(name))
                images.append(["filename": name, "idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)"])
            }
        }
        let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
        let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
        try json.write(to: folder.appendingPathComponent("Contents.json"))
        print("wrote \(images.count) icons to \(folder.path)")
    }

    // MARK: Drawing

    /// Drawn on the standard 1024 canvas and scaled down, so every size has the same proportions.
    static func icon(pixels: Int) -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(
            data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        // y down, like the design grid.
        context.translateBy(x: 0, y: CGFloat(pixels))
        context.scaleBy(x: CGFloat(pixels) / 1024, y: -CGFloat(pixels) / 1024)
        context.interpolationQuality = .high

        // The macOS icon grid: an 824 squircle centred on the 1024 canvas, corners at 22.5 %.
        let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
        let squircle = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

        // Soft drop shadow below the tile.
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: rgb(0x141e3c, alpha: 0.22))
        context.addPath(squircle)
        context.setFillColor(rgb(0xa9c8a4))
        context.fillPath()
        context.restoreGState()

        // Aurora mesh: the middle stop as the base, the light stop glowing from the top left and the deep
        // stop from the bottom right.
        context.saveGState()
        context.addPath(squircle)
        context.clip()
        context.setFillColor(rgb(0xa9c8a4))
        context.fill(tile)
        glow(rgb(0xd6e2bf), at: CGPoint(x: tile.minX, y: tile.minY), radii: CGSize(width: tile.width * 0.8, height: tile.height * 1.1), in: context)
        glow(rgb(0x7fae9f), at: CGPoint(x: tile.maxX, y: tile.maxY), radii: CGSize(width: tile.width * 0.9, height: tile.height * 1.2), in: context)
        // Faint inner highlight along the edge.
        context.addPath(squircle)
        context.setStrokeColor(rgb(0xffffff, alpha: 0.35))
        context.setLineWidth(16)
        context.strokePath()
        context.restoreGState()

        // Sẻ, idle, filling 60 % of the tile, with the eye and wing cut through to the gradient. Tiny sizes
        // drop the feet, grow the bird and widen the wing cut so it still reads.
        let tiny = pixels <= 32
        let birdSize = tile.width * (tiny ? 0.72 : 0.6)
        context.saveGState()
        context.translateBy(x: tile.midX - birdSize / 2, y: tile.midY - birdSize / 2)
        context.scaleBy(x: birdSize / 24, y: birdSize / 24)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(rgb(0x1f2430))
        let pose = SparrowPose()
        fill(SparrowGeometry.silhouette(for: pose, feet: !tiny), in: context)
        context.setBlendMode(.clear)
        fill(SparrowGeometry.cutouts(for: pose, wingWidth: tiny ? 2.4 : SparrowGeometry.lineWidth), in: context)
        context.setBlendMode(.normal)
        context.endTransparencyLayer()
        context.restoreGState()

        return context.makeImage()!
    }

    /// A radial glow of `colour` fading out at 70 % of an ellipse with the given radii, like the CSS
    /// `radial-gradient(… at corner, colour 0, transparent 70%)` of the design.
    static func glow(_ colour: CGColor, at centre: CGPoint, radii: CGSize, in context: CGContext) {
        let clear = colour.copy(alpha: 0)!
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [colour, clear] as CFArray, locations: [0, 0.7])!
        context.saveGState()
        context.translateBy(x: centre.x, y: centre.y)
        context.scaleBy(x: radii.width, y: radii.height)
        context.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        context.restoreGState()
    }

    static func fill(_ paths: [CGPath], in context: CGContext) {
        for path in paths {
            context.addPath(path)
            context.fillPath()
        }
    }

    static func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: alpha
        )
    }

    static func write(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }
}
