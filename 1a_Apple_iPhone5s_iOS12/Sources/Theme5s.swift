import UIKit

enum ThemePreset5s: String, CaseIterable {
    case obsidian = "Mat Obsidyen"
    case cream = "Sıcak Krem"
    case minimal = "Saf Minimal"
    case midnight = "Gece Mavisi"

    var isDark: Bool { self == .obsidian || self == .midnight }
    var bg: UIColor {
        switch self {
        case .obsidian: return UIColor(hex: "#0E1015")
        case .cream: return UIColor(hex: "#F6F3EC")
        case .minimal: return UIColor(hex: "#F3F4F7")
        case .midnight: return UIColor(hex: "#0B1220")
        }
    }
    var surface: UIColor {
        switch self {
        case .obsidian: return UIColor(hex: "#181B23")
        case .cream, .minimal: return .white
        case .midnight: return UIColor(hex: "#131D31")
        }
    }
    var elevated: UIColor {
        switch self {
        case .obsidian: return UIColor(hex: "#232734")
        case .cream: return UIColor(hex: "#EDE7DB")
        case .minimal: return UIColor(hex: "#EAEDF2")
        case .midnight: return UIColor(hex: "#1C2A45")
        }
    }
    var accent: UIColor {
        switch self {
        case .obsidian, .minimal: return UIColor(hex: "#F55C73")
        case .cream: return UIColor(hex: "#E04F66")
        case .midnight: return UIColor(hex: "#38BDF8")
        }
    }
    var studio: UIColor {
        switch self {
        case .obsidian: return UIColor(hex: "#FAAE3D")
        case .cream: return UIColor(hex: "#D98A16")
        case .minimal: return UIColor(hex: "#F59E0B")
        case .midnight: return UIColor(hex: "#FBBF24")
        }
    }
    var cyan: UIColor { isDark ? UIColor(hex: "#38CCEB") : UIColor(hex: "#0284C7") }
    var textPrimary: UIColor { isDark ? UIColor(hex: "#F8FAFC") : UIColor(hex: "#14161D") }
    var textSecondary: UIColor { isDark ? UIColor(hex: "#94A3B8") : UIColor(hex: "#646975") }
    var border: UIColor { isDark ? UIColor.white.withAlphaComponent(0.10) : UIColor.black.withAlphaComponent(0.08) }
}

final class ThemeStore5s {
    static let shared = ThemeStore5s()
    static let didChangeNotification = Notification.Name("ProStudyo5sThemeDidChange")

    var current: ThemePreset5s {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: "prostudyo5s_theme")
            NotificationCenter.default.post(name: ThemeStore5s.didChangeNotification, object: nil)
        }
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: "prostudyo5s_theme") ?? ThemePreset5s.obsidian.rawValue
        self.current = ThemePreset5s(rawValue: raw) ?? .obsidian
    }
}

extension UIColor {
    convenience init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}
