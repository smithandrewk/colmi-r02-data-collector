//
//  BLEConstants.swift
//  colmi-app
//
//  BLE service and characteristic UUIDs for Colmi R02 ring
//

import CoreBluetooth
import Foundation

/// BLE constants for Colmi R02 smart ring communication
struct BLEConstants {

    // MARK: - Service UUIDs

    /// Main ring service UUID (Nordic UART Service pattern)
    static let ringServiceUUID = CBUUID(string: "6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E")

    /// Device information service (standard BLE service)
    static let deviceInfoServiceUUID = CBUUID(string: "0000180A-0000-1000-8000-00805F9B34FB")

    // MARK: - Characteristic UUIDs

    /// RX characteristic - for writing commands TO the ring
    /// (Central writes, Peripheral receives)
    static let rxCharacteristicUUID = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")

    /// TX characteristic - for receiving data FROM the ring
    /// (Central subscribes to notifications, Peripheral transmits)
    static let txCharacteristicUUID = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")

    // MARK: - Command IDs

    /// Battery query command
    static let batteryQueryCommand: UInt8 = 0x03

    /// Set device time command
    static let setTimeCommand: UInt8 = 0x08

    // TODO: Discover these command IDs through hardware testing
    /// Enable accelerometer streaming (TBD - needs hardware testing)
    static let enableAccelerometerCommand: UInt8? = nil

    /// Disable accelerometer streaming (TBD - needs hardware testing)
    static let disableAccelerometerCommand: UInt8? = nil

    /// Accelerometer data packet marker (TBD - needs hardware testing)
    static let accelerometerDataMarker: UInt8? = nil

    // MARK: - Connection Parameters

    /// Scan timeout in seconds
    static let scanTimeout: TimeInterval = 5.0

    /// Connection timeout in seconds
    static let connectionTimeout: TimeInterval = 10.0

    /// Initial reconnection delay in seconds
    static let initialReconnectionDelay: TimeInterval = 1.0

    /// Maximum reconnection delay in seconds
    static let maxReconnectionDelay: TimeInterval = 30.0

    /// Reconnection backoff factor
    static let reconnectionBackoffFactor: Double = 2.0
}
