import PhotosUI
import SwiftUI
import AIdolCore
import UIKit

struct LoginView: View {
    @EnvironmentObject private var model: AppModel
    @State private var step = 0
    @State private var registerMode = true
    @State private var name = ""
    @State private var phone = ""
    @State private var password = ""
    @State private var catName = "咪酱"
    @State private var breed = "英短蓝猫"
    @State private var birthday = "2024-03-12"
    @State private var persona: PersonaId = .gentle
    @State private var callAs = ""
    @State private var error: String?
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @FocusState private var focused: Bool

    var body: some View {
        DesignFill {
            ZStack {
                if step < 3 {
                    WebImage(path: "/images/auth/login-hero.jpg", contentMode: .fill)
                        .accessibilityHidden(true)
                    LinearGradient(
                        colors: [Color.black.opacity(step == 0 ? 0.15 : 0.35), Color.black.opacity(0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                } else {
                    Theme.bg
                }
                VStack(spacing: 0) {
                    if step < 3 {
                        HStack(spacing: 6) {
                            ForEach(0..<3, id: \.self) { index in
                                Capsule()
                                    .fill(index == step ? Color.white : Color.white.opacity(0.4))
                                    .frame(width: index == step ? 18 : 6, height: 6)
                            }
                        }
                        .padding(.top, 12)
                        .accessibilityLabel("引导第 \(step + 1) 步，共 3 步")
                    }
                    if step == 0 {
                        Spacer()
                        welcome
                    } else if step == 1 {
                        ScrollView { authForm.padding(.top, 18) }
                            .scrollDismissesKeyboard(.interactively)
                    } else if step == 2 {
                        ScrollView { quiz.padding(.top, 18) }
                            .scrollDismissesKeyboard(.interactively)
                    } else {
                        photoStep
                    }
                }
                .padding(.horizontal, step >= 3 ? 0 : 20)
            }
        }
        .background(Color(hex: 0x1C1612))
        .onTapGesture { focused = false }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { focused = false }
            }
        }
        .onChange(of: photoItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await model.generateAvatar(image: image)
                    Haptics.success()
                    model.completeOnboarding()
                }
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                Task {
                    await model.generateAvatar(image: image)
                    model.completeOnboarding()
                }
            }
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("窝里的健康知己")
                .xmFont(14, .medium)
                .foregroundStyle(.white.opacity(0.86))
            Text("窝知")
                .xmFont(52, .bold)
                .foregroundStyle(.white)
            Text("称重、陪伴、健康趋势——一只懂你猫猫的数字分身，在窝里等你回家。")
                .xmFont(15, .regular)
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: "开始使用") {
                registerMode = true
                step = 1
            }
            .padding(.top, 8)
            Button {
                Haptics.tap()
                registerMode = false
                step = 1
            } label: {
                Text("我有账号，去登录")
                    .xmFont(16, .semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.16), in: Capsule())
            }
            .buttonStyle(XMPressStyle())
        }
        .padding(.bottom, 28)
    }

    private var authForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("进入窝知").xmFont(26, .bold).foregroundStyle(.white)
            Text("新建账号，或登录已有账号继续陪伴。")
                .xmFont(13.5, .regular)
                .foregroundStyle(.white.opacity(0.8))
            HStack(spacing: 8) {
                authTab("新建账号", on: registerMode) { registerMode = true; error = nil }
                authTab("登录已有", on: !registerMode) { registerMode = false; error = nil }
            }
            if registerMode {
                loginField("你的昵称", "例如：铲屎官小鱼", text: $name)
            }
            loginField("手机号", "11 位手机号", text: $phone, number: true)
            loginField("密码", "至少 4 位（演示任意密码）", text: $password, secure: true)
            if let error {
                Text(error).xmFont(13, .medium).foregroundStyle(Color(hex: 0xFFD2CC))
            }
            HStack(spacing: 10) {
                Button("返回") { step = 0; error = nil }
                    .xmFont(15, .semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                PrimaryButton(title: registerMode ? "下一步" : "登录", disabled: !canAuth) { submitAuth() }
            }
            Text("演示账号速登")
                .xmFont(12, .medium)
                .foregroundStyle(.white.opacity(0.7))
                .frame(maxWidth: .infinity)
            FlowChips {
                ForEach(AppCatalog.demoAccounts) { account in
                    Button(account.userId == AppCatalog.fixedQiuqiuId ? "小林·秋秋" : account.displayName) {
                        Haptics.success()
                        model.quickLogin(account)
                    }
                    .xmFont(13, .semibold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.18), in: Capsule())
                    .foregroundStyle(.white)
                }
            }
            Text("演示环境数据保存在本机。登录即表示同意用户协议与隐私政策。")
                .xmFont(11.5, .regular)
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(16)
        .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.bottom, 20)
    }

    private var quiz: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("认识你的猫猫").xmFont(26, .bold).foregroundStyle(.white)
            Text("几个小问题，帮窝知记住TA，也记住怎么叫你。")
                .xmFont(13.5, .regular)
                .foregroundStyle(.white.opacity(0.8))
            question("1. 猫猫叫什么？") {
                TextField("例如：咪酱", text: $catName)
                    .focused($focused)
                    .padding(12)
                    .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(Theme.ink)
            }
            question("2. 品种大概是？") {
                FlowChips {
                    ForEach(AppCatalog.breeds, id: \.self) { item in
                        Button(item) { breed = item; Haptics.tap() }
                            .xmFont(13, .semibold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(breed == item ? Theme.brown : Color.white.opacity(0.16), in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
            }
            question("3. 生日（可估）") {
                TextField("2024-03-12", text: $birthday)
                    .focused($focused)
                    .padding(12)
                    .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(Theme.ink)
            }
            question("4. 希望猫猫是怎样的人设？") {
                VStack(spacing: 8) {
                    ForEach(PersonaId.allCases, id: \.self) { item in
                        Button {
                            persona = item
                            Haptics.tap()
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.label).xmFont(15, .semibold)
                                Text(item.blurb).xmFont(12.5, .regular).foregroundStyle(.white.opacity(0.8))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(persona == item ? Theme.brown.opacity(0.85) : Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(XMPressStyle())
                        .foregroundStyle(.white)
                    }
                }
            }
            question("5. 希望怎么称呼你？") {
                TextField("例如：小鱼、爸爸、铲屎官", text: $callAs)
                    .focused($focused)
                    .padding(12)
                    .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(Theme.ink)
            }
            if let error { Text(error).foregroundStyle(Color(hex: 0xFFD2CC)).xmFont(13, .medium) }
            HStack {
                Button("返回") { step = 1; error = nil }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                PrimaryButton(title: "下一步", disabled: !canQuiz) {
                    model.finishOnboarding(catName: catName, breed: breed, birthday: birthday, persona: persona, callAs: callAs)
                    Haptics.success()
                    step = 3
                }
            }
        }
        .padding(16)
        .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.bottom, 24)
        .xmFont(16, .regular)
    }

    private var photoStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("为 \(catName.trimmingCharacters(in: .whitespaces).isEmpty ? "猫猫" : catName) 制作专属形象")
                .xmFont(24, .bold)
                .foregroundStyle(Theme.ink)
            Text("拍一张或从相册选一张清晰正面照，窝知会在后台生成家居场景与陪伴形象。也可稍后在「我的 → 我的猫形象」补传。")
                .xmFont(13.5, .regular)
                .foregroundStyle(Theme.soft)
            ZStack {
                WebImage(path: "/images/paimomo/cat-avatar.jpg")
                Text("预览区 · 建议光线充足、正面照")
                    .xmFont(12, .medium)
                    .foregroundStyle(.white)
                    .padding(8)
                    .background(Color.black.opacity(0.35), in: Capsule())
            }
            .frame(maxWidth: .infinity)
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            if model.avatarBusy {
                SkeletonBlock(height: 12)
                Text("后台生成，进入窝知").xmFont(13, .medium).foregroundStyle(Theme.muted)
            }
            PrimaryButton(title: "拍摄") { showCamera = true }
            PhotosPicker(selection: $photoItem, matching: .images) {
                Text("从相册选择")
                    .xmFont(16, .semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(Theme.brown)
                    .background(Color.white.opacity(0.8), in: Capsule())
            }
            Button {
                Haptics.tap()
                model.completeOnboarding()
            } label: {
                Text("稍后再说，先进入窝知")
                    .xmFont(15, .medium)
                    .foregroundStyle(Theme.soft)
                    .frame(maxWidth: .infinity)
            }
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.bg)
    }

    private func authTab(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { Haptics.tab(); action() }) {
            Text(title)
                .xmFont(14, on ? .semibold : .medium)
                .foregroundStyle(on ? Theme.ink : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(on ? Color.white : Color.white.opacity(0.12), in: Capsule())
        }
        .buttonStyle(XMPressStyle())
    }

    private func loginField(_ title: String, _ placeholder: String, text: Binding<String>, number: Bool = false, secure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).xmFont(12.5, .medium).foregroundStyle(.white.opacity(0.75))
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                        .keyboardType(number ? .numberPad : .default)
                }
            }
            .focused($focused)
            .xmFont(16, .regular)
            .padding(12)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .foregroundStyle(Theme.ink)
        }
    }

    private func question<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).xmFont(14, .semibold).foregroundStyle(.white)
            control()
                .xmFont(16, .regular)
        }
    }

    private var canAuth: Bool {
        phone.filter(\.isNumber).count == 11 && password.trimmingCharacters(in: .whitespaces).count >= 4 && (!registerMode || !name.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    private var canQuiz: Bool {
        !catName.trimmingCharacters(in: .whitespaces).isEmpty && !breed.isEmpty && !birthday.isEmpty && !callAs.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func submitAuth() {
        focused = false
        if let message = model.login(phone: phone, password: password, registerName: name, isRegister: registerMode) {
            error = message
            Haptics.error()
            return
        }
        error = nil
        Haptics.success()
        if registerMode && !model.workspace.onboardingDone {
            callAs = name
            step = 2
        }
    }
}

struct FlowChips<Content: View>: View {
    var content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8)], alignment: .leading, spacing: 8) {
            content
        }
    }
}
