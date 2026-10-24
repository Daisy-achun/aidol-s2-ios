import PhotosUI
import SwiftUI
import AIdolCore
import UIKit

struct SettingsView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject private var model: AppModel
    @State private var connecting = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false

    var body: some View {
        DesignScroll(refresh: { await model.pullRefresh() }) {
            VStack(alignment: .leading, spacing: 18) {
                hero
                avatarCard
                deviceCard
                preferenceCard
                accountCard
                aboutCard
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .background(AppBackground())
        .onChange(of: photoItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await model.generateAvatar(image: image)
                }
                photoItem = nil
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                Task { await model.generateAvatar(image: image) }
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                WebImage(path: "/images/settings/profile-banner.jpg")
                    .frame(height: 168)
                    .clipped()
                    .accessibilityHidden(true)
                LinearGradient(colors: [.clear, Theme.bg.opacity(0.2), Theme.bg], startPoint: .top, endPoint: .bottom)
                    .frame(height: 70)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    WebImage(path: face, contentMode: .fill)
                        .frame(width: 72, height: 72)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white, lineWidth: 3))
                        .accessibilityLabel("\(name)的头像")
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(name).xmFont(22, .bold)
                            Text(Formatters.ageText(birthday: model.workspace.profile.birthday))
                                .xmFont(12, .semibold)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Theme.blush, in: Capsule())
                        }
                        Text(model.workspace.profile.breed).xmFont(13, .regular).foregroundStyle(Theme.soft)
                        Text("生日 \(model.workspace.profile.birthday)").xmFont(12.5, .regular).foregroundStyle(Theme.muted)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("亲密度 \(model.workspace.companion.bond)")
                        Spacer()
                        Text(bondHint)
                    }
                    .xmFont(13, .semibold)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(hex: 0x1F1B17, alpha: 0.08))
                            Capsule().fill(Theme.tan).frame(width: geo.size.width * CGFloat(model.workspace.companion.bond) / 100)
                        }
                    }
                    .frame(height: 6)
                    .accessibilityHidden(true)
                }
                .padding(12)
                .background(Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                HStack {
                    miniStat("今日体重", latest.map { Formatters.fixed($0.weightKg, digits: 2) } ?? "—", latest == nil ? "" : "kg")
                    miniStat("连续陪伴", "\(model.workspace.companion.streakDays)", "天")
                    miniStat("等级", "\(model.workspace.companion.level)", "Lv")
                }
            }
            .padding(.top, -28)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("猫咪资料")
    }

    private var avatarCard: some View {
        card(title: "我的猫形象", status: avatarStatus) {
            HStack(alignment: .top, spacing: 12) {
                WebImage(path: preview)
                    .frame(width: 108, height: 132)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        if model.avatarBusy { SkeletonBlock(height: 132, radius: 16) }
                    }
                    .accessibilityLabel("猫形象预览")
                VStack(spacing: 8) {
                    Button {
                        Haptics.tap()
                        showCamera = true
                    } label: {
                        Text(model.avatarBusy ? "生成中…" : "拍照生成场景")
                            .xmFont(14, .semibold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(.white)
                            .background(Theme.brown, in: Capsule())
                    }
                    .buttonStyle(XMPressStyle())
                    .disabled(model.avatarBusy)
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Text("从相册上传")
                            .xmFont(14, .semibold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(Theme.brown)
                            .overlay { Capsule().stroke(Theme.brown.opacity(0.3), lineWidth: 1) }
                    }
                    .disabled(model.avatarBusy)
                    if model.workspace.avatar != nil {
                        Button {
                            Haptics.tap()
                            model.clearAvatar()
                        } label: {
                            Text("恢复默认场景")
                                .xmFont(14, .medium)
                                .foregroundStyle(Theme.soft)
                        }
                        .disabled(model.avatarBusy)
                    }
                }
            }
            if model.avatarBusy {
                Text("后台生成中：静帧 → 动态视频（常需几分钟）。可以先去别的页面，完成后到「陪伴」查看。")
                    .xmFont(12.5, .regular)
                    .foregroundStyle(Theme.soft)
            }
            if let tip = model.avatarTip, !model.avatarBusy {
                Text(tip).xmFont(12.5, .regular).foregroundStyle(Theme.soft)
            }
            if let video = model.workspace.avatar?.videoURL ?? model.workspace.avatar?.localVideo, !model.avatarBusy {
                Text("已附带循环视频，打开底部「陪伴」即可看到会动的家居背景。")
                    .xmFont(12.5, .regular)
                    .foregroundStyle(Theme.soft)
                    .accessibilityHidden(video.isEmpty)
            }
            if let error = model.avatarError {
                Text(error).xmFont(12.5, .medium).foregroundStyle(Theme.danger)
            }
        }
    }

    private var deviceCard: some View {
        let connected = model.device.connection == .connected
        let isDemo = model.device.mode == .demo
        return card(title: "猫窝体重秤", status: deviceStatus) {
            HStack(spacing: 0) {
                modeButton("实物蓝牙", on: !isDemo) {
                    Task { _ = await model.scale.setMode(.ble) }
                }
                modeButton("演示模式", on: isDemo) {
                    Task { _ = await model.scale.setMode(.demo) }
                }
            }
            .background(Color(hex: 0x2F2C2A, alpha: 0.06), in: Capsule())
            .accessibilityElement(children: .contain)
            .accessibilityLabel("接入方式")
            HStack(spacing: 12) {
                WebImage(path: "/images/xiaomi-product.jpg")
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.device.name).xmFont(15, .semibold)
                    Text(model.device.transportLabel).xmFont(12.5, .regular).foregroundStyle(Theme.muted)
                    if connected, let live = model.device.liveReading?.weightKg {
                        Text("实时读数 \(Formatters.fixed(live, digits: 1)) kg")
                            .xmFont(12.5, .medium)
                    } else if connected {
                        Text("等待秤的数据…").xmFont(12.5, .regular).foregroundStyle(Theme.muted)
                    } else if let battery = model.device.batteryPercent {
                        Text("电量 \(battery)%").xmFont(12.5, .regular).foregroundStyle(Theme.muted)
                    } else {
                        Text(isDemo ? "模拟数据，不连接硬件" : "在系统蓝牙里靠近并连接猫窝体重秤")
                            .xmFont(12.5, .regular)
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            if let problem = model.device.supportProblem, !isDemo {
                Text(problem).xmFont(12.5, .regular).foregroundStyle(Theme.soft)
            }
            if let error = model.device.lastError {
                Text(error).xmFont(12.5, .medium).foregroundStyle(Theme.danger)
            }
            if !isDemo && !connected && model.device.supportProblem == nil {
                Text("点「连接小咪」后，在系统蓝牙列表里选择猫窝体重秤。若模块仍是经典蓝牙，iPhone 连不上，请改用演示模式。")
                    .xmFont(12.5, .regular)
                    .foregroundStyle(Theme.soft)
            }
            HStack {
                if connected {
                    ghost("开始测量") { path.append(AppRoute.weigh) }
                    ghost(isDemo ? "停止演示" : "断开连接") {
                        Task {
                            connecting = true
                            await model.scale.disconnect()
                            connecting = false
                        }
                    }
                } else {
                    Button {
                        Haptics.tap()
                        Task {
                            connecting = true
                            defer { connecting = false }
                            do { _ = try await model.scale.connect(interactive: true) }
                            catch { Haptics.error() }
                        }
                    } label: {
                        Text(connecting ? "连接中…" : (isDemo ? "启动演示" : "连接小咪"))
                            .xmFont(14, .semibold)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Theme.brown, in: Capsule())
                    }
                    .buttonStyle(XMPressStyle())
                    .disabled(connecting || model.device.supportProblem != nil && !isDemo)
                }
            }
        }
    }

    private var preferenceCard: some View {
        card(title: "偏好") {
            toggleRow("差值优先展示", "健康页优先看涨跌，而不是绝对值", model.account.deltaFirst) {
                model.patchAccount { $0.deltaFirst.toggle() }
            }
            toggleRow("本地优先 · 不朗读体重", "数据留在本机，语音不报具体公斤数", model.account.localPrivacy) {
                model.patchAccount { $0.localPrivacy.toggle() }
            }
        }
    }

    private var accountCard: some View {
        card(title: "设置") {
            Button {
                Haptics.tap()
                path.append(AppRoute.account)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("账号与登录").xmFont(15, .semibold).foregroundStyle(Theme.ink)
                        Text("\(model.account.displayName.isEmpty ? model.account.userCode : model.account.displayName) · \(Formatters.maskPhone(model.account.phone)) · 详情 / 退出")
                            .xmFont(12, .regular)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Text("›").foregroundStyle(Theme.muted).accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var aboutCard: some View {
        card(title: "关于窝知") {
            about("版本", "1.0.0")
            about("账号", model.account.userCode)
            about("昵称", model.account.displayName.isEmpty ? "—" : model.account.displayName)
            about("猫怎么叫我", model.account.callAs?.isEmpty == false ? (model.account.callAs ?? "—") : (model.account.displayName.isEmpty ? "—" : model.account.displayName))
            about("猫猫人设", model.workspace.companion.personaId.label)
            about("猫猫名", name)
        }
    }

    private func card<Content: View>(title: String, status: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).xmFont(16, .bold)
                Spacer()
                if let status {
                    Text(status).xmFont(12, .semibold).foregroundStyle(Theme.brown)
                }
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func modeButton(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .xmFont(13, on ? .semibold : .medium)
                .foregroundStyle(on ? .white : Theme.soft)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(on ? Theme.brown : Color.clear, in: Capsule())
        }
        .buttonStyle(XMPressStyle())
        .disabled(connecting)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func ghost(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .xmFont(14, .semibold)
                .foregroundStyle(Theme.brown)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .overlay { Capsule().stroke(Theme.brown.opacity(0.28), lineWidth: 1) }
        }
        .buttonStyle(XMPressStyle())
    }

    private func toggleRow(_ title: String, _ hint: String, _ on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).xmFont(15, .semibold).foregroundStyle(Theme.ink)
                    Text(hint).xmFont(12, .regular).foregroundStyle(Theme.muted)
                }
                Spacer()
                Capsule()
                    .fill(on ? Theme.brown : Color(hex: 0x1F1B17, alpha: 0.15))
                    .frame(width: 46, height: 28)
                    .overlay(alignment: on ? .trailing : .leading) {
                        Circle().fill(.white).padding(3).frame(width: 28, height: 28)
                    }
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(on ? "打开" : "关闭")
    }

    private func miniStat(_ label: String, _ value: String, _ unit: String) -> some View {
        VStack(spacing: 2) {
            Text(label).xmFont(11, .medium).foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).xmFont(16, .bold)
                if !unit.isEmpty { Text(unit).xmFont(11, .medium).foregroundStyle(Theme.muted) }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func about(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(Theme.muted)
            Spacer()
            Text(value)
        }
        .xmFont(13.5, .regular)
    }

    private var name: String { model.workspace.profile.name }
    private var latest: WeightRecord? { model.workspace.measurements.first }
    private var face: String {
        model.workspace.avatar?.localCutout ?? model.workspace.avatar?.cutoutURL ?? "/images/paimomo/cat-avatar.jpg"
    }
    private var preview: String {
        model.workspace.avatar?.localImage ?? model.workspace.avatar?.imageURL ?? "/images/companion/companion-scene-poster.jpg"
    }
    private var avatarStatus: String {
        guard let avatar = model.workspace.avatar else { return "默认场景" }
        if avatar.mock { return "Mock" }
        if avatar.videoURL != nil || avatar.localVideo != nil { return "已生成·含视频" }
        return "已生成·仅静帧"
    }
    private var bondHint: String {
        let bond = model.workspace.companion.bond
        if bond >= 85 { return "和你很亲" }
        if bond >= 60 { return "越来越熟悉" }
        return "还在熟悉中"
    }
    private var deviceStatus: String {
        switch model.device.connection {
        case .connected: return model.device.mode == .demo ? "演示中" : "已连接"
        case .connecting, .scanning: return "连接中"
        case .error: return "连接失败"
        case .disconnected: return connecting ? "连接中" : "未连接"
        }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
