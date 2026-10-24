import SwiftUI
import AIdolCore

struct StatusBanner: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let text = model.statusBanner ?? (model.offline ? "现在离线，先用窝里的缓存。" : nil) {
            Text(text)
                .xmFont(12.5, .medium)
                .foregroundStyle(Theme.brownDeep)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Theme.blush.opacity(0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .accessibilityLabel(text)
        }
    }
}

struct SkeletonBlock: View {
    var height: CGFloat = 16
    var radius: CGFloat = 8

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Color(hex: 0x1F1B17, alpha: 0.06))
            .frame(height: height)
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.clear, Color.white.opacity(0.55), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
            .accessibilityLabel("正在加载")
    }
}

struct PageHeader: View {
    var title: String?
    var subtitle: String?
    var showSearch: Bool = false
    var onSearch: () -> Void = {}
    var onNotes: () -> Void = {}
    var onPlus: () -> Void = {}
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            if let title {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .xmFont(21.6, .bold)
                        .foregroundStyle(Theme.ink)
                        .tracking(-0.4)
                    if let subtitle {
                        Text(subtitle)
                            .xmFont(11.5, .regular)
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 8)
            if showSearch {
                roundButton("magnifyingglass", label: "搜索", action: onSearch)
            }
            ZStack(alignment: .topTrailing) {
                roundButton("bell", label: model.unreadCount > 0 ? "通知，\(model.unreadCount)条未读" : "通知", action: onNotes)
                if model.unreadCount > 0 {
                    Text(model.unreadCount > 99 ? "99+" : "\(model.unreadCount)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .background(Theme.danger, in: Capsule())
                        .offset(x: 6, y: -4)
                        .accessibilityHidden(true)
                }
            }
            roundButton("plus", label: "添加", action: onPlus)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, title == nil ? 6 : 10)
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 36, height: 36)
                .background(Color.white.opacity(0.72), in: Circle())
                .foregroundStyle(Theme.ink)
        }
        .buttonStyle(XMPressStyle())
        .accessibilityLabel(label)
    }
}

struct XMPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    var title: String
    var filled: Bool = true
    var disabled: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .xmFont(16, .semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(filled ? Theme.brown : Color.white.opacity(0.72), in: Capsule())
                .foregroundStyle(filled ? Color.white : Theme.brown)
                .overlay {
                    if !filled { Capsule().stroke(Theme.brown.opacity(0.35), lineWidth: 1) }
                }
        }
        .buttonStyle(XMPressStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
    }
}

struct SoftCard<Content: View>: View {
    var content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.88), in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                    .stroke(Color.white.opacity(0.7), lineWidth: 1)
            }
    }
}

enum DayText {
    static func relative(_ iso: String) -> String {
        guard let date = parse(iso) else { return iso }
        let cal = Calendar(identifier: .gregorian)
        let diff = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: Date())).day ?? 0
        if diff == 0 { return "今天" }
        if diff == 1 { return "昨天" }
        return "\(diff) 天前"
    }

    static func short(_ iso: String) -> String {
        guard let date = parse(iso) else { return iso }
        let cal = Calendar(identifier: .gregorian)
        let parts = cal.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)/\(parts.day ?? 0)"
    }

    private static func parse(_ iso: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: iso) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: iso) { return date }
        let day = DateFormatter()
        day.calendar = Calendar(identifier: .gregorian)
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd"
        return day.date(from: String(iso.prefix(10)))
    }
}

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
