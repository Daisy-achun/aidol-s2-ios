import Foundation

public struct WeighSessionOptions: Sendable {
    public var previousKg: Double?
    public var personaId: PersonaId
    public var source: MeasurementSource

    public init(previousKg: Double? = nil, personaId: PersonaId = .gentle, source: MeasurementSource = .mock) {
        self.previousKg = previousKg
        self.personaId = personaId
        self.source = source
    }
}

public enum WeighEvent: Equatable {
    case phase(WeighPhase)
    case live(Double)
    case notice(String?)
    case locked(WeightRecord)
    case aiLine(String)
}

/// Synchronous half of `ScaleDeviceService.startWeighSession`.
/// The Bluetooth / demo service adds the locked → ai → done delays around this.
public final class WeighLockController {
    private let detector: StabilityDetector
    private var phase: WeighPhase = .idle
    private var locked = false
    public var options: WeighSessionOptions
    public var pickAiLine: (PersonaId) -> String
    public var now: () -> Date
    public var makeSessionId: () -> String

    public init(
        options: WeighSessionOptions = WeighSessionOptions(),
        stability: StabilityOptions = .default,
        pickAiLine: @escaping (PersonaId) -> String = { PersonaLines.pick($0) },
        now: @escaping () -> Date = Date.init,
        makeSessionId: @escaping () -> String = {
            "s-\(String(Int(Date().timeIntervalSince1970 * 1000), radix: 36))"
        }
    ) {
        self.options = options
        self.detector = StabilityDetector(options: stability)
        self.pickAiLine = pickAiLine
        self.now = now
        self.makeSessionId = makeSessionId
    }

    public func reset() {
        detector.reset()
        phase = .idle
        locked = false
    }

    public func begin(phase next: WeighPhase) -> [WeighEvent] {
        setPhase(next)
    }

    public func push(_ reading: ScaleReading) -> [WeighEvent] {
        if locked { return [] }
        switch detector.push(reading.weightKg) {
        case .empty:
            return clearNotice() + setPhase(.waiting)
        case .outOfRange(let kg):
            let message = "读数 \(Formatters.fixed(kg, digits: 1)) kg 超出猫咪范围，请检查秤是否去皮 / 窝里有没有杂物"
            return [.notice(message)] + setPhase(.waiting)
        case .fluctuating(let kg):
            let live = Formatters.roundFixed(kg, digits: 2)
            return clearNotice() + setPhase(.fluctuating) + [.live(live)]
        case .stable(let kg):
            locked = true
            let live = Formatters.roundFixed(kg, digits: 2)
            let delta: Double?
            if let previous = options.previousKg {
                delta = Formatters.roundFixed(kg - previous, digits: 2)
            } else {
                delta = nil
            }
            let measurement = WeightRecord(
                sessionId: makeSessionId(),
                weightKg: kg,
                deltaKg: delta,
                lockedAt: Formatters.iso8601(now()),
                source: options.source
            )
            return clearNotice()
                + setPhase(.fluctuating)
                + [.live(live)]
                + setPhase(.locked)
                + [.locked(measurement)]
        }
    }

    public func advanceToAI() -> [WeighEvent] {
        guard locked, phase == .locked else { return [] }
        let line = pickAiLine(options.personaId)
        var events = setPhase(.ai)
        if !line.isEmpty { events.append(.aiLine(line)) }
        return events
    }

    public func advanceToDone() -> [WeighEvent] {
        guard phase == .ai else { return [] }
        return setPhase(.done)
    }

    public var isLocked: Bool { locked }
    public var currentPhase: WeighPhase { phase }

    private func clearNotice() -> [WeighEvent] { [.notice(nil)] }

    private func setPhase(_ next: WeighPhase) -> [WeighEvent] {
        guard phase != next else { return [] }
        phase = next
        return [.phase(next)]
    }
}
