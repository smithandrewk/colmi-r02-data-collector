//
//  BLEManager.swift
//  colmi-app
//
//  BLE Manager for Colmi R02 ring communication
//

import CoreBluetooth
import Combine
import Foundation

/// Manages Bluetooth Low Energy communication with Colmi R02 ring
class BLEManager: NSObject, ObservableObject {

    // MARK: - Published Properties

    /// Current connection state
    @Published var connectionState: ConnectionState = .disconnected

    /// Discovered peripherals (rings) with RSSI
    @Published var discoveredRings: [(peripheral: CBPeripheral, rssi: Int)] = []

    /// Battery level (0-100%)
    @Published var batteryLevel: Int?

    /// RSSI (signal strength) for connected device
    @Published var rssi: Int?

    /// Firmware version string
    @Published var firmwareVersion: String?

    /// Device info string
    @Published var deviceInfo: String?

    /// Last received data (for debugging)
    @Published var lastReceivedData: String = ""

    /// Log messages
    @Published var logMessages: [String] = []

    /// Streaming statistics
    @Published var isStreaming: Bool = false
    @Published var packetCount: Int = 0
    @Published var samplesPerSecond: Double = 0

    /// Recent readings for visualization (keep last 60 seconds)
    @Published var recentReadings: [AccelerometerReading] = []
    private let maxReadings = 60

    /// Parameter sweep results
    @Published var sweepResults: [SweepResult] = []
    @Published var isSweeping: Bool = false

    private var streamingStartTime: Date?

    // MARK: - Sweep Result

    struct SweepResult: Identifiable {
        let id = UUID()
        let configName: String
        let payload: [UInt8]
        let averageHz: Double
        let averageIntervalMs: Double
        let packetCount: Int
        let success: Bool

        var description: String {
            "\(configName): \(String(format: "%.2f", averageHz)) Hz (\(String(format: "%.0f", averageIntervalMs))ms) - \(packetCount) packets"
        }
    }

    // MARK: - Connection States

    enum ConnectionState: Equatable {
        case poweredOff
        case disconnected
        case scanning
        case connecting
        case connected
        case discovering
        case ready
        case error(String)

        var description: String {
            switch self {
            case .poweredOff: return "Bluetooth Off"
            case .disconnected: return "Disconnected"
            case .scanning: return "Scanning..."
            case .connecting: return "Connecting..."
            case .connected: return "Connected"
            case .discovering: return "Discovering Services..."
            case .ready: return "Ready"
            case .error(let msg): return "Error: \(msg)"
            }
        }
    }

    // MARK: - Private Properties

    private var centralManager: CBCentralManager!
    private var connectedPeripheral: CBPeripheral?
    private var rxCharacteristic: CBCharacteristic?
    private var txCharacteristic: CBCharacteristic?

    // Auto-reconnection
    private var shouldAutoReconnect = false
    private var lastConnectedPeripheral: CBPeripheral?
    private var reconnectionAttempts = 0
    private let maxReconnectionAttempts = 5
    private var reconnectionTimer: Timer?

    // Scan mode
    private var isScanningAll = false

    // Callbacks for data
    var onAccelerometerData: ((AccelerometerReading) -> Void)?

    // MARK: - Initialization

    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
        log("BLEManager initialized")
    }

    // MARK: - Public Methods

    /// Start scanning for Colmi R02 rings
    /// - Parameter scanAll: If true, scans for ALL BLE devices (debug mode)
    func startScanning(scanAll: Bool = false) {
        guard centralManager.state == .poweredOn else {
            log("Cannot scan: Bluetooth not powered on")
            return
        }

        isScanningAll = scanAll

        if scanAll {
            log("🔍 Starting scan for ALL BLE devices (debug mode)...")
        } else {
            log("🔍 Starting scan for Colmi R02 rings (name: R02_*)...")
        }

        discoveredRings.removeAll()
        connectionState = .scanning

        // Scan for all devices (filter by name in didDiscover callback)
        // R02 rings don't advertise the service UUID, so we can't filter by service
        centralManager.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )

        // Stop scanning after timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + BLEConstants.scanTimeout) { [weak self] in
            if self?.connectionState == .scanning {
                self?.stopScanning()
            }
        }
    }

    /// Stop scanning for devices
    func stopScanning() {
        guard connectionState == .scanning else { return }
        centralManager.stopScan()
        connectionState = .disconnected
        log("Scan stopped. Found \(discoveredRings.count) ring(s)")
    }

    /// Connect to a specific peripheral
    func connect(to peripheral: CBPeripheral, enableAutoReconnect: Bool = true) {
        log("Attempting to connect to \(peripheral.name ?? "Unknown")")
        connectionState = .connecting
        connectedPeripheral = peripheral
        lastConnectedPeripheral = peripheral
        shouldAutoReconnect = enableAutoReconnect
        reconnectionAttempts = 0
        peripheral.delegate = self
        centralManager.connect(peripheral, options: nil)
    }

    /// Disconnect from current peripheral
    func disconnect() {
        guard let peripheral = connectedPeripheral else { return }
        log("Disconnecting from \(peripheral.name ?? "Unknown")")

        // Disable auto-reconnect when user manually disconnects
        shouldAutoReconnect = false
        reconnectionTimer?.invalidate()
        reconnectionTimer = nil

        centralManager.cancelPeripheralConnection(peripheral)
    }

    // MARK: - Auto-Reconnection

    /// Enable auto-reconnection feature
    func enableAutoReconnect() {
        shouldAutoReconnect = true
        log("🔄 Auto-reconnection enabled")
    }

    /// Disable auto-reconnection feature
    func disableAutoReconnect() {
        shouldAutoReconnect = false
        reconnectionTimer?.invalidate()
        reconnectionTimer = nil
        log("🔄 Auto-reconnection disabled")
    }

    /// Attempt to reconnect to last known peripheral
    private func attemptReconnection() {
        guard shouldAutoReconnect,
              let peripheral = lastConnectedPeripheral,
              reconnectionAttempts < maxReconnectionAttempts else {
            if reconnectionAttempts >= maxReconnectionAttempts {
                log("❌ Max reconnection attempts reached (\(maxReconnectionAttempts))")
                shouldAutoReconnect = false
            }
            return
        }

        reconnectionAttempts += 1
        let delay = min(Double(reconnectionAttempts) * 2.0, 10.0) // Exponential backoff, max 10s

        log("🔄 Reconnection attempt \(reconnectionAttempts)/\(maxReconnectionAttempts) in \(Int(delay))s...")

        reconnectionTimer?.invalidate()
        reconnectionTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.log("🔄 Attempting to reconnect to \(peripheral.name ?? "Unknown")...")
            self.centralManager.connect(peripheral, options: nil)
        }
    }

    /// Reset reconnection state (call on successful connection)
    private func resetReconnectionState() {
        reconnectionAttempts = 0
        reconnectionTimer?.invalidate()
        reconnectionTimer = nil
    }

    /// Computed property for connection status
    var isConnected: Bool {
        return connectionState == .ready || connectionState == .connected
    }

    /// Computed property for connected device
    var connectedDevice: CBPeripheral? {
        return isConnected ? connectedPeripheral : nil
    }

    // MARK: - Command Methods

    /// Query battery level from ring
    func queryBattery() {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot query battery: not ready")
            return
        }

        let packet = PacketUtilities.buildPacket(command: BLEConstants.batteryQueryCommand)
        log("Sending battery query command: \(packet.hexString)")
        peripheral.writeValue(packet, for: rx, type: .withResponse)
    }

    /// Query firmware version from ring
    func queryFirmwareVersion() {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot query firmware version: not ready")
            return
        }

        let packet = PacketUtilities.buildPacket(command: BLEConstants.firmwareVersionCommand)
        log("🔍 Querying firmware version: \(packet.hexString)")
        peripheral.writeValue(packet, for: rx, type: .withResponse)
    }

    /// Query device info from ring
    func queryDeviceInfo() {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot query device info: not ready")
            return
        }

        let packet = PacketUtilities.buildPacket(command: BLEConstants.deviceInfoCommand)
        log("🔍 Querying device info: \(packet.hexString)")
        peripheral.writeValue(packet, for: rx, type: .withResponse)
    }

    /// Set ring time to current time
    func setTime() {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot set time: not ready")
            return
        }

        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)

        var payload = [UInt8]()
        let year = UInt16(components.year ?? 2025)
        payload.append(UInt8(year & 0xFF))
        payload.append(UInt8(year >> 8))
        payload.append(UInt8(components.month ?? 1))
        payload.append(UInt8(components.day ?? 1))
        payload.append(UInt8(components.hour ?? 0))
        payload.append(UInt8(components.minute ?? 0))
        payload.append(UInt8(components.second ?? 0))

        let packet = PacketUtilities.buildPacket(command: BLEConstants.setTimeCommand, payload: payload)
        log("Sending set time command: \(packet.hexString)")
        peripheral.writeValue(packet, for: rx, type: .withResponse)
    }

    /// Send a test command with specific ID (for discovery)
    func sendTestCommand(_ commandId: UInt8) {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot send test command: not ready")
            return
        }

        let packet = PacketUtilities.buildPacket(command: commandId)
        log("Sending test command 0x\(String(format: "%02X", commandId)): \(packet.hexString)")
        peripheral.writeValue(packet, for: rx, type: .withResponse)
    }

    /// Enable continuous sensor streaming (accelerometer, PPG, SpO2)
    /// - Parameter variant: Optional variant number to test different configurations (0-2)
    func enableSensorStreaming(variant: Int = 0) {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot enable streaming: not ready")
            return
        }

        var payload: [UInt8]

        switch variant {
        case 1:
            // Try with 0x01 in byte 2 (might enable high-frequency mode)
            payload = [0x04, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
            log("🎯 Trying variant 1: byte 2 = 0x01")
        case 2:
            // Try with 0x32 (50 decimal) in byte 2 (might set 50Hz)
            payload = [0x04, 0x32, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
            log("🎯 Trying variant 2: byte 2 = 0x32 (50 decimal)")
        default:
            // Original: all zeros
            payload = Array(BLEConstants.enableSensorStreamingCommand.dropFirst())
            log("🎯 Using default variant (all zeros)")
        }

        let packet = PacketUtilities.buildPacket(
            command: BLEConstants.enableSensorStreamingCommand[0],
            payload: payload
        )
        log("🎯 Enabling sensor streaming: \(packet.hexString)")
        log("⚠️ Note: LEDs will flash (PPG/SpO2 sensors active)")
        peripheral.writeValue(packet, for: rx, type: .withResponse)

        // Reset counters
        isStreaming = true
        packetCount = 0
        samplesPerSecond = 0
        streamingStartTime = Date()
    }

    /// Enable ONLY accelerometer streaming (no PPG/SpO2 LEDs!)
    func enableAccelerometerOnly() {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot enable streaming: not ready")
            return
        }

        let packet = PacketUtilities.buildPacket(
            command: BLEConstants.enableAccelerometerOnlyCommand[0],
            payload: Array(BLEConstants.enableAccelerometerOnlyCommand.dropFirst())
        )
        log("🎯 Enabling ACCELEROMETER ONLY (no LEDs): \(packet.hexString)")
        peripheral.writeValue(packet, for: rx, type: .withResponse)

        // Reset counters
        isStreaming = true
        packetCount = 0
        samplesPerSecond = 0
        streamingStartTime = Date()
    }

    /// Disable continuous sensor streaming
    func disableSensorStreaming() {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot disable streaming: not ready")
            return
        }

        let packet = PacketUtilities.buildPacket(
            command: BLEConstants.disableSensorStreamingCommand[0],
            payload: Array(BLEConstants.disableSensorStreamingCommand.dropFirst())
        )
        log("🛑 Disabling sensor streaming: \(packet.hexString)")
        log("📊 Total packets received: \(packetCount)")
        if let startTime = streamingStartTime {
            let duration = Date().timeIntervalSince(startTime)
            log("📊 Average rate: \(String(format: "%.1f", Double(packetCount) / duration)) Hz")
        }
        peripheral.writeValue(packet, for: rx, type: .withResponse)

        isStreaming = false
        packetCount = 0
        recentReadings.removeAll()
    }

    /// Systematic parameter sweep to find 50Hz configuration
    func startParameterSweep() {
        guard let rx = rxCharacteristic,
              let peripheral = connectedPeripheral else {
            log("Cannot start sweep: not ready")
            return
        }

        isSweeping = true
        sweepResults.removeAll()
        log("🔬 Starting parameter sweep...")

        // Test configurations
        let configurations: [(name: String, payload: [UInt8])] = [
            // Current default
            ("Default (all zeros)", [0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),

            // Byte 2 variations (potential mode/rate)
            ("Byte2=0x01", [0x04, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("Byte2=0x0A (10)", [0x04, 0x0A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("Byte2=0x14 (20)", [0x04, 0x14, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("Byte2=0x19 (25)", [0x04, 0x19, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("Byte2=0x32 (50)", [0x04, 0x32, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("Byte2=0x64 (100)", [0x04, 0x64, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),

            // Byte 3 variations (potential quality)
            ("Byte3=0x01", [0x04, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("Byte3=0x02", [0x04, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("Byte3=0x03", [0x04, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),

            // Command variations
            ("CMD=A1_05", [0x05, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("CMD=A1_06", [0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
            ("CMD=A1_08", [0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]),
        ]

        // Run sweep asynchronously
        Task {
            for (index, config) in configurations.enumerated() {
                await testConfiguration(name: config.name, payload: config.payload, peripheral: peripheral, rx: rx)

                // Wait between tests
                if index < configurations.count - 1 {
                    await Task.sleep(UInt64(2 * 1_000_000_000)) // 2 seconds
                }
            }

            await MainActor.run {
                self.isSweeping = false
                self.log("✅ Parameter sweep complete! Check results.")

                // Log best result
                if let best = self.sweepResults.max(by: { $0.averageHz < $1.averageHz }) {
                    self.log("🏆 Best: \(best.description)")
                }
            }
        }
    }

    private func testConfiguration(name: String, payload: [UInt8], peripheral: CBPeripheral, rx: CBCharacteristic) async {
        await MainActor.run {
            log("🧪 Testing: \(name)")

            // Reset counters
            packetCount = 0
            samplesPerSecond = 0
            streamingStartTime = Date()

            // Send command
            let packet = PacketUtilities.buildPacket(command: BLEConstants.sensorDataMarker, payload: payload)
            log("   Command: \(packet.hexString)")
            peripheral.writeValue(packet, for: rx, type: .withResponse)
        }

        // Collect for 10 seconds
        await Task.sleep(UInt64(10 * 1_000_000_000))

        // Calculate results
        await MainActor.run {
            let finalHz = samplesPerSecond
            let intervalMs = packetCount > 1 ? (10000.0 / Double(packetCount - 1)) : 0
            let success = finalHz > 5.0

            let result = SweepResult(
                configName: name,
                payload: payload,
                averageHz: finalHz,
                averageIntervalMs: intervalMs,
                packetCount: packetCount,
                success: success
            )

            sweepResults.append(result)
            log("   Result: \(String(format: "%.2f", finalHz)) Hz, \(packetCount) packets")

            // Stop streaming
            let stopPacket = PacketUtilities.buildPacket(
                command: BLEConstants.disableSensorStreamingCommand[0],
                payload: Array(BLEConstants.disableSensorStreamingCommand.dropFirst())
            )
            peripheral.writeValue(stopPacket, for: rx, type: .withResponse)
        }
    }

    // MARK: - Response Parsing

    private func parseFirmwareVersion(_ data: Data) {
        // Firmware version typically in bytes 1-3 or as string
        log("📱 Firmware Version Response:")
        log("   Full packet: \(data.hexString)")

        let versionBytes = Array(data[1..<4])
        let versionString = versionBytes.map { String(format: "%d", $0) }.joined(separator: ".")

        log("   Parsed as bytes 1-3: \(versionString)")

        // Also try parsing as ASCII string from bytes 1-14
        if let asciiVersion = String(bytes: data[1..<15], encoding: .ascii)?.trimmingCharacters(in: .controlCharacters) {
            if !asciiVersion.isEmpty {
                log("   Parsed as ASCII: \(asciiVersion)")
            }
        }

        DispatchQueue.main.async {
            self.firmwareVersion = versionString
        }
    }

    private func parseDeviceInfo(_ data: Data) {
        // Device info may contain model, SoC type, etc.
        let infoBytes = Array(data[1..<15])

        // Try to parse as string
        if let infoString = String(bytes: infoBytes, encoding: .ascii)?.trimmingCharacters(in: .controlCharacters) {
            if !infoString.isEmpty {
                DispatchQueue.main.async {
                    self.deviceInfo = infoString
                }
                log("ℹ️ Device Info: \(infoString)")
            }
        }

        log("   Full response: \(data.hexString)")
    }

    // MARK: - Logging

    private func log(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let logMessage = "[\(timestamp)] \(message)"
        print(logMessage)

        DispatchQueue.main.async {
            self.logMessages.append(logMessage)
            // Keep only last 100 messages
            if self.logMessages.count > 100 {
                self.logMessages.removeFirst()
            }
        }
    }
}

// MARK: - CBCentralManagerDelegate

extension BLEManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        log("Bluetooth state: \(central.state.description)")

        switch central.state {
        case .poweredOn:
            connectionState = .disconnected
        case .poweredOff:
            connectionState = .poweredOff
        case .unsupported:
            connectionState = .error("Bluetooth not supported")
        case .unauthorized:
            connectionState = .error("Bluetooth not authorized")
        case .resetting:
            connectionState = .error("Bluetooth resetting")
        case .unknown:
            connectionState = .error("Bluetooth state unknown")
        @unknown default:
            connectionState = .error("Unknown Bluetooth state")
        }
    }

    func centralManager(_ central: CBCentralManager,
                       didDiscover peripheral: CBPeripheral,
                       advertisementData: [String: Any],
                       rssi RSSI: NSNumber) {

        let rssiValue = RSSI.intValue
        let deviceName = peripheral.name ?? ""

        // Filter by device name (only show R02 rings unless scanning all)
        // R02 rings have names like "R02_XXXX"
        let isR02Ring = deviceName.hasPrefix("R02")

        if !isScanningAll && !isR02Ring {
            // Skip non-R02 devices in filtered mode
            return
        }

        log("Discovered: \(deviceName.isEmpty ? "Unknown" : deviceName) (RSSI: \(rssiValue) dBm)")

        // Add to discovered list if not already present
        if !discoveredRings.contains(where: { $0.peripheral.identifier == peripheral.identifier }) {
            discoveredRings.append((peripheral: peripheral, rssi: rssiValue))
            // Sort by RSSI (strongest signal first)
            discoveredRings.sort { $0.rssi > $1.rssi }
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        log("✅ Connected to \(peripheral.name ?? "Unknown")")
        connectionState = .connected

        // Reset reconnection state on successful connection
        resetReconnectionState()

        // Stop scanning if still active
        if central.isScanning {
            central.stopScan()
        }

        // Discover services
        connectionState = .discovering
        peripheral.discoverServices([BLEConstants.ringServiceUUID])
    }

    func centralManager(_ central: CBCentralManager,
                       didDisconnectPeripheral peripheral: CBPeripheral,
                       error: Error?) {

        if let error = error {
            log("⚠️ Disconnected with error: \(error.localizedDescription)")
            connectionState = .error(error.localizedDescription)
        } else {
            log("🔌 Disconnected from \(peripheral.name ?? "Unknown")")
            connectionState = .disconnected
        }

        // Clear references
        connectedPeripheral = nil
        rxCharacteristic = nil
        txCharacteristic = nil

        // Attempt auto-reconnection if enabled
        if shouldAutoReconnect && error != nil {
            log("🔄 Connection lost unexpectedly, attempting auto-reconnect...")
            attemptReconnection()
        }
    }

    func centralManager(_ central: CBCentralManager,
                       didFailToConnect peripheral: CBPeripheral,
                       error: Error?) {

        log("❌ Failed to connect: \(error?.localizedDescription ?? "Unknown error")")
        connectionState = .error(error?.localizedDescription ?? "Connection failed")
        connectedPeripheral = nil

        // Attempt auto-reconnection if enabled
        if shouldAutoReconnect {
            log("🔄 Connection failed, will retry...")
            attemptReconnection()
        }
    }
}

// MARK: - CBPeripheralDelegate

extension BLEManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error = error {
            log("Service discovery error: \(error.localizedDescription)")
            connectionState = .error(error.localizedDescription)
            return
        }

        guard let services = peripheral.services else {
            log("No services found")
            return
        }

        log("Discovered \(services.count) service(s)")

        for service in services {
            log("Service: \(service.uuid)")
            if service.uuid == BLEConstants.ringServiceUUID {
                log("Found ring service! Discovering characteristics...")
                peripheral.discoverCharacteristics(
                    [BLEConstants.rxCharacteristicUUID, BLEConstants.txCharacteristicUUID],
                    for: service
                )
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                   didDiscoverCharacteristicsFor service: CBService,
                   error: Error?) {

        if let error = error {
            log("Characteristic discovery error: \(error.localizedDescription)")
            connectionState = .error(error.localizedDescription)
            return
        }

        guard let characteristics = service.characteristics else {
            log("No characteristics found")
            return
        }

        log("Discovered \(characteristics.count) characteristic(s)")

        for characteristic in characteristics {
            log("Characteristic: \(characteristic.uuid) - Properties: \(characteristic.properties.description)")

            if characteristic.uuid == BLEConstants.rxCharacteristicUUID {
                log("Found RX characteristic (write to ring)")
                rxCharacteristic = characteristic
            }

            if characteristic.uuid == BLEConstants.txCharacteristicUUID {
                log("Found TX characteristic (receive from ring)")
                txCharacteristic = characteristic
                // Subscribe to notifications
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }

        // Check if we have both characteristics
        if rxCharacteristic != nil && txCharacteristic != nil {
            log("✅ Ready to communicate!")
            connectionState = .ready

            // Auto-query battery and firmware on connection
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.queryBattery()
                self?.queryFirmwareVersion()
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                   didUpdateValueFor characteristic: CBCharacteristic,
                   error: Error?) {

        if let error = error {
            log("Read error: \(error.localizedDescription)")
            return
        }

        guard let data = characteristic.value else {
            log("No data received")
            return
        }

        // Check if it's sensor data (streaming)
        if DataParser.isSensorDataPacket(data) {
            if let subtype = DataParser.getSensorSubtype(data) {
                if subtype == BLEConstants.accelerometerSubtype {
                    // Accelerometer data!
                    if let reading = DataParser.parseAccelerometerPacket(data) {
                        packetCount += 1

                        // Debug: print each reading
                        print("DEBUG Reading #\(packetCount): X=\(reading.accX), Y=\(reading.accY), Z=\(reading.accZ)")

                        // Calculate average Hz since streaming started
                        if let startTime = streamingStartTime {
                            let elapsed = Date().timeIntervalSince(startTime)
                            if elapsed > 0 {
                                let calculatedHz = Double(packetCount) / elapsed
                                print("DEBUG Hz: count=\(packetCount), elapsed=\(String(format: "%.3f", elapsed))s, hz=\(String(format: "%.2f", calculatedHz))")

                                // Update on main thread to ensure @Published triggers properly
                                DispatchQueue.main.async {
                                    self.samplesPerSecond = calculatedHz

                                    // Add to recent readings for visualization
                                    self.recentReadings.append(reading)
                                    if self.recentReadings.count > self.maxReadings {
                                        self.recentReadings.removeFirst()
                                    }
                                }
                            }
                        } else {
                            print("DEBUG Hz: streamingStartTime is nil!")
                        }

                        // Only log every 50th packet to reduce spam
                        if packetCount % 50 == 0 {
                            log("📊 [\(packetCount) @ \(String(format: "%.1f", samplesPerSecond))Hz] X=\(reading.accX), Y=\(reading.accY), Z=\(reading.accZ)")
                        }

                        onAccelerometerData?(reading)
                    }
                } else {
                    // PPG or SpO2 data - silently ignore (don't log to reduce spam)
                    // These cause the LED flashing
                }
            }
        } else {
            // Regular command response
            log("📥 Received \(data.count) bytes: \(data.hexString)")

            // Validate checksum
            if PacketUtilities.validateChecksum(data) {
                log("✅ Checksum valid")

                // Parse specific responses
                if data.count == 16 {
                    let commandId = data[0]

                    // Firmware version response
                    if commandId == BLEConstants.firmwareVersionCommand {
                        parseFirmwareVersion(data)
                    }

                    // Device info response
                    else if commandId == BLEConstants.deviceInfoCommand {
                        parseDeviceInfo(data)
                    }

                    // Battery response
                    else if commandId == BLEConstants.batteryQueryCommand {
                        if data[1] != 0 {
                            DispatchQueue.main.async {
                                self.batteryLevel = Int(data[1])
                            }
                            log("🔋 Battery: \(data[1])%")
                        }
                    }
                }
            } else {
                log("❌ Checksum invalid!")
            }
        }

        // Store for debugging
        lastReceivedData = data.hexString
    }

    func peripheral(_ peripheral: CBPeripheral,
                   didWriteValueFor characteristic: CBCharacteristic,
                   error: Error?) {

        if let error = error {
            log("Write error: \(error.localizedDescription)")
        } else {
            log("✅ Command sent successfully")
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                   didUpdateNotificationStateFor characteristic: CBCharacteristic,
                   error: Error?) {

        if let error = error {
            log("Notification state error: \(error.localizedDescription)")
        } else if characteristic.isNotifying {
            log("✅ Subscribed to notifications on \(characteristic.uuid)")
        } else {
            log("Unsubscribed from notifications on \(characteristic.uuid)")
        }
    }
}

// MARK: - Helper Extensions

extension CBManagerState {
    var description: String {
        switch self {
        case .unknown: return "Unknown"
        case .resetting: return "Resetting"
        case .unsupported: return "Unsupported"
        case .unauthorized: return "Unauthorized"
        case .poweredOff: return "Powered Off"
        case .poweredOn: return "Powered On"
        @unknown default: return "Unknown State"
        }
    }
}

extension CBCharacteristicProperties {
    var description: String {
        var props: [String] = []
        if contains(.read) { props.append("Read") }
        if contains(.write) { props.append("Write") }
        if contains(.writeWithoutResponse) { props.append("WriteNoResp") }
        if contains(.notify) { props.append("Notify") }
        if contains(.indicate) { props.append("Indicate") }
        return props.joined(separator: ", ")
    }
}

extension Data {
    var hexString: String {
        map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
