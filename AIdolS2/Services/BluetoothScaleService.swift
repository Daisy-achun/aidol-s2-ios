import Combine
import CoreBluetooth
import Foundation
import AIdolCore

struct DiscoveredScale: Identifiable, Equatable {
    var id: UUID
    var name: String
    var rssi: Int
}

enum ScaleConnectError: LocalizedError {
    case poweredOff
    case unauthorized
    case unavailable
    case needPicker
    case timeout
    case missingCharacteristic
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .poweredOff:
            return "请先打开 iPhone 的蓝牙，再连接小咪。"
        case .unauthorized:
            return "系统没有允许小咪使用蓝牙。请到「设置 → 隐私与安全性 → 蓝牙」里打开。"
        case .unavailable:
            return "这台设备暂时不能用蓝牙。"
        case .needPicker:
            return "请先点「连接小咪」，在系统列表里选择猫窝体重秤"
        case .timeout:
            return "连接超时。请确认秤已开机，并且模块已经换成 BLE（常见是 HM-10 / JDY-23），不是经典蓝牙 JDY-31。"
        case .missingCharacteristic:
            return "连上了设备，但没有找到可订阅的通知特征。默认是服务 FFE0、特征 FFE1，可以在设置里改。"
        case .failed(let message):
            return message
        }
    }
}

/// CoreBluetooth stand-in for the web `ScaleDeviceService`.
///
/// The scale only pushes text. This service scans, connects, and subscribes to
/// notifications. It never calls `writeValue`.
@MainActor
final class BluetoothScaleService: NSObject, ObservableObject {
    @Published private(set) var info: DeviceInfo
    @Published private(set) var discovered: [DiscoveredScale] = []
    @Published var serviceUUID: String
    @Published var characteristicUUID: String
    @Published var scanAllNearby = false

    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var connectedPeripheral: CBPeripheral?
    private var notifyCharacteristic: CBCharacteristic?
    private let pipeline = ScalePipeline()
    private let demo: DemoScaleSource
    private var deviceListeners: [UUID: (DeviceInfo) -> Void] = [:]
    private var readingListeners: [UUID: (ScaleReading) -> Void] = [:]
    private var activeSession: ActiveWeighSession?
    private var savedPeripheralID: UUID?
    private var connectGeneration = 0
    private var broadenedServiceSearch = false
    private var broadenedCharacteristics = false
    private let defaults = UserDefaults.standard

    private enum Key {
        static let mode = "xm:device-mode"
        static let peripheral = "xm:ble-peripheral"
        static let service = "xm:ble-service"
        static let characteristic = "xm:ble-characteristic"
    }

    override init() {
        let mode: DeviceMode = defaults.string(forKey: Key.mode) == DeviceMode.demo.rawValue ? .demo : .ble
        var seed = DeviceInfo.seed
        seed.mode = mode
        seed.transportLabel = mode == .demo ? "演示模式" : "蓝牙 · 未连接"
        info = seed
        serviceUUID = defaults.string(forKey: Key.service) ?? "FFE0"
        characteristicUUID = defaults.string(forKey: Key.characteristic) ?? "FFE1"
        if let raw = defaults.string(forKey: Key.peripheral) {
            savedPeripheralID = UUID(uuidString: raw)
        }
        demo = DemoScaleSource(options: DemoScaleOptions(intervalMs: 450))
        super.init()
        pipeline.onReading = { [weak self] reading in
            self?.handle(reading)
        }
        demo.onBytes = { [weak self] bytes in
            self?.pipeline.feed(bytes)
        }
        central = CBCentralManager(delegate: self, queue: .main)
        if mode == .demo {
            startDemo()
        }
    }

    func getDevice() -> DeviceInfo { info }

    func subscribe(_ listener: @escaping (DeviceInfo) -> Void) -> () -> Void {
        let id = UUID()
        deviceListeners[id] = listener
        listener(info)
        return { [weak self] in self?.deviceListeners[id] = nil }
    }

    func setMode(_ mode: DeviceMode) async -> DeviceInfo {
        guard mode != info.mode else { return info }
        await disconnect()
        defaults.set(mode.rawValue, forKey: Key.mode)
        patch { info in
            info.mode = mode
            info.lastError = nil
            info.liveReading = nil
            info.transportLabel = mode == .demo ? "演示模式" : "蓝牙 · 未连接"
            info.supportProblem = nil
        }
        if mode == .demo { startDemo() }
        return info
    }

    func updateUUIDs(service: String, characteristic: String) -> String? {
        guard let service = Self.normalizeUUID(service), let characteristic = Self.normalizeUUID(characteristic) else {
            return "UUID 需要是 4 位短码（FFE0）或完整的 128 位 UUID。"
        }
        serviceUUID = service
        characteristicUUID = characteristic
        defaults.set(service, forKey: Key.service)
        defaults.set(characteristic, forKey: Key.characteristic)
        return nil
    }

    func connect(interactive: Bool) async throws -> DeviceInfo {
        if info.mode == .demo {
            startDemo()
            return info
        }
        switch central.state {
        case .poweredOn:
            break
        case .poweredOff:
            fail(.poweredOff)
            throw ScaleConnectError.poweredOff
        case .unauthorized:
            fail(.unauthorized)
            throw ScaleConnectError.unauthorized
        default:
            fail(.unavailable)
            throw ScaleConnectError.unavailable
        }
        if let id = savedPeripheralID {
            if peripherals[id] == nil, let known = central.retrievePeripherals(withIdentifiers: [id]).first {
                peripherals[id] = known
            }
            if peripherals[id] != nil {
                connect(to: id)
                return info
            }
        }
        if interactive {
            startScan()
            return info
        }
        fail(.needPicker)
        throw ScaleConnectError.needPicker
    }

    func startScan() {
        discovered = []
        wantsScanCleanup()
        patch { info in
            info.connection = .scanning
            info.lastError = nil
        }
        let services: [CBUUID]? = scanAllNearby ? nil : [CBUUID(string: serviceUUID)]
        central.scanForPeripherals(withServices: services, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() {
        central.stopScan()
        if info.connection == .scanning {
            patch { $0.connection = .disconnected }
        }
    }

    func connect(to id: UUID) {
        guard let peripheral = peripherals[id] else { return }
        central.stopScan()
        savedPeripheralID = id
        defaults.set(id.uuidString, forKey: Key.peripheral)
        connectGeneration += 1
        let generation = connectGeneration
        pipeline.reset()
        broadenedServiceSearch = false
        broadenedCharacteristics = false
        connectedPeripheral = peripheral
        peripheral.delegate = self
        patch { info in
            info.connection = .connecting
            info.lastError = nil
            info.rxBytes = 0
            info.name = peripheral.name ?? info.name
        }
        central.connect(peripheral, options: nil)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            guard let self, generation == self.connectGeneration, self.info.connection == .connecting else { return }
            self.central.cancelPeripheralConnection(peripheral)
            self.fail(.timeout)
        }
    }

    func disconnect() async {
        connectGeneration += 1
        demo.stop()
        central.stopScan()
        if let peripheral = connectedPeripheral {
            central.cancelPeripheralConnection(peripheral)
        }
        connectedPeripheral = nil
        notifyCharacteristic = nil
        pipeline.finish()
        patch { info in
            info.connection = .disconnected
            info.lastError = nil
            info.transportLabel = info.mode == .demo ? "演示模式" : "蓝牙 · 未连接"
        }
    }

    func startWeighSession(
        previousKg: Double?,
        personaId: PersonaId,
        onPhase: @escaping (WeighPhase) -> Void,
        onLiveWeight: @escaping (Double) -> Void,
        onLocked: @escaping (WeightRecord) -> Void,
        onAiLine: @escaping (String) -> Void,
        onError: @escaping (String) -> Void,
        onNotice: @escaping (String?) -> Void
    ) -> WeighSessionHandle {
        let source: MeasurementSource = info.mode == .ble ? .ble : .mock
        let session = ActiveWeighSession(
            service: self,
            options: WeighSessionOptions(previousKg: previousKg, personaId: personaId, source: source)
        )
        session.callbacks = ActiveWeighSession.WeighCallbacks(
            onPhase: onPhase,
            onLiveWeight: onLiveWeight,
            onLocked: onLocked,
            onAiLine: onAiLine,
            onError: onError,
            onNotice: onNotice
        )
        activeSession?.cancel()
        activeSession = session
        session.begin()
        return WeighSessionHandle { [weak session] in session?.cancel() }
    }

    fileprivate func deliver(_ events: [WeighEvent], to session: ActiveWeighSession) {
        for event in events {
            switch event {
            case .phase(let phase): session.callbacks.onPhase(phase)
            case .live(let kg): session.callbacks.onLiveWeight?(kg)
            case .notice(let message): session.callbacks.onNotice?(message)
            case .locked(let measurement): session.callbacks.onLocked(measurement)
            case .aiLine(let line): session.callbacks.onAiLine?(line)
            }
        }
    }

    private func startDemo() {
        pipeline.reset()
        demo.restart()
        if !demo.isRunning { demo.start() }
        patch { info in
            info.connection = .connected
            info.lastError = nil
            info.supportProblem = nil
            info.transportLabel = "演示模式 · 模拟数据"
            info.lastSeenAt = Formatters.iso8601()
            info.rxBytes = 0
        }
    }

    private func handle(_ reading: ScaleReading) {
        let live = LiveScaleReading(
            weightKg: reading.weightKg,
            rawWeight: reading.rawWeight,
            rawUnit: reading.rawUnit,
            heightM: reading.heightM,
            bmiRaw: reading.bmiRaw,
            at: reading.at
        )
        patch { info in
            info.liveReading = live
            info.lastSeenAt = reading.at
            info.rxBytes = pipeline.rxBytes
            if info.connection == .connected { info.lastError = nil }
        }
        for listener in readingListeners.values { listener(reading) }
        activeSession?.consume(reading)
    }

    fileprivate func subscribeReadings(_ listener: @escaping (ScaleReading) -> Void) -> () -> Void {
        let id = UUID()
        readingListeners[id] = listener
        return { [weak self] in self?.readingListeners[id] = nil }
    }

    private func fail(_ error: ScaleConnectError) {
        patch { info in
            info.connection = .error
            info.lastError = error.localizedDescription
        }
    }

    private func wantsScanCleanup() {
        discovered.removeAll()
    }

    private func patch(_ change: (inout DeviceInfo) -> Void) {
        var next = info
        change(&next)
        info = next
        let snapshot = next
        for listener in deviceListeners.values { listener(snapshot) }
    }

    fileprivate func noteDisconnect(_ message: String) {
        pipeline.finish()
        notifyCharacteristic = nil
        patch { info in
            info.connection = .disconnected
            info.transportLabel = "蓝牙 · 已断开"
            info.lastError = message
        }
        activeSession?.fail(message)
    }

    static func normalizeUUID(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let hex = trimmed.replacingOccurrences(of: "-", with: "")
        guard hex.allSatisfy(\.isHexDigit) else { return nil }
        if hex.count == 4 { return hex }
        if hex.count == 32 {
            let chars = Array(hex)
            let groups = [8, 4, 4, 4, 12]
            var cursor = 0
            var parts: [String] = []
            for size in groups {
                parts.append(String(chars[cursor..<(cursor + size)]))
                cursor += size
            }
            return parts.joined(separator: "-")
        }
        return nil
    }

    private func uuidMatches(_ uuid: CBUUID, configured: String) -> Bool {
        uuid == CBUUID(string: configured)
    }
}

struct WeighSessionHandle {
    let cancel: () -> Void
}

@MainActor
private final class ActiveWeighSession {
    weak var service: BluetoothScaleService?
    let controller: WeighLockController
    var callbacks = WeighCallbacks()
    private var cancelled = false
    private var armed = false
    private var task: Task<Void, Never>?

    struct WeighCallbacks {
        var onPhase: (WeighPhase) -> Void = { _ in }
        var onLiveWeight: ((Double) -> Void)?
        var onLocked: (WeightRecord) -> Void = { _ in }
        var onAiLine: ((String) -> Void)?
        var onError: ((String) -> Void)?
        var onNotice: ((String?) -> Void)?
    }

    init(service: BluetoothScaleService, options: WeighSessionOptions) {
        self.service = service
        controller = WeighLockController(options: options, pickAiLine: { PersonaLines.pick($0) })
    }

    func begin() {
        guard let service else { return }
        Task { @MainActor in
            if service.info.connection != .connected {
                self.service?.deliver(self.controller.begin(phase: .connecting), to: self)
                do {
                    _ = try await service.connect(interactive: false)
                } catch {
                    self.fail(error.localizedDescription)
                    return
                }
                for _ in 0..<40 {
                    if self.cancelled { return }
                    let state = service.info.connection
                    if state == .connected { break }
                    if state == .error || state == .disconnected {
                        self.fail(service.info.lastError ?? "小咪还没有连上。")
                        return
                    }
                    try? await Task.sleep(nanoseconds: 300_000_000)
                }
            }
            guard !self.cancelled else { return }
            if service.info.connection != .connected {
                self.fail(service.info.lastError ?? "小咪还没有连上。")
                return
            }
            self.armed = true
            self.service?.deliver(self.controller.begin(phase: .waiting), to: self)
            if service.info.mode == .demo {
                service.restartDemoScript()
            }
        }
    }

    func consume(_ reading: ScaleReading) {
        guard armed, !cancelled, let service else { return }
        let events = controller.push(reading)
        service.deliver(events, to: self)
        guard controller.isLocked, task == nil else { return }
        task = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !self.cancelled, let service = self.service else { return }
            service.deliver(self.controller.advanceToAI(), to: self)
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !self.cancelled, let service = self.service else { return }
            service.deliver(self.controller.advanceToDone(), to: self)
        }
    }

    func fail(_ message: String) {
        guard !cancelled else { return }
        cancelled = true
        armed = false
        task?.cancel()
        callbacks.onPhase(.idle)
        callbacks.onError?(message)
    }

    func cancel() {
        cancelled = true
        armed = false
        task?.cancel()
    }
}

extension BluetoothScaleService {
    fileprivate func restartDemoScript() {
        demo.restart()
        if !demo.isRunning { demo.start() }
    }
}

extension BluetoothScaleService: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor in
            switch state {
            case .poweredOn:
                self.patch { $0.supportProblem = nil }
            case .poweredOff:
                if self.info.mode == .ble {
                    self.patch { info in
                        info.supportProblem = ScaleConnectError.poweredOff.localizedDescription
                        if info.connection == .connected || info.connection == .connecting || info.connection == .scanning {
                            info.connection = .disconnected
                            info.lastError = ScaleConnectError.poweredOff.localizedDescription
                        }
                    }
                }
            case .unauthorized:
                self.patch { $0.supportProblem = ScaleConnectError.unauthorized.localizedDescription }
            default:
                break
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let id = peripheral.identifier
        let advertised = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = peripheral.name ?? advertised ?? "未命名设备"
        let rssi = RSSI.intValue
        Task { @MainActor in
            self.peripherals[id] = peripheral
            if let index = self.discovered.firstIndex(where: { $0.id == id }) {
                self.discovered[index].name = name
                self.discovered[index].rssi = rssi
            } else {
                self.discovered.append(DiscoveredScale(id: id, name: name, rssi: rssi))
                self.discovered.sort { $0.rssi > $1.rssi }
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            peripheral.delegate = self
            peripheral.discoverServices([CBUUID(string: self.serviceUUID)])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        let message = error?.localizedDescription ?? "连接失败，请靠近秤再试一次。"
        Task { @MainActor in
            self.connectGeneration += 1
            self.patch { info in
                info.connection = .error
                info.lastError = message
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        let message = error == nil
            ? "小咪已断开。"
            : "小咪断开了连接：蓝牙掉线、秤关机或离得太远，请靠近后重新连接。"
        Task { @MainActor in
            guard self.connectedPeripheral?.identifier == peripheral.identifier || self.info.connection == .connected else { return }
            self.connectedPeripheral = nil
            self.noteDisconnect(message)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            if let error {
                self.fail(.failed(error.localizedDescription))
                return
            }
            let services = peripheral.services ?? []
            if let match = services.first(where: { self.uuidMatches($0.uuid, configured: self.serviceUUID) }) {
                peripheral.discoverCharacteristics([CBUUID(string: self.characteristicUUID)], for: match)
                return
            }
            if !self.broadenedServiceSearch {
                self.broadenedServiceSearch = true
                peripheral.discoverServices(nil)
                return
            }
            guard !services.isEmpty else {
                self.fail(.missingCharacteristic)
                return
            }
            for service in services {
                peripheral.discoverCharacteristics(nil, for: service)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        Task { @MainActor in
            if let error {
                self.fail(.failed(error.localizedDescription))
                return
            }
            let chars = service.characteristics ?? []
            let preferred = chars.first { self.uuidMatches($0.uuid, configured: self.characteristicUUID) }
                ?? chars.first { $0.properties.contains(.notify) || $0.properties.contains(.indicate) }
            guard let characteristic = preferred else {
                if !self.broadenedCharacteristics {
                    self.broadenedCharacteristics = true
                    for service in peripheral.services ?? [] {
                        peripheral.discoverCharacteristics(nil, for: service)
                    }
                    return
                }
                let stillLooking = (peripheral.services ?? []).contains { $0.characteristics == nil }
                if stillLooking { return }
                self.fail(.missingCharacteristic)
                return
            }
            guard characteristic.properties.contains(.notify) || characteristic.properties.contains(.indicate) else {
                self.fail(.missingCharacteristic)
                return
            }
            self.notifyCharacteristic = characteristic
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        Task { @MainActor in
            if let error {
                self.fail(.failed(error.localizedDescription))
                return
            }
            guard characteristic.isNotifying else { return }
            self.patch { info in
                info.connection = .connected
                info.lastError = nil
                info.transportLabel = "BLE · \(self.serviceUUID)/\(self.characteristicUUID)"
                info.lastSeenAt = Formatters.iso8601()
                info.name = peripheral.name ?? "小咪"
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        let bytes = characteristic.value.map { [UInt8]($0) }
        Task { @MainActor in
            if let error {
                self.patch { $0.lastError = error.localizedDescription }
                return
            }
            if let bytes, !bytes.isEmpty {
                self.pipeline.feed(bytes)
            }
        }
    }
}
