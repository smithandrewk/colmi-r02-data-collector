# Implementation Roadmap

## Overview

This document provides a step-by-step implementation plan for building the Colmi R02 continuous accelerometer data collection iOS app.

**Goal**: Continuous accelerometer data streaming from ring to iPhone.

---

## Phase 1: iOS Foundation (Est: 2-3 hours)

### 1.1 Create Xcode Project
```bash
# Create new iOS app project
- Name: ColmiAccelerometer
- Interface: SwiftUI
- Language: Swift
- Minimum Deployment: iOS 15.0
```

### 1.2 Configure Project Settings
- [x] Enable Core Bluetooth framework
- [x] Add `bluetooth-central` background mode to Info.plist
- [x] Add Bluetooth usage description to Info.plist
- [x] Configure code signing

### 1.3 Create Project Structure
```
ColmiAccelerometer/
├── App/
│   ├── ColmiAccelerometerApp.swift
│   └── AppState.swift
├── BLE/
│   ├── BLEConstants.swift
│   └── BLEManager.swift
├── Models/
│   └── AccelerometerData.swift
├── Views/
│   └── MainView.swift
└── Utils/
    └── Logger.swift
```

### Success Criteria
- ✅ Project builds successfully
- ✅ App launches on physical device
- ✅ Core Bluetooth framework accessible
- ✅ Background mode configured

---

## Phase 2: BLE Foundation (Est: 3-4 hours)

### 2.1 Create BLE Constants
File: `BLE/BLEConstants.swift`

```swift
import CoreBluetooth

struct BLEConstants {
    // Service UUID
    static let ringServiceUUID = CBUUID(string: "6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E")

    // Characteristic UUIDs
    static let rxCharacteristicUUID = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    static let txCharacteristicUUID = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")

    // Device Info
    static let deviceInfoServiceUUID = CBUUID(string: "0000180A-0000-1000-8000-00805F9B34FB")
}
```

### 2.2 Create BLE Manager Skeleton
File: `BLE/BLEManager.swift`

```swift
import CoreBluetooth
import Combine

class BLEManager: NSObject, ObservableObject {
    @Published var connectionState: ConnectionState = .disconnected
    @Published var batteryLevel: Int?

    private var centralManager: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var rxCharacteristic: CBCharacteristic?
    private var txCharacteristic: CBCharacteristic?

    enum ConnectionState {
        case disconnected
        case scanning
        case connecting
        case discovering
        case ready
        case streaming
    }

    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }

    func startScanning() {
        // TODO: Implement
    }

    func stopScanning() {
        // TODO: Implement
    }

    func connect(to peripheral: CBPeripheral) {
        // TODO: Implement
    }

    func disconnect() {
        // TODO: Implement
    }
}
```

### 2.3 Implement CBCentralManagerDelegate
```swift
extension BLEManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        // Handle Bluetooth state changes
    }

    func centralManager(_ central: CBCentralManager,
                       didDiscover peripheral: CBPeripheral,
                       advertisementData: [String: Any],
                       rssi RSSI: NSNumber) {
        // Handle discovered peripherals
    }

    func centralManager(_ central: CBCentralManager,
                       didConnect peripheral: CBPeripheral) {
        // Handle successful connection
    }

    func centralManager(_ central: CBCentralManager,
                       didDisconnectPeripheral peripheral: CBPeripheral,
                       error: Error?) {
        // Handle disconnection
    }
}
```

### 2.4 Implement CBPeripheralDelegate
```swift
extension BLEManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral,
                   didDiscoverServices error: Error?) {
        // Discover characteristics
    }

    func peripheral(_ peripheral: CBPeripheral,
                   didDiscoverCharacteristicsFor service: CBService,
                   error: Error?) {
        // Subscribe to notifications
    }

    func peripheral(_ peripheral: CBPeripheral,
                   didUpdateValueFor characteristic: CBCharacteristic,
                   error: Error?) {
        // Handle incoming data
    }
}
```

### Success Criteria
- ✅ Can scan for BLE devices
- ✅ Can connect to ring
- ✅ Can discover services
- ✅ Can subscribe to TX notifications
- ✅ Can receive data notifications

---

## Phase 3: Packet Handling (Est: 2-3 hours)

### 3.1 Create Packet Utilities
File: `BLE/PacketUtilities.swift`

```swift
struct PacketUtilities {
    static func calculateChecksum(_ bytes: [UInt8]) -> UInt8 {
        let sum = bytes.prefix(15).reduce(0, +)
        return UInt8(sum % 255)
    }

    static func validateChecksum(_ packet: Data) -> Bool {
        guard packet.count == 16 else { return false }
        let bytes = [UInt8](packet)
        let expectedChecksum = calculateChecksum(bytes)
        return bytes[15] == expectedChecksum
    }

    static func buildPacket(command: UInt8, payload: [UInt8] = []) -> Data {
        var packet = [UInt8](repeating: 0, count: 16)
        packet[0] = command

        let payloadSize = min(payload.count, 14)
        if payloadSize > 0 {
            packet[1...payloadSize] = payload[0..<payloadSize]
        }

        packet[15] = calculateChecksum(packet)
        return Data(packet)
    }
}
```

### 3.2 Create Command Builders
File: `BLE/Commands.swift`

```swift
struct RingCommands {
    static func batteryQuery() -> Data {
        return PacketUtilities.buildPacket(command: 0x03)
    }

    static func setTime(_ date: Date = Date()) -> Data {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)

        var payload = [UInt8]()
        // Year (little endian)
        let year = UInt16(components.year ?? 2025)
        payload.append(UInt8(year & 0xFF))
        payload.append(UInt8(year >> 8))
        payload.append(UInt8(components.month ?? 1))
        payload.append(UInt8(components.day ?? 1))
        payload.append(UInt8(components.hour ?? 0))
        payload.append(UInt8(components.minute ?? 0))
        payload.append(UInt8(components.second ?? 0))

        return PacketUtilities.buildPacket(command: 0x08, payload: payload)
    }

    // TODO: Add accelerometer enable/disable commands
    // Command IDs need to be discovered through testing
}
```

### Success Criteria
- ✅ Can build valid command packets
- ✅ Checksum calculation works correctly
- ✅ Checksum validation works correctly
- ✅ Can send commands to ring

---

## Phase 4: Data Collection (Est: 4-5 hours)

### 4.1 Create Data Model
File: `Models/AccelerometerData.swift`

```swift
import Foundation

struct AccelerometerReading: Codable {
    let timestamp: Date
    let unixMs: Int64
    let accX: Int16
    let accY: Int16
    let accZ: Int16
    let quality: DataQuality

    enum DataQuality: String, Codable {
        case good
        case interpolated
        case suspect
    }

    init(accX: Int16, accY: Int16, accZ: Int16, quality: DataQuality = .good) {
        self.timestamp = Date()
        self.unixMs = Int64(timestamp.timeIntervalSince1970 * 1000)
        self.accX = accX
        self.accY = accY
        self.accZ = accZ
        self.quality = quality
    }
}
```

### 4.2 Create Data Parser
File: `BLE/DataParser.swift`

```swift
struct DataParser {
    static func parseAccelerometerData(_ data: Data) -> AccelerometerReading? {
        guard data.count == 16 else { return nil }
        guard PacketUtilities.validateChecksum(data) else { return nil }

        let bytes = [UInt8](data)

        // TODO: Determine exact packet format through testing
        // This is a placeholder based on research

        // Assuming bytes 1-2 = accX, 3-4 = accY, 5-6 = accZ (little endian)
        let accX = Int16(bytes[1]) | (Int16(bytes[2]) << 8)
        let accY = Int16(bytes[3]) | (Int16(bytes[4]) << 8)
        let accZ = Int16(bytes[5]) | (Int16(bytes[6]) << 8)

        return AccelerometerReading(accX: accX, accY: accY, accZ: accZ)
    }
}
```

### 4.3 Implement Streaming in BLE Manager
```swift
// In BLEManager class
private var dataCallback: ((AccelerometerReading) -> Void)?

func startStreaming(onData: @escaping (AccelerometerReading) -> Void) {
    self.dataCallback = onData

    // TODO: Send enable streaming command
    // Command ID needs to be discovered
}

func stopStreaming() {
    self.dataCallback = nil

    // TODO: Send disable streaming command
}

// In CBPeripheralDelegate
func peripheral(_ peripheral: CBPeripheral,
               didUpdateValueFor characteristic: CBCharacteristic,
               error: Error?) {
    guard characteristic.uuid == BLEConstants.txCharacteristicUUID,
          let data = characteristic.value else { return }

    if let reading = DataParser.parseAccelerometerData(data) {
        dataCallback?(reading)
    }
}
```

### Success Criteria
- ✅ Can parse accelerometer data packets
- ✅ Data validation works
- ✅ Callback mechanism functional
- ✅ Real-time data flow working

---

## Phase 5: Storage (Est: 3-4 hours)

### 5.1 Create Storage Manager
File: `Storage/StorageManager.swift`

```swift
import Foundation

class StorageManager {
    static let shared = StorageManager()

    private let fileManager = FileManager.default
    private var currentSessionFile: URL?
    private var writeBuffer: [AccelerometerReading] = []
    private let bufferSize = 100

    private init() {
        setupDirectories()
    }

    func startNewSession() -> URL {
        let timestamp = ISO8601DateFormatter().string(from: Date())
            .replacingOccurrences(of: ":", with: "")
        let filename = "session_\(timestamp).csv"

        let url = documentsDirectory
            .appendingPathComponent("ColmiAccelerometer/active")
            .appendingPathComponent(filename)

        createCSVHeader(at: url)
        currentSessionFile = url
        return url
    }

    func append(_ reading: AccelerometerReading) {
        writeBuffer.append(reading)

        if writeBuffer.count >= bufferSize {
            flush()
        }
    }

    func flush() {
        guard !writeBuffer.isEmpty,
              let fileURL = currentSessionFile else { return }

        let csvLines = writeBuffer.map { reading in
            "\(reading.timestamp.ISO8601Format()),\(reading.unixMs),\(reading.accX),\(reading.accY),\(reading.accZ),\(reading.quality.rawValue)"
        }.joined(separator: "\n")

        do {
            let handle = try FileHandle(forWritingTo: fileURL)
            handle.seekToEndOfFile()
            handle.write((csvLines + "\n").data(using: .utf8)!)
            handle.closeFile()
            writeBuffer.removeAll()
        } catch {
            print("Failed to write data: \(error)")
        }
    }

    private func createCSVHeader(at url: URL) {
        let header = "timestamp,unix_ms,accX,accY,accZ,quality\n"
        try? header.data(using: .utf8)?.write(to: url)
    }

    private var documentsDirectory: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private func setupDirectories() {
        // Create directory structure
    }
}
```

### 5.2 Integrate Storage with BLE
```swift
// In main app or view model
bleManager.startStreaming { reading in
    StorageManager.shared.append(reading)
}
```

### Success Criteria
- ✅ Can create CSV files
- ✅ Can write data to files
- ✅ Buffering works correctly
- ✅ No data loss during writes
- ✅ File format is valid CSV

---

## Phase 6: Reconnection Logic (Est: 3-4 hours)

### 6.1 Create Reconnection Manager
File: `Services/ReconnectionManager.swift`

```swift
import Foundation

class ReconnectionManager {
    private var reconnectionTimer: Timer?
    private var currentDelay: TimeInterval = 1.0
    private let maxDelay: TimeInterval = 30.0
    private let backoffFactor: Double = 2.0

    var onReconnect: (() -> Void)?

    func scheduleReconnection() {
        cancelReconnection()

        reconnectionTimer = Timer.scheduledTimer(withTimeInterval: currentDelay, repeats: false) { [weak self] _ in
            self?.onReconnect?()
            self?.increaseDelay()
        }
    }

    func cancelReconnection() {
        reconnectionTimer?.invalidate()
        reconnectionTimer = nil
    }

    func reset() {
        currentDelay = 1.0
        cancelReconnection()
    }

    private func increaseDelay() {
        currentDelay = min(currentDelay * backoffFactor, maxDelay)
    }
}
```

### 6.2 Integrate with BLE Manager
```swift
// In BLEManager
private let reconnectionManager = ReconnectionManager()

init() {
    super.init()
    centralManager = CBCentralManager(delegate: self, queue: nil)
    reconnectionManager.onReconnect = { [weak self] in
        self?.startScanning()
    }
}

func centralManager(_ central: CBCentralManager,
                   didDisconnectPeripheral peripheral: CBPeripheral,
                   error: Error?) {
    connectionState = .disconnected
    reconnectionManager.scheduleReconnection()
}

func centralManager(_ central: CBCentralManager,
                   didConnect peripheral: CBPeripheral) {
    reconnectionManager.reset()
    // ... rest of connection logic
}
```

### Success Criteria
- ✅ Auto-reconnection works
- ✅ Exponential backoff implemented
- ✅ Can reconnect after range issues
- ✅ Can reconnect after Bluetooth toggle

---

## Phase 7: User Interface (Est: 4-5 hours)

### 7.1 Create Main View
File: `Views/MainView.swift`

```swift
import SwiftUI

struct MainView: View {
    @StateObject private var bleManager = BLEManager()
    @State private var isCollecting = false
    @State private var sampleCount = 0
    @State private var sessionStart: Date?

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Connection Status
                ConnectionStatusCard(bleManager: bleManager)

                // Collection Status
                CollectionStatusCard(
                    isCollecting: isCollecting,
                    sampleCount: sampleCount,
                    sessionStart: sessionStart
                )

                // Control Buttons
                HStack {
                    if isCollecting {
                        Button("Stop Collection") {
                            stopCollection()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                    } else {
                        Button("Start Collection") {
                            startCollection()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(bleManager.connectionState != .ready)
                    }
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Colmi Accelerometer")
        }
    }

    private func startCollection() {
        sessionStart = Date()
        sampleCount = 0
        StorageManager.shared.startNewSession()

        bleManager.startStreaming { reading in
            StorageManager.shared.append(reading)
            sampleCount += 1
        }

        isCollecting = true
    }

    private func stopCollection() {
        bleManager.stopStreaming()
        StorageManager.shared.flush()
        isCollecting = false
    }
}
```

### Success Criteria
- ✅ UI displays connection status
- ✅ Can start/stop collection
- ✅ Shows real-time sample count
- ✅ Shows session duration
- ✅ Responsive and smooth

---

## Phase 8: Background Execution (Est: 2-3 hours)

### 8.1 Configure Background Modes
Already done in Phase 1, but verify:
- `bluetooth-central` in UIBackgroundModes
- Proper handling of app lifecycle

### 8.2 Implement State Preservation
```swift
// In SceneDelegate or App
func sceneDidEnterBackground(_ scene: UIScene) {
    // Flush any pending data
    StorageManager.shared.flush()

    // Save state
    UserDefaults.standard.set(isCollecting, forKey: "isCollecting")
}

func sceneWillEnterForeground(_ scene: UIScene) {
    // Restore state
    let wasCollecting = UserDefaults.standard.bool(forKey: "isCollecting")
    if wasCollecting && bleManager.connectionState == .ready {
        startCollection()
    }
}
```

### Success Criteria
- ✅ App continues collecting when backgrounded
- ✅ No data loss when backgrounded
- ✅ Properly handles termination
- ✅ Restores state on launch

---

## Phase 9: Testing & Validation (Est: 8+ hours)

### 9.1 Unit Tests
- Checksum calculation
- Packet building
- Data parsing
- Storage operations

### 9.2 Integration Tests
- End-to-end data flow
- Reconnection scenarios
- Background operation
- File I/O

### 9.3 Real-World Testing
```
Test Plan:
1. Connection stability test (8 hours)
2. Range test (walk away/return)
3. Background test (lock screen, switch apps)
4. Battery drain test
5. Data integrity validation
6. Stress test (24+ hours)
```

### Success Criteria
- ✅ 99%+ uptime over 8 hours
- ✅ <0.1% data loss
- ✅ Successful reconnection
- ✅ Background operation works
- ✅ Acceptable battery impact

---

## Phase 10: Polish & Documentation (Est: 2-3 hours)

### 10.1 User Documentation
- Usage guide
- Troubleshooting
- FAQ

### 10.2 Code Documentation
- Inline comments
- API documentation
- Architecture updates

### 10.3 Final Testing
- Complete test suite
- User acceptance testing

---

## Critical Path Items

These items MUST be determined through hardware testing:

1. **Accelerometer Enable Command**
   - Command ID: TBD
   - Payload format: TBD
   - Test: Send various command IDs and monitor TX notifications

2. **Accelerometer Data Packet Format**
   - Exact byte layout: TBD
   - Test: Capture multiple packets and analyze patterns

3. **Streaming Behavior**
   - Does it need keep-alive? TBD
   - What starts/stops streaming? TBD
   - Test: Monitor long-duration behavior

4. **Data Range & Units**
   - Actual accelerometer range: TBD
   - Units (g-forces vs raw ADC): TBD
   - Test: Perform known movements and analyze values

---

## Estimated Total Time

- **Phase 1-3**: 8-10 hours (Foundation)
- **Phase 4-6**: 10-13 hours (Core Features)
- **Phase 7-8**: 6-8 hours (UX & Background)
- **Phase 9**: 8+ hours (Testing)
- **Phase 10**: 2-3 hours (Polish)

**Total**: 34-42 hours of focused development

---

## Next Immediate Steps

1. Open Xcode and create new project
2. Configure project settings (Phase 1.2)
3. Create file structure (Phase 1.3)
4. Implement BLE constants (Phase 2.1)
5. Begin BLE Manager skeleton (Phase 2.2)

---

## Notes

- Keep hardware nearby for testing
- Document any deviations from plan
- Update LESSONS_LEARNED.md as you go
- Commit frequently to git
- Test on real device only (BLE requires physical device)

---

**Ready to begin implementation!**
