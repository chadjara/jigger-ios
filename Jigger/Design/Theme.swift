import SwiftUI
import UIKit

/// Design tokens: every colour, typeface and measurement the app uses lives here.
///
/// The look: warm charcoal, soft cards and one confident number at a time. Futura (it ships with iOS)
/// is the voice of the app: titles, drink names, buttons and prices. San Francisco does the reading:
/// details, labels and everything people type. Brass is kept for the main action and the price to charge.
enum Theme {
    // MARK: Colour (light, dark)
    static let bg = dynamic(0xF4F2EE, 0x131211)
    static let surface = dynamic(0xFFFFFF, 0x1F1D1B)
    /// Fields and quiet buttons, sitting on a card.
    static let well = dynamic(0xF0EDE7, 0x2C2926)
    /// Quiet buttons sitting straight on the background, and notices.
    static let raised = dynamic(0xE8E4DC, 0x2C2926)
    static let line = dynamic(0xE4E0D8, 0x34302C)
    static let text = dynamic(0x1E1C1A, 0xF3EEE5)
    static let muted = dynamic(0x625C53, 0xB3AB9F)
    static let faint = dynamic(0x716A60, 0x968E82)
    static let brass = dynamic(0x856423, 0xD2AB62)
    static let onBrass = dynamic(0xFFFFFF, 0x1A1714)
    /// Behind the selected sidebar entry. Deep in both modes, because the system writes on it in white.
    static let selection = dynamic(0x856423, 0x856423)
    static let danger = dynamic(0xB0412E, 0xEE9A88)
    static let good = dynamic(0x35703A, 0x9FCB9C)
    static let warn = dynamic(0x8A5C0B, 0xE4BB6C)

    /// Shades for the cost strip: the ingredient that costs most is strongest, the rest step back.
    static func share(rank: Int) -> Color {
        text.opacity([1, 0.62, 0.44, 0.32, 0.23][min(rank, 4)])
    }

    // MARK: Measurements (an 8-point grid)
    /// Cards share the corner iOS gives its own grouped lists, so every screen matches.
    static let corner: CGFloat = if #available(iOS 26.0, *) { 26 } else { 16 }
    static let buttonCorner: CGFloat = 16
    static let controlCorner: CGFloat = 12
    static let gutter: CGFloat = 20
    static let cardPadding: CGFloat = 20
    static let sectionSpacing: CGFloat = 32
    static let hairline: CGFloat = 1
    static let tapTarget: CGFloat = 44
    static let resultWidth: CGFloat = 400
    /// Widest a single column of cards gets before it starts to look stretched.
    static let columnWidth: CGFloat = 720

    // MARK: Type

    /// Futura in one of its installed cuts, scaled with Dynamic Type relative to `style`.
    static func futura(_ size: CGFloat, _ cut: FuturaCut = .medium, relativeTo style: Font.TextStyle = .body) -> Font {
        if UIFont(name: cut.postScriptName, size: size) != nil {
            return .custom(cut.postScriptName, size: size, relativeTo: style)
        }
        return .system(style).weight(cut == .bold || cut == .condensedBold ? .bold : .regular)
    }

    /// Drink and ingredient names in lists.
    static let name = futura(18, relativeTo: .body)
    static let button = futura(16, .bold, relativeTo: .body)
    static let buttonSmall = futura(15, .bold, relativeTo: .subheadline)
    static let section = futura(21, .bold, relativeTo: .title3)

    static let body = Font.body
    static let label = Font.subheadline
    static let detail = Font.footnote
    static let caption = Font.caption

    /// Prices and totals: heavy, condensed, unmistakable.
    static func figure(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        futura(size, .condensedBold, relativeTo: style)
    }

    /// Drink names and page titles.
    static func heading(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        futura(size, .bold, relativeTo: style)
    }

    /// UIKit equivalents, for navigation bars, tab bars and segmented controls.
    static func uiFutura(_ size: CGFloat, _ cut: FuturaCut = .medium, style: UIFont.TextStyle = .body,
                         upTo maximum: CGFloat = .greatestFiniteMagnitude) -> UIFont {
        let base = UIFont(name: cut.postScriptName, size: size) ?? .systemFont(ofSize: size)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: base, maximumPointSize: maximum)
    }

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

enum FuturaCut {
    case medium, bold, italic, condensed, condensedBold

    var postScriptName: String {
        switch self {
        case .medium: return "Futura-Medium"
        case .bold: return "Futura-Bold"
        case .italic: return "Futura-MediumItalic"
        case .condensed: return "Futura-CondensedMedium"
        case .condensedBold: return "Futura-CondensedExtraBold"
        }
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Puts Futura into the UIKit-drawn chrome SwiftUI can't style directly.
enum ChromeAppearance {
    static func apply() {
        let title = Theme.uiFutura(17, .bold, style: .headline)
        // A page title gets one line, so it stops growing where "My Ingredients" would be cut off.
        let largeTitle = Theme.uiFutura(32, .bold, style: .largeTitle, upTo: 39)
        UINavigationBar.appearance().titleTextAttributes = [.font: title, .foregroundColor: UIColor(Theme.text)]
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: largeTitle, .foregroundColor: UIColor(Theme.text)]

        let barButton = Theme.uiFutura(16, .medium, style: .body)
        for state: UIControl.State in [.normal, .highlighted, .disabled] {
            UIBarButtonItem.appearance().setTitleTextAttributes([.font: barButton], for: state)
        }

        let tab = Theme.uiFutura(11, .medium, style: .caption2)
        UITabBarItem.appearance().setTitleTextAttributes([.font: tab], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes([.font: tab], for: .selected)

        // The switch keeps its height at every text size, so its letters stop growing where they'd be cut off.
        let segment = Theme.uiFutura(14, .medium, style: .subheadline, upTo: 19)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: segment], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: Theme.uiFutura(14, .bold, style: .subheadline, upTo: 19)], for: .selected)
    }
}
