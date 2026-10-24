import Foundation

/// Shared domain types. Hardware-facing shapes stay here so views never parse scale bytes.

public enum DeviceConnectionState: String, Codable, Sendable, Equatable {
    case disconnected
    case scanning
    case connecting
    case connected
    case error
}

public enum WeighPhase: String, Codable, Sendable, Equatable {
    case idle
    case connecting
    case waiting
    case fluctuating
    case locked
    case ai
    case done
}

public enum CompanionMood: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case calm, curious, sleepy, playful, hungry
}

public enum PersonaId: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case gentle, sassy, cool

    public var label: String {
        switch self {
        case .gentle: return "温柔陪聊"
        case .sassy: return "傲娇吐槽"
        case .cool: return "冷静管家"
        }
    }

    public var blurb: String {
        switch self {
        case .gentle: return "软软的、会哄人，像窝里的小暖炉"
        case .sassy: return "嘴硬心软，称重偷懒会被记一笔"
        case .cool: return "少废话、看趋势，数据讲清楚"
        }
    }
}

public enum AvatarTone: String, Codable, Sendable, Equatable, Hashable {
    case cream, orange, gray
}

public struct CatProfile: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var breed: String
    public var birthday: String
    public var avatarTone: AvatarTone

    public init(id: String, name: String, breed: String, birthday: String, avatarTone: AvatarTone) {
        self.id = id
        self.name = name
        self.breed = breed
        self.birthday = birthday
        self.avatarTone = avatarTone
    }
}

public struct CompanionState: Codable, Equatable, Sendable {
    public var mood: CompanionMood
    public var energy: Int
    public var level: Int
    public var streakDays: Int
    public var bond: Int
    public var greeting: String
    public var personaId: PersonaId

    public init(
        mood: CompanionMood,
        energy: Int,
        level: Int,
        streakDays: Int,
        bond: Int,
        greeting: String,
        personaId: PersonaId
    ) {
        self.mood = mood
        self.energy = energy
        self.level = level
        self.streakDays = streakDays
        self.bond = bond
        self.greeting = greeting
        self.personaId = personaId
    }
}

public enum MeasurementSource: String, Codable, Sendable, Equatable {
    /// CoreBluetooth UART (HM-10 / JDY-23 class modules).
    case ble
    /// Web app's Classic Bluetooth SPP path. iOS cannot open that radio.
    case serial
    case mock
}

public struct WeightRecord: Codable, Equatable, Sendable, Identifiable {
    public var id: String { sessionId }
    public var sessionId: String
    public var weightKg: Double
    public var deltaKg: Double?
    public var lockedAt: String
    public var source: MeasurementSource

    public init(sessionId: String, weightKg: Double, deltaKg: Double?, lockedAt: String, source: MeasurementSource) {
        self.sessionId = sessionId
        self.weightKg = weightKg
        self.deltaKg = deltaKg
        self.lockedAt = lockedAt
        self.source = source
    }
}

/// Web `DeviceMode` is `serial | demo`. On iOS the hardware mode is BLE (`ble`); demo is unchanged.
public enum DeviceMode: String, Codable, Sendable, Equatable, Hashable {
    case ble
    case demo
}

public struct LiveScaleReading: Codable, Equatable, Sendable {
    public var weightKg: Double?
    public var rawWeight: String?
    public var rawUnit: String
    public var heightM: Double?
    public var bmiRaw: String?
    public var at: String

    public init(weightKg: Double?, rawWeight: String?, rawUnit: String, heightM: Double?, bmiRaw: String?, at: String) {
        self.weightKg = weightKg
        self.rawWeight = rawWeight
        self.rawUnit = rawUnit
        self.heightM = heightM
        self.bmiRaw = bmiRaw
        self.at = at
    }
}

public struct DeviceInfo: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var firmware: String
    public var connection: DeviceConnectionState
    public var batteryPercent: Int?
    public var lastSeenAt: String?
    public var mode: DeviceMode
    public var transportLabel: String
    public var lastError: String?
    public var supportProblem: String?
    public var liveReading: LiveScaleReading?
    public var rxBytes: Int

    public init(
        id: String,
        name: String,
        firmware: String,
        connection: DeviceConnectionState,
        batteryPercent: Int?,
        lastSeenAt: String?,
        mode: DeviceMode,
        transportLabel: String,
        lastError: String?,
        supportProblem: String?,
        liveReading: LiveScaleReading?,
        rxBytes: Int
    ) {
        self.id = id
        self.name = name
        self.firmware = firmware
        self.connection = connection
        self.batteryPercent = batteryPercent
        self.lastSeenAt = lastSeenAt
        self.mode = mode
        self.transportLabel = transportLabel
        self.lastError = lastError
        self.supportProblem = supportProblem
        self.liveReading = liveReading
        self.rxBytes = rxBytes
    }

    public static let seed = DeviceInfo(
        id: "xiaomi-pod-01",
        name: "小咪",
        firmware: "0.9.2-mvp",
        connection: .disconnected,
        batteryPercent: nil,
        lastSeenAt: nil,
        mode: .demo,
        transportLabel: "演示模式",
        lastError: nil,
        supportProblem: nil,
        liveReading: nil,
        rxBytes: 0
    )
}

public struct TrendPoint: Codable, Equatable, Sendable, Identifiable {
    public var id: String { date }
    public var date: String
    public var weightKg: Double
    public var deltaKg: Double?

    public init(date: String, weightKg: Double, deltaKg: Double?) {
        self.date = date
        self.weightKg = weightKg
        self.deltaKg = deltaKg
    }
}

public enum WeightPeriod: String, Codable, CaseIterable, Hashable, Sendable {
    case day, month, year

    public var tab: String {
        switch self {
        case .day: return "日"
        case .month: return "月"
        case .year: return "年"
        }
    }
}

public struct SeriesPoint: Equatable, Sendable, Identifiable {
    public var id: String { key }
    public var key: String
    public var date: String
    public var weightKg: Double
    public var label: String
    public var title: String
    public var count: Int
    public var deltaKg: Double?

    public init(key: String, date: String, weightKg: Double, label: String, title: String, count: Int, deltaKg: Double?) {
        self.key = key
        self.date = date
        self.weightKg = weightKg
        self.label = label
        self.title = title
        self.count = count
        self.deltaKg = deltaKg
    }
}

public enum PersonaLines {
    public static let all: [PersonaId: [String]] = [
        .gentle: [
            "稳稳的，今天也好好见面了。",
            "轻轻落地就很棒，继续保持这份节奏。",
            "窝里等你，不催不催。",
        ],
        .sassy: [
            "又来踩窝了？行，记上。",
            "晃完就走？至少别空着肚子。",
            "连续打卡不错，别飘。",
        ],
        .cool: [
            "锁定完成。差值已写入。",
            "稳定窗通过，会话结束。",
            "数据已缓存，可离线查看。",
        ],
    ]

    public static func pick(_ persona: PersonaId, random: () -> Double = { Double.random(in: 0..<1) }) -> String {
        let lines = all[persona] ?? all[.gentle]!
        let index = min(lines.count - 1, Int(random() * Double(lines.count)))
        return lines[index]
    }
}

public enum Formatters {
    public static func formatKg(_ value: Double, digits: Int = 2) -> String {
        "\(fixed(value, digits: digits)) kg"
    }

    public static func formatDelta(_ delta: Double?) -> String {
        guard let delta else { return "首次记录" }
        if delta == 0 { return "持平" }
        let sign = delta > 0 ? "↑" : "↓"
        return "\(sign) \(fixed(abs(delta), digits: 2)) kg"
    }

    public static func fixed(_ value: Double, digits: Int) -> String {
        let factor = pow(10.0, Double(digits))
        let rounded = (value * factor).rounded(.toNearestOrAwayFromZero) / factor
        return String(format: "%.\(digits)f", rounded)
    }

    public static func roundFixed(_ value: Double, digits: Int) -> Double {
        let factor = pow(10.0, Double(digits))
        return (value * factor).rounded(.toNearestOrAwayFromZero) / factor
    }

    public static func iso8601(_ date: Date = Date()) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    public static func ageText(birthday: String?) -> String {
        guard let birthday, !birthday.isEmpty else { return "未设置" }
        let parts = birthday.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return "未设置" }
        let cal = Calendar(identifier: .gregorian)
        guard let born = cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else {
            return "未设置"
        }
        let now = Date()
        let bornParts = cal.dateComponents([.year, .month, .day], from: born)
        let nowParts = cal.dateComponents([.year, .month, .day], from: now)
        guard let by = bornParts.year, let bm = bornParts.month, let bd = bornParts.day,
              let ny = nowParts.year, let nm = nowParts.month, let nd = nowParts.day else {
            return "未设置"
        }
        var months = (ny - by) * 12 + (nm - bm)
        if nd < bd { months -= 1 }
        if months < 0 { months = 0 }
        let years = months / 12
        let rem = months % 12
        if years <= 0 { return "\(rem) 个月" }
        if rem == 0 { return "\(years) 岁" }
        return "\(years) 岁 \(rem) 个月"
    }

    public static func greeting(hour: Int) -> String {
        if hour < 11 { return "早上好" }
        if hour < 14 { return "中午好" }
        if hour < 18 { return "下午好" }
        return "晚上好"
    }

    public static func maskPhone(_ phone: String) -> String {
        let digits = phone.filter(\.isNumber)
        guard digits.count == 11 else { return phone.isEmpty ? "—" : phone }
        let start = digits.prefix(3)
        let end = digits.suffix(4)
        return "\(start)****\(end)"
    }
}
