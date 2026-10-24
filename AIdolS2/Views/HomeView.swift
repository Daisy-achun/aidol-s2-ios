import SwiftUI
import AIdolCore

private enum HomeEditor: String, Identifiable {
    case age, expense, vaccine, device
    var id: String { rawValue }
}

struct HomeView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject private var model: AppModel
    @State private var editor: HomeEditor?
    @State private var deviceLinked = false
    @State private var draftBirthday = ""
    @State private var draftAmount = "20"
    @State private var draftVaxName = "猫三联"
    @State private var draftVaxDate = ""

    var body: some View {
        DesignScroll(refresh: { await model.pullRefresh() }) {
            VStack(spacing: 0) {
                PageHeader(
                    onNotes: { push(.notifications) },
                    onPlus: { push(.compose) }
                )
                hero
                sheet
            }
            .padding(.bottom, 12)
        }
        .background(AppBackground())
        .sheet(item: $editor) { kind in
            editorSheet(kind)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear { prepareDrafts() }
    }

    private var hero: some View {
        let nest = NestPresence.snapshot(energy: model.workspace.companion.energy)
        let hour = Calendar.current.component(.hour, from: Date())
        return VStack(alignment: .leading, spacing: 0) {
            Text("\(Formatters.greeting(hour: hour))，\(model.account.displayName.isEmpty ? model.account.userCode : model.account.displayName)")
                .xmFont(24.8, .bold)
                .foregroundStyle(Theme.ink)
                .tracking(-0.3)
                .padding(.horizontal, 16)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.96), Color(hex: 0xFAF6F2).opacity(0.92), Color(hex: 0xF3ECE4).opacity(0.9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                            .stroke(Color.white.opacity(0.7), lineWidth: 1)
                    }
                    .shadow(color: Color(hex: 0x3C2D1E, alpha: 0.08), radius: 16, y: 8)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("今日在窝时长")
                            .xmFont(13.1, .regular)
                            .foregroundStyle(Theme.muted)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(NestPresence.formatHours(nest.todayHours))
                                .xmFont(33.6, .bold)
                                .foregroundStyle(Theme.ink)
                            Text("小时")
                                .xmFont(15.2, .semibold)
                                .foregroundStyle(Theme.muted)
                        }
                        .padding(.top, 4)
                        Text(NestPresence.formatDelta(nest.deltaHours))
                            .xmFont(13.1, .semibold)
                            .foregroundStyle(Theme.success)
                            .padding(.top, 4)
                        Spacer(minLength: 8)
                        Button {
                            Haptics.tap()
                            model.selectedTab = .companion
                        } label: {
                            Text("和我聊聊")
                                .xmFont(14.4, .semibold)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(Theme.brown, in: Capsule())
                        }
                        .buttonStyle(XMPressStyle())
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    WebImage(path: heroCat, contentMode: .fit)
                        .frame(width: 180, height: 230)
                        .accessibilityHidden(true)
                        .offset(x: 8, y: 18)
                }
            }
            .frame(height: 210)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)
        }
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(Color(hex: 0x2F2C2A, alpha: 0.12))
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .padding(.bottom, 14)
                .accessibilityHidden(true)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("猫猫数据")
                        .xmFont(19.2, .bold)
                        .foregroundStyle(Theme.ink)
                    Text("点一下就能记，体重 / 开销 / 疫苗都在这")
                        .xmFont(12.5, .regular)
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Button {
                    Haptics.tap()
                    push(.weigh)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "scalemass")
                            .font(.system(size: 13, weight: .semibold))
                            .accessibilityHidden(true)
                        Text("去称重")
                            .xmFont(12.5, .semibold)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Theme.brown, in: Capsule())
                }
                .buttonStyle(XMPressStyle())
                .accessibilityLabel("去称重")
            }
            .padding(.bottom, 14)
            quickRow
                .padding(.bottom, 14)
            VStack(spacing: 10) {
                record(label: "今日体重", value: weightValue, hint: weightHint, action: latest == nil ? "去称重" : "再测一次", primary: false) {
                    push(.weigh)
                }
                record(label: "宠物年龄", value: Formatters.ageText(birthday: model.workspace.profile.birthday), hint: "生日 \(model.workspace.profile.birthday)", action: "编辑", primary: false) {
                    open(.age)
                }
                record(label: "本月开销", value: "¥\(Int(model.workspace.expense.rounded()))", hint: "粮、医疗、玩具都可记", action: "+ 记账", primary: true) {
                    open(.expense)
                }
                record(label: "疫苗接种", value: model.workspace.vaccines.isEmpty ? "暂无记录" : "\(model.workspace.vaccines.count) 条记录", hint: vaxPreview, action: "+ 添加", primary: true) {
                    open(.vaccine)
                }
                record(label: "智能设备", value: deviceLinked ? "已连接" : "未连接", hint: deviceLinked ? "猫窝体重秤在线" : "扫码绑定猫窝体重秤", action: deviceLinked ? "管理" : "连接", primary: false) {
                    open(.device)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 28)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.96), Color(hex: 0xFAF7F3).opacity(0.94)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: Color(hex: 0x3C2D1E, alpha: 0.06), radius: 16, y: -6)
                .padding(.bottom, -40)
        )
    }

    private var quickRow: some View {
        HStack(spacing: 8) {
            quick("kg", "记体重") { push(.weigh) }
            quick("¥", "记开销") { open(.expense) }
            quick("针", "记疫苗") { open(.vaccine) }
            quick("龄", "改年龄") { open(.age) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("快捷记录")
    }

    private func quick(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(spacing: 6) {
                Text(icon)
                    .xmFont(11.5, .bold)
                    .foregroundStyle(Theme.brown)
                    .frame(width: 34, height: 34)
                    .background(Theme.tan.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                Text(title)
                    .xmFont(11.5, .semibold)
                    .foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Theme.cream, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.tan.opacity(0.14), lineWidth: 1)
            }
        }
        .buttonStyle(XMPressStyle())
    }

    private func record(label: String, value: String, hint: String, action: String, primary: Bool, tap: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).xmFont(11.5, .semibold).foregroundStyle(Theme.muted)
                Text(value).xmFont(19.2, .bold).foregroundStyle(Theme.ink).lineLimit(1)
                Text(hint).xmFont(11.5, .regular).foregroundStyle(Color(hex: 0x9A9084)).lineLimit(1)
            }
            Spacer(minLength: 8)
            Button {
                Haptics.tap()
                tap()
            } label: {
                Text(action)
                    .xmFont(12.5, .semibold)
                    .foregroundStyle(primary ? Color.white : Theme.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(primary ? Theme.brown : Color(hex: 0x2F2C2A, alpha: 0.06), in: Capsule())
            }
            .buttonStyle(XMPressStyle())
        }
        .padding(.vertical, 14)
        .padding(.leading, 16)
        .padding(.trailing, 14)
        .background(Theme.cream, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(hex: 0x2F2C2A, alpha: 0.05), lineWidth: 1)
        }
    }

    @ViewBuilder
    private func editorSheet(_ kind: HomeEditor) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            switch kind {
            case .age:
                Text("设置生日").xmFont(19.2, .bold)
                Text("填好生日，年龄会自动算好").xmFont(12.8, .regular).foregroundStyle(Theme.muted)
                field("出生日期") {
                    TextField("2024-05-18", text: $draftBirthday)
                        .textInputAutocapitalization(.never)
                }
                PrimaryButton(title: "保存") {
                    model.setBirthday(draftBirthday)
                    Haptics.success()
                    editor = nil
                }
            case .expense:
                Text("记一笔开销").xmFont(19.2, .bold)
                Text("保存后会累加到本月开销").xmFont(12.8, .regular).foregroundStyle(Theme.muted)
                field("金额（元）") {
                    TextField("20", text: $draftAmount).keyboardType(.decimalPad)
                }
                PrimaryButton(title: "保存这笔") {
                    model.addExpense(Double(draftAmount) ?? 0)
                    Haptics.success()
                    editor = nil
                }
            case .vaccine:
                Text("添加疫苗记录").xmFont(19.2, .bold)
                Text("下次提醒会更准时").xmFont(12.8, .regular).foregroundStyle(Theme.muted)
                field("疫苗名称") {
                    TextField("如：猫三联", text: $draftVaxName)
                }
                field("接种日期") {
                    TextField("2026-10-18", text: $draftVaxDate)
                }
                if !model.workspace.vaccines.isEmpty {
                    ForEach(model.workspace.vaccines) { item in
                        HStack {
                            Text(item.name)
                            Spacer()
                            Text(item.date).foregroundStyle(Theme.muted)
                        }
                        .xmFont(13, .regular)
                    }
                }
                PrimaryButton(title: "添加记录", disabled: draftVaxName.trimmingCharacters(in: .whitespaces).isEmpty) {
                    model.addVaccine(name: draftVaxName.trimmingCharacters(in: .whitespaces), date: draftVaxDate)
                    Haptics.success()
                    editor = nil
                }
            case .device:
                Text(deviceLinked ? "设备已连接" : "连接智能设备").xmFont(19.2, .bold)
                Text(deviceLinked ? "可在测量页直接读取猫窝体重秤数据" : "模拟扫码绑定猫窝体重秤（演示）")
                    .xmFont(12.8, .regular)
                    .foregroundStyle(Theme.muted)
                PrimaryButton(title: deviceLinked ? "去测量" : "扫码连接") {
                    deviceLinked = true
                    editor = nil
                    push(.weigh)
                }
                if deviceLinked {
                    PrimaryButton(title: "断开连接", filled: false) {
                        deviceLinked = false
                        editor = nil
                    }
                }
            }
            Button("取消") { editor = nil }
                .xmFont(15, .medium)
                .foregroundStyle(Theme.soft)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .padding(20)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cream)
        .xmFont(16, .regular)
    }

    private func field<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).xmFont(13.1, .regular).foregroundStyle(Theme.muted)
            control()
                .xmFont(16, .regular)
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(Color(hex: 0xF1ECE6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var latest: WeightRecord? { model.workspace.measurements.first }

    private var weightValue: String {
        guard let latest else { return "还没称过" }
        return "\(Formatters.fixed(latest.weightKg, digits: 2)) kg"
    }

    private var weightHint: String {
        guard let latest else { return "暂无数据" }
        guard let delta = latest.deltaKg else { return "已记录" }
        if delta == 0 { return "持平" }
        return Formatters.formatDelta(delta)
    }

    private var vaxPreview: String {
        if model.workspace.vaccines.isEmpty { return "还没有疫苗记录" }
        return model.workspace.vaccines.prefix(2).map { "\($0.name) · \(String($0.date.suffix(5)))" }.joined(separator: " / ")
    }

    private var heroCat: String {
        if let cutout = model.workspace.avatar?.cutoutURL, !cutout.isEmpty { return cutout }
        if let local = model.workspace.avatar?.localCutout, !local.isEmpty { return local }
        return "/images/companion-cat-layer.png"
    }

    private func open(_ kind: HomeEditor) {
        prepareDrafts()
        editor = kind
    }

    private func prepareDrafts() {
        draftBirthday = model.workspace.profile.birthday
        draftAmount = "20"
        draftVaxName = "猫三联"
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        draftVaxDate = formatter.string(from: Date())
    }

    private func push(_ route: AppRoute) {
        path.append(route)
    }
}
