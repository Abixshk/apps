import Foundation
import CoreBluetooth
import Combine
final class MiniMapBridge: NSObject, ObservableObject {
    private let serviceUUID = CBUUID(string: "0000FFF0-0000-1000-8000-00805F9B34FB")

    private let commandUUID = CBUUID(string: "0000FFF2-0000-1000-8000-00805F9B34FB")
    private let notifyUUID = CBUUID(string: "0000FFF1-0000-1000-8000-00805F9B34FB")

    private let shellWriteUUID = CBUUID(string: "77D4FF01-2FE2-2334-0D35-9CCD078F529C")
    private let shellNotifyUUID = CBUUID(string: "77D4FF02-2FE2-2334-0D35-9CCD078F529C")

    private let dataNotifyUUID = CBUUID(string: "02F00000-0000-0000-0000-00000000FFE2")

    @Published private(set) var status = "Starting Bluetooth..."
    
    private var central: CBCentralManager!
    private var watch: CBPeripheral?

    private var characteristics: [CBUUID: CBCharacteristic] = [:]
    private var channelKey: Data?
    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    private func findWatch() {
        guard central.state == .poweredOn else { return }

        status = "Looking for CMF Watch..."

        let connected = central.retrieveConnectedPeripherals(
            withServices: [serviceUUID]
        )

        if let peripheral = connected.first {
            connect(peripheral)
        } else {
            central.scanForPeripherals(
                withServices: [serviceUUID],
                options: nil
            )
        }
    }

    private func connect(_ peripheral: CBPeripheral) {
        central.stopScan()
        watch = peripheral
        watch?.delegate = self
        status = "Connecting to watch..."
        central.connect(peripheral, options: nil)
    }
}

extension MiniMapBridge: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            findWatch()
        } else {
            status = "Bluetooth unavailable"
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        connect(peripheral)
    }
    
    func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        status = "Connected. Discovering services..."
        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        status = "Connection failed"
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        characteristics.removeAll()
        status = "Disconnected"
    }
}

extension MiniMapBridge: CBPeripheralDelegate {
    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverServices error: Error?
    ) {
        guard error == nil,
              let service = peripheral.services?.first(where: {
                  $0.uuid == serviceUUID
              }) else {
            status = "CMF service not found"
            return
        }

        peripheral.discoverCharacteristics(
            [commandUUID, notifyUUID, shellWriteUUID,
             shellNotifyUUID, dataNotifyUUID],
            for: service
        )
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard error == nil else {
            status = "Characteristic discovery failed"
            return
        }

        for characteristic in service.characteristics ?? [] {
            characteristics[characteristic.uuid] = characteristic

            if characteristic.uuid == notifyUUID ||
               characteristic.uuid == shellNotifyUUID ||
               characteristic.uuid == dataNotifyUUID {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }

        status = "Bluetooth characteristics discovered"
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, let data = characteristic.value else {
            return
        }

        print("Received BLE data: \(data.count) bytes")
    }
}
