//
//  PacketUtilitiesTests.swift
//  colmi-appTests
//
//  Test suite for packet utilities (checksum calculation and validation)
//

import XCTest
@testable import colmi_app

final class PacketUtilitiesTests: XCTestCase {

    // MARK: - Checksum Calculation Tests

    func testChecksumCalculation_AllZeros() {
        // Given: All zero bytes
        let bytes = [UInt8](repeating: 0, count: 15)

        // When: Calculate checksum
        let checksum = PacketUtilities.calculateChecksum(bytes)

        // Then: Checksum should be 0
        XCTAssertEqual(checksum, 0, "Checksum of all zeros should be 0")
    }

    func testChecksumCalculation_SimpleCase() {
        // Given: First byte is 0x03, rest are zeros
        let bytes: [UInt8] = [0x03] + [UInt8](repeating: 0, count: 14)

        // When: Calculate checksum
        let checksum = PacketUtilities.calculateChecksum(bytes)

        // Then: Checksum should equal the sum (0x03)
        XCTAssertEqual(checksum, 0x03, "Checksum should be 0x03")
    }

    func testChecksumCalculation_ModuloWraparound() {
        // Given: Bytes that sum to 256 (should wrap to 1 with % 255)
        let bytes: [UInt8] = [0xFF, 0x01] + [UInt8](repeating: 0, count: 13)

        // When: Calculate checksum
        let checksum = PacketUtilities.calculateChecksum(bytes)

        // Then: (255 + 1) % 255 = 1
        XCTAssertEqual(checksum, 1, "Checksum should wrap around: (255+1) % 255 = 1")
    }

    func testChecksumCalculation_MaxValue() {
        // Given: All bytes at max value (0xFF)
        let bytes = [UInt8](repeating: 0xFF, count: 15)

        // When: Calculate checksum
        let checksum = PacketUtilities.calculateChecksum(bytes)

        // Then: (255 * 15) % 255 = 0
        XCTAssertEqual(checksum, 0, "Max value checksum should be 0")
    }

    func testChecksumCalculation_RealWorldExample() {
        // Given: Battery query command packet (0x03 + zeros)
        let bytes: [UInt8] = [0x03] + [UInt8](repeating: 0, count: 14)

        // When: Calculate checksum
        let checksum = PacketUtilities.calculateChecksum(bytes)

        // Then: Should match expected value
        XCTAssertEqual(checksum, 0x03)
    }

    // MARK: - Checksum Validation Tests

    func testPacketValidation_ValidPacket() {
        // Given: A valid 16-byte packet with correct checksum
        let packet = Data([0x03] + [UInt8](repeating: 0, count: 14) + [0x03])

        // When: Validate checksum
        let isValid = PacketUtilities.validateChecksum(packet)

        // Then: Should be valid
        XCTAssertTrue(isValid, "Valid packet should pass validation")
    }

    func testPacketValidation_InvalidChecksum() {
        // Given: Packet with wrong checksum
        let packet = Data([0x03] + [UInt8](repeating: 0, count: 14) + [0xFF])

        // When: Validate checksum
        let isValid = PacketUtilities.validateChecksum(packet)

        // Then: Should be invalid
        XCTAssertFalse(isValid, "Packet with wrong checksum should fail validation")
    }

    func testPacketValidation_WrongSize_TooSmall() {
        // Given: Packet that's too small
        let packet = Data([0x03, 0x00, 0x00])

        // When: Validate checksum
        let isValid = PacketUtilities.validateChecksum(packet)

        // Then: Should be invalid
        XCTAssertFalse(isValid, "Packet too small should fail validation")
    }

    func testPacketValidation_WrongSize_TooLarge() {
        // Given: Packet that's too large
        let packet = Data([UInt8](repeating: 0, count: 20))

        // When: Validate checksum
        let isValid = PacketUtilities.validateChecksum(packet)

        // Then: Should be invalid
        XCTAssertFalse(isValid, "Packet too large should fail validation")
    }

    func testPacketValidation_EmptyPacket() {
        // Given: Empty packet
        let packet = Data()

        // When: Validate checksum
        let isValid = PacketUtilities.validateChecksum(packet)

        // Then: Should be invalid
        XCTAssertFalse(isValid, "Empty packet should fail validation")
    }

    // MARK: - Packet Building Tests

    func testBuildPacket_SimpleCommand() {
        // Given: Battery query command (0x03)
        let command: UInt8 = 0x03

        // When: Build packet
        let packet = PacketUtilities.buildPacket(command: command)

        // Then: Should be 16 bytes with correct checksum
        XCTAssertEqual(packet.count, 16, "Packet should be 16 bytes")
        XCTAssertEqual(packet[0], 0x03, "First byte should be command")
        XCTAssertEqual(packet[15], 0x03, "Checksum should be correct")
    }

    func testBuildPacket_WithPayload() {
        // Given: Command with payload
        let command: UInt8 = 0x08
        let payload: [UInt8] = [0x01, 0x02, 0x03, 0x04]

        // When: Build packet
        let packet = PacketUtilities.buildPacket(command: command, payload: payload)

        // Then: Should contain command and payload
        XCTAssertEqual(packet.count, 16)
        XCTAssertEqual(packet[0], 0x08)
        XCTAssertEqual(packet[1], 0x01)
        XCTAssertEqual(packet[2], 0x02)
        XCTAssertEqual(packet[3], 0x03)
        XCTAssertEqual(packet[4], 0x04)

        // Verify checksum is correct
        XCTAssertTrue(PacketUtilities.validateChecksum(packet))
    }

    func testBuildPacket_MaxPayload() {
        // Given: Maximum payload (14 bytes)
        let command: UInt8 = 0xFF
        let payload = [UInt8](repeating: 0xAA, count: 14)

        // When: Build packet
        let packet = PacketUtilities.buildPacket(command: command, payload: payload)

        // Then: All payload bytes should be included
        XCTAssertEqual(packet.count, 16)
        for i in 1...14 {
            XCTAssertEqual(packet[i], 0xAA)
        }

        // Verify checksum
        XCTAssertTrue(PacketUtilities.validateChecksum(packet))
    }

    func testBuildPacket_OversizedPayload() {
        // Given: Payload larger than 14 bytes (should be truncated)
        let command: UInt8 = 0x10
        let payload = [UInt8](repeating: 0xBB, count: 20)

        // When: Build packet
        let packet = PacketUtilities.buildPacket(command: command, payload: payload)

        // Then: Should still be 16 bytes (truncated)
        XCTAssertEqual(packet.count, 16)

        // Only first 14 bytes of payload should be included
        for i in 1...14 {
            XCTAssertEqual(packet[i], 0xBB)
        }
    }

    func testBuildPacket_EmptyPayload() {
        // Given: No payload
        let command: UInt8 = 0x05

        // When: Build packet
        let packet = PacketUtilities.buildPacket(command: command)

        // Then: Should be zero-padded
        XCTAssertEqual(packet.count, 16)
        XCTAssertEqual(packet[0], 0x05)
        for i in 1...14 {
            XCTAssertEqual(packet[i], 0)
        }
    }

    // MARK: - Integration Tests

    func testBuildAndValidate_RoundTrip() {
        // Given: A command with payload
        let command: UInt8 = 0x08
        let payload: [UInt8] = [0x07, 0xE9, 0x0B, 0x0D, 0x0E, 0x1E, 0x00]

        // When: Build packet
        let packet = PacketUtilities.buildPacket(command: command, payload: payload)

        // Then: Should validate successfully
        XCTAssertTrue(PacketUtilities.validateChecksum(packet))
    }

    func testPacketConstants() {
        // Test that constants are correct
        XCTAssertEqual(PacketUtilities.packetSize, 16)
        XCTAssertEqual(PacketUtilities.checksumIndex, 15)
        XCTAssertEqual(PacketUtilities.maxPayloadSize, 14)
    }
}
