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

/// Design system tokens (docs/design-system/README.md). Direction A · Blueprint.
/// Contrast checked to WCAG AA.
enum Theme {
    static let ground = Color.dynamic(light: 0xF5F7FB, dark: 0x0E1117)
    static let text = Color.dynamic(light: 0x0F172A, dark: 0xF1F5F9)
    static let secondary = Color.dynamic(light: 0x5B6478, dark: 0x94A3B8)
    /// Primary actions, selected tabs, links, ON toggles. Separate from secondary so controls never look disabled.
    static let accent = Color.dynamic(light: 0x2563EB, dark: 0x5B9BFF)
    /// Kept as an alias of accent so older call sites stay interactive cobalt, never muted grey.
    static let platinum = accent
    /// Text on a cobalt button: white in light mode, deep ink in dark mode.
    static let onAccent = Color.dynamic(light: 0xFFFFFF, dark: 0x0A1222)
    static let highlight = Color.dynamic(light: 0xF6C453, dark: 0xF0B429)
    static let dueFill = Color.dynamic(light: 0xFFFBEB, dark: 0x3A2E12)
    /// Small soon/due text. Darker than the chip hue so it meets 4.5:1 on cards.
    static let dueText = Color.dynamic(light: 0xB16105, dark: 0xFBBF24)
    /// Icons and chips for soon/due.
    static let soon = Color.dynamic(light: 0xD97706, dark: 0xFBBF24)
    static let overdueFill = Color.dynamic(light: 0xFEE2E2, dark: 0x3A1A1C)
    /// Small overdue text. Darker than the chip hue so it meets 4.5:1 on cards.
    static let overdueText = Color.dynamic(light: 0xB42318, dark: 0xFF6B63)
    /// Icons and chips for overdue.
    static let overdue = Color.dynamic(light: 0xDC3B2E, dark: 0xFF6B63)
    static let floor = Color.dynamic(light: 0xFFFFFF, dark: 0x1A2230)
    static let floorSide = Color.dynamic(light: 0xD6E2F5, dark: 0x152033)
    static let wall = Color.dynamic(light: 0x2563EB, dark: 0x5B9BFF)
    static let wallLeft = Color.dynamic(light: 0xC5D4EE, dark: 0x1B2A44)
    static let wallRight = Color.dynamic(light: 0xAFC3E6, dark: 0x142033)
    static let litFloor = Color.dynamic(light: 0xF6C453, dark: 0xC9922A)
    static let labelGround = Color.dynamic(light: 0xFFFFFF, dark: 0x161B24)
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
        case .ok: return Theme.secondary
        case .soon, .due: return Theme.dueText
        case .overdue: return Theme.overdueText
        }
    }

    var iconColor: Color {
        switch self {
        case .ok: return Theme.secondary
        case .soon, .due: return Theme.soon
        case .overdue: return Theme.overdue
        }
    }

    var floorColor: Color {
        switch self {
        case .ok: return Theme.floor
        case .soon: return Theme.dueFill.opacity(0.7)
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
        HStack(spacing: 6) {
            Image(systemName: state.symbol)
                .imageScale(.small)
                .foregroundStyle(state.iconColor)
            Text(text)
                .foregroundStyle(state.textColor)
        }
        .font(.footnote.weight(.semibold))
        .monospacedDigit()
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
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
        value.formatted(.currency(code: code).precision(.fractionLength(2)))
    }
}

private struct DueSoonLeadDaysKey: EnvironmentKey {
    static let defaultValue = ReminderPreferences.defaultSoonDays
}

private struct DistanceUnitRawKey: EnvironmentKey {
    static let defaultValue = DistanceUnit.miles.rawValue
}

extension EnvironmentValues {
    var dueSoonLeadDays: Int {
        get { self[DueSoonLeadDaysKey.self] }
        set { self[DueSoonLeadDaysKey.self] = newValue }
    }

    var distanceUnitRaw: String {
        get { self[DistanceUnitRawKey.self] }
        set { self[DistanceUnitRawKey.self] = newValue }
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
