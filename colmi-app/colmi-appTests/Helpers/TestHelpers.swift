//
//  TestHelpers.swift
//  colmi-appTests
//
//  Created for Colmi R02 Accelerometer Collection
//

import Foundation
@testable import colmi_app

/// Helper utilities for creating test data
class TestHelpers {

    /// Creates a properly formatted test packet with given accelerometer values
    /// - Parameters:
    ///   - command: Command byte (default: 0x10 for accelerometer data)
    ///   - accX: X-axis acceleration value
    ///   - accY: Y-axis acceleration value
    ///   - accZ: Z-axis acceleration value
    /// - Returns: Valid 16-byte packet with correct checksum
    static func createTestPacket(
        command: UInt8 = 0x10,
        accX: Int16,
        accY: Int16,
        accZ: Int16
    ) -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        bytes[0] = command

        // Pack accelerometer data (little endian)
        bytes[1] = UInt8(truncatingIfNeeded: accX & 0xFF)
        bytes[2] = UInt8(truncatingIfNeeded: (accX >> 8) & 0xFF)
        bytes[3] = UInt8(truncatingIfNeeded: accY & 0xFF)
        bytes[4] = UInt8(truncatingIfNeeded: (accY >> 8) & 0xFF)
        bytes[5] = UInt8(truncatingIfNeeded: accZ & 0xFF)
        bytes[6] = UInt8(truncatingIfNeeded: (accZ >> 8) & 0xFF)

        // Calculate and set checksum (low byte of sum)
        let sum = bytes.prefix(15).reduce(UInt(0)) { $0 + UInt($1) }
        bytes[15] = UInt8(sum & 0xFF)

        return Data(bytes)
    }

    /// Creates a packet with an invalid checksum for testing error handling
    /// - Returns: 16-byte packet with wrong checksum
    static func createInvalidChecksumPacket() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        bytes[0] = 0x03
        bytes[15] = 0xFF // Intentionally wrong checksum
        return Data(bytes)
    }

    /// Creates a malformed packet (wrong size) for testing error handling
    /// - Parameter size: Size of malformed packet
    /// - Returns: Packet with wrong size
    static func createMalformedPacket(size: Int) -> Data {
        return Data([UInt8](repeating: 0, count: size))
    }
}
