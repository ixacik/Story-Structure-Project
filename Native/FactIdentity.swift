import AppKit

enum FactIdentity {
    private static let palette: [(dark: UInt32, light: UInt32, lightFill: UInt32)] = [
        (0xd4a8ff, 0x572a54, 0xe1bed9), (0xf3a4ca, 0x503261, 0xd7c2e0),
        (0xffb49e, 0x413366, 0xd1c5e8), (0xf1d17f, 0x313c71, 0xc6cbed),
        (0xacdaa9, 0x25435e, 0xbacfe7), (0x8dd8d8, 0x1e4963, 0xb6d4e0),
        (0x98c1ff, 0x1a514f, 0xb5d9d4), (0xb4a8f3, 0x355244, 0xc8dcd0)
    ]

    static var lightWash: [NSColor] {
        [1, 3, 5, 7, 8].map { fill(for: $0, dark: false) }
    }

    static func label(for id: Int) -> String { "F\(id)" }

    static func ink(for id: Int, dark: Bool) -> NSColor {
        guard id > 0 else { return .secondaryLabelColor }
        let pair = palette[(id - 1) % palette.count]
        return color(dark ? pair.dark : pair.light)
    }

    static func fill(for id: Int, dark: Bool) -> NSColor {
        if dark || id < 1 { return ink(for: id, dark: dark).withAlphaComponent(0.26) }
        return color(palette[(id - 1) % palette.count].lightFill)
    }

    private static func color(_ code: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((code >> 16) & 255) / 255,
                green: CGFloat((code >> 8) & 255) / 255,
                blue: CGFloat(code & 255) / 255, alpha: 1)
    }
}
