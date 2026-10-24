import Foundation

/**
 Xiaomi nest scale text protocol.

 Port of `app/src/services/serial/scaleProtocol.ts` (itself ported from the
 health-scale-51 firmware web client). Rules kept identical:

 - 9600 8-N-1, GBK text, lines split on CR or LF.
 - One frame about every 1–1.5s, for example
   `身高:1.70m 体重:3.2Kg \r\nBMI值:--.-\r\n\r\n`
 - Also accepts legacy `H:0.06m G:963.9Kg`, `W:3200g`, `重量：0.0kg`, `距离：0.06m`.
 - Numbers are shown as the device sent them. `--.-` is an empty value.
 - The app only reads. Nothing in this module builds an outbound command.
 */

public enum FieldKey: String, Sendable {
    case height, weight, bmi
}

public struct FieldValue: Equatable, Sendable {
    public var raw: String?
    public var unit: String
}

public struct ParsedLine: Equatable, Sendable {
    public var values: [FieldKey: FieldValue]
    public var acknowledgement: Bool
}

private let num = "-?\\d+(?:\\.\\d+)?"
private let empty = "--(?:\\.-)?"

private let fieldPatterns: [(FieldKey, NSRegularExpression)] = {
    let pairs: [(FieldKey, String)] = [
        (.height, "(?:身高|距离|\\bH)\\s*[:：]\\s*(\(num)|\(empty))\\s*(cm|mm|m)?"),
        (.weight, "(?:体重|重量|\\b[GW])\\s*[:：]\\s*(\(num)|\(empty))\\s*(kg|g)?"),
        (.bmi, "\\bBMI\\s*(?:值)?\\s*[:：]\\s*(\(num)|\(empty))"),
    ]
    return pairs.map { key, pattern in
        (key, try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive]))
    }
}()

private let ackPattern = try! NSRegularExpression(pattern: "Test\\s+Ok!", options: [.caseInsensitive])

public func parseLine(_ line: String) -> ParsedLine {
    let range = NSRange(line.startIndex..<line.endIndex, in: line)
    var values: [FieldKey: FieldValue] = [:]
    for (key, pattern) in fieldPatterns {
        guard let match = pattern.firstMatch(in: line, options: [], range: range), match.numberOfRanges >= 2,
              let rawRange = Range(match.range(at: 1), in: line) else { continue }
        let raw = String(line[rawRange])
        var unit = ""
        if match.numberOfRanges >= 3, match.range(at: 2).location != NSNotFound,
           let unitRange = Range(match.range(at: 2), in: line) {
            unit = String(line[unitRange]).lowercased()
        }
        values[key] = FieldValue(raw: raw.hasPrefix("--") ? nil : raw, unit: unit)
    }
    let acknowledgement = ackPattern.firstMatch(in: line, options: [], range: range) != nil
    return ParsedLine(values: values, acknowledgement: acknowledgement)
}

/// Byte stream → complete text lines. Survives splits anywhere, including a GBK
/// character cut in half across BLE notifications.
public enum ScaleTextEncoding: Sendable {
    /// Nest scale firmware. Default.
    case gbk
    /// Used by the firmware web client's mixed-ending fixture, not by the scale.
    case utf8
}

public final class PacketDecoder {
    public var onLine: (String) -> Void
    public var onOverflow: () -> Void
    private let encoding: ScaleTextEncoding
    private var pending: [UInt8] = []
    private var partial = ""

    public init(
        encoding: ScaleTextEncoding = .gbk,
        onLine: @escaping (String) -> Void = { _ in },
        onOverflow: @escaping () -> Void = {}
    ) {
        self.encoding = encoding
        self.onLine = onLine
        self.onOverflow = onOverflow
    }

    @discardableResult
    public func push(_ bytes: [UInt8]) -> String {
        pending.append(contentsOf: bytes)
        let text = encoding == .utf8 ? drainUTF8(finish: false) : drain(finish: false)
        consume(text)
        return text
    }

    @discardableResult
    public func finish() -> String {
        let tail = encoding == .utf8 ? drainUTF8(finish: true) : drain(finish: true)
        consume(tail)
        if !partial.isEmpty {
            onLine(partial)
            partial = ""
        }
        return tail
    }

    /// GB18030 streaming decode. An invalid second byte is put back and read again,
    /// matching TextDecoder, so a stray `0xFF` between chunks does not eat the next
    /// real byte. Incomplete multi-byte characters stay in `pending` until `finish`.
    private func drain(finish: Bool) -> String {
        var text = ""
        var index = 0
        let bytes = pending
        while index < bytes.count {
            let lead = bytes[index]
            if lead <= 0x7F || lead == 0x80 {
                text += Self.decodeUnit(Array(bytes[index...index]))
                index += 1
                continue
            }
            if (0x81...0xFE).contains(lead) {
                if index + 1 >= bytes.count {
                    if finish {
                        text += "\u{FFFD}"
                        index += 1
                        continue
                    }
                    break
                }
                let second = bytes[index + 1]
                if (0x30...0x39).contains(second) {
                    if index + 4 > bytes.count {
                        if finish {
                            text += "\u{FFFD}"
                            index += 1
                            continue
                        }
                        break
                    }
                    let slice = Array(bytes[index..<(index + 4)])
                    if let piece = String(bytes: slice, encoding: GBK.stringEncoding) {
                        text += piece
                        index += 4
                    } else {
                        text += "\u{FFFD}"
                        index += 1
                    }
                    continue
                }
                if Self.isTrail(second) {
                    let slice = [lead, second]
                    if let piece = String(bytes: slice, encoding: GBK.stringEncoding) {
                        text += piece
                    } else {
                        text += "\u{FFFD}"
                    }
                    index += 2
                    continue
                }
                text += "\u{FFFD}"
                index += 1
                continue
            }
            text += "\u{FFFD}"
            index += 1
        }
        pending = Array(bytes[index...])
        return text
    }

    /// Streaming UTF-8. Incomplete sequences stay buffered, matching `TextDecoder`.
    private func drainUTF8(finish: Bool) -> String {
        var text = ""
        var index = 0
        let bytes = pending
        while index < bytes.count {
            let lead = bytes[index]
            let needed: Int
            if lead < 0x80 {
                needed = 1
            } else if lead & 0xE0 == 0xC0 {
                needed = 2
            } else if lead & 0xF0 == 0xE0 {
                needed = 3
            } else if lead & 0xF8 == 0xF0 {
                needed = 4
            } else {
                text += "\u{FFFD}"
                index += 1
                continue
            }
            if index + needed > bytes.count {
                if finish {
                    text += "\u{FFFD}"
                    index += 1
                    continue
                }
                break
            }
            let slice = Array(bytes[index..<(index + needed)])
            if let piece = String(bytes: slice, encoding: .utf8) {
                text += piece
                index += needed
            } else {
                text += "\u{FFFD}"
                index += 1
            }
        }
        pending = Array(bytes[index...])
        return text
    }

    private static func isTrail(_ byte: UInt8) -> Bool {
        (0x40...0x7E).contains(byte) || (0x80...0xFE).contains(byte)
    }

    private static func decodeUnit(_ bytes: [UInt8]) -> String {
        if let text = String(bytes: bytes, encoding: GBK.stringEncoding), !text.isEmpty {
            return text
        }
        return "\u{FFFD}"
    }

    private func consume(_ text: String) {
        // Walk scalars, not Characters. Swift treats CRLF as one grapheme, which
        // would hide the firmware's line break and glue the weight and BMI lines.
        for scalar in text.unicodeScalars {
            if scalar == "\r" || scalar == "\n" {
                if !partial.isEmpty {
                    onLine(partial)
                    partial = ""
                }
            } else {
                partial.unicodeScalars.append(scalar)
                if partial.unicodeScalars.count > 4096 {
                    partial = ""
                    onOverflow()
                }
            }
        }
    }
}

public struct ScaleReading: Equatable, Sendable {
    public var weightKg: Double?
    public var rawWeight: String?
    public var rawUnit: String
    public var heightM: Double?
    public var bmiRaw: String?
    public var line: String
    public var at: String
}

private func toNumber(_ raw: String?) -> Double? {
    guard let raw, raw.count <= 12, let n = Double(raw), n.isFinite else { return nil }
    return n
}

/// Lines → readings. Weight and BMI arrive on separate lines: a weight line emits
/// immediately; a following BMI line only fills in the most recent reading.
public final class ScaleFrameAssembler {
    public var onReading: (ScaleReading) -> Void
    public var onAck: () -> Void
    public var now: () -> Date
    public private(set) var last: ScaleReading?

    public init(
        onReading: @escaping (ScaleReading) -> Void = { _ in },
        onAck: @escaping () -> Void = {},
        now: @escaping () -> Date = Date.init
    ) {
        self.onReading = onReading
        self.onAck = onAck
        self.now = now
    }

    public func pushLine(_ line: String) {
        let parsed = parseLine(line)
        if parsed.acknowledgement { onAck() }
        guard let weight = parsed.values[.weight] else {
            if let bmi = parsed.values[.bmi], var previous = last {
                previous.bmiRaw = bmi.raw
                last = previous
            }
            return
        }
        let number = toNumber(weight.raw)
        let kg: Double?
        if let number {
            kg = weight.unit == "g" ? number / 1000 : number
        } else {
            kg = nil
        }
        let height = parsed.values[.height]
        let heightNumber = height.flatMap { toNumber($0.raw) }
        let heightM: Double?
        if let height, let heightNumber {
            switch height.unit {
            case "cm": heightM = heightNumber / 100
            case "mm": heightM = heightNumber / 1000
            default: heightM = heightNumber
            }
        } else {
            heightM = nil
        }
        let reading = ScaleReading(
            weightKg: kg.map { Formatters.roundFixed($0, digits: 3) },
            rawWeight: weight.raw,
            rawUnit: weight.unit.isEmpty ? "kg" : weight.unit,
            heightM: heightM,
            bmiRaw: parsed.values[.bmi]?.raw,
            line: line,
            at: Formatters.iso8601(now())
        )
        last = reading
        onReading(reading)
    }
}

public struct StabilityOptions: Sendable, Equatable {
    public var minKg: Double
    public var maxKg: Double
    public var windowSize: Int
    public var toleranceKg: Double

    public init(minKg: Double = 0.3, maxKg: Double = 30, windowSize: Int = 3, toleranceKg: Double = 0.1) {
        self.minKg = minKg
        self.maxKg = maxKg
        self.windowSize = windowSize
        self.toleranceKg = toleranceKg
    }

    public static let `default` = StabilityOptions()
}

public enum StabilityState: Equatable, Sendable {
    case empty
    case outOfRange(kg: Double)
    case fluctuating(kg: Double)
    /// Locked weight is the median of the stable window, rounded to 0.01 kg.
    case stable(kg: Double)
}

/// Below `minKg` the nest is empty. `windowSize` frames within `toleranceKg` lock on their median.
public final class StabilityDetector {
    private var window: [Double] = []
    public let options: StabilityOptions

    public init(options: StabilityOptions = .default) {
        self.options = options
    }

    public func reset() {
        window = []
    }

    public func push(_ kg: Double?) -> StabilityState {
        guard let kg, kg >= options.minKg else {
            window = []
            return .empty
        }
        if kg > options.maxKg {
            window = []
            return .outOfRange(kg: kg)
        }
        window.append(kg)
        if window.count > options.windowSize {
            window.removeFirst(window.count - options.windowSize)
        }
        if window.count < options.windowSize {
            return .fluctuating(kg: kg)
        }
        let minValue = window.min() ?? kg
        let maxValue = window.max() ?? kg
        if maxValue - minValue > options.toleranceKg + 1e-9 {
            return .fluctuating(kg: kg)
        }
        let sorted = window.sorted()
        let median = sorted[sorted.count / 2]
        return .stable(kg: Formatters.roundFixed(median, digits: 2))
    }
}

/// One firmware frame, for the demo source and tests.
/// `身高:1.70m 体重:3.2Kg \r\nBMI值:--.-\r\n\r\n`
public func encodeFirmwareFrame(weightKg: Double, heightM: Double = 1.7, bmi: String? = nil) -> [UInt8] {
    let heightLabel: [UInt8] = [0xC9, 0xED, 0xB8, 0xDF, 0x3A] // 身高:
    let weightLabel: [UInt8] = [0xCC, 0xE5, 0xD6, 0xD8, 0x3A] // 体重:
    let bmiLabel: [UInt8] = [0x42, 0x4D, 0x49, 0xD6, 0xB5, 0x3A] // BMI值:
    func ascii(_ text: String) -> [UInt8] {
        text.utf8.map { $0 & 0x7F }
    }
    return heightLabel
        + ascii("\(Formatters.fixed(heightM, digits: 2))m ")
        + weightLabel
        + ascii("\(Formatters.fixed(weightKg, digits: 1))Kg \r\n")
        + bmiLabel
        + ascii("\(bmi ?? "--.-")\r\n\r\n")
}

/// Owns the decoder and assembler so BLE notifications and the demo source share one path.
public final class ScalePipeline {
    public var onReading: (ScaleReading) -> Void = { _ in }
    public private(set) var rxBytes: Int = 0
    private let decoder = PacketDecoder()
    private let assembler = ScaleFrameAssembler()

    public init() {
        decoder.onLine = { [assembler] line in
            assembler.pushLine(line)
        }
        assembler.onReading = { [weak self] reading in
            self?.onReading(reading)
        }
    }

    public func feed(_ bytes: [UInt8]) {
        rxBytes += bytes.count
        decoder.push(bytes)
    }

    public func finish() {
        decoder.finish()
    }

    public func reset() {
        _ = decoder.finish()
        rxBytes = 0
    }

    public var lastReading: ScaleReading? { assembler.last }
}
