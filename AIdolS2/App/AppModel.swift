import Foundation
import Network
import UIKit
import AIdolCore

@MainActor
final class AppModel: ObservableObject {
    @Published var ready = false
    @Published var loggedIn = true
    @Published var accounts: [UserAccount] = []
    @Published var activeUserId = AppCatalog.fixedQiuqiuId
    @Published var workspace = Workspace(
        profile: AppCatalog.seedProfile(for: AppCatalog.demoAccounts[0]),
        companion: AppCatalog.seedCompanion(for: AppCatalog.demoAccounts[0]),
        measurements: [],
        onboardingDone: true,
        chat: [],
        avatar: AppCatalog.qiuqiuAvatar(),
        expense: 0,
        vaccines: []
    )
    @Published var notices: [NoticeItem] = AppCatalog.notices
    @Published var posts: [DiscoverPost] = AppCatalog.posts
    @Published var device: DeviceInfo = .seed
    @Published var apiBase = "https://aidol-s2-api.vercel.app"
    @Published var chatError: String?
    @Published var sendingChat = false
    @Published var avatarBusy = false
    @Published var avatarError: String?
    @Published var avatarTip: String?
    @Published var selectedTab: AppTab = .home
    @Published var article: KnowledgeArticle?
    @Published var offline = false
    @Published var statusBanner: String?
    @Published var refreshing = false

    let scale: BluetoothScaleService
    let sim: KittenSimFile?
    private var deviceId = UUID().uuidString
    private var persistTask: Task<Void, Never>?
    private let pathMonitor = NWPathMonitor()

    var account: UserAccount {
        accounts.first { $0.userId == activeUserId } ?? AppCatalog.demoAccounts[0]
    }

    var unreadCount: Int { notices.filter(\.unread).count }

    init() {
        scale = BluetoothScaleService()
        device = scale.info
        sim = Self.loadSim()
        load()
        if workspace.chat.isEmpty {
            workspace.chat = [welcomeBubble()]
        }
        ready = true
        if let raw = ProcessInfo.processInfo.environment["AIDOL_TAB"],
           let tab = AppTab(rawValue: raw) {
            selectedTab = tab
        }
        _ = scale.subscribe { [weak self] info in
            Task { @MainActor in self?.device = info }
        }
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.offline = path.status != .satisfied
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "aidol.network"))
    }

    func pullRefresh() async {
        refreshing = true
        defer { refreshing = false }
        try? await Task.sleep(nanoseconds: 350_000_000)
        if offline {
            statusBanner = "现在离线，先给你看窝里存好的内容。"
            Haptics.error()
        } else {
            statusBanner = nil
            Haptics.success()
        }
    }

    func completeOnboarding() {
        workspace.onboardingDone = true
        persist()
    }

    func welcomeBubble() -> ChatBubble {
        ChatBubble.welcome(
            catName: workspace.profile.name,
            callUserAs: account.spokenName,
            persona: workspace.companion.personaId
        )
    }

    func login(phone: String, password: String, registerName: String?, isRegister: Bool) -> String? {
        let digits = String(phone.filter(\.isNumber).prefix(11))
        if digits.count != 11 { return "请输入 11 位手机号" }
        if password.trimmingCharacters(in: .whitespaces).count < 4 { return "密码至少 4 位（演示任意密码即可）" }
        if isRegister {
            if (registerName ?? "").trimmingCharacters(in: .whitespaces).isEmpty { return "请填写昵称" }
            if accounts.contains(where: { $0.phone == digits }) { return "这个手机号已经有账号了，可以直接登录" }
            let id = nextUserId()
            let created = UserAccount(
                userId: id,
                displayName: registerName!.trimmingCharacters(in: .whitespaces),
                callAs: registerName!.trimmingCharacters(in: .whitespaces),
                phone: digits,
                email: "",
                notifyPush: true,
                notifyWeigh: true,
                deltaFirst: true,
                localPrivacy: true
            )
            accounts.append(created)
            switchAccount(id)
            workspace.onboardingDone = false
            loggedIn = true
            persist()
            return nil
        }
        guard let existing = accounts.first(where: { $0.phone == digits }) else {
            return "还没有这个账号，可以切换到「新建账号」"
        }
        switchAccount(existing.userId)
        loggedIn = true
        persist()
        return nil
    }

    func quickLogin(_ account: UserAccount) {
        if !accounts.contains(where: { $0.userId == account.userId }) {
            accounts.append(account)
        }
        switchAccount(account.userId)
        loggedIn = true
        persist()
    }

    func logout() {
        loggedIn = false
        persist()
    }

    func switchAccount(_ userId: String) {
        var workspaces = storedState?.workspaces ?? [:]
        workspaces[activeUserId] = workspace
        if var state = storedState {
            state.workspaces = workspaces
            storedState = state
        } else {
            storedState = PersistedState(
                loggedIn: loggedIn,
                activeUserId: userId,
                accounts: accounts,
                apiBase: apiBase,
                deviceId: deviceId,
                notices: notices,
                posts: posts,
                workspaces: workspaces
            )
        }
        activeUserId = userId
        workspace = workspaces[userId] ?? loadWorkspace(userId)
        if workspace.chat.isEmpty { workspace.chat = [welcomeBubble()] }
        persist()
    }

    func patchAccount(_ change: (inout UserAccount) -> Void) {
        guard let index = accounts.firstIndex(where: { $0.userId == activeUserId }) else { return }
        change(&accounts[index])
        persist()
    }

    func removeAccount(_ userId: String) -> String? {
        if userId == AppCatalog.fixedQiuqiuId { return "「小林 · 秋秋」是固定演示账号，不能删除" }
        accounts.removeAll { $0.userId == userId }
        if accounts.isEmpty {
            loggedIn = false
            activeUserId = ""
        } else if activeUserId == userId {
            switchAccount(accounts[0].userId)
        }
        persist()
        return nil
    }

    func finishOnboarding(catName: String, breed: String, birthday: String, persona: PersonaId, callAs: String) {
        workspace.profile.name = catName.trimmingCharacters(in: .whitespaces)
        workspace.profile.breed = breed
        workspace.profile.birthday = birthday
        workspace.companion.personaId = persona
        workspace.onboardingDone = false
        patchAccount { account in
            account.callAs = callAs.trimmingCharacters(in: .whitespaces)
            if account.displayName.isEmpty { account.displayName = callAs }
        }
        workspace.chat = [welcomeBubble()]
        persist()
    }

    func updateProfile(name: String, breed: String, birthday: String, persona: PersonaId) {
        workspace.profile.name = name
        workspace.profile.breed = breed
        workspace.profile.birthday = birthday
        workspace.companion.personaId = persona
        if workspace.chat.count <= 1 { workspace.chat = [welcomeBubble()] }
        persist()
    }

    func setBirthday(_ birthday: String) {
        workspace.profile.birthday = birthday
        persist()
    }

    func addExpense(_ amount: Double) {
        workspace.expense += amount
        persist()
    }

    func addVaccine(name: String, date: String) {
        workspace.vaccines.insert(VaccineRecord(id: UUID().uuidString, name: name, date: date), at: 0)
        persist()
    }

    func record(_ measurement: WeightRecord) {
        workspace.measurements.removeAll { $0.sessionId == measurement.sessionId }
        workspace.measurements.insert(measurement, at: 0)
        workspace.companion.streakDays += 1
        workspace.companion.bond = min(100, workspace.companion.bond + 1)
        workspace.companion.energy = min(100, workspace.companion.energy + 3)
        persist()
    }

    func sendChat(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !sendingChat else { return }
        let history = workspace.chat.filter { !$0.pending && $0.id != "m0" }.suffix(12).map { bubble -> [String: String] in
            ["role": bubble.role == "cat" ? "assistant" : "user", "content": bubble.text]
        }
        workspace.chat.append(ChatBubble(id: "u-\(UUID().uuidString)", role: "user", text: trimmed, pending: false))
        let pending = "c-\(UUID().uuidString)"
        workspace.chat.append(ChatBubble(id: pending, role: "cat", text: "呼噜……在想", pending: true))
        sendingChat = true
        chatError = nil
        defer { sendingChat = false }
        if offline {
            chatError = "现在离线。这句话先留在对话里，连上后再发给\(workspace.profile.name)。"
            replacePending(pending, text: "喵……这会儿没网，等信号回来再聊。", pending: false)
            Haptics.error()
            persist()
            return
        }
        do {
            let result = try await APIClient(baseURL: apiBase).chat(
                userId: scopedUserId(),
                message: trimmed,
                history: history,
                profile: chatProfile()
            )
            replacePending(pending, text: result.reply ?? "喵。", pending: false)
            if let mood = result.mood, let parsed = CompanionMood(rawValue: mood) {
                workspace.companion.mood = parsed
            }
        } catch {
            chatError = "没连上窝知的服务器，你可以再发一次。"
            replacePending(pending, text: "喵……信号有点糊，你再发一次好不好？", pending: false)
            Haptics.error()
        }
        persist()
    }

    func generateAvatar(image: UIImage) async {
        guard !avatarBusy else { return }
        if offline {
            avatarError = "现在离线，照片先留在手机里，连上后再生成形象。"
            Haptics.error()
            return
        }
        guard let data = image.jpegData(compressionQuality: 0.85) else {
            avatarError = "这张照片读不出来，换一张试试。"
            return
        }
        avatarBusy = true
        avatarError = nil
        avatarTip = "后台生成中：静帧 → 动态视频（常需几分钟）。可以先去别的页面。"
        defer { avatarBusy = false }
        do {
            let result = try await APIClient(baseURL: apiBase).generateAvatar(imageData: data, filename: "cat.jpg", mime: "image/jpeg")
            workspace.avatar = SavedAvatar(
                imageURL: result.imageUrl,
                cutoutURL: result.cutoutUrl,
                videoURL: result.videoUrl,
                localImage: nil,
                localCutout: nil,
                localVideo: nil,
                mock: result.mock ?? false,
                tip: result.tip
            )
            avatarTip = result.tip
        } catch {
            avatarError = error.localizedDescription
            avatarTip = nil
        }
        persist()
    }

    func clearAvatar() {
        workspace.avatar = activeUserId == AppCatalog.fixedQiuqiuId ? AppCatalog.qiuqiuAvatar() : nil
        avatarTip = nil
        avatarError = nil
        persist()
    }

    func setAPIBase(_ value: String) {
        apiBase = value.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    func markNotice(_ id: String) {
        guard let index = notices.firstIndex(where: { $0.id == id }) else { return }
        notices[index].unread = false
        persist()
    }

    func markAllNoticesRead() {
        for index in notices.indices { notices[index].unread = false }
        persist()
    }

    func toggleLike(_ id: String) {
        guard let index = posts.firstIndex(where: { $0.id == id }) else { return }
        posts[index].liked.toggle()
        posts[index].likes += posts[index].liked ? 1 : -1
        persist()
    }

    func toggleStar(_ id: String) {
        guard let index = posts.firstIndex(where: { $0.id == id }) else { return }
        posts[index].starred.toggle()
        persist()
    }

    func publish(text: String, topic: String) {
        let post = DiscoverPost(
            id: UUID().uuidString,
            user: account.label,
            avatar: workspace.avatar?.localCutout ?? "/images/paimomo/cat-avatar.jpg",
            title: workspace.profile.name,
            body: text.trimmingCharacters(in: .whitespacesAndNewlines),
            image: "/images/discover/discover-post-1.jpg",
            date: "刚刚",
            likes: 0,
            comments: 0,
            liked: false,
            starred: false,
            mine: true
        )
        posts.insert(post, at: 0)
        _ = topic
        persist()
    }

    func chart(period: WeightPeriod, board: Bool) -> [SeriesPoint] {
        if let sim {
            return board ? sim.board(period: period) : sim.summary(period: period)
        }
        return WeightSeries.build(workspace.measurements, period: period, longBoard: board)
    }

    func healthSnapshot() -> HealthSnapshot {
        let latest = workspace.measurements.first?.weightKg ?? sim?.analysis.latest.weightKg
        let week = sim?.analysis.stats.weekDeltaKg ?? HealthMath.weekDelta(measurements: workspace.measurements)
        return HealthMath.snapshot(
            name: workspace.profile.name,
            latestKg: latest,
            weekDelta: week,
            energy: workspace.companion.energy,
            mood: workspace.companion.mood.rawValue
        )
    }

    private func replacePending(_ id: String, text: String, pending: Bool) {
        guard let index = workspace.chat.firstIndex(where: { $0.id == id }) else { return }
        workspace.chat[index] = ChatBubble(id: id, role: "cat", text: text, pending: pending)
    }

    private func chatProfile() -> [String: Any] {
        let latest = workspace.measurements.first
        let health = healthSnapshot()
        let week = HealthMath.weekDelta(measurements: workspace.measurements) ?? sim?.analysis.stats.weekDeltaKg
        return [
            "ownerName": account.displayName,
            "ownerCallAs": account.spokenName,
            "catName": workspace.profile.name,
            "breed": workspace.profile.breed,
            "birthday": workspace.profile.birthday,
            "personaId": workspace.companion.personaId.rawValue,
            "personaLabel": workspace.companion.personaId.label,
            "mood": workspace.companion.mood.rawValue,
            "energy": workspace.companion.energy,
            "bond": workspace.companion.bond,
            "streakDays": workspace.companion.streakDays,
            "latestWeightKg": latest?.weightKg ?? NSNull(),
            "weekDeltaKg": week ?? NSNull(),
            "idealMinKg": health.idealRange.min,
            "idealMaxKg": health.idealRange.max,
            "healthInsight": health.insight,
            "lifestyleLines": health.lifestyle.map { "\($0.label) \($0.value)\($0.unit)（\($0.hint)）" },
        ]
    }

    private func scopedUserId() -> String {
        let raw = "\(deviceId):\(activeUserId)"
        return String(raw.prefix(64))
    }

    private func nextUserId() -> String {
        let used = Set(accounts.map(\.userId))
        for _ in 0..<80 {
            let id = String(Int.random(in: 30000...89999))
            if !used.contains(id) { return id }
        }
        return String(90000 + accounts.count)
    }

    private func loadWorkspace(_ userId: String) -> Workspace {
        if let stored = storedState?.workspaces[userId] { return stored }
        let account = accounts.first { $0.userId == userId } ?? AppCatalog.demoAccounts[0]
        return Workspace(
            profile: AppCatalog.seedProfile(for: account),
            companion: AppCatalog.seedCompanion(for: account),
            measurements: sim?.measurements ?? [],
            onboardingDone: true,
            chat: [],
            avatar: userId == AppCatalog.fixedQiuqiuId ? AppCatalog.qiuqiuAvatar() : nil,
            expense: 0,
            vaccines: []
        )
    }

    private var storedState: PersistedState?

    private func load() {
        let url = Self.storeURL()
        if let data = try? Data(contentsOf: url), let state = try? JSONDecoder().decode(PersistedState.self, from: data) {
            storedState = state
            loggedIn = state.loggedIn
            accounts = state.accounts
            activeUserId = state.activeUserId
            notices = state.notices
            posts = state.posts
            apiBase = state.apiBase
            deviceId = state.deviceId
            workspace = state.workspaces[state.activeUserId] ?? loadWorkspace(state.activeUserId)
            return
        }
        accounts = AppCatalog.demoAccounts
        activeUserId = AppCatalog.fixedQiuqiuId
        workspace = loadWorkspace(activeUserId)
        deviceId = UUID().uuidString
    }

    private func persist() {
        var workspaces = storedState?.workspaces ?? [:]
        workspaces[activeUserId] = workspace
        let state = PersistedState(
            loggedIn: loggedIn,
            activeUserId: activeUserId,
            accounts: accounts,
            apiBase: apiBase,
            deviceId: deviceId,
            notices: notices,
            posts: posts,
            workspaces: workspaces
        )
        storedState = state
        let url = Self.storeURL()
        persistTask?.cancel()
        persistTask = Task {
            let data = try? JSONEncoder().encode(state)
            if let data { try? data.write(to: url, options: .atomic) }
        }
    }

    private static func storeURL() -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("aidol-s2-state.json")
    }

    private static func loadSim() -> KittenSimFile? {
        guard let data = WebAssets.data(name: "kittenWeightSim", ext: "json") else { return nil }
        return try? JSONDecoder().decode(KittenSimFile.self, from: data)
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case home, companion, health, discover, me
    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: return "首页"
        case .companion: return "陪伴"
        case .health: return "健康"
        case .discover: return "发现"
        case .me: return "我的"
        }
    }
    var symbol: String {
        switch self {
        case .home: return "cat.fill"
        case .companion: return "bubble.left.and.bubble.right.fill"
        case .health: return "chart.bar.fill"
        case .discover: return "safari.fill"
        case .me: return "person.fill"
        }
    }
}

private struct PersistedState: Codable {
    var loggedIn: Bool
    var activeUserId: String
    var accounts: [UserAccount]
    var apiBase: String
    var deviceId: String
    var notices: [NoticeItem]
    var posts: [DiscoverPost]
    var workspaces: [String: Workspace]
}
