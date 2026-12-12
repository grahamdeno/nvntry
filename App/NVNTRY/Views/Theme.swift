import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Color {
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

/// Design system tokens (docs/design-system/README.md). Contrast checked to WCAG AA.
enum Theme {
    // Palette from the app icon: slate background, gold wrench, platinum key. Contrast checked to WCAG AA.
    static let ground = Color.dynamic(light: 0xF3F1EC, dark: 0x171A23)
    static let text = Color.dynamic(light: 0x17191F, dark: 0xECEDEF)
    static let secondary = Color.dynamic(light: 0x4E5360, dark: 0xA3A7B0)
    static let accent = Color.dynamic(light: 0x8A5F14, dark: 0xDAAA62)
    /// Links, chevrons and app tint. Gold is kept for the one thing on each screen that needs you.
    static let platinum = Color.dynamic(light: 0x4E5360, dark: 0xC9CCD3)
    /// Text on a gold button: white in light mode, slate in dark mode (gold is too light for white text).
    static let onAccent = Color.dynamic(light: 0xFFFFFF, dark: 0x171A23)
    static let highlight = Color.dynamic(light: 0xF6E3BF, dark: 0xF9C059)
    static let dueFill = Color.dynamic(light: 0xF6E3BF, dark: 0x3A2E17)
    static let dueText = Color.dynamic(light: 0x7A4A00, dark: 0xF2C46E)
    static let overdueFill = Color.dynamic(light: 0xF7CBC6, dark: 0x4A1F1C)
    static let overdueText = Color.dynamic(light: 0x9B1C14, dark: 0xFF9B92)
    static let floor = Color.dynamic(light: 0xFFFFFF, dark: 0x262B36)
    static let floorSide = Color.dynamic(light: 0xC9C4B8, dark: 0x0E1016)
    static let wall = Color.dynamic(light: 0x17191F, dark: 0xECEDEF)
    static let labelGround = Color.dynamic(light: 0xFFFFFF, dark: 0x1F232D)
}

extension DueState {
    /// Shape as well as color, so status never depends on color alone.
    var symbol: String {
        switch self {
        case .ok: return "circle.fill"
        case .soon: return "triangle"
        case .due: return "triangle.fill"
        case .overdue: return "square.fill"
        }
    }

    var word: String {
        switch self {
        case .ok: return "OK"
        case .soon: return "Soon"
        case .due: return "Due"
        case .overdue: return "Overdue"
        }
    }

    var textColor: Color {
        switch self {
        case .ok, .soon: return Theme.secondary
        case .due: return Theme.dueText
        case .overdue: return Theme.overdueText
        }
    }

    var floorColor: Color {
        switch self {
        case .ok: return Theme.floor
        case .soon: return Theme.dueFill.opacity(0.45)
        case .due: return Theme.dueFill
        case .overdue: return Theme.overdueFill
        }
    }

    var pillColor: Color {
        switch self {
        case .ok: return Theme.floor
        case .soon, .due: return Theme.dueFill
        case .overdue: return Theme.overdueFill
        }
    }
}

struct StatusLabel: View {
    let state: DueState
    let text: String

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: state.symbol).imageScale(.small)
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(state == .soon ? Theme.dueText : state.textColor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(state.word). \(text)")
    }
}

struct StatusPill: View {
    let state: DueState
    let text: String

    var body: some View {
        StatusLabel(state: state, text: text)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(state.pillColor, in: Capsule())
    }
}

enum Money {
    static var code: String { Locale.current.currency?.identifier ?? "USD" }
    static func text(_ value: Double) -> String {
        value.formatted(.currency(code: code).precision(.fractionLength(0...2)))
    }
}

extension View {
    /// Lists and forms on the app's ground color, with rows on the card color.
    func themedList() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.ground.ignoresSafeArea())
    }

    /// Plain screens on the app's ground color.
    func themedScreen() -> some View {
        background(Theme.ground.ignoresSafeArea())
    }
}
