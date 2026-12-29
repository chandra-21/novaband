// Berasal dari TurnBitMotoBand. SPDX-License-Identifier: Apache-2.0. Diubah untuk Novaband (lihat THIRD_PARTY_NOTICES.md).
#if os(iOS)
@preconcurrency import CoreBluetooth
import UIKit

@MainActor
public final class BandBluetooth: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    private static let service = CBUUID(string: "0000FE95-0000-1000-8000-00805F9B34FB")
    private static let notify = CBUUID(string: "0000005E-0000-1000-8000-00805F9B34FB")
    private static let write = CBUUID(string: "0000005F-0000-1000-8000-00805F9B34FB")

    public enum Status {
        case searching
        case connected
        case failed(String)
    }

    public var onStatus: ((Status) -> Void)?
    public var onLink: ((UUID, BandGATTLink) -> Void)?
    public var onLost: (() -> Void)?
    public var rememberedID: UUID?

    private var manager: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var link: BandGATTLink?
    private var writeCharacteristic: CBCharacteristic?
    private var timer: Task<Void, Never>?
    private var attempted = Set<UUID>()

    public func start() {
        guard manager == nil else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(becameActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(enteredBackground),
                                               name: UIApplication.didEnterBackgroundNotification, object: nil)
        onStatus?(.searching)
        manager = CBCentralManager(delegate: self, queue: nil)
    }

    public func stop() {
        NotificationCenter.default.removeObserver(self)
        clearConnection()
        manager?.delegate = nil
        manager = nil
        attempted.removeAll()
    }

    @objc private func becameActive() {
        guard peripheral == nil, timer == nil else { return }
        seek()
    }

    @objc private func enteredBackground() {
        guard manager?.isScanning == true else { return }
        manager?.stopScan()
        timer?.cancel()
        timer = nil
    }

    public func reconnect(reason: String) {
        clearConnection()
        onStatus?(.failed(reason))
        guard manager?.state == .poweredOn else { return }
        schedule(after: 4) { bluetooth in
            bluetooth.seek()
        }
    }

    private func seek() {
        guard let manager, manager.state == .poweredOn, peripheral == nil else { return }
        onStatus?(.searching)
        let connected = manager.retrieveConnectedPeripherals(withServices: [Self.service])
            .filter { !attempted.contains($0.identifier) }
        let connectedBand = connected.first { $0.identifier == rememberedID }
            ?? connected.first { Self.isBand($0.name) }
        if let connectedBand {
            connect(connectedBand)
            return
        }

        if let rememberedID, !attempted.contains(rememberedID),
           let known = manager.retrievePeripherals(withIdentifiers: [rememberedID]).first {
            connect(known)
            return
        }
        if rememberedID == nil, connected.count == 1, let candidate = connected.first {
            connect(candidate)
            return
        }

        attempted.removeAll()
        guard UIApplication.shared.applicationState == .active else { return }
        manager.scanForPeripherals(withServices: nil, options: nil)
        schedule(after: 12) { $0.reconnect(reason: "Band tidak ditemukan") }
    }

    private static func isBand(_ name: String?) -> Bool {
        guard let name = name?.lowercased() else { return false }
        return name.contains("band 10")
    }

    private func connect(_ candidate: CBPeripheral) {
        guard let manager else { return }
        attempted.insert(candidate.identifier)
        manager.stopScan()
        peripheral = candidate
        candidate.delegate = self
        manager.connect(candidate, options: nil)
        // Di latar belakang permintaan sambung dibiarkan menunggu: iOS menyelesaikannya saat band kembali dekat.
        guard UIApplication.shared.applicationState == .active else { return }
        schedule(after: 12) { $0.reconnect(reason: "Band tidak menjawab") }
    }

    private func clearConnection() {
        timer?.cancel()
        timer = nil
        manager?.stopScan()
        link?.finish()
        link = nil
        writeCharacteristic = nil
        if let peripheral {
            self.peripheral = nil
            peripheral.delegate = nil
            manager?.cancelPeripheralConnection(peripheral)
        }
        onLost?()
    }

    private func schedule(after seconds: TimeInterval, _ action: @escaping (BandBluetooth) -> Void) {
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            self.timer = nil
            action(self)
        }
    }

    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central === manager else { return }
        switch central.state {
        case .poweredOn:
            attempted.removeAll()
            seek()
        case .unknown, .resetting:
            clearConnection()
            onStatus?(.searching)
        default:
            clearConnection()
            onStatus?(.failed("Bluetooth mati atau belum diizinkan"))
        }
    }

    public func centralManager(_ central: CBCentralManager, didDiscover candidate: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        guard central === manager, central.isScanning, peripheral == nil else { return }
        let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        guard candidate.identifier == rememberedID || Self.isBand(localName) || Self.isBand(candidate.name)
        else { return }
        connect(candidate)
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard central === manager, peripheral === self.peripheral else { return }
        onStatus?(.connected)
        peripheral.discoverServices([Self.service])
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard central === manager, peripheral === self.peripheral else { return }
        reconnect(reason: "Tidak bisa tersambung")
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard central === manager, peripheral === self.peripheral else { return }
        attempted.remove(peripheral.identifier)
        reconnect(reason: "Sambungan terputus")
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard peripheral === self.peripheral else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.service }) else {
            reconnect(reason: "Layanan band tidak ditemukan")
            return
        }
        peripheral.discoverCharacteristics([Self.notify, Self.write], for: service)
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard peripheral === self.peripheral, service.uuid == Self.service else { return }
        guard error == nil,
              let notify = service.characteristics?.first(where: { $0.uuid == Self.notify }),
              let write = service.characteristics?.first(where: { $0.uuid == Self.write }),
              write.properties.contains(.write) || write.properties.contains(.writeWithoutResponse) else {
            reconnect(reason: "Band ini memakai protokol lain")
            return
        }
        writeCharacteristic = write
        peripheral.setNotifyValue(true, for: notify)
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard peripheral === self.peripheral, characteristic.uuid == Self.notify else { return }
        guard error == nil, characteristic.isNotifying, let writeCharacteristic else {
            reconnect(reason: "Band menolak mengirim data")
            return
        }
        guard link == nil else { return }
        timer?.cancel()
        timer = nil
        let link = BandGATTLink(peripheral: peripheral, characteristic: writeCharacteristic)
        self.link = link
        onLink?(peripheral.identifier, link)
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === self.peripheral, characteristic.uuid == Self.notify else { return }
        if error != nil { reconnect(reason: "Gagal menerima data dari band"); return }
        if let data = characteristic.value { link?.receive(data) }
    }

    public func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === self.peripheral, characteristic === writeCharacteristic else { return }
        link?.writeCompleted(success: error == nil)
    }

    public func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        guard peripheral === self.peripheral else { return }
        link?.writeIfReady()
    }
}

@MainActor
public final class BandGATTLink: BandLink {
    private enum Failure: Error { case closed, busy, writeFailed }

    public nonisolated let maximumWriteLength: Int
    private let peripheral: CBPeripheral
    private let characteristic: CBCharacteristic
    public var writesWithResponse: Bool { writeType == .withResponse }
    // ATT limits Write Requests to MTU - 3. CoreBluetooth's without-response limit
    // reflects that payload size even when the chosen write type supports long writes.
    public var attMTUEstimate: Int { peripheral.maximumWriteValueLength(for: .withoutResponse) + 3 }
    private let writeType: CBCharacteristicWriteType
    private let stream: AsyncThrowingStream<Data, Error>
    private let continuation: AsyncThrowingStream<Data, Error>.Continuation
    private var writer: CheckedContinuation<Void, Error>?
    private var pendingData: Data?
    private var writeTimeout: Task<Void, Never>?
    private var closed = false

    init(peripheral: CBPeripheral, characteristic: CBCharacteristic) {
        self.peripheral = peripheral
        self.characteristic = characteristic
        writeType = characteristic.properties.contains(.write) ? .withResponse : .withoutResponse
        maximumWriteLength = peripheral.maximumWriteValueLength(for: writeType)
        (stream, continuation) = AsyncThrowingStream.makeStream(bufferingPolicy: .bufferingOldest(64))
    }

    public func notifications() async -> AsyncThrowingStream<Data, Error> { stream }
    public func close() async { finish() }

    func receive(_ data: Data) {
        if case .dropped = continuation.yield(data) { finish() }
    }

    public func write(_ data: Data) async throws {
        try Task.checkCancellation()
        guard !closed, peripheral.state == .connected else { throw Failure.closed }
        guard writer == nil else { throw Failure.busy }
        try await withCheckedThrowingContinuation { continuation in
            writer = continuation
            pendingData = data
            writeTimeout = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(2500))
                guard !Task.isCancelled else { return }
                self?.finish()
            }
            writeIfReady()
        }
    }

    func writeIfReady() {
        guard let data = pendingData,
              writeType == .withResponse || peripheral.canSendWriteWithoutResponse else { return }
        pendingData = nil
        peripheral.writeValue(data, for: characteristic, type: writeType)
        if writeType == .withoutResponse { writeCompleted(success: true) }
    }

    func writeCompleted(success: Bool) {
        writeTimeout?.cancel()
        writeTimeout = nil
        let writer = writer
        self.writer = nil
        if success { writer?.resume() }
        else { writer?.resume(throwing: Failure.writeFailed) }
    }

    func finish() {
        guard !closed else { return }
        closed = true
        writeTimeout?.cancel()
        writeTimeout = nil
        pendingData = nil
        writer?.resume(throwing: Failure.closed)
        writer = nil
        continuation.finish(throwing: Failure.closed)
    }
}
#endif
