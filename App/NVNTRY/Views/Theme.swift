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
    static let ground = Color.dynamic(light: 0xDCE4EC, dark: 0x0F1419)
    static let text = Color.dynamic(light: 0x12161C, dark: 0xEEF2F6)
    static let secondary = Color.dynamic(light: 0x4A5562, dark: 0xA5B0BC)
    static let accent = Color.dynamic(light: 0x0A64D6, dark: 0x4D9BFF)
    static let dueFill = Color.dynamic(light: 0xFCDDB4, dark: 0x4A3415)
    static let dueText = Color.dynamic(light: 0x6E3200, dark: 0xFFC98A)
    static let overdueFill = Color.dynamic(light: 0xF7CBC6, dark: 0x4A1F1C)
    static let overdueText = Color.dynamic(light: 0x9B1C14, dark: 0xFF9B92)
    static let floor = Color.dynamic(light: 0xF4F7FA, dark: 0x2A323C)
    static let floorSide = Color.dynamic(light: 0xA9B5C2, dark: 0x11161C)
    static let wall = Color.dynamic(light: 0x12161C, dark: 0xDCE4EC)
    static let labelGround = Color.dynamic(light: 0xFFFFFF, dark: 0x1A2027)
}

extension DueState {
    /// Shape as well as color, so status never depends on color alone.
    var symbol: String {
        switch self {
        case .ok: return "circle.fill"
        case .soon, .due: return "triangle.fill"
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
        case .ok, .soon: return Theme.floor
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
