import SwiftUI

// The colours of AMS Beast Mode, shared by the app and its Lock Screen clock.
// Earth colours of a barbarian toy: rust, burnt orange, moss, ochre, maroon, storm blue, plum — matte, no glow.

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
    /// One colour by day, another by night.
    init(day: UInt32, night: UInt32) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { a in
            let dark = a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let h = dark ? night : day
            return NSColor(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1)
        })
        #else
        self.init(uiColor: UIColor { t in
            let h = t.userInterfaceStyle == .dark ? night : day
            return UIColor(red: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1)
        })
        #endif
    }
}

/// One of the seven list colours: the fill, the words on it, and a darker edge under it.
struct Paint: Identifiable {
    let id: Int
    let name: String
    let fill: Color
    let ink: Color
    let deep: Color

    private static func make(_ id: Int, _ name: String, _ day: UInt32, _ night: UInt32, inkDay: UInt32, inkNight: UInt32) -> Paint {
        func darker(_ h: UInt32) -> UInt32 {
            let r = UInt32(Double((h >> 16) & 0xFF) * 0.62), g = UInt32(Double((h >> 8) & 0xFF) * 0.62), b = UInt32(Double(h & 0xFF) * 0.62)
            return (r << 16) | (g << 8) | b
        }
        return Paint(id: id, name: name, fill: Color(day: day, night: night), ink: Color(day: inkDay, night: inkNight),
                     deep: Color(day: darker(day), night: darker(night)))
    }

    static let ivory: UInt32 = 0xF6EFDC
    static let soot: UInt32 = 0x1A120C

    static let all: [Paint] = [
        make(0, "Rust", 0xA8321E, 0xC8452F, inkDay: ivory, inkNight: ivory),
        make(1, "Orange", 0xD0621F, 0xE8782E, inkDay: soot, inkNight: soot),
        make(2, "Moss", 0x4F6B2C, 0x8DA85A, inkDay: ivory, inkNight: soot),
        make(3, "Ochre", 0xC2952A, 0xD9A92F, inkDay: soot, inkNight: soot),
        make(4, "Maroon", 0x6E1B1B, 0x9C3535, inkDay: ivory, inkNight: ivory),
        make(5, "Storm", 0x34507E, 0x6F8FC4, inkDay: ivory, inkNight: soot),
        make(6, "Plum", 0x6B3A6E, 0xA974AD, inkDay: ivory, inkNight: soot),
    ]
    static func of(_ index: Int) -> Paint { all[((index % all.count) + all.count) % all.count] }
}

/// The few colours that are not a list colour.
enum Look {
    /// The page: white by day, dark grey by night (the owner's pick, 16 Dec 2026: no brownish backgrounds).
    static let page = Color(day: 0xFFFFFF, night: 0x121214)
    /// A card on the page.
    static let card = Color(day: 0xF0F0F3, night: 0x232326)
    /// A field inside a card.
    static let field = Color(day: 0xE1E1E6, night: 0x34343A)
    static let text = Color(day: 0x111113, night: 0xFFFFFF)
    static let soft = Color(day: 0x4A4A50, night: 0xC8C8CE)
    /// The app's own colour (titles, Cancel and Save).
    static let rust = Color(day: 0xA8321E, night: 0xE0604A)
    static let orange = Color(day: 0xD0621F, night: 0xE8782E)
    static let moss = Color(day: 0x4F6B2C, night: 0x8DA85A)
    static let ochre = Color(day: 0xA67C12, night: 0xD9A92F)
    static let maroon = Color(day: 0x6E1B1B, night: 0xA63A3A)
    /// The app icon's blue (0.6: the list page's title); lighter by night so it reads on the dark page.
    static let blue = Color(day: 0x30537E, night: 0x7FA6D6)
    static let fur = Color(day: 0x5C5C62, night: 0x5C5C62)
    static let ivory = Color(hex: 0xF6EFDC)
    static let soot = Color(hex: 0x1A120C)
    /// A skipped task: its own colour, used for nothing else.
    static let skipped = Color(day: 0x6B3A6E, night: 0xA974AD)
    static let skippedInk = Color(day: 0xF6EFDC, night: 0x1A120C)
    /// Over its time: one signal colour, used for nothing else.
    static let over = Color(day: 0xB3261E, night: 0xFF6B5A)

    /// Heavy, narrow letters for titles and the clock.
    static func heavy(_ size: CGFloat) -> Font { .system(size: size, weight: .black).width(.compressed) }
}
