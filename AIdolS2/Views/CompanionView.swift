import SwiftUI

struct CompanionView: View {
    @EnvironmentObject private var model: AppModel
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Color(hex: 0x1C1612)
                .ignoresSafeArea()

            scene
                .ignoresSafeArea()

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: Color(hex: 0xFAF8F6, alpha: 0.18), location: 0.42),
                    .init(color: Color(hex: 0xF2F0ED, alpha: 0.72), location: 0.72),
                    .init(color: Theme.bgBottom.opacity(0.96), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            chat
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") {
                    focused = false
                    Haptics.tap()
                }
            }
        }
    }

    @ViewBuilder
    private var scene: some View {
        ZStack {
            WebImage(path: poster, contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let url = videoURL {
                LoopingVideo(url: url)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .accessibilityLabel("\(model.workspace.profile.name)在家")
    }

    private var chat: some View {
        GeometryReader { geo in
            let bubbleMax = min(252, max(120, geo.size.width - 40 - 56))
            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 8) {
                        WebImage(path: face, contentMode: .fill)
                            .frame(width: 30, height: 30)
                            .clipShape(Circle())
                            .accessibilityHidden(true)
                        Text(model.workspace.profile.name)
                            .xmFont(13.4, .semibold)
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.leading, 5)
                    .padding(.trailing, 12)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.88), in: Capsule())
                    Spacer(minLength: 0)
                    Button {
                        Haptics.tap()
                    } label: {
                        Image(systemName: "phone.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 40, height: 40)
                            .background(Color.white.opacity(0.88), in: Circle())
                            .foregroundStyle(Theme.ink)
                    }
                    .buttonStyle(XMPressStyle())
                    .accessibilityLabel("语音陪伴")
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)

                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 10) {
                            Color.clear.frame(height: 220)
                            Text("刚才")
                                .xmFont(12, .medium)
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 20)
                            ForEach(model.workspace.chat) { bubble in
                                bubbleRow(bubble, bubbleMax: bubbleMax).id(bubble.id)
                            }
                            if let chatError = model.chatError {
                                Text(chatError)
                                    .xmFont(12.5, .medium)
                                    .foregroundStyle(Theme.danger)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                                    .background(Color.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .padding(.horizontal, 20)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                        .frame(minWidth: geo.size.width, maxWidth: geo.size.width, alignment: .leading)
                    }
                    .frame(width: geo.size.width)
                    .clipped()
                    .scrollDismissesKeyboard(.interactively)
                    .onTapGesture { focused = false }
                    .onChange(of: model.workspace.chat.count) { _ in
                        if let last = model.workspace.chat.last {
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                composer
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func bubbleRow(_ bubble: ChatBubble, bubbleMax: CGFloat) -> some View {
        let isCat = bubble.role == "cat"
        let body = bubble.pending ? bubble.text + "…" : bubble.text
        // Exact-width Text (required for wrap); offset creates durable left gutter
        // that ScrollView width-lock cannot collapse the way padding can.
        return Text(verbatim: body)
            .font(.system(size: 15))
            .foregroundStyle(isCat ? Theme.ink : Color.white)
            .multilineTextAlignment(.leading)
            .lineLimit(nil)
            .frame(width: bubbleMax, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                isCat ? Color.white.opacity(0.92) : Theme.brown,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .frame(maxWidth: .infinity, alignment: isCat ? .leading : .trailing)
            .offset(x: isCat ? 48 : -48)
    }

    private var composer: some View {
        HStack(spacing: 8) {
            Button {
                Haptics.tap()
            } label: {
                Text("+")
                    .xmFont(22, .medium)
                    .frame(width: 36, height: 36)
                    .foregroundStyle(Theme.ink)
            }
            .accessibilityLabel("更多")
            TextField(model.sendingChat ? "\(model.workspace.profile.name)正在想…" : "和我聊聊...", text: $draft)
                .xmFont(15.5, .regular)
                .focused($focused)
                .submitLabel(.send)
                .disabled(model.sendingChat)
                .onSubmit { send() }
            if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !model.sendingChat {
                Button(action: send) {
                    Text("↑")
                        .xmFont(18, .bold)
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Theme.brown, in: Circle())
                }
                .accessibilityLabel("发送")
            } else {
                Image(systemName: "mic")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .foregroundStyle(Theme.ink)
                    .accessibilityLabel("语音输入")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.92), in: Capsule())
    }

    private func send() {
        let text = draft
        draft = ""
        Haptics.tap()
        Task { await model.sendChat(text) }
    }

    private var poster: String {
        if let still = model.workspace.avatar?.imageURL, !still.isEmpty { return still }
        if let local = model.workspace.avatar?.localImage, !local.isEmpty { return local }
        return "/images/companion/companion-scene-poster.jpg"
    }

    private var face: String {
        if let cutout = model.workspace.avatar?.cutoutURL, !cutout.isEmpty { return cutout }
        if let local = model.workspace.avatar?.localCutout, !local.isEmpty { return local }
        if let still = model.workspace.avatar?.imageURL, !still.isEmpty { return still }
        return "/images/paimomo/cat-avatar.jpg"
    }

    private var videoURL: URL? {
        if let remote = model.workspace.avatar?.videoURL, remote.hasPrefix("http") {
            return URL(string: remote)
        }
        if let local = model.workspace.avatar?.localVideo {
            return WebAssets.bundleURL(local)
        }
        if model.workspace.avatar?.imageURL != nil && model.workspace.avatar?.videoURL == nil && model.workspace.avatar?.localVideo == nil {
            return nil
        }
        return WebAssets.bundleURL("/images/companion/companion-scene.mp4")
    }
}
