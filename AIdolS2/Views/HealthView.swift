import SwiftUI
import AIdolCore

struct HealthView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject private var model: AppModel
    @State private var period: WeightPeriod = .day
    @State private var board = false

    var body: some View {
        DesignScroll(refresh: { await model.pullRefresh() }) {
            VStack(alignment: .leading, spacing: 28) {
                StatusBanner()
                header
                hero
                weight
                life
                recent
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(AppBackground())
        .sheet(isPresented: $board) {
            WeightBoardSheet(period: period, catName: model.workspace.profile.name)
                .environmentObject(model)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("健康").xmFont(28, .bold).foregroundStyle(Theme.ink)
                Text("\(model.workspace.profile.name)的身体节奏")
                    .xmFont(13, .regular)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            Button {
                Haptics.tap()
                path.append(AppRoute.weigh)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "scalemass").font(.system(size: 14, weight: .semibold)).accessibilityHidden(true)
                    Text("测量").xmFont(14, .semibold)
                }
                .foregroundStyle(Theme.brown)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Theme.brownSoft, in: Capsule())
            }
            .buttonStyle(XMPressStyle())
            .accessibilityLabel("测量")
        }
    }

    private var hero: some View {
        let analysis = model.sim?.analysis
        let score = analysis?.score ?? health.score
        let grade = analysis?.grade ?? health.grade
        let insight = analysis?.insight ?? health.insight
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("健康指数").xmFont(12.5, .medium).foregroundStyle(Theme.muted)
                    Text("\(score)").xmFont(40, .bold).foregroundStyle(Theme.ink)
                    Text(grade).xmFont(14, .semibold).foregroundStyle(Theme.success)
                }
                Spacer()
                ZStack {
                    Circle()
                        .trim(from: 0, to: CGFloat(score) / 100)
                        .stroke(Theme.tan, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    WebImage(path: face, contentMode: .fill)
                        .frame(width: 64, height: 64)
                        .clipShape(Circle())
                        .accessibilityHidden(true)
                }
                .frame(width: 84, height: 84)
                .accessibilityHidden(true)
            }
            Text(insight)
                .xmFont(14, .regular)
                .foregroundStyle(Theme.soft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background(Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var weight: some View {
        let series = model.chart(period: period, board: false)
        let latest = model.workspace.measurements.first
        let rangeDelta: Double? = series.count >= 2
            ? Formatters.roundFixed(series[series.count - 1].weightKg - series[0].weightKg, digits: 2)
            : latest?.deltaKg
        let avg = series.isEmpty ? nil : series.reduce(0.0) { $0 + $1.weightKg } / Double(series.count)
        let checks = series.reduce(0) { $0 + $1.count }
        let ideal = model.sim?.analysis.idealRange
        let minKg = ideal?.min ?? 4.2
        let maxKg = ideal?.max ?? 4.6
        let inRange = latest.map { $0.weightKg >= minKg && $0.weightKg <= maxKg } ?? false
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("当前体重").xmFont(12.5, .medium).foregroundStyle(Theme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(latest.map { Formatters.fixed($0.weightKg, digits: 2) } ?? "—")
                            .xmFont(32, .bold)
                        Text("kg").xmFont(14, .semibold).foregroundStyle(Theme.muted)
                    }
                    HStack(spacing: 6) {
                        Text(Formatters.formatDelta(latest?.deltaKg))
                        Text("·").accessibilityHidden(true)
                        Text(inRange ? "理想区间" : "需关注")
                            .foregroundStyle(inRange ? Theme.success : Theme.tan)
                    }
                    .xmFont(12.5, .medium)
                    .foregroundStyle(Theme.soft)
                }
                Spacer()
                HStack(spacing: 4) {
                    ForEach(WeightPeriod.allCases, id: \.self) { item in
                        Button {
                            Haptics.tab()
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { period = item }
                        } label: {
                            Text(item.tab)
                                .xmFont(12.5, period == item ? .semibold : .medium)
                                .foregroundStyle(period == item ? .white : Theme.soft)
                                .frame(width: 32, height: 28)
                                .background(period == item ? Theme.brown : Color.clear, in: Capsule())
                        }
                        .buttonStyle(XMPressStyle())
                        .accessibilityAddTraits(period == item ? .isSelected : [])
                    }
                }
                .padding(3)
                .background(Color(hex: 0x2F2C2A, alpha: 0.06), in: Capsule())
                .accessibilityLabel("分析维度")
            }
            Button {
                Haptics.tap()
                board = true
            } label: {
                VStack(spacing: 6) {
                    WeightChart(points: series, minKg: minKg, maxKg: maxKg)
                        .frame(height: 168)
                    HStack(spacing: 6) {
                        Text("点进看板 · 左右滑动")
                        Text("·").accessibilityHidden(true)
                        Text(periodCue)
                    }
                    .xmFont(11.5, .medium)
                    .foregroundStyle(Theme.muted)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("打开体重看板，左右滑动查看每日或每月数据")
            HStack {
                stat("今日在窝", NestPresence.formatHours(nest.todayHours), "小时")
                stat(avgLabel, avg.map { Formatters.fixed($0, digits: 2) } ?? "—", "kg")
                stat(changeLabel, rangeDelta.map { "\($0 > 0 ? "+" : "")\(Formatters.fixed($0, digits: 2))" } ?? "—", "kg")
                stat(countLabel, period == .day ? "\(checks)" : "\(series.count)", countUnit)
            }
            Button {
                Haptics.tap()
                board = true
            } label: {
                HStack {
                    Text("进入体重看板")
                    Spacer()
                    Text("›").accessibilityHidden(true)
                }
                .xmFont(15, .semibold)
                .foregroundStyle(Theme.brown)
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .background(Theme.brownSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(XMPressStyle())
        }
        .padding(16)
        .background(Color.white.opacity(0.78), in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
    }

    private var life: some View {
        let nestMetric = health.lifestyle.first { $0.id == "nest" }
        let rest = health.lifestyle.filter { $0.id != "nest" }.prefix(3)
        return VStack(alignment: .leading, spacing: 12) {
            Text("日常节奏").xmFont(18, .bold)
            HStack(alignment: .top, spacing: 10) {
                if let nestMetric {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("今日在窝时长").xmFont(12, .medium).foregroundStyle(Theme.muted)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(nestMetric.value).xmFont(26, .bold)
                            Text(nestMetric.unit).xmFont(12, .medium).foregroundStyle(Theme.muted)
                        }
                        bar(Double(nestMetric.score) / 100)
                        Text("\(NestPresence.formatDelta(nest.deltaHours)) · \(nestMetric.hint)")
                            .xmFont(11.5, .regular)
                            .foregroundStyle(Theme.soft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.cream, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                VStack(spacing: 8) {
                    ForEach(Array(rest)) { metric in
                        HStack(spacing: 8) {
                            WebImage(path: pic(metric.id), contentMode: .fill)
                                .frame(width: 28, height: 28)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(metric.label).xmFont(11, .medium).foregroundStyle(Theme.muted)
                                HStack(alignment: .firstTextBaseline, spacing: 2) {
                                    Text(metric.value).xmFont(15, .bold)
                                    Text(metric.unit).xmFont(10, .medium).foregroundStyle(Theme.muted)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .frame(width: 150)
            }
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("近期变化").xmFont(18, .bold)
            if model.workspace.measurements.isEmpty {
                Text("再测几次，趋势就会出现")
                    .xmFont(13, .regular)
                    .foregroundStyle(Theme.muted)
            }
            ForEach(model.workspace.measurements.prefix(6)) { item in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DayText.relative(item.lockedAt)).xmFont(14, .semibold)
                        Text("\(DayText.short(item.lockedAt)) · \(Formatters.formatKg(item.weightKg))")
                            .xmFont(12, .regular)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Text(Formatters.formatDelta(item.deltaKg))
                        .xmFont(13, .semibold)
                        .foregroundStyle(deltaColor(item.deltaKg))
                }
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { Theme.hairline.frame(height: 1) }
            }
        }
    }

    private func stat(_ label: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).xmFont(10.5, .medium).foregroundStyle(Theme.muted).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).xmFont(14, .bold).lineLimit(1)
                Text(unit).xmFont(10, .medium).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func bar(_ fraction: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(hex: 0x1F1B17, alpha: 0.06))
                Capsule().fill(Theme.tan).frame(width: geo.size.width * fraction)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }

    private func pic(_ id: String) -> String? {
        switch id {
        case "sleep": return "/images/health/icon-sleep.jpg"
        case "activity": return "/images/health/icon-activity.jpg"
        case "nestVisits": return "/images/health/icon-appetite.jpg"
        default: return nil
        }
    }

    private func deltaColor(_ delta: Double?) -> Color {
        guard let delta else { return Theme.soft }
        if delta > 0 { return Theme.success }
        if delta < 0 { return Theme.danger }
        return Theme.soft
    }

    private var health: HealthSnapshot { model.healthSnapshot() }
    private var nest: NestPresenceSnapshot { NestPresence.snapshot(energy: model.workspace.companion.energy) }
    private var face: String {
        model.workspace.avatar?.localCutout ?? model.workspace.avatar?.cutoutURL ?? "/images/paimomo/cat-avatar.jpg"
    }
    private var periodCue: String {
        switch period {
        case .day: return "近两周按日"
        case .month: return "近一年按月"
        case .year: return "长期按年"
        }
    }
    private var avgLabel: String {
        switch period {
        case .day: return "近14日均"
        case .month: return "近12月均"
        case .year: return "年均重"
        }
    }
    private var changeLabel: String { period == .year ? "跨年变化" : "区间变化" }
    private var countLabel: String {
        switch period {
        case .day: return "打卡"
        case .month: return "有数据月"
        case .year: return "有数据年"
        }
    }
    private var countUnit: String {
        switch period {
        case .day: return "次"
        case .month: return "月"
        case .year: return "年"
        }
    }
}

struct WeightChart: View {
    var points: [SeriesPoint]
    var minKg: Double
    var maxKg: Double

    var body: some View {
        GeometryReader { geo in
            let values = points.map(\.weightKg)
            let low = min((values.min() ?? minKg) - 0.08, minKg)
            let high = max((values.max() ?? maxKg) + 0.08, maxKg)
            let span = max(high - low, 0.01)
            let step = points.count > 1 ? geo.size.width / CGFloat(points.count - 1) : 0
            let ys = points.enumerated().map { index, point in
                CGPoint(
                    x: CGFloat(index) * step,
                    y: geo.size.height - 18 - CGFloat((point.weightKg - low) / span) * (geo.size.height - 28)
                )
            }
            ZStack(alignment: .topLeading) {
                if high > minKg && low < maxKg {
                    let y1 = geo.size.height - 18 - CGFloat((maxKg - low) / span) * (geo.size.height - 28)
                    let y2 = geo.size.height - 18 - CGFloat((minKg - low) / span) * (geo.size.height - 28)
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.tan.opacity(0.12))
                        .frame(width: geo.size.width, height: max(4, y2 - y1))
                        .offset(y: y1)
                }
                if ys.count > 1 {
                    Path { path in
                        path.move(to: ys[0])
                        ys.dropFirst().forEach { path.addLine(to: $0) }
                    }
                    .stroke(Theme.brown, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    Circle().fill(Theme.tan).frame(width: 9, height: 9).position(ys[ys.count - 1])
                } else {
                    Text("再测几次，趋势就会出现")
                        .xmFont(13, .regular)
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

struct WeightBoardSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var period: WeightPeriod
    var catName: String
    @State private var page = 0

    var body: some View {
        let points = model.chart(period: period, board: true)
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(catName) · 左右滑动")
                    .xmFont(13, .regular)
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 16)
                TabView(selection: $page) {
                    ForEach(Array(points.enumerated()), id: \.element.id) { index, point in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(point.title).xmFont(13, .medium).foregroundStyle(Theme.muted)
                            Text(Formatters.fixed(point.weightKg, digits: 2))
                                .xmFont(36, .bold)
                            Text("kg").xmFont(14, .medium).foregroundStyle(Theme.muted)
                            Text(Formatters.formatDelta(point.deltaKg))
                                .xmFont(14, .semibold)
                                .foregroundStyle(Theme.soft)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .background(Theme.cream, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .padding(.horizontal, 16)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
                .frame(height: 220)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppBackground())
            .navigationTitle("体重看板")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .onChange(of: page) { _ in Haptics.tab() }
    }
}
