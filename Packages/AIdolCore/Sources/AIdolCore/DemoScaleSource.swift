import Foundation

/// Demo source. No hardware: it emits the same GBK frames the firmware sends,
/// sometimes split across packets and sometimes prefixed with noise bytes, so the
/// app walks the real parser. Script: empty nest → kitten climbs in → settles → leaves.
public struct DemoScaleOptions: Sendable {
    public var intervalMs: Int
    public var baseKg: Double?
    public var random: @Sendable () -> Double

    public init(intervalMs: Int = 450, baseKg: Double? = nil, random: @escaping @Sendable () -> Double = { Double.random(in: 0..<1) }) {
        self.intervalMs = intervalMs
        self.baseKg = baseKg
        self.random = random
    }
}

public final class DemoScaleSource {
    public var onBytes: ([UInt8]) -> Void
    public private(set) var isRunning = false
    private var step = 0
    private var script: [Double] = []
    private let options: DemoScaleOptions
    private var timer: Timer?

    public init(onBytes: @escaping ([UInt8]) -> Void = { _ in }, options: DemoScaleOptions = DemoScaleOptions()) {
        self.onBytes = onBytes
        self.options = options
    }

    public func start() {
        stop()
        restart()
        let interval = TimeInterval(options.intervalMs) / 1000
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.emitNext()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        isRunning = true
    }

    /// Restart at an empty nest so a weigh session shows the whole story.
    public func restart() {
        let random = options.random
        let base = options.baseKg ?? (4.35 + random() * 0.15)
        func jitter(_ amp: Double) -> Double { (random() - 0.5) * 2 * amp }
        script = [
            0, 0, 0.1,
            1.4 + jitter(0.3), 3.2 + jitter(0.4), base + 0.35 + jitter(0.1), base - 0.2 + jitter(0.1), base + 0.1,
            base, base + jitter(0.04), base + jitter(0.04), base, base + jitter(0.04), base, base, base,
            base + jitter(0.04), base, base, base, base,
            2.1 + jitter(0.3), 0.2, 0, 0, 0,
        ]
        step = 0
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    /// One script step. Tests call this directly; `start()` calls it on the timer.
    public func emitNext() {
        guard !script.isEmpty else { return }
        let random = options.random
        let kg = max(0, script[step % script.count])
        step += 1
        let frame = encodeFirmwareFrame(weightKg: kg)
        if random() < 0.08 {
            onBytes([0xFF, 0x00, 0x7E])
        }
        guard frame.count >= 3 else {
            onBytes(frame)
            return
        }
        let cut1 = 1 + Int(random() * Double(frame.count - 2))
        let cut2 = cut1 + Int(random() * Double(frame.count - cut1))
        let parts: [[UInt8]]
        if random() < 0.3 {
            parts = [frame]
        } else {
            parts = [Array(frame[..<cut1]), Array(frame[cut1..<cut2]), Array(frame[cut2...])]
        }
        for part in parts where !part.isEmpty {
            onBytes(part)
        }
    }
}
