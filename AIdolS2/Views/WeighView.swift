import SwiftUI
import AIdolCore

struct WeighView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var phase: WeighPhase = .idle
    @State private var live: Double?
    @State private var result: WeightRecord?
    @State private var error: String?
    @State private var notice: String?
    @State private var sessionKey = 0
    @State private var handle: WeighSessionHandle?
    @State private var connecting = false

    var body: some View {
        DesignFill {
            VStack(spacing: 16) {
                readout
                WebImage(path: "/images/weigh-kitten-celebrate.jpg")
                    .frame(maxWidth: .infinity)
                    .frame(height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                    .scaleEffect(complete ? 1.03 : 1)
                    .animation(.spring(response: 0.42, dampingFraction: 0.78), value: complete)
                    .accessibilityHidden(true)
                actions
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .background(AppBackground())
        .navigationTitle("正在测量")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden(false)
        .onAppear { start() }
        .onDisappear { stop() }
        .onChange(of: sessionKey) { _ in start() }
        .onChange(of: phase) { newPhase in
            if newPhase == .locked { Haptics.lock() }
        }
    }

    private var isDemo: Bool { model.device.mode == .demo }
    private var needsConnect: Bool { phase == .idle && error != nil }
    private var complete: Bool { phase == .locked || phase == .ai || phase == .done }
    private var displayKg: Double? {
        if phase == .fluctuating { return live }
        return result?.weightKg
    }
    private var progress: Double {
        switch phase {
        case .fluctuating: return 0.72
        case .locked, .ai, .done: return 0.68
        case .waiting: return 0.28
        default: return 0.12
        }
    }

    private var readout: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().stroke(Theme.blush, lineWidth: 12)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(complete ? Theme.success : Theme.brown, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress)
                VStack(spacing: 0) {
                    Text(displayKg.map { Formatters.fixed($0, digits: 1) } ?? "—.―")
                        .xmFont(56, .bold)
                        .foregroundStyle(Theme.ink)
                    Text("kg").xmFont(16, .medium).foregroundStyle(Theme.muted)
                }
                .accessibilityElement(children: .combine)
            }
            .frame(width: 220, height: 220)
            HStack(spacing: 6) {
                if complete {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Theme.success, in: Circle())
                        .accessibilityHidden(true)
                }
                Text(badge)
                    .xmFont(14, .semibold)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background((needsConnect ? Theme.danger : Theme.brown).opacity(0.12), in: Capsule())
            .foregroundStyle(needsConnect ? Theme.danger : Theme.brown)
            Text(isDemo ? "演示数据 · 非实物测量" : "小咪实物 · \(model.device.transportLabel)")
                .xmFont(12, .medium)
                .foregroundStyle(Theme.muted)
        }
    }

    private var badge: String {
        if needsConnect { return error ?? "请先连接" }
        if complete { return "测量完成" }
        if let notice { return notice }
        switch phase {
        case .connecting: return "正在连接…"
        case .waiting: return "请让小猫上秤"
        case .fluctuating: return "读数中…"
        case .ai: return "整理结果…"
        default: return "准备中…"
        }
    }

    @ViewBuilder
    private var actions: some View {
        if needsConnect {
            if !isDemo {
                PrimaryButton(title: connecting ? "连接中…" : "连接小咪", disabled: connecting || model.device.supportProblem != nil) {
                    Task {
                        connecting = true
                        defer { connecting = false }
                        do {
                            _ = try await model.scale.connect(interactive: true)
                            if model.device.connection == .connected { restart() }
                        } catch {
                            self.error = error.localizedDescription
                            Haptics.error()
                        }
                    }
                }
            } else {
                PrimaryButton(title: "重新开始") { restart() }
            }
            if !isDemo {
                PrimaryButton(title: "没有硬件？用演示模式", filled: false) {
                    Task {
                        _ = await model.scale.setMode(.demo)
                        Haptics.success()
                        restart()
                    }
                }
            }
        } else if complete {
            PrimaryButton(title: "保存记录") {
                Haptics.success()
                dismiss()
            }
        } else {
            PrimaryButton(title: "取消", filled: false) {
                stop()
                dismiss()
            }
        }
    }

    private func start() {
        stop()
        handle = model.scale.startWeighSession(
            previousKg: model.workspace.measurements.first?.weightKg,
            personaId: model.workspace.companion.personaId,
            onPhase: { phase = $0 },
            onLiveWeight: { live = $0 },
            onLocked: { record in
                result = record
                model.record(record)
            },
            onAiLine: { _ in },
            onError: { message in
                error = message
                Haptics.error()
            },
            onNotice: { notice = $0 }
        )
    }

    private func stop() { handle?.cancel() }

    private func restart() {
        error = nil
        notice = nil
        live = nil
        result = nil
        sessionKey += 1
    }
}
