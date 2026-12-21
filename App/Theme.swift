import SwiftUI

/// Colours and type from the web prototype: dark soil, glowing roots,
/// gold for messages, coral for the trace.
enum Theme {
    static let bg = Color(hex: 0x17110D)
    static let sky = Color(hex: 0x0F0B09)
    static let panel = Color(hex: 0x221912)
    static let raised = Color(hex: 0x2E231A)
    static let line = Color(hex: 0x3D2F24)
    static let ink = Color(hex: 0xF3EBE1)
    static let muted = Color(hex: 0xB3A291)
    static let faded = Color(hex: 0x6D5D50)
    static let root = Color(hex: 0xC6DF78)
    static let rootDim = Color(hex: 0x6F8A32)
    static let onRoot = Color(hex: 0x16200A)
    static let hot = Color(hex: 0xFF6B4A)
    static let gold = Color(hex: 0xF0C870)
    static let building = Color(hex: 0x241A13)
    static let ground = Color(hex: 0x4A3A2C)

    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// A rounded panel like the web prototype's cards.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.line))
    }
}

struct PillButtonStyle: ButtonStyle {
    var primary = false

    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration, primary: primary)
    }

    private struct PillBody: View {
        let configuration: ButtonStyleConfiguration
        let primary: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.body.weight(.semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .frame(maxWidth: .infinity)
                .foregroundStyle(primary ? Theme.onRoot : Theme.ink)
                .background(primary ? Theme.root : Theme.raised, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(primary ? Theme.root : Theme.line))
                .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
        }
    }
}
