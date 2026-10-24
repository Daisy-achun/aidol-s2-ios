import CoreText
import SwiftUI
import UIKit

enum Theme {
    static let bg = Color(hex: 0xF2F0ED)
    static let bgTop = Color(hex: 0xFAF8F6)
    static let bgMid = Color(hex: 0xF0EEEB)
    static let bgBottom = Color(hex: 0xE8E4DF)
    static let ink = Color(hex: 0x1F1B17)
    static let soft = Color(hex: 0x5A554E)
    static let muted = Color(hex: 0x8A837C)
    static let brown = Color(hex: 0x6B4235)
    static let brownDeep = Color(hex: 0x5A362C)
    static let tan = Color(hex: 0xC48A5A)
    static let blush = Color(hex: 0xE8D5C8)
    static let success = Color(hex: 0x3CB371)
    static let danger = Color(hex: 0xE85D4C)
    static let cream = Color(hex: 0xFFFCF8)
    static let card = Color.white.opacity(0.88)
    static let hairline = Color(hex: 0x1F1B17, alpha: 0.07)
    static let brownSoft = Color(hex: 0x6B4235, alpha: 0.12)

    static let radiusSm: CGFloat = 14
    static let radiusMd: CGFloat = 20
    static let radiusLg: CGFloat = 28

    static let designWidth: CGFloat = 430
    static let designHeight: CGFloat = 932

    static func installChrome() {
        let brown = UIColor(hex: 0x6B4235)
        let ink = UIColor(hex: 0x1F1B17)
        let muted = UIColor(hex: 0x8A837C)
        let bar = UIColor(hex: 0xF7F3EF)

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(red: 1, green: 0.992, blue: 0.980, alpha: 0.98)
        tab.shadowColor = UIColor(hex: 0x785A3C, alpha: 0.14)
        let normal: [NSAttributedString.Key: Any] = [
            .foregroundColor: muted,
            .font: UIFont.systemFont(ofSize: 11, weight: .medium),
        ]
        let selected: [NSAttributedString.Key: Any] = [
            .foregroundColor: brown,
            .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
        ]
        tab.stackedLayoutAppearance.normal.iconColor = muted
        tab.stackedLayoutAppearance.normal.titleTextAttributes = normal
        tab.stackedLayoutAppearance.selected.iconColor = brown
        tab.stackedLayoutAppearance.selected.titleTextAttributes = selected
        tab.inlineLayoutAppearance = tab.stackedLayoutAppearance
        tab.compactInlineLayoutAppearance = tab.stackedLayoutAppearance
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        UITabBar.appearance().tintColor = brown
        UITabBar.appearance().unselectedItemTintColor = muted

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = bar
        nav.shadowColor = UIColor(hex: 0x1F1B17, alpha: 0.07)
        nav.titleTextAttributes = [
            .foregroundColor: ink,
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold),
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = brown
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func tab() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func lock() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

enum XMWeight {
    case regular, medium, semibold, bold

    var outfit: String {
        switch self {
        case .regular: return "Outfit-Regular"
        case .medium: return "Outfit-Medium"
        case .semibold: return "Outfit-SemiBold"
        case .bold: return "Outfit-Bold"
        }
    }

    var pingFang: String {
        switch self {
        case .regular: return "PingFangSC-Regular"
        case .medium: return "PingFangSC-Medium"
        case .semibold, .bold: return "PingFangSC-Semibold"
        }
    }

    var system: UIFont.Weight {
        switch self {
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        }
    }
}

enum OutfitFont {
    private static var registered = false

    static func register() {
        guard !registered else { return }
        registered = true
        for name in ["Outfit-Regular", "Outfit-Medium", "Outfit-SemiBold", "Outfit-Bold"] {
            let urls = [
                Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts"),
                Bundle.main.url(forResource: name, withExtension: "ttf"),
            ].compactMap { $0 }
            for url in urls {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
}

enum XMFont {
    static func factor(_ category: ContentSizeCategory) -> CGFloat {
        switch category {
        case .extraSmall: return 0.88
        case .small: return 0.94
        case .medium: return 0.97
        case .large: return 1
        case .extraLarge: return 1.08
        default: return 1.08
        }
    }

    static func uiFont(_ cssPx: CGFloat, _ weight: XMWeight, category: ContentSizeCategory) -> UIFont {
        let size = cssPx * factor(category)
        let base = UIFont(name: weight.outfit, size: size) ?? UIFont.systemFont(ofSize: size, weight: weight.system)
        let cascade = UIFontDescriptor(fontAttributes: [.name: weight.pingFang])
        let descriptor = base.fontDescriptor.addingAttributes([.cascadeList: [cascade]])
        return UIFont(descriptor: descriptor, size: size)
    }

    static func font(_ cssPx: CGFloat, _ weight: XMWeight, category: ContentSizeCategory) -> Font {
        Font(uiFont(cssPx, weight, category: category))
    }
}

struct XMFontModifier: ViewModifier {
    @Environment(\.sizeCategory) private var category
    var size: CGFloat
    var weight: XMWeight

    func body(content: Content) -> some View {
        content.font(XMFont.font(size, weight, category: category))
    }
}

extension View {
    func xmFont(_ size: CGFloat, _ weight: XMWeight = .regular) -> some View {
        modifier(XMFontModifier(size: size, weight: weight))
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(hex: 0xFCFAF8), location: 0),
                    .init(color: Color(hex: 0xF3F0EC), location: 0.42),
                    .init(color: Color(hex: 0xE9E4DE), location: 1),
                ],
                startPoint: UnitPoint(x: 0.5, y: 0),
                endPoint: UnitPoint(x: 0.35, y: 1)
            )
            RadialGradient(
                colors: [Theme.tan.opacity(0.34), .clear],
                center: UnitPoint(x: 1, y: -0.04),
                startRadius: 8,
                endRadius: 420
            )
            RadialGradient(
                colors: [Theme.brown.opacity(0.14), .clear],
                center: UnitPoint(x: -0.08, y: 0.06),
                startRadius: 8,
                endRadius: 360
            )
            RadialGradient(
                colors: [Theme.blush.opacity(0.55), .clear],
                center: UnitPoint(x: 0.4, y: 1.05),
                startRadius: 10,
                endRadius: 380
            )
        }
        .ignoresSafeArea()
    }
}

struct DesignScroll<Content: View>: View {
    var refresh: (() async -> Void)?
    var content: Content
    init(refresh: (() async -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.refresh = refresh
        self.content = content()
    }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width, Theme.designWidth)
            ScrollView {
                content
                    .frame(width: width, alignment: .top)
                    .frame(maxWidth: .infinity, alignment: .top)
            }
            .scrollDismissesKeyboard(.interactively)
            .modifier(Refreshable(action: refresh))
        }
    }
}

private struct Refreshable: ViewModifier {
    var action: (() async -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let action {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

struct DesignFill<Content: View>: View {
    var content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width, Theme.designWidth)
            content
                .frame(width: width, height: geo.size.height, alignment: .top)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}
