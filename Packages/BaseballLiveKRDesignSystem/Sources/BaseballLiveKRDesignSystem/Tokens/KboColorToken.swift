import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

public enum KboColorToken {
    public static let backgroundPrimary = adaptive(light: RGB.hex(0xF0F0F0), dark: RGB.hex(0x171717))
    public static let backgroundSecondary = adaptive(light: RGB.hex(0xFAFAFA), dark: RGB.hex(0x262626))
    // The page gradient stays shallow so cards stand out by the same step from top to bottom.
    public static let appBackgroundTop = adaptive(light: RGB.hex(0xF5F5F5), dark: RGB.hex(0x1A1A1A))
    public static let appBackgroundPrimary = backgroundPrimary
    public static let appBackgroundSecondary = adaptive(light: RGB.hex(0xEBEBEB), dark: RGB.hex(0x141414))
    public static let scoreboardSpotlightSurface = Color.white
    public static let surfaceCard = adaptive(light: RGB.hex(0xFFFFFF), dark: RGB.hex(0x242424))
    public static let surfaceElevated = adaptive(light: RGB.hex(0xFFFFFF), dark: RGB.hex(0x2C2C2C))
    /// Opaque base under the team gradient of the featured game. White text sits on it in both appearances.
    public static let featuredGameBase = adaptive(light: RGB.hex(0x3A3D42), dark: RGB.hex(0x24262A))
    public static let borderMuted = adaptive(light: RGB.hex(0xC4C4C4), dark: RGB.hex(0xFFFFFF, alpha: 0.20))
    public static let borderEmphasized = adaptive(light: RGB.hex(0xA8A8A8), dark: RGB.hex(0x6E6E6E))
    /// Drawn over a border in a team color. Navy and black team colors vanish on dark surfaces without it.
    public static let teamBorderLift = adaptive(light: RGB.hex(0xFFFFFF, alpha: 0), dark: RGB.hex(0xFFFFFF, alpha: 0.30))
    /// Fill of a ball, strike or out lamp that is off. Kept lighter than the borders so it doesn't read as lit.
    public static let countLampOff = adaptive(light: RGB.hex(0xD4D4D4), dark: RGB.hex(0x525252))
    public static let shadow = adaptive(light: RGB.hex(0x000000), dark: RGB.hex(0x000000))

    public static let textPrimary = adaptive(light: RGB.hex(0x171717), dark: RGB.hex(0xFAFAFA))
    public static let textSecondary = adaptive(light: RGB.hex(0x696969), dark: RGB.hex(0xA3A3A3))
    public static let textMuted = adaptive(light: RGB.hex(0xA3A3A3), dark: RGB.hex(0x737373))
    public static let scoreboardSpotlightTextPrimary = fixed(RGB.hex(0x171717))
    public static let scoreboardSpotlightTextSecondary = fixed(RGB.hex(0x737373)).opacity(0.86)

    public static let accentNeutral = adaptive(light: RGB.hex(0x262626), dark: RGB.hex(0xEBEBEB))
    public static let accentBlue = adaptive(light: RGB.hex(0x00458C), dark: RGB.hex(0xA0CAFF))
    public static let accentTeal = adaptive(light: RGB.hex(0x005348), dark: RGB.hex(0x83DAC9))

    public static let statusLive = adaptive(light: RGB.hex(0xA50C25), dark: RGB.hex(0xFFC6C1))
    public static let statusFinal = adaptive(light: RGB.hex(0x737373), dark: RGB.hex(0xA3A3A3))
    public static let statusDelayed = adaptive(light: RGB.hex(0x745B00), dark: RGB.hex(0xFDCF4F))
    public static let statusScheduled = adaptive(light: RGB.hex(0x00458C), dark: RGB.hex(0xA0CAFF))

    public static let success = adaptive(light: RGB.hex(0x007004), dark: RGB.hex(0x9FE59B))
    public static let warning = statusDelayed
    public static let danger = statusLive

    // Broadcast graphics drawn over the live ballpark artwork. The artwork is always a night
    // scene, so these stay fixed in both appearances.
    public static let broadcastBoard = fixed(RGB.hex(0x0B0E13))
    public static let broadcastTurf = fixed(RGB.hex(0x1F4A22))
    public static let broadcastRunner = fixed(RGB.hex(0xFFC82E))
    public static let broadcastLive = fixed(RGB.hex(0xE5352B))
    public static let broadcastBall = fixed(RGB.hex(0x2FB457))
    public static let broadcastStrike = fixed(RGB.hex(0xF2B01E))
    public static let broadcastOut = fixed(RGB.hex(0xE5352B))

    private struct RGB {
        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        init(_ red: Double, _ green: Double, _ blue: Double, alpha: Double = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }

        static func hex(_ value: Int, alpha: Double = 1) -> RGB {
            RGB(
                Double((value >> 16) & 0xFF) / 255.0,
                Double((value >> 8) & 0xFF) / 255.0,
                Double(value & 0xFF) / 255.0,
                alpha: alpha
            )
        }
    }

    private static func fixed(_ rgb: RGB) -> Color {
        Color(red: rgb.red, green: rgb.green, blue: rgb.blue, opacity: rgb.alpha)
    }

    private static func adaptive(light: RGB, dark: RGB) -> Color {
#if canImport(AppKit)
        Color(NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            let selected = match == .darkAqua ? dark : light
            return NSColor(
                calibratedRed: selected.red,
                green: selected.green,
                blue: selected.blue,
                alpha: selected.alpha
            )
        })
#elseif canImport(UIKit)
        Color(UIColor { traits in
            let selected = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: selected.red,
                green: selected.green,
                blue: selected.blue,
                alpha: selected.alpha
            )
        })
#else
        fixed(dark)
#endif
    }
}
