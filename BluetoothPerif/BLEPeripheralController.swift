import CoreBluetooth
import UIKit

final class BLEPeripheralController: NSObject, ObservableObject {
    static let shared = BLEPeripheralController()

    @Published private(set) var bluetoothStateDescription = "Unknown"
    @Published private(set) var isAdvertising = false
    @Published private(set) var lastWriteHex = "-"
    @Published private(set) var restoreEvents: [String] = []

    private static let serviceUUID = CBUUID(string: "7F12A8F1-07F1-4B89-8655-7C3B8DF10A01")
    private static let characteristicUUID = CBUUID(string: "7F12A8F1-07F1-4B89-8655-7C3B8DF10A02")

    private let restoreIdentifier = "com.example.BluetoothPerif.peripheral.restore"
    private let bleQueue = DispatchQueue(label: "com.example.BluetoothPerif.ble.queue")

    private var peripheralManager: CBPeripheralManager?
    private var mutableCharacteristic: CBMutableCharacteristic?
    private var isServiceAdded = false
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    private override init() {
        super.init()
    }

    func start() {
        if peripheralManager != nil {
            restartAdvertising()
            return
        }

        let options: [String: Any] = [
            CBPeripheralManagerOptionRestoreIdentifierKey: restoreIdentifier,
            CBPeripheralManagerOptionShowPowerAlertKey: true
        ]

        peripheralManager = CBPeripheralManager(delegate: self, queue: bleQueue, options: options)
    }

    func restartAdvertising() {
        bleQueue.async { [weak self] in
            guard let self, let manager = self.peripheralManager else { return }
            guard manager.state == .poweredOn else { return }

            if manager.isAdvertising {
                manager.stopAdvertising()
            }
            manager.startAdvertising(self.advertisingData())
        }
    }

    func stopAdvertising() {
        bleQueue.async { [weak self] in
            guard let self, let manager = self.peripheralManager else { return }
            if manager.isAdvertising {
                manager.stopAdvertising()
            }
            DispatchQueue.main.async {
                self.isAdvertising = false
            }
        }
    }

    func handleDidEnterBackground() {
        beginShortBackgroundTask()
        restartAdvertising()
    }

    func handleWillEnterForeground() {
        endShortBackgroundTaskIfNeeded()
        restartAdvertising()
    }

    private func configureServiceIfNeeded() {
        guard let manager = peripheralManager else { return }

        if isServiceAdded {
            return
        }

        let characteristic = CBMutableCharacteristic(
            type: Self.characteristicUUID,
            properties: [.read, .write, .notify],
            value: nil,
            permissions: [.readable, .writeable]
        )

        let service = CBMutableService(type: Self.serviceUUID, primary: true)
        service.characteristics = [characteristic]

        mutableCharacteristic = characteristic
        isServiceAdded = true
        manager.add(service)
    }

    private func advertisingData() -> [String: Any] {
        [
            CBAdvertisementDataServiceUUIDsKey: [Self.serviceUUID],
            CBAdvertisementDataLocalNameKey: "BluetoothPerif"
        ]
    }

    private func beginShortBackgroundTask() {
        guard backgroundTask == .invalid else { return }

        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "BLEPeripheralTransition") { [weak self] in
            DispatchQueue.main.async {
                self?.endShortBackgroundTaskIfNeeded()
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 25) { [weak self] in
            self?.endShortBackgroundTaskIfNeeded()
        }
    }

    private func endShortBackgroundTaskIfNeeded() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func setBluetoothState(_ state: CBManagerState) {
        let description: String

        switch state {
        case .unknown:
            description = "unknown"
        case .resetting:
            description = "resetting"
        case .unsupported:
            description = "unsupported"
        case .unauthorized:
            description = "unauthorized"
        case .poweredOff:
            description = "poweredOff"
        case .poweredOn:
            description = "poweredOn"
        @unknown default:
            description = "@unknown"
        }

        bluetoothStateDescription = description
    }

    private func appendRestoreEvent(_ event: String) {
        restoreEvents.insert(event, at: 0)
        if restoreEvents.count > 12 {
            restoreEvents = Array(restoreEvents.prefix(12))
        }
    }

    private func dataToHex(_ data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

extension BLEPeripheralController: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        DispatchQueue.main.async {
            self.setBluetoothState(peripheral.state)
        }

        guard peripheral.state == .poweredOn else {
            if peripheral.state == .resetting {
                mutableCharacteristic = nil
                isServiceAdded = false
            }
            DispatchQueue.main.async {
                self.isAdvertising = false
            }
            return
        }

        configureServiceIfNeeded()
        peripheral.startAdvertising(advertisingData())
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, willRestoreState dict: [String: Any]) {
        if let restoredServices = dict[CBPeripheralManagerRestoredStateServicesKey] as? [CBService],
           let matchingService = restoredServices.first(where: { $0.uuid == Self.serviceUUID }),
           let restoredCharacteristic = matchingService.characteristics?.first(where: { $0.uuid == Self.characteristicUUID }) as? CBMutableCharacteristic {
            mutableCharacteristic = restoredCharacteristic
            isServiceAdded = true
        }

        let wasAdvertising = dict[CBPeripheralManagerRestoredStateAdvertisementDataKey] != nil

        DispatchQueue.main.async {
            self.appendRestoreEvent("State restored; advertising=\(wasAdvertising)")
        }

        if peripheral.state == .poweredOn && !peripheral.isAdvertising {
            peripheral.startAdvertising(advertisingData())
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: (any Error)?) {
        guard service.uuid == Self.serviceUUID else { return }
        guard error == nil else {
            isServiceAdded = false
            mutableCharacteristic = nil
            DispatchQueue.main.async {
                self.appendRestoreEvent("Service add error: \(error!.localizedDescription)")
            }
            return
        }

        if peripheral.state == .poweredOn && !peripheral.isAdvertising {
            peripheral.startAdvertising(advertisingData())
        }
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: (any Error)?) {
        DispatchQueue.main.async {
            self.isAdvertising = error == nil && peripheral.isAdvertising
            if let error {
                self.appendRestoreEvent("Advertising error: \(error.localizedDescription)")
            }
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        guard request.characteristic.uuid == Self.characteristicUUID else {
            peripheral.respond(to: request, withResult: .attributeNotFound)
            return
        }

        let value = Data([0x4F, 0x4B]) // "OK"
        request.value = value
        peripheral.respond(to: request, withResult: .success)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        guard !requests.isEmpty else { return }

        for request in requests {
            guard request.characteristic.uuid == Self.characteristicUUID else {
                peripheral.respond(to: request, withResult: .attributeNotFound)
                continue
            }

            guard let value = request.value else {
                peripheral.respond(to: request, withResult: .invalidAttributeValueLength)
                continue
            }

            DispatchQueue.main.async {
                self.lastWriteHex = self.dataToHex(value)
                self.appendRestoreEvent("Write: \(self.lastWriteHex)")
            }

            mutableCharacteristic?.value = value
            peripheral.respond(to: request, withResult: .success)
        }
    }
}
