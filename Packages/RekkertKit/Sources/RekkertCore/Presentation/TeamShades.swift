import Foundation

/// The new look's team colours, as numbers so their contrast can be tested. Indexed by
/// `court % 8`, with the same hues as the classic palette.
public enum TeamShades {
    public struct RGB: Sendable, Hashable {
        public var red: Double
        public var green: Double
        public var blue: Double

        public init(red: Double, green: Double, blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }

        public init(hex: Int) {
            self.init(
                red: Double((hex >> 16) & 0xFF) / 255,
                green: Double((hex >> 8) & 0xFF) / 255,
                blue: Double(hex & 0xFF) / 255
            )
        }

        var luminance: Double {
            func linear(_ channel: Double) -> Double {
                channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
    }

    public struct Shade: Sendable, Hashable {
        public var light: RGB
        public var dark: RGB
        /// Text drawn on the fill.
        public var ink: RGB
        /// The team's name on black, in blackout.
        public var blackoutInk: RGB
        public var name: String
    }

    public struct Pair: Sendable, Hashable {
        public var a: Shade
        public var b: Shade
    }

    public static func contrast(_ one: RGB, _ other: RGB) -> Double {
        let (high, low) = (max(one.luminance, other.luminance), min(one.luminance, other.luminance))
        return (high + 0.05) / (low + 0.05)
    }

    public static func pair(forCourt court: Int) -> Pair {
        pairs[((court % pairs.count) + pairs.count) % pairs.count]
    }

    private static func shade(_ fill: Int, blackout: Int, _ name: String) -> Shade {
        Shade(light: RGB(hex: fill), dark: RGB(hex: fill), ink: RGB(hex: 0xFFFFFF), blackoutInk: RGB(hex: blackout), name: name)
    }

    public static let pairs: [Pair] = [
        Pair(a: shade(0x0A56D0, blackout: 0x3D7FF0, "blue"), b: shade(0xC24E08, blackout: 0xE0661A, "orange")),
        Pair(a: shade(0x7233BC, blackout: 0x945ED3, "purple"), b: shade(0x1A7F37, blackout: 0x1C8B3C, "green")),
        Pair(a: shade(0xE01772, blackout: 0xE71976, "pink"), b: shade(0x006E77, blackout: 0x008792, "teal")),
        Pair(a: shade(0xE22626, blackout: 0xE43333, "red"), b: shade(0x4B50E0, blackout: 0x676BE5, "indigo")),
        Pair(a: shade(0x986C45, blackout: 0x9D6F47, "brown"), b: shade(0x17715B, blackout: 0x1C896E, "mint")),
        Pair(a: shade(0x927000, blackout: 0x977400, "gold"), b: shade(0x006B96, blackout: 0x0082B6, "cyan")),
        Pair(a: shade(0xC432BF, blackout: 0xCB34C5, "magenta"), b: shade(0x5A6A19, blackout: 0x6E811E, "olive")),
        Pair(a: shade(0x334C9E, blackout: 0x5B75CA, "navy"), b: shade(0xE32613, blackout: 0xEB2714, "coral")),
    ]
}
