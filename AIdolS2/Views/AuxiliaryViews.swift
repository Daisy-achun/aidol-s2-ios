import SwiftUI
import AIdolCore

struct NotificationsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var unreadOnly = false

    private var list: [NoticeItem] {
        unreadOnly ? model.notices.filter(\.unread) : model.notices
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                filter("全部", on: !unreadOnly) { unreadOnly = false }
                filter("未读", on: unreadOnly, badge: model.unreadCount) { unreadOnly = true }
            }
            .padding(12)
            if model.refreshing && model.notices.isEmpty {
                VStack(spacing: 10) {
                    SkeletonBlock(height: 72, radius: 16)
                    SkeletonBlock(height: 72, radius: 16)
                }
                .padding(.horizontal, 16)
            } else if list.isEmpty {
                VStack(spacing: 6) {
                    Text("暂时没有未读通知").xmFont(16, .semibold)
                    Text("小咪会在有健康提醒或互动时叫你").xmFont(13, .regular).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(list) { item in
                        Button {
                            Haptics.tap()
                            model.markNotice(item.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(item.kind)
                                        .xmFont(11, .semibold)
                                        .foregroundStyle(Theme.brown)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Theme.blush, in: Capsule())
                                    Spacer()
                                    Text(item.time).xmFont(12, .regular).foregroundStyle(Theme.muted)
                                }
                                Text(item.title).xmFont(16, .semibold).foregroundStyle(Theme.ink)
                                Text(item.body).xmFont(13.5, .regular).foregroundStyle(Theme.soft)
                            }
                            .padding(.vertical, 6)
                            .opacity(item.unread ? 1 : 0.72)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(item.unread ? Theme.cream : Color.white.opacity(0.6))
                    }
                }
                .listStyle(.plain)
                .refreshable { await model.pullRefresh() }
            }
            if model.offline {
                Text("现在离线，通知列表是上次留在手机里的。")
                    .xmFont(12, .medium)
                    .foregroundStyle(Theme.soft)
                    .padding(10)
            }
        }
        .background(AppBackground())
        .navigationTitle("通知")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("全部已读") {
                    Haptics.success()
                    model.markAllNoticesRead()
                }
                .disabled(model.unreadCount == 0)
            }
        }
    }

    private func filter(_ title: String, on: Bool, badge: Int = 0, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tab()
            action()
        } label: {
            HStack(spacing: 4) {
                Text(title)
                if badge > 0 { Text("\(badge)").xmFont(11, .bold) }
            }
            .xmFont(14, on ? .semibold : .medium)
            .foregroundStyle(on ? .white : Theme.soft)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(on ? Theme.brown : Color.white.opacity(0.7), in: Capsule())
        }
        .buttonStyle(XMPressStyle())
    }
}

struct ComposeView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var topic = "晒猫"
    @State private var hasCover = true
    @State private var posted = false
    @FocusState private var focused: Bool
    private let topics = ["日常", "晒猫", "求助", "健康", "好物"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    WebImage(path: model.workspace.avatar?.localCutout ?? "/images/paimomo/cat-avatar.jpg")
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.account.displayName.isEmpty ? model.account.userCode : model.account.displayName)
                            .xmFont(15, .semibold)
                        Text("分享给宠友圈").xmFont(12, .regular).foregroundStyle(Theme.muted)
                    }
                }
                TextField("今天想和铲屎官们说点什么…", text: $text, axis: .vertical)
                    .lineLimit(6...10)
                    .focused($focused)
                    .xmFont(16, .regular)
                HStack {
                    Spacer()
                    Text("\(text.count)/500").xmFont(12, .regular).foregroundStyle(Theme.muted)
                }
                Text("话题").xmFont(15, .bold)
                FlowChips {
                    ForEach(topics, id: \.self) { item in
                        Button("#\(item)") {
                            Haptics.tab()
                            topic = item
                        }
                        .xmFont(13, .semibold)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .foregroundStyle(topic == item ? Color.white : Theme.ink)
                        .background(topic == item ? Theme.brown : Color(hex: 0x2F2C2A, alpha: 0.06), in: Capsule())
                    }
                }
                Text("配图").xmFont(15, .bold)
                HStack(spacing: 10) {
                    if hasCover {
                        ZStack(alignment: .topTrailing) {
                            WebImage(path: "/images/discover/discover-post-1.jpg")
                                .frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            Button {
                                hasCover = false
                                Haptics.tap()
                            } label: {
                                Text("×").frame(width: 22, height: 22).background(.white, in: Circle())
                            }
                            .accessibilityLabel("移除配图")
                        }
                    }
                    Button {
                        hasCover = true
                        Haptics.tap()
                    } label: {
                        VStack {
                            Text("+").xmFont(22, .medium)
                            Text("添加图片").xmFont(11, .medium)
                        }
                        .foregroundStyle(Theme.muted)
                        .frame(width: 96, height: 96)
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4]))
                        }
                    }
                }
                HStack {
                    Text("📍 添加位置")
                    Spacer()
                    Text("可选").foregroundStyle(Theme.muted)
                }
                .xmFont(14, .medium)
                if model.offline {
                    Text("现在离线，帖子会先记在这台手机上。")
                        .xmFont(12.5, .medium)
                        .foregroundStyle(Theme.soft)
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppBackground())
        .onTapGesture { focused = false }
        .navigationTitle("发布帖子")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(posted ? "已发布" : "发布") {
                    model.publish(text: String(text.prefix(500)), topic: topic)
                    posted = true
                    Haptics.success()
                    dismiss()
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || posted)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { focused = false }
            }
        }
    }
}

struct SearchView: View {
    @EnvironmentObject private var model: AppModel
    @State private var query = ""
    @State private var recent = ["梳毛", "疫苗"]
    @FocusState private var focused: Bool

    private var results: [KnowledgeArticle] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        return AppCatalog.articles.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.summary.localizedCaseInsensitiveContains(q) || $0.topic.contains(q)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted).accessibilityHidden(true)
                TextField("搜索养宠知识、话题…", text: $query)
                    .focused($focused)
                    .xmFont(16, .regular)
                    .submitLabel(.search)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                    }
                    .accessibilityLabel("清空")
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.86), in: Capsule())
            .padding(.horizontal, 16)
            .padding(.top, 8)
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    if !recent.isEmpty {
                        chipSection("最近搜索", recent, clear: true)
                    }
                    chipSection("热门搜索", AppCatalog.hotSearches, clear: false)
                }
                .padding(.horizontal, 16)
            } else {
                Text(results.isEmpty ? "没有找到相关内容，换个词试试" : "找到 \(results.count) 条相关内容")
                    .xmFont(13, .regular)
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 16)
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(results) { article in
                            HStack(spacing: 10) {
                                WebImage(path: article.cover)
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(article.topic).xmFont(11, .semibold).foregroundStyle(Theme.tan)
                                    Text(article.title).xmFont(14, .semibold).foregroundStyle(Theme.ink)
                                    Text(article.summary).xmFont(12, .regular).foregroundStyle(Theme.muted).lineLimit(2)
                                }
                            }
                            .padding(8)
                            .background(Color.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            if model.offline {
                Text("现在离线，只能在已经下载的文章里找。")
                    .xmFont(12, .medium)
                    .foregroundStyle(Theme.soft)
                    .padding(.horizontal, 16)
            }
            Spacer(minLength: 0)
        }
        .background(AppBackground())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("搜索")
        .toolbar(.visible, for: .navigationBar)
        .scrollDismissesKeyboard(.interactively)
        .onTapGesture { focused = false }
        .onAppear { focused = true }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { focused = false }
            }
        }
    }

    private func chipSection(_ title: String, _ items: [String], clear: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).xmFont(15, .bold)
                Spacer()
                if clear {
                    Button("清空") { recent = []; Haptics.tap() }
                        .xmFont(13, .medium)
                        .foregroundStyle(Theme.muted)
                }
            }
            FlowChips {
                ForEach(items, id: \.self) { item in
                    Button(item) {
                        query = item
                        recent = [item] + recent.filter { $0 != item }
                        recent = Array(recent.prefix(6))
                        Haptics.tap()
                    }
                    .xmFont(13, .medium)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.85), in: Capsule())
                    .foregroundStyle(Theme.ink)
                }
            }
        }
    }
}

struct AccountView: View {
    @EnvironmentObject private var model: AppModel
    @State private var tip: String?
    @State private var error: String?
    @State private var confirmLogout = false
    @State private var pendingDelete: UserAccount?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                card("账号详情", status: "使用中") {
                    HStack {
                        Text(model.account.userCode).padding(8).background(Theme.blush, in: Capsule())
                        Text(Formatters.maskPhone(model.account.phone)).padding(8).background(Theme.blush, in: Capsule())
                    }
                    .xmFont(13, .semibold)
                    field("昵称", text: displayName)
                    field("手机号", text: phone)
                    field("邮箱（选填）", text: email)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("账号 ID").xmFont(12.5, .medium).foregroundStyle(Theme.muted)
                        Text(model.account.userId)
                            .xmFont(16, .regular)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color(hex: 0xF1ECE6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    toggle("推送通知", "体重提醒、亲密度变化等", model.account.notifyPush) {
                        model.patchAccount { $0.notifyPush.toggle() }
                    }
                    toggle("测量完成提醒", "称重锁定后发送本地提醒", model.account.notifyWeigh) {
                        model.patchAccount { $0.notifyWeigh.toggle() }
                    }
                }
                card("切换账号") {
                    Text("点选切换；右侧可删除该账号。").xmFont(12.5, .regular).foregroundStyle(Theme.muted)
                    ForEach(model.accounts) { item in
                        HStack {
                            Button {
                                if item.userId != model.activeUserId {
                                    model.switchAccount(item.userId)
                                    tip = "已切换到 \(item.displayName.isEmpty ? item.userCode : item.displayName)"
                                    error = nil
                                    Haptics.success()
                                }
                            } label: {
                                HStack {
                                    Text(String((item.displayName.isEmpty ? item.userCode : item.displayName).prefix(1)))
                                        .frame(width: 32, height: 32)
                                        .background(Theme.blush, in: Circle())
                                    VStack(alignment: .leading) {
                                        Text(item.displayName.isEmpty ? item.userCode : item.displayName).xmFont(14, .semibold)
                                        Text("\(item.userCode) · \(Formatters.maskPhone(item.phone))").xmFont(11, .regular).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    if item.userId == model.activeUserId {
                                        Text("使用中").xmFont(12, .semibold).foregroundStyle(Theme.brown)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            Button("删除") { pendingDelete = item }
                                .xmFont(13, .medium)
                                .foregroundStyle(Theme.danger)
                                .accessibilityLabel("删除 \(item.displayName.isEmpty ? item.userCode : item.displayName)")
                        }
                    }
                }
                card("登录状态") {
                    Text("退出后回到登录页，账号仍保留；删除账号会清除本机该账号资料。")
                        .xmFont(12.5, .regular)
                        .foregroundStyle(Theme.muted)
                    Button("退出登录") { confirmLogout = true }
                        .xmFont(15, .semibold)
                        .foregroundStyle(Theme.brown)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .overlay { Capsule().stroke(Theme.brown.opacity(0.35), lineWidth: 1) }
                    Button("删除当前账号") { pendingDelete = model.account }
                        .xmFont(15, .semibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.danger, in: Capsule())
                }
                if let tip { Text(tip).xmFont(13, .medium).foregroundStyle(Theme.success) }
                if let error { Text(error).xmFont(13, .medium).foregroundStyle(Theme.danger) }
                if model.offline {
                    Text("现在离线，账号改动只保存在这台手机上。")
                        .xmFont(12.5, .medium)
                        .foregroundStyle(Theme.soft)
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppBackground())
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .alert("确定退出登录？", isPresented: $confirmLogout) {
            Button("退出", role: .destructive) {
                model.logout()
                Haptics.tap()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("退出后需重新进入猫窝。")
        }
        .alert("删除账号", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })) {
            Button("删除", role: .destructive) {
                if let item = pendingDelete, let message = model.removeAccount(item.userId) {
                    error = message
                    Haptics.error()
                } else {
                    tip = "已删除"
                    Haptics.success()
                }
                pendingDelete = nil
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        } message: {
            Text(deleteMessage)
        }
    }

    private var displayName: Binding<String> {
        Binding(get: { model.account.displayName }, set: { value in model.patchAccount { $0.displayName = value } })
    }
    private var phone: Binding<String> {
        Binding(get: { model.account.phone }, set: { value in model.patchAccount { $0.phone = String(value.filter(\.isNumber).prefix(11)) } })
    }
    private var email: Binding<String> {
        Binding(get: { model.account.email }, set: { value in model.patchAccount { $0.email = value } })
    }

    private var deleteMessage: String {
        guard let item = pendingDelete else { return "" }
        let label = item.displayName.isEmpty ? item.userCode : item.displayName
        if item.userId == AppCatalog.fixedQiuqiuId { return "「小林 · 秋秋」是固定演示账号，不能删除" }
        if model.accounts.count <= 1 { return "确定删除账号「\(label)」？这是本机最后一个账号，删除后将退出登录。" }
        if item.userId == model.activeUserId { return "确定删除当前账号「\(label)」？删除后将切换到其他账号。" }
        return "确定删除账号「\(label)」？本机相关建档与聊天记录也会清除。"
    }

    private func card<Content: View>(_ title: String, status: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).xmFont(16, .bold)
                Spacer()
                if let status { Text(status).xmFont(12, .semibold).foregroundStyle(Theme.brown) }
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).xmFont(12.5, .medium).foregroundStyle(Theme.muted)
            TextField(title, text: text)
                .xmFont(16, .regular)
                .padding(12)
                .background(Color(hex: 0xF1ECE6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func toggle(_ title: String, _ hint: String, _ on: Bool, action: @escaping () -> Void) -> some View {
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
                        Circle().fill(.white).padding(3)
                    }
            }
        }
        .buttonStyle(.plain)
        .accessibilityValue(on ? "打开" : "关闭")
    }
}

struct ArticleView: View {
    var article: KnowledgeArticle

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                WebImage(path: article.cover)
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                Text(article.topic).xmFont(12, .semibold).foregroundStyle(Theme.tan)
                Text(article.title).xmFont(22, .bold)
                Text("\(article.author) · \(article.readMins) 分钟 · \(article.views)")
                    .xmFont(12.5, .regular)
                    .foregroundStyle(Theme.muted)
                Text(article.summary)
                    .xmFont(16, .regular)
                    .foregroundStyle(Theme.soft)
                Text("全文还在整理。这里先保留网页上的摘要、封面和阅读信息。")
                    .xmFont(14, .regular)
                    .foregroundStyle(Theme.muted)
            }
            .padding(16)
        }
        .background(AppBackground())
        .navigationTitle(article.topic)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
