import Foundation

public struct NestPresenceSnapshot: Equatable, Sendable {
    public var todayHours: Double
    public var deltaHours: Double?
    public var weekAvgHours: Double
    public var idealHours: (min: Double, max: Double)
    public var hint: String
    public var score: Int

    public static func == (lhs: NestPresenceSnapshot, rhs: NestPresenceSnapshot) -> Bool {
        lhs.todayHours == rhs.todayHours && lhs.deltaHours == rhs.deltaHours && lhs.hint == rhs.hint && lhs.score == rhs.score
    }
}

public enum NestPresence {
    public static func snapshot(energy: Int = 78) -> NestPresenceSnapshot {
        let todayHours = Formatters.roundFixed(6.4 + Double(energy % 10) * 0.08, digits: 1)
        let deltaHours = Formatters.roundFixed(0.2 + Double((energy % 7) - 3) * 0.08, digits: 1)
        let weekAvg = Formatters.roundFixed(todayHours - deltaHours * 0.35, digits: 1)
        let ideal = (min: 5.5, max: 8.5)
        var score = 84
        var hint = "窝里待得刚刚好"
        if todayHours < ideal.min {
            score = 68
            hint = "今天在窝偏少，多陪一会儿"
        } else if todayHours > ideal.max {
            score = 78
            hint = "窝里赖太久啦，起来溜达溜达"
        } else if deltaHours > 0.15 {
            score = 90
            hint = "比昨天多窝一会儿"
        } else if deltaHours < -0.15 {
            score = 76
            hint = "比昨天少了一点"
        }
        return NestPresenceSnapshot(
            todayHours: todayHours,
            deltaHours: deltaHours,
            weekAvgHours: weekAvg,
            idealHours: ideal,
            hint: hint,
            score: score
        )
    }

    public static func formatHours(_ hours: Double) -> String {
        Formatters.fixed(hours, digits: 1)
    }

    public static func formatDelta(_ deltaHours: Double?) -> String {
        guard let deltaHours else { return "暂无对比" }
        if deltaHours == 0 { return "与昨天持平" }
        let absText = Formatters.fixed(abs(deltaHours), digits: 1)
        return deltaHours > 0 ? "↑ \(absText) 小时" : "↓ \(absText) 小时"
    }
}

public struct LifestyleMetric: Equatable, Sendable, Identifiable {
    public enum Tone: String, Sendable { case good, ok, watch }
    public var id: String
    public var label: String
    public var value: String
    public var unit: String
    public var hint: String
    public var score: Int
    public var tone: Tone
}

public struct HealthSnapshot: Equatable, Sendable {
    public var score: Int
    public var grade: String
    public var insight: String
    public var idealRange: (min: Double, max: Double)
    public var lifestyle: [LifestyleMetric]

    public static func == (lhs: HealthSnapshot, rhs: HealthSnapshot) -> Bool {
        lhs.score == rhs.score && lhs.grade == rhs.grade && lhs.insight == rhs.insight && lhs.lifestyle == rhs.lifestyle
    }
}

public enum HealthMath {
    public static func snapshot(
        name: String,
        latestKg: Double?,
        weekDelta: Double?,
        energy: Int,
        mood: String
    ) -> HealthSnapshot {
        let ideal = (min: 4.2, max: 4.6)
        var weightScore = 82
        if let latestKg {
            if latestKg < ideal.min || latestKg > ideal.max {
                weightScore = 68
            } else if abs(weekDelta ?? 0) > 0.08 {
                weightScore = 74
            } else {
                weightScore = 90
            }
        }
        let nest = NestPresence.snapshot(energy: energy)
        let sleepHours = 14.2 + Double(energy % 10) * 0.05
        let activityMin = 38 + Int((Double(100 - energy) * 0.12).rounded())
        var nestVisits = 6
        if let weekDelta, abs(weekDelta) > 0.05 {
            nestVisits += weekDelta > 0 ? 1 : -1
        }
        nestVisits = min(8, max(4, nestVisits))

        let lifestyle: [LifestyleMetric] = [
            LifestyleMetric(
                id: "nest",
                label: "在窝时长",
                value: NestPresence.formatHours(nest.todayHours),
                unit: "小时",
                hint: nest.hint,
                score: nest.score,
                tone: nest.score >= 84 ? .good : nest.score >= 74 ? .ok : .watch
            ),
            LifestyleMetric(
                id: "sleep",
                label: "睡眠",
                value: Formatters.fixed(sleepHours, digits: 1),
                unit: "小时",
                hint: "昨夜深睡充足",
                score: 86,
                tone: .good
            ),
            LifestyleMetric(
                id: "activity",
                label: "活动",
                value: String(activityMin),
                unit: "分钟",
                hint: "玩耍略偏少",
                score: min(92, 55 + Int((Double(activityMin) * 0.6).rounded())),
                tone: activityMin < 40 ? .ok : .good
            ),
            LifestyleMetric(
                id: "nestVisits",
                label: "上窝次数",
                value: String(nestVisits),
                unit: "次",
                hint: nestVisits >= 6 ? "进出窝节奏正常" : "今天上窝偏少",
                score: min(96, 58 + nestVisits * 6),
                tone: nestVisits >= 5 ? .good : nestVisits >= 3 ? .ok : .watch
            ),
            LifestyleMetric(
                id: "energy",
                label: "精力",
                value: String(energy),
                unit: "分",
                hint: moodHint(mood),
                score: energy,
                tone: energy >= 70 ? .good : energy >= 50 ? .ok : .watch
            ),
        ]
        let lifeAvg = Double(lifestyle.reduce(0) { $0 + $1.score }) / Double(lifestyle.count)
        let score = Int((Double(weightScore) * 0.55 + lifeAvg * 0.45).rounded())
        var grade = "良好"
        var insight = "\(name)整体状态不错，继续保持每日见面打卡。"
        if score >= 88 {
            grade = "优秀"
            insight = "\(name)体重落在理想区间，在窝与上窝节奏也很稳，继续温柔陪伴就好。"
        } else if score < 72 {
            grade = "关注"
            insight = "\(name)近期波动稍大，建议多观察进食与活动，必要时咨询宠物医生。"
        } else if let weekDelta, abs(weekDelta) >= 0.06 {
            insight = weekDelta > 0
                ? "近一周体重略升 \(Formatters.fixed(weekDelta, digits: 2)) kg，属于轻量变化，多陪玩一会儿更安心。"
                : "近一周体重略降 \(Formatters.fixed(abs(weekDelta), digits: 2)) kg，留意食欲与精神状态即可。"
        }
        return HealthSnapshot(score: score, grade: grade, insight: insight, idealRange: ideal, lifestyle: lifestyle)
    }

    public static func weekDelta(measurements: [WeightRecord]) -> Double? {
        guard measurements.count >= 2 else { return nil }
        let sorted = measurements.sorted { $0.lockedAt < $1.lockedAt }
        guard let latest = sorted.last else { return nil }
        let latestMs = date(latest.lockedAt)?.timeIntervalSince1970 ?? 0
        let weekAgo = latestMs - 7 * 24 * 60 * 60
        var baseline = sorted[0]
        for item in sorted where (date(item.lockedAt)?.timeIntervalSince1970 ?? 0) <= weekAgo {
            baseline = item
        }
        if baseline.lockedAt == latest.lockedAt {
            guard sorted.count >= 2 else { return nil }
            return Formatters.roundFixed(latest.weightKg - sorted[sorted.count - 2].weightKg, digits: 2)
        }
        return Formatters.roundFixed(latest.weightKg - baseline.weightKg, digits: 2)
    }

    private static func date(_ iso: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: iso) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso)
    }

    private static func moodHint(_ mood: String) -> String {
        switch mood {
        case "sleepy": return "有点犯困"
        case "playful": return "活力满满"
        case "hungry": return "有点想吃"
        case "calm": return "心情平稳"
        default: return "好奇探索中"
        }
    }
}

public enum WeightSeries {
    public static func build(_ measurements: [WeightRecord], period: WeightPeriod, longBoard: Bool) -> [SeriesPoint] {
        let window = longBoard ? (day: 90, month: 24) : (day: 14, month: 12)
        return buildSeries(measurements, period: period, dayWindow: window.day, monthWindow: window.month)
    }

    private static func buildSeries(_ measurements: [WeightRecord], period: WeightPeriod, dayWindow: Int, monthWindow: Int) -> [SeriesPoint] {
        guard !measurements.isEmpty else { return [] }
        let sorted = measurements.sorted { $0.lockedAt < $1.lockedAt }
        let raw: [SeriesPoint]
        switch period {
        case .day: raw = aggregateDaily(sorted, days: dayWindow)
        case .month: raw = aggregateMonthly(sorted, months: monthWindow)
        case .year: raw = aggregateYearly(sorted)
        }
        return withDeltas(raw)
    }

    private static func withDeltas(_ points: [SeriesPoint]) -> [SeriesPoint] {
        points.enumerated().map { index, point in
            var copy = point
            if index == 0 {
                copy.deltaKg = nil
            } else {
                copy.deltaKg = Formatters.roundFixed(point.weightKg - points[index - 1].weightKg, digits: 2)
            }
            return copy
        }
    }

    private static func aggregateDaily(_ sorted: [WeightRecord], days: Int) -> [SeriesPoint] {
        var byDay: [String: WeightRecord] = [:]
        for item in sorted {
            byDay[String(item.lockedAt.prefix(10))] = item
        }
        let cal = Calendar(identifier: .gregorian)
        let end = cal.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        let weekdays = ["日", "一", "二", "三", "四", "五", "六"]
        var out: [SeriesPoint] = []
        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let day = cal.date(byAdding: .day, value: -offset, to: end) else { continue }
            let key = isoDate(day, calendar: cal)
            guard let hit = byDay[key] else { continue }
            let comps = cal.dateComponents([.month, .day, .weekday], from: day)
            let month = comps.month ?? 1
            let date = comps.day ?? 1
            let weekday = weekdays[max(0, (comps.weekday ?? 1) - 1)]
            out.append(SeriesPoint(
                key: key,
                date: key,
                weightKg: hit.weightKg,
                label: "\(month)/\(date)",
                title: "\(month)月\(date)日 · 周\(weekday)",
                count: 1,
                deltaKg: nil
            ))
        }
        return out
    }

    private static func aggregateMonthly(_ sorted: [WeightRecord], months: Int) -> [SeriesPoint] {
        var buckets: [String: [Double]] = [:]
        for item in sorted {
            let key = String(item.lockedAt.prefix(7))
            buckets[key, default: []].append(item.weightKg)
        }
        let cal = Calendar(identifier: .gregorian)
        let now = Date()
        let year = cal.component(.year, from: now)
        let month = cal.component(.month, from: now)
        var out: [SeriesPoint] = []
        for offset in stride(from: months - 1, through: 0, by: -1) {
            let absolute = year * 12 + (month - 1) - offset
            let y = absolute / 12
            let m = absolute % 12 + 1
            let key = String(format: "%04d-%02d", y, m)
            guard let list = buckets[key], !list.isEmpty else { continue }
            let avg = list.reduce(0, +) / Double(list.count)
            out.append(SeriesPoint(
                key: key,
                date: key,
                weightKg: Formatters.roundFixed(avg, digits: 2),
                label: "\(m)月",
                title: "\(y)年\(m)月",
                count: list.count,
                deltaKg: nil
            ))
        }
        return out
    }

    private static func aggregateYearly(_ sorted: [WeightRecord]) -> [SeriesPoint] {
        var buckets: [String: [Double]] = [:]
        for item in sorted {
            buckets[String(item.lockedAt.prefix(4)), default: []].append(item.weightKg)
        }
        return buckets.keys.sorted().map { key in
            let list = buckets[key] ?? []
            let avg = list.reduce(0, +) / Double(max(list.count, 1))
            return SeriesPoint(
                key: key,
                date: key,
                weightKg: Formatters.roundFixed(avg, digits: 2),
                label: "\(key)年",
                title: "\(key)年",
                count: list.count,
                deltaKg: nil
            )
        }
    }

    private static func isoDate(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

public struct SimPoint: Decodable, Sendable {
    public var date: String
    public var weightKg: Double
    public var deltaKg: Double?
    public var label: String
    public var title: String
    public var count: Int
}

public struct KittenSimFile: Decodable, Sendable {
    public struct RangeBox: Decodable, Sendable {
        public var min: Double
        public var max: Double
    }
    public struct Meta: Decodable, Sendable {
        public var catName: String
        public var breed: String
        public var birthday: String
        public var idealRange: RangeBox
    }
    public struct Latest: Decodable, Sendable {
        public var date: String
        public var weightKg: Double
        public var deltaKg: Double?
        public var inIdeal: Bool
    }
    public struct Stats: Decodable, Sendable {
        public var totalRecords: Int
        public var weekDeltaKg: Double
        public var avg14dKg: Double
    }
    public struct Analysis: Decodable, Sendable {
        public var catName: String
        public var score: Int
        public var grade: String
        public var insight: String
        public var highlights: [String]
        public var latest: Latest
        public var stats: Stats
        public var idealRange: RangeBox
    }

    public var meta: Meta
    public var analysis: Analysis
    public var daily: [SimPoint]
    public var monthly: [SimPoint]
    public var yearly: [SimPoint]
    public var measurements: [WeightRecord]

    public func summary(period: WeightPeriod) -> [SeriesPoint] {
        let all = series(period)
        switch period {
        case .day: return Array(all.suffix(14))
        case .month: return Array(all.suffix(12))
        case .year: return all
        }
    }

    public func board(period: WeightPeriod) -> [SeriesPoint] {
        let all = series(period)
        if period == .day { return Array(all.suffix(90)) }
        return all
    }

    private func series(_ period: WeightPeriod) -> [SeriesPoint] {
        let source: [SimPoint]
        switch period {
        case .day: source = daily
        case .month: source = monthly
        case .year: source = yearly
        }
        return source.map {
            SeriesPoint(key: $0.date, date: $0.date, weightKg: $0.weightKg, label: $0.label, title: $0.title, count: $0.count, deltaKg: $0.deltaKg)
        }
    }
}
