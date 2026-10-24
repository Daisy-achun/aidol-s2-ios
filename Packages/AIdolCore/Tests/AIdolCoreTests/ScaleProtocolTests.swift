import XCTest
@testable import AIdolCore

final class ScaleProtocolTests: XCTestCase {
    /// Firmware captures from `firmware/health-scale-51/web-client/dist/fixtures.json`.
    private let fixtures = [
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 32 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 33 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 32 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 34 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 33 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 32 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 31 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
        "c9 ed b8 df 3a 31 2e 37 30 6d 20 cc e5 d6 d8 3a 33 2e 32 4b 67 20 0d 0a 42 4d 49 d6 b5 3a 2d 2d 2e 2d 0d 0a 0d 0a",
    ]

    func testEveryGBKSplitPreservesChineseAndWeight() throws {
        let bytes = try HexCodec.fromHex(fixtures[0])
        let expected = "身高:1.70m 体重:3.2Kg \r\nBMI值:--.-\r\n\r\n"
        for split in 0...bytes.count {
            let lines = LineBox()
            let decoder = PacketDecoder(onLine: { lines.values.append($0) })
            let text = decoder.push(Array(bytes[..<split])) + decoder.push(Array(bytes[split...])) + decoder.finish()
            XCTAssertEqual(text, expected, "split \(split)")
            XCTAssertEqual(lines.values.count, 2, "split \(split)")
            XCTAssertEqual(parseLine(lines.values[0]).values[.weight]?.raw, "3.2", "split \(split)")
            XCTAssertNil(parseLine(lines.values[1]).values[.bmi]?.raw, "split \(split)")
        }
    }

    func testSingleByteChunksAndMixedLineEndings() {
        let lines = LineBox()
        let decoder = PacketDecoder(encoding: .utf8, onLine: { lines.values.append($0) })
        let payload = Data("距离：0.06m\r\n重量：0.0kg\nBMI:-188369400000.0".utf8)
        for byte in payload {
            _ = decoder.push([byte])
        }
        XCTAssertEqual(lines.values.count, 2)
        _ = decoder.finish()
        XCTAssertEqual(lines.values.count, 3)
        XCTAssertEqual(parseLine(lines.values[0]).values[.height]?.raw, "0.06")
        XCTAssertEqual(parseLine(lines.values[1]).values[.weight]?.raw, "0.0")
        XCTAssertEqual(parseLine(lines.values[2]).values[.bmi]?.raw, "-188369400000.0")
    }

    func testLegacyFieldsUnitsPlaceholdersAndAck() {
        let legacy = parseLine("H:0.06m G:963.9Kg")
        XCTAssertEqual(legacy.values[.height], FieldValue(raw: "0.06", unit: "m"))
        XCTAssertEqual(legacy.values[.weight], FieldValue(raw: "963.9", unit: "kg"))
        XCTAssertEqual(parseLine("W:3200g").values[.weight]?.unit, "g")
        XCTAssertEqual(parseLine("BMI值:24.4").values[.bmi]?.raw, "24.4")
        XCTAssertNil(parseLine("BMI值:--.-").values[.bmi]?.raw)
        XCTAssertTrue(parseLine("Test Ok!").acknowledgement)
        XCTAssertTrue(parseLine("<img src=x onerror=alert(1)>").values.isEmpty)
    }

    func testLongUnbrokenInputCannotGrowWithoutBound() {
        let lines = LineBox()
        var overflow = 0
        let decoder = PacketDecoder(encoding: .utf8, onLine: { lines.values.append($0) }, onOverflow: { overflow += 1 })
        let payload = Data(String(repeating: "x", count: 4097).utf8) + Data("W:0.1kg\n".utf8)
        _ = decoder.push([UInt8](payload))
        XCTAssertEqual(overflow, 1)
        XCTAssertEqual(parseLine(lines.values[0]).values[.weight]?.raw, "0.1")
    }

    func testHexRoundTripAndRejection() {
        XCTAssertEqual(try HexCodec.toHex(HexCodec.fromHex("00 2a 25 FF")), "00 2A 25 FF")
        for bad in ["", "2A2", "zz", "2G", "0x2A"] {
            XCTAssertThrowsError(try HexCodec.fromHex(bad))
        }
    }

    func testFirmwareSamplesAnySplitYield32kg() throws {
        let bytes = try HexCodec.fromHex(fixtures[0])
        for split in 0...bytes.count {
            let readings = ReadingBox()
            let assembler = ScaleFrameAssembler(onReading: { readings.values.append($0) })
            let decoder = PacketDecoder(onLine: { assembler.pushLine($0) })
            decoder.push(Array(bytes[..<split]))
            decoder.push(Array(bytes[split...]))
            decoder.finish()
            XCTAssertEqual(readings.values.count, 1, "split \(split)")
            XCTAssertEqual(readings.values[0].weightKg, 3.2, "split \(split)")
            XCTAssertEqual(readings.values[0].heightM, 1.7, "split \(split)")
            XCTAssertEqual(readings.values[0].rawWeight, "3.2", "split \(split)")
            XCTAssertNil(readings.values[0].bmiRaw)
        }
    }

    func testAllFixturesByteByByte() throws {
        let readings = ReadingBox()
        let assembler = ScaleFrameAssembler(onReading: { readings.values.append($0) })
        let decoder = PacketDecoder(onLine: { assembler.pushLine($0) })
        for fixture in fixtures {
            for byte in try HexCodec.fromHex(fixture) {
                decoder.push([byte])
            }
        }
        XCTAssertEqual(readings.values.map(\.weightKg), [3.2, 3.3, 3.2, 3.4, 3.3, 3.2, 3.1, 3.2])
        XCTAssertNil(readings.values[0].bmiRaw)
    }

    func testNoisePartialLineLegacyGramsNegativeAndOverlong() {
        let readings = ReadingBox()
        let assembler = ScaleFrameAssembler(onReading: { readings.values.append($0) })
        let decoder = PacketDecoder(onLine: { assembler.pushLine($0) })
        decoder.push([0xFF, 0x00, 0x7E])
        decoder.push([UInt8](Data("garbage\r\nW:3200g\nG:-0.4Kg\r\nG:99999999999999.0kg\r\nW:4.".utf8)))
        XCTAssertEqual(readings.values.map(\.weightKg), [3.2, -0.4, nil])
        decoder.push([UInt8](Data("3Kg\r\n".utf8)))
        XCTAssertEqual(readings.values.last?.weightKg, 4.3)
    }

    func testEncodeFirmwareFrameMatchesFixture() throws {
        let encoded = encodeFirmwareFrame(weightKg: 3.2)
        XCTAssertEqual(HexCodec.toHex(encoded), try HexCodec.toHex(HexCodec.fromHex(fixtures[0])))
    }

    func testStabilityEmptyThenLockMedian() {
        let detector = StabilityDetector()
        XCTAssertEqual(detector.push(0), .empty)
        XCTAssertEqual(detector.push(0.29), .empty)
        XCTAssertEqual(detector.push(2.1), .fluctuating(kg: 2.1))
        XCTAssertEqual(detector.push(4.6), .fluctuating(kg: 4.6))
        XCTAssertEqual(detector.push(4.3), .fluctuating(kg: 4.3))
        XCTAssertEqual(detector.push(4.4), .fluctuating(kg: 4.4))
        XCTAssertEqual(detector.push(4.3), .stable(kg: 4.3))
        XCTAssertEqual(detector.push(963.9), .outOfRange(kg: 963.9))
        XCTAssertEqual(detector.push(nil), .empty)
    }

    func testThreeCloseFramesLockOnMedianNotMean() {
        let detector = StabilityDetector()
        XCTAssertEqual(detector.push(4.20), .fluctuating(kg: 4.20))
        XCTAssertEqual(detector.push(4.30), .fluctuating(kg: 4.30))
        // sorted [4.20, 4.25, 4.30], index 1 is 4.25 — not the average 4.25 coincidentally.
        // Use a skewed window so median and mean differ: 4.20, 4.21, 4.30.
        let skewed = StabilityDetector()
        _ = skewed.push(4.20)
        _ = skewed.push(4.21)
        XCTAssertEqual(skewed.push(4.30), .stable(kg: 4.21))
    }

    func testOutOfRangeAndEmptyResetTheWindow() {
        let detector = StabilityDetector()
        _ = detector.push(4.40)
        _ = detector.push(4.41)
        XCTAssertEqual(detector.push(40), .outOfRange(kg: 40))
        // Window was cleared, so two more frames are not enough to lock.
        XCTAssertEqual(detector.push(4.40), .fluctuating(kg: 4.40))
        XCTAssertEqual(detector.push(4.40), .fluctuating(kg: 4.40))
        XCTAssertEqual(detector.push(4.40), .stable(kg: 4.40))
        XCTAssertEqual(detector.push(0.1), .empty)
        XCTAssertEqual(detector.push(4.40), .fluctuating(kg: 4.40))
    }

    func testWeighLockControllerPhaseSequence() {
        let controller = WeighLockController(
            options: WeighSessionOptions(previousKg: 4.5, personaId: .gentle, source: .ble),
            pickAiLine: { _ in "稳稳的。" },
            makeSessionId: { "s-test" }
        )
        var phases: [WeighPhase] = []
        var lives: [Double] = []
        var locked: WeightRecord?
        var ai: String?
        func apply(_ events: [WeighEvent]) {
            for event in events {
                switch event {
                case .phase(let phase): phases.append(phase)
                case .live(let kg): lives.append(kg)
                case .locked(let measurement): locked = measurement
                case .aiLine(let line): ai = line
                case .notice: break
                }
            }
        }
        apply(controller.begin(phase: .waiting))
        let pipeline = ScalePipeline()
        pipeline.onReading = { apply(controller.push($0)) }
        for kg in [0, 1.8, 4.6, 4.3, 4.4, 4.3] {
            let bytes = encodeFirmwareFrame(weightKg: kg)
            pipeline.feed(Array(bytes.prefix(3)))
            pipeline.feed([0xFF])
            pipeline.feed(Array(bytes.dropFirst(3).prefix(17)))
            pipeline.feed(Array(bytes.dropFirst(20)))
        }
        apply(controller.advanceToAI())
        apply(controller.advanceToDone())
        XCTAssertEqual(locked?.weightKg, 4.3)
        XCTAssertEqual(locked?.deltaKg, -0.2)
        XCTAssertEqual(locked?.source, .ble)
        XCTAssertEqual(phases, [.waiting, .fluctuating, .locked, .ai, .done])
        XCTAssertEqual(lives, [1.8, 4.6, 4.3, 4.4, 4.3])
        XCTAssertEqual(ai, "稳稳的。")
    }

    func testBundledKittenSimDecodes() throws {
        let here = URL(fileURLWithPath: #filePath)
        let json = here
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("AIdolS2/Resources/Data/kittenWeightSim.json")
        let data = try Data(contentsOf: json)
        let sim = try JSONDecoder().decode(KittenSimFile.self, from: data)
        XCTAssertEqual(sim.analysis.score, 96)
        XCTAssertEqual(sim.analysis.latest.weightKg, 4.45)
        XCTAssertEqual(sim.measurements.first?.weightKg, 4.45)
        XCTAssertEqual(sim.measurements.first?.source, .mock)
        XCTAssertEqual(sim.summary(period: .day).count, 14)
        XCTAssertFalse(sim.summary(period: .year).isEmpty)
    }

    func testBMILineUpdatesLastReadingWithoutEmitting() {
        let readings = ReadingBox()
        let assembler = ScaleFrameAssembler(onReading: { readings.values.append($0) })
        assembler.pushLine("身高:1.70m 体重:3.2Kg ")
        XCTAssertEqual(readings.values.count, 1)
        XCTAssertNil(readings.values[0].bmiRaw)
        assembler.pushLine("BMI值:24.4")
        XCTAssertEqual(readings.values.count, 1)
        XCTAssertEqual(assembler.last?.bmiRaw, "24.4")
    }
}

private final class LineBox {
    var values: [String] = []
}

private final class ReadingBox {
    var values: [ScaleReading] = []
}
