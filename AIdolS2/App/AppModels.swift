import Foundation
import AIdolCore

struct UserAccount: Codable, Equatable, Identifiable {
    var id: String { userId }
    var userId: String
    var displayName: String
    var callAs: String?
    var phone: String
    var email: String
    var notifyPush: Bool
    var notifyWeigh: Bool
    var deltaFirst: Bool
    var localPrivacy: Bool

    var spokenName: String {
        let call = callAs?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !call.isEmpty { return call }
        if !displayName.isEmpty { return displayName }
        return "你"
    }

    /// Web `formatUserLabel`: always `用户` + id, including the fixed demo account.
    var userCode: String { "用户\(userId)" }

    var label: String {
        displayName.isEmpty ? userCode : displayName
    }
}

struct VaccineRecord: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var date: String
}

struct ChatBubble: Codable, Equatable, Identifiable {
    var id: String
    var role: String
    var text: String
    var pending: Bool

    static func welcome(catName: String, callUserAs: String, persona: PersonaId) -> ChatBubble {
        let cat = catName.isEmpty ? "咪酱" : catName
        let you = callUserAs.isEmpty ? "你" : callUserAs
        let text: String
        switch persona {
        case .sassy:
            text = "\(you)来了？我是\(cat)。称重打卡了没——有事快说，别以为我会先软。"
        case .cool:
            text = "\(you)。我是\(cat)。可查体重趋势，或简述今天事项。"
        case .gentle:
            text = "嗨，\(you)。我是\(cat)，在窝里等你啦。想晒太阳、撒娇，还是听你讲今天的事？"
        }
        return ChatBubble(id: "m0", role: "cat", text: text, pending: false)
    }
}

struct SavedAvatar: Codable, Equatable {
    var imageURL: String?
    var cutoutURL: String?
    var videoURL: String?
    var localImage: String?
    var localCutout: String?
    var localVideo: String?
    var mock: Bool
    var tip: String?
}

struct NoticeItem: Codable, Equatable, Identifiable {
    var id: String
    var kind: String
    var title: String
    var body: String
    var time: String
    var unread: Bool
}

struct DiscoverPost: Codable, Equatable, Identifiable {
    var id: String
    var user: String
    var avatar: String
    var title: String
    var body: String
    var image: String
    var date: String
    var likes: Int
    var comments: Int
    var liked: Bool
    var starred: Bool
    var mine: Bool
}

struct KnowledgeArticle: Identifiable, Equatable {
    var id: Int
    var topic: String
    var title: String
    var summary: String
    var cover: String
    var readMins: Int
    var views: String
    var author: String
    var featured: Bool
}

struct Workspace: Codable, Equatable {
    var profile: CatProfile
    var companion: CompanionState
    var measurements: [WeightRecord]
    var onboardingDone: Bool
    var chat: [ChatBubble]
    var avatar: SavedAvatar?
    var expense: Double
    var vaccines: [VaccineRecord]
}

enum AppCatalog {
    static let fixedQiuqiuId = "33801"
    static let breeds = ["英短蓝猫", "布偶猫", "暹罗猫", "中华田园猫", "其他"]

    static let demoAccounts: [UserAccount] = [
        UserAccount(userId: fixedQiuqiuId, displayName: "小林", callAs: "小林", phone: "13800033801", email: "", notifyPush: true, notifyWeigh: true, deltaFirst: true, localPrivacy: true),
        UserAccount(userId: "08645", displayName: "铲屎官小鱼", callAs: nil, phone: "13800108645", email: "", notifyPush: true, notifyWeigh: true, deltaFirst: true, localPrivacy: true),
        UserAccount(userId: "10288", displayName: "团团家长", callAs: nil, phone: "15900010288", email: "tuantuan@example.com", notifyPush: true, notifyWeigh: false, deltaFirst: true, localPrivacy: true),
        UserAccount(userId: "22017", displayName: "灰灰的管家", callAs: nil, phone: "18600022017", email: "", notifyPush: false, notifyWeigh: true, deltaFirst: false, localPrivacy: true),
    ]

    static let notices: [NoticeItem] = [
        NoticeItem(id: "1", kind: "健康", title: "疫苗提醒", body: "小咪的加强免疫建议在 10 月 25 日前完成，可去健康档案里更新记录。", time: "今天 09:20", unread: true),
        NoticeItem(id: "2", kind: "健康", title: "体重波动提醒", body: "近 7 日体重较上周下降 0.2kg，建议多观察饮食与精神状态。", time: "昨天 18:40", unread: true),
        NoticeItem(id: "3", kind: "互动", title: "团团的铲屎官 赞了你", body: "赞了你在宠友圈的动态「晒晒今天的小咪」。", time: "昨天 12:08", unread: false),
        NoticeItem(id: "4", kind: "系统", title: "智能设备已连接", body: "猫窝体重秤连接成功，可以开始今日测量啦。", time: "10/16", unread: false),
        NoticeItem(id: "5", kind: "互动", title: "灰灰的家长 评论了你", body: "「好可爱！你们家主子也爱趴窗台吗？」", time: "10/15", unread: false),
    ]

    static let posts: [DiscoverPost] = [
        DiscoverPost(id: "1", user: "团团的铲屎官", avatar: "/images/discover/discover-user-2.jpg", title: "团团", body: "晒太阳晒到融化了，谁来叫它吃饭", image: "/images/discover/discover-post-1.jpg", date: "10/17", likes: 128, comments: 16, liked: true, starred: false, mine: false),
        DiscoverPost(id: "2", user: "灰灰的家长", avatar: "/images/discover/discover-user-3.jpg", title: "灰灰", body: "窗台观察员正式上岗，楼下鸟一个没放过", image: "/images/discover/discover-post-2.jpg", date: "10/16", likes: 86, comments: 9, liked: false, starred: false, mine: false),
        DiscoverPost(id: "3", user: "花卷妈咪", avatar: "/images/discover/discover-user-1.jpg", title: "花卷", body: "今天也要睡够十八小时，别吵", image: "/images/discover/discover-post-3.jpg", date: "10/15", likes: 203, comments: 24, liked: false, starred: true, mine: false),
        DiscoverPost(id: "4", user: "饼饼的管家", avatar: "/images/discover/discover-user-4.jpg", title: "饼饼", body: "新玩具到货，战斗力瞬间拉满", image: "/images/discover/discover-post-4.jpg", date: "10/14", likes: 67, comments: 5, liked: false, starred: false, mine: false),
        DiscoverPost(id: "5", user: "雪球家的猫", avatar: "/images/discover/discover-user-1.jpg", title: "雪球", body: "猫爬架顶层才是王座，谁也别抢", image: "/images/discover/discover-post-5.jpg", date: "10/13", likes: 154, comments: 11, liked: true, starred: false, mine: false),
    ]

    static let articles: [KnowledgeArticle] = [
        KnowledgeArticle(id: 1, topic: "饮食", title: "新手喂粮指南：怎么判断猫粮适不适合你家主子", summary: "从成分表、便便状态到挑食信号，三步帮你选对口粮。", cover: "/images/discover/knowledge-food.jpg", readMins: 4, views: "2.4万", author: "小咪营养官", featured: true),
        KnowledgeArticle(id: 2, topic: "健康", title: "年度体检该查什么？铲屎官必看清单", summary: "血常规、粪检、口腔，哪些项目值得优先安排。", cover: "/images/discover/knowledge-health.jpg", readMins: 6, views: "1.8万", author: "猫科健康站", featured: false),
        KnowledgeArticle(id: 3, topic: "护理", title: "换毛季不爆毛：梳毛、洗澡与环境清洁", summary: "正确工具比用力更重要，避开常见梳毛误区。", cover: "/images/discover/knowledge-groom.jpg", readMins: 5, views: "3.1万", author: "毛孩子研究所", featured: false),
        KnowledgeArticle(id: 4, topic: "行为", title: "每天玩多久？用游戏消耗猫的狩猎本能", summary: "追扑、抓咬、收尾，一套完整互动流程更安心。", cover: "/images/discover/knowledge-play.jpg", readMins: 3, views: "9560", author: "行为观察室", featured: false),
        KnowledgeArticle(id: 5, topic: "健康", title: "为什么猫咪总爱蹲水碗旁边？", summary: "缺水、结石风险与饮水机选择，一篇讲清楚。", cover: "/images/discover/knowledge-water.jpg", readMins: 4, views: "1.2万", author: "小咪营养官", featured: false),
        KnowledgeArticle(id: 6, topic: "行为", title: "主子白天睡很久正常吗？", summary: "猫咪睡眠周期与人类不同，这些情况才需要留意。", cover: "/images/discover/knowledge-sleep.jpg", readMins: 3, views: "7800", author: "行为观察室", featured: false),
    ]

    static let quickTips: [(String, String, String)] = [
        ("饮水小技巧", "流水更能勾起喝水欲", "/images/discover/knowledge-water.jpg"),
        ("梳毛节奏", "换毛季每天 5 分钟", "/images/discover/knowledge-groom.jpg"),
        ("优质睡眠", "安静角落胜过豪华窝", "/images/discover/knowledge-sleep.jpg"),
    ]

    static let hotSearches = ["换毛季梳毛", "猫粮怎么选", "疫苗时间表", "饮水技巧", "主子不爱动", "体检清单"]

    static func seedProfile(for account: UserAccount) -> CatProfile {
        if account.userId == fixedQiuqiuId {
            return CatProfile(id: "cat-qiuqiu", name: "秋秋", breed: "中华田园猫", birthday: "2024-05-18", avatarTone: .orange)
        }
        return CatProfile(id: "cat-\(account.userId)", name: "咪酱", breed: "英短蓝猫", birthday: "2024-03-12", avatarTone: .cream)
    }

    static func seedCompanion(for account: UserAccount) -> CompanionState {
        CompanionState(
            mood: .curious,
            energy: 78,
            level: 4,
            streakDays: 12,
            bond: 86,
            greeting: "窝里暖暖的，今天也来见面吧。",
            personaId: .gentle
        )
    }

    static func qiuqiuAvatar() -> SavedAvatar {
        SavedAvatar(
            imageURL: nil,
            cutoutURL: nil,
            videoURL: nil,
            localImage: "/images/fixed/qiuqiu/scene-still.jpg",
            localCutout: "/images/fixed/qiuqiu/cutout.png",
            localVideo: "/images/fixed/qiuqiu/scene-loop.mp4",
            mock: false,
            tip: "小林和秋秋的家居循环已经放好了。"
        )
    }
}
