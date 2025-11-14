//
//  PacketUtilities.swift
//  colmi-app
//
//  Utilities for building and validating BLE packets for Colmi R02 ring
//
//  The Colmi R02 uses 16-byte fixed packets with the following structure:
//  - Byte 0: Command ID
//  - Bytes 1-14: Payload (14 bytes)
//  - Byte 15: Checksum (sum of first 15 bytes % 255)
//

import Foundation

struct PacketUtilities {

    // MARK: - Constants

    /// Size of all packets in bytes
    static let packetSize = 16

    /// Index of checksum byte
    static let checksumIndex = 15

    /// Maximum payload size in bytes
    static let maxPayloadSize = 14

    // MARK: - Checksum Operations

    /// Calculates checksum for the first 15 bytes of a packet
    /// - Parameter bytes: Array of bytes (should be at least 15 bytes)
    /// - Returns: Checksum value (low byte of sum of first 15 bytes)
    static func calculateChecksum(_ bytes: [UInt8]) -> UInt8 {
        guard bytes.count >= checksumIndex else { return 0 }

        let sum = bytes.prefix(checksumIndex).reduce(UInt(0)) { $0 + UInt($1) }
        // Checksum is low byte of sum (equivalent to sum % 256)
        return UInt8(sum & 0xFF)
    }

    /// Validates that a packet has the correct checksum
    /// - Parameter packet: 16-byte packet data
    /// - Returns: True if packet is valid (correct size and checksum)
    static func validateChecksum(_ packet: Data) -> Bool {
        guard packet.count == packetSize else { return false }

        let bytes = [UInt8](packet)
        let expectedChecksum = calculateChecksum(bytes)
        return bytes[checksumIndex] == expectedChecksum
    }

    // MARK: - Packet Building

    /// Builds a properly formatted 16-byte packet with checksum
    /// - Parameters:
    ///   - command: Command ID (byte 0)
    ///   - payload: Optional payload bytes (max 14 bytes, will be truncated if longer)
    /// - Returns: Complete 16-byte packet with calculated checksum
    static func buildPacket(command: UInt8, payload: [UInt8] = []) -> Data {
        var packet = [UInt8](repeating: 0, count: packetSize)

        // Set command byte
        packet[0] = command

        // Copy payload (truncate if too long, pad with zeros if too short)
        let payloadSize = min(payload.count, maxPayloadSize)
        if payloadSize > 0 {
            packet[1...(payloadSize)] = payload[0..<payloadSize]
        }

        // Calculate and set checksum
        packet[checksumIndex] = calculateChecksum(packet)

        return Data(packet)
    }
}
