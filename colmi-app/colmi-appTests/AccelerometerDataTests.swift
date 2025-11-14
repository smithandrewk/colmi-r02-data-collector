//
//  AccelerometerDataTests.swift
//  colmi-appTests
//
//  Test suite for AccelerometerReading data model
//

import XCTest
@testable import colmi_app

final class AccelerometerDataTests: XCTestCase {

    // MARK: - Initialization Tests

    func testAccelerometerReading_BasicInitialization() {
        // Given: Accelerometer values
        let accX: Int16 = 372
        let accY: Int16 = 291
        let accZ: Int16 = -1859

        // When: Create reading
        let reading = AccelerometerReading(accX: accX, accY: accY, accZ: accZ)

        // Then: All values should be set correctly
        XCTAssertEqual(reading.accX, 372)
        XCTAssertEqual(reading.accY, 291)
        XCTAssertEqual(reading.accZ, -1859)
        XCTAssertEqual(reading.quality, .good, "Default quality should be 'good'")
    }

    func testAccelerometerReading_WithQuality() {
        // Given: Values with specific quality
        let reading = AccelerometerReading(
            accX: 100,
            accY: 200,
            accZ: 300,
            quality: .interpolated
        )

        // Then: Quality should be set
        XCTAssertEqual(reading.quality, .interpolated)
    }

    func testAccelerometerReading_NegativeValues() {
        // Given: Negative accelerometer values
        let reading = AccelerometerReading(accX: -500, accY: -1000, accZ: -2000)

        // Then: Should handle negative values
        XCTAssertEqual(reading.accX, -500)
        XCTAssertEqual(reading.accY, -1000)
        XCTAssertEqual(reading.accZ, -2000)
    }

    func testAccelerometerReading_MaxValues() {
        // Given: Maximum Int16 values
        let maxValue = Int16.max
        let reading = AccelerometerReading(accX: maxValue, accY: maxValue, accZ: maxValue)

        // Then: Should handle max values
        XCTAssertEqual(reading.accX, Int16.max)
        XCTAssertEqual(reading.accY, Int16.max)
        XCTAssertEqual(reading.accZ, Int16.max)
    }

    func testAccelerometerReading_MinValues() {
        // Given: Minimum Int16 values
        let minValue = Int16.min
        let reading = AccelerometerReading(accX: minValue, accY: minValue, accZ: minValue)

        // Then: Should handle min values
        XCTAssertEqual(reading.accX, Int16.min)
        XCTAssertEqual(reading.accY, Int16.min)
        XCTAssertEqual(reading.accZ, Int16.min)
    }

    // MARK: - Timestamp Tests

    func testAccelerometerReading_HasTimestamp() {
        // Given/When: Create reading
        let before = Date()
        let reading = AccelerometerReading(accX: 0, accY: 0, accZ: 0)
        let after = Date()

        // Then: Timestamp should be between before and after
        XCTAssertGreaterThanOrEqual(reading.timestamp, before)
        XCTAssertLessThanOrEqual(reading.timestamp, after)
    }

    func testAccelerometerReading_UnixMilliseconds() {
        // Given/When: Create reading
        let reading = AccelerometerReading(accX: 100, accY: 200, accZ: 300)

        // Then: Unix milliseconds should be reasonable
        let expectedUnixMs = Int64(reading.timestamp.timeIntervalSince1970 * 1000)
        XCTAssertEqual(reading.unixMs, expectedUnixMs)

        // Should be a recent timestamp (within last minute)
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        XCTAssertLessThan(abs(reading.unixMs - now), 60_000) // Within 60 seconds
    }

    // MARK: - Data Quality Tests

    func testDataQuality_AllCases() {
        // Test all quality enum cases
        let goodReading = AccelerometerReading(accX: 0, accY: 0, accZ: 0, quality: .good)
        XCTAssertEqual(goodReading.quality, .good)

        let interpolatedReading = AccelerometerReading(accX: 0, accY: 0, accZ: 0, quality: .interpolated)
        XCTAssertEqual(interpolatedReading.quality, .interpolated)

        let suspectReading = AccelerometerReading(accX: 0, accY: 0, accZ: 0, quality: .suspect)
        XCTAssertEqual(suspectReading.quality, .suspect)
    }

    func testDataQuality_RawValueStrings() {
        // Verify raw values match expected CSV format
        XCTAssertEqual(AccelerometerReading.DataQuality.good.rawValue, "good")
        XCTAssertEqual(AccelerometerReading.DataQuality.interpolated.rawValue, "interpolated")
        XCTAssertEqual(AccelerometerReading.DataQuality.suspect.rawValue, "suspect")
    }

    // MARK: - Codable Tests

    func testAccelerometerReading_Encodable() throws {
        // Given: A reading
        let reading = AccelerometerReading(accX: 372, accY: 291, accZ: -1859)

        // When: Encode to JSON
        let encoder = JSONEncoder()
        let data = try encoder.encode(reading)

        // Then: Should encode without error
        XCTAssertGreaterThan(data.count, 0)

        // Decode to verify
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(AccelerometerReading.self, from: data)
        XCTAssertEqual(decoded.accX, 372)
        XCTAssertEqual(decoded.accY, 291)
        XCTAssertEqual(decoded.accZ, -1859)
    }

    func testAccelerometerReading_Decodable() throws {
        // Given: JSON data
        let json = """
        {
            "accX": 100,
            "accY": 200,
            "accZ": 300,
            "quality": "good",
            "timestamp": "2025-11-13T12:00:00Z",
            "unixMs": 1699876800000
        }
        """.data(using: .utf8)!

        // When: Decode
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let reading = try decoder.decode(AccelerometerReading.self, from: json)

        // Then: Should decode correctly
        XCTAssertEqual(reading.accX, 100)
        XCTAssertEqual(reading.accY, 200)
        XCTAssertEqual(reading.accZ, 300)
        XCTAssertEqual(reading.quality, .good)
    }

    // MARK: - CSV Formatting Tests

    func testAccelerometerReading_CSVFormat() {
        // Given: A reading
        let reading = AccelerometerReading(accX: 372, accY: 291, accZ: -1859)

        // When: Format as CSV
        let csvLine = reading.toCSVLine()

        // Then: Should contain all values
        XCTAssertTrue(csvLine.contains("372"), "Should contain accX")
        XCTAssertTrue(csvLine.contains("291"), "Should contain accY")
        XCTAssertTrue(csvLine.contains("-1859"), "Should contain accZ")
        XCTAssertTrue(csvLine.contains("good"), "Should contain quality")

        // Verify format matches header
        let headerFields = AccelerometerReading.csvHeader.components(separatedBy: ",")
        let dataFields = csvLine.components(separatedBy: ",")
        XCTAssertEqual(dataFields.count, headerFields.count, "CSV should have same field count as header")

        // Should have at least timestamp, unixMs, accX, accY, accZ, quality
        XCTAssertGreaterThanOrEqual(dataFields.count, 6, "CSV should have at least 6 core fields")
    }

    // MARK: - Equality Tests

    func testAccelerometerReading_SameValues() {
        // Given: Two readings with identical accelerometer values
        let reading1 = AccelerometerReading(accX: 100, accY: 200, accZ: 300)

        // Add tiny delay to ensure different timestamps
        Thread.sleep(forTimeInterval: 0.001)

        let reading2 = AccelerometerReading(accX: 100, accY: 200, accZ: 300)

        // Then: Timestamps should be different (created at different times)
        XCTAssertNotEqual(reading1.unixMs, reading2.unixMs, "Unix milliseconds should differ")

        // But should have same accelerometer values
        XCTAssertEqual(reading1.accX, reading2.accX)
        XCTAssertEqual(reading1.accY, reading2.accY)
        XCTAssertEqual(reading1.accZ, reading2.accZ)
    }

    // MARK: - Performance Tests

    func testAccelerometerReading_CreationPerformance() {
        // Test that we can create many readings quickly (for 50Hz streaming)
        measure {
            for _ in 0..<1000 {
                _ = AccelerometerReading(accX: 100, accY: 200, accZ: 300)
            }
        }
    }
}
