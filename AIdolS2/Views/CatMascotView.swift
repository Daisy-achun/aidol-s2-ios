import SwiftUI

/// Port of `CatMascot.tsx`. The web component is not mounted by the router;
/// this view is the same three poses so the recovered images stay wired.
enum CatPose: String {
    case idle, wave, heart

    var imagePath: String {
        switch self {
        case .idle: return "/images/cat-idle.jpg"
        case .wave: return "/images/cat-wave.jpg"
        case .heart: return "/images/cat-heart.jpg"
        }
    }
}

struct CatMascotView: View {
    var pose: CatPose = .idle
    var alt: String = "小咪"
    var interactive: Bool = false
    var showRug: Bool? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var petPose: CatPose?
    @State private var floating = false

    private var active: CatPose { petPose ?? pose }
    private var rug: Bool { showRug ?? (active != .idle) }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width * 0.78, 280)
            ZStack(alignment: .bottom) {
                if rug {
                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [Color(hex: 0xF7EBE0), Color(hex: 0xEAD7C6), Color(hex: 0xDCC4AE)],
                                center: UnitPoint(x: 0.5, y: 0.4),
                                startRadius: 4,
                                endRadius: side * 0.45
                            )
                        )
                        .frame(width: side * 0.78, height: side * 0.22)
                        .shadow(color: Color(hex: 0x785028, alpha: 0.12), radius: 9, y: 8)
                        .padding(.bottom, side * 0.06)
                        .accessibilityHidden(true)
                }
                Circle()
                    .fill(Theme.tan.opacity(0.16))
                    .frame(width: 10, height: 10)
                    .offset(x: side * 0.32, y: -side * 0.38)
                    .opacity(reduceMotion ? 0.55 : (floating ? 0.7 : 0.25))
                    .accessibilityHidden(true)
                Circle()
                    .fill(Theme.tan.opacity(0.16))
                    .frame(width: 7, height: 7)
                    .offset(x: -side * 0.3, y: -side * 0.28)
                    .opacity(reduceMotion ? 0.55 : (floating ? 0.25 : 0.7))
                    .accessibilityHidden(true)
                WebImage(path: active.imagePath, contentMode: .fit)
                    .frame(width: side, height: side * 0.92)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .blendMode(.multiply)
                    .shadow(color: Color(hex: 0x5A3C1E, alpha: 0.14), radius: 11, y: 10)
                    .offset(y: reduceMotion ? 0 : (floating ? -7 : 0))
                    .scaleEffect(interactive && petPose != nil ? 0.96 : 1)
                    .accessibilityLabel(alt)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .contentShape(Rectangle())
            .onTapGesture { pet() }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 280)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) {
                floating = true
            }
        }
        .accessibilityAddTraits(interactive ? .isButton : [])
        .accessibilityHint(interactive ? "点一下，小咪会招手" : "")
    }

    private func pet() {
        guard interactive else { return }
        Haptics.tap()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
            petPose = .wave
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                petPose = nil
            }
        }
    }
}
