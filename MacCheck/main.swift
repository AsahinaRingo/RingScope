import Foundation
import CoreBluetooth

let ringService = CBUUID(string: RingID.service)
let scanOnly = CommandLine.arguments.contains("--scan")
func report(_ message: String) {
    print(message)
    fflush(stdout)
}

final class Check: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    private var manager: CBCentralManager!
    private var discovered = Set<UUID>()
    private var rings = [UUID: CBPeripheral]()
    private var target: CBPeripheral?
    private var servicesLeft = 0
    private var readsLeft = 0
    private var ending = false
    private var timer: Timer?
    private var hadError = false
    private var queryQueue = RingQuery.allCases
    private var tx: CBCharacteristic?
    private var rx: CBCharacteristic?
    private var querying = false

    func start() {
        report("Waiting for Bluetooth access…")
        deadline(120) { self.finish("Bluetooth access timed out.") }
        manager = CBCentralManager(delegate: self, queue: .main)
    }

    func deadline(_ seconds: Double, _ block: @escaping () -> Void) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in block() }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            report("Scanning for an Oura ring…")
            central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
            deadline(25) { self.selectRing() }
        case .unauthorized: finish("Allow Oura Check in System Settings → Privacy & Security → Bluetooth.")
        case .poweredOff: finish("Bluetooth is off.")
        case .unsupported: finish("Bluetooth LE is unavailable.")
        default: break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData ad: [String: Any], rssi: NSNumber) {
        let first = discovered.insert(p.identifier).inserted
        let name = (ad[CBAdvertisementDataLocalNameKey] as? String) ?? p.name ?? ""
        let services = ad[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let oura = services.contains(ringService)
        let manufacturer = (ad[CBAdvertisementDataManufacturerDataKey] as? Data)?.prefix(2) == Data([0xb2, 0x02])
        guard oura || manufacturer || name.lowercased().hasPrefix("oura") else { return }
        let connectable = (ad[CBAdvertisementDataIsConnectable] as? NSNumber)?.boolValue
        // CoreBluetooth reports 127 when the signal strength is unavailable.
        let valid = oura && connectable != false && rssi.intValue < 0
        if first || (valid && rings[p.identifier] == nil) {
            let label = name.range(of: #"^Oura Ring (?:Gen)?[0-9]"#, options: [.regularExpression,.caseInsensitive])
                .map { String(name[$0]) } ?? "Oura device"
            let signal = rssi.intValue < 0 ? "\(rssi) dBm" : "waiting for signal"
            report("\(label) • \(signal) • ring service \(oura) • connectable \(connectable != false)")
        }
        guard valid, rings[p.identifier] == nil else { return }
        rings[p.identifier] = p
        if rings.count == 1 { deadline(5) { self.selectRing() } }
    }

    func selectRing() {
        manager.stopScan()
        report("Saw \(discovered.count) BLE devices, \(rings.count) connectable Oura ring(s).")
        guard rings.count == 1, let ring = rings.values.first else {
            return finish(rings.isEmpty ? "No connectable ring found." : "Multiple rings in range. Move away from other rings and retry.")
        }
        if scanOnly { return finish("OK Found a ring. Scan only.") }
        target = ring
        ring.delegate = self
        report("Connecting…")
        manager.connect(ring)
        deadline(15) { self.finish("Connection timed out.") }
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        report("Connected. Checking GATT services…")
        p.discoverServices(nil)
        deadline(40) { self.finish("Service inspection timed out.") }
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        finish("Connection failed. \(error?.localizedDescription ?? "")")
    }
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        if !ending { report("Link closed during inspection. \(error?.localizedDescription ?? "")") }
        else { report("Disconnected.") }
        exit(0)
    }
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = p.services, !services.isEmpty else {
            return finish("Service discovery failed. \(error?.localizedDescription ?? "")")
        }
        servicesLeft = services.count
        for service in services {
            report("Service \(service.uuid.uuidString)")
            p.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error { report(error.localizedDescription); hadError = true }
        for c in service.characteristics ?? [] {
            if service.uuid == ringService {
                if c.uuid.uuidString == RingID.request && c.properties.contains(.write) { tx = c }
                if c.uuid.uuidString == RingID.response && c.properties.contains(.notify) { rx = c }
            }
            let flags: [(CBCharacteristicProperties,String)] = [(.read,"read"),(.notify,"notify"),(.indicate,"indicate"),(.write,"write"),(.writeWithoutResponse,"writeNoResponse")]
            let properties = flags.compactMap { c.properties.contains($0.0) ? $0.1 : nil }.joined(separator: ", ")
            report("  \(service.uuid.uuidString) / \(c.uuid.uuidString) [\(properties)]")
            if c.properties.contains(.read) && ((service.uuid.uuidString == "180F" && c.uuid.uuidString == "2A19") ||
                (service.uuid.uuidString == "180A" && ["2A24", "2A26", "2A29"].contains(c.uuid.uuidString))) {
                readsLeft += 1
                p.readValue(for: c)
            }
        }
        servicesLeft -= 1
        checkDone()
    }
    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        if c === rx {
            if let error { return finish(error.localizedDescription) }
            guard querying, let query = queryQueue.first, let data = c.value, let result = query.parse(data) else { return }
            report("\(query.rawValue) • \(result.description)")
            queryQueue.removeFirst()
            nextQuery()
            return
        }
        if let data = c.value, error == nil {
            if c.uuid.uuidString == "2A19", let level = data.first { report("Battery \(level)%") }
            else { report("\(c.uuid.uuidString) \(String(decoding: data, as: UTF8.self))") }
        } else { report("Optional read unavailable. \(error?.localizedDescription ?? "")") }
        readsLeft -= 1
        checkDone()
    }
    func checkDone() {
        guard servicesLeft == 0, readsLeft == 0 else { return }
        if hadError { return finish("Incomplete service discovery.") }
        guard CommandLine.arguments.contains("--status") else { return finish("OK Bluetooth service discovery complete.") }
        guard let rx, tx != nil else { return finish("Ring status service unavailable.") }
        report("Enabling replies…")
        target?.setNotifyValue(true, for: rx)
        deadline(25) { self.finish("Timed out waiting for notifications.") }
    }

    func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        guard c === rx, !ending else { return }
        guard error == nil, c.isNotifying else { return finish(error?.localizedDescription ?? "Replies unavailable.") }
        querying = true
        nextQuery()
    }

    func nextQuery() {
        guard let query = queryQueue.first, let tx else { return finish("OK Status check complete.") }
        target?.writeValue(query.request, for: tx, type: .withResponse)
        deadline(8) { self.finish("No reply for \(query.rawValue).") }
    }

    func peripheral(_ p: CBPeripheral, didWriteValueFor c: CBCharacteristic, error: Error?) {
        if let error { finish(error.localizedDescription) }
    }
    func finish(_ message: String) {
        guard !ending else { return }
        ending = true
        report(message)
        if let target {
            manager.cancelPeripheralConnection(target)
            deadline(2) { exit(0) }
        } else { exit(0) }
    }
}

let check = Check()
check.start()
RunLoop.main.run()
