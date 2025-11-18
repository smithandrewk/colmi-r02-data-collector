//
//  DataParser.swift
//  colmi-app
//
//  Parser for Colmi R02 sensor data packets
//

import Foundation

struct DataParser {

    // MARK: - Timing

    /// Track time between packets to verify actual rate
    private static var lastPacketTime: Date?

    // MARK: - Accelerometer Parsing

    /// Parse accelerometer data packet from ring
    /// - Parameter data: 16-byte packet data
    /// - Returns: AccelerometerReading if valid, nil otherwise
    static func parseAccelerometerPacket(_ data: Data) -> AccelerometerReading? {
        // Validate packet size
        guard data.count == 16 else { return nil }

        // Validate it's a sensor data packet (0xA1) with accelerometer subtype (0x03)
        guard data[0] == BLEConstants.sensorDataMarker,
              data[1] == BLEConstants.accelerometerSubtype else {
            return nil
        }

        // TIMING: Check actual packet arrival rate
        let now = Date()
        if let last = lastPacketTime {
            let interval = now.timeIntervalSince(last)
            print("⏱️ Time since last packet: \(String(format: "%.0f", interval * 1000))ms")
        }
        lastPacketTime = now

        // DEBUG: Print raw packet bytes
        let hexString = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        print("DEBUG Raw packet: \(hexString)")

        // Parse 12-bit packed values
        // accY is in bytes 2-3
        // accZ is in bytes 4-5
        // accX is in bytes 6-7
        let accY = parse12BitSigned(highByte: data[2], lowByte: data[3])
        let accZ = parse12BitSigned(highByte: data[4], lowByte: data[5])
        let accX = parse12BitSigned(highByte: data[6], lowByte: data[7])

        return AccelerometerReading(accX: accX, accY: accY, accZ: accZ, quality: .good)
    }

    // MARK: - 12-Bit Parsing

    /// Parse a 12-bit signed value from two bytes
    /// Format: (highByte << 4) | (lowByte & 0xF)
    /// If bit 11 is set, value is negative (sign extend)
    ///
    /// - Parameters:
    ///   - highByte: Upper byte
    ///   - lowByte: Lower byte (only lower 4 bits used)
    /// - Returns: Signed 16-bit integer
    private static func parse12BitSigned(highByte: UInt8, lowByte: UInt8) -> Int16 {
        // Combine bytes to get 12-bit unsigned value
        let value = (Int16(highByte) << 4) | (Int16(lowByte) & 0xF)

        // Check if negative (bit 11 set - MSB of 12-bit value)
        // Bit 11 is at position 0x800 in the combined value
        if value & 0x800 != 0 {
            // Sign extend from 12-bit to 16-bit: subtract 2^12 (4096)
            return value - 4096
        }

        return value
    }

    // MARK: - Packet Type Detection

    /// Check if packet is a sensor data packet
    static func isSensorDataPacket(_ data: Data) -> Bool {
        guard data.count >= 2 else { return false }
        return data[0] == BLEConstants.sensorDataMarker
    }

    /// Get sensor subtype from packet
    static func getSensorSubtype(_ data: Data) -> UInt8? {
        guard data.count >= 2 else { return nil }
        guard data[0] == BLEConstants.sensorDataMarker else { return nil }
        return data[1]
    }
}
