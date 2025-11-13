//
//  AccelerometerData.swift
//  colmi-app
//
//  Data model for accelerometer readings from Colmi R02 ring
//

import Foundation

/// Represents a single accelerometer reading with three-axis data
struct AccelerometerReading: Codable {

    // MARK: - Properties

    /// ISO 8601 timestamp when reading was captured
    let timestamp: Date

    /// Unix timestamp in milliseconds
    let unixMs: Int64

    /// X-axis acceleration value
    let accX: Int16

    /// Y-axis acceleration value
    let accY: Int16

    /// Z-axis acceleration value
    let accZ: Int16

    /// Data quality indicator
    let quality: DataQuality

    // MARK: - Data Quality

    /// Quality indicators for accelerometer data
    enum DataQuality: String, Codable {
        /// Good quality data directly from sensor
        case good

        /// Interpolated data (filled in during brief disconnection)
        case interpolated

        /// Suspect data (potential error or outlier)
        case suspect
    }

    // MARK: - Initialization

    /// Creates a new accelerometer reading with current timestamp
    /// - Parameters:
    ///   - accX: X-axis acceleration
    ///   - accY: Y-axis acceleration
    ///   - accZ: Z-axis acceleration
    ///   - quality: Data quality (defaults to .good)
    init(accX: Int16, accY: Int16, accZ: Int16, quality: DataQuality = .good) {
        self.timestamp = Date()
        self.unixMs = Int64(timestamp.timeIntervalSince1970 * 1000)
        self.accX = accX
        self.accY = accY
        self.accZ = accZ
        self.quality = quality
    }

    // MARK: - CSV Formatting

    /// Converts reading to CSV line format
    /// - Returns: CSV formatted string (timestamp,unix_ms,accX,accY,accZ,quality)
    func toCSVLine() -> String {
        let iso8601 = ISO8601DateFormatter()
        iso8601.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let timestampString = iso8601.string(from: timestamp)

        return "\(timestampString),\(unixMs),\(accX),\(accY),\(accZ),\(quality.rawValue)"
    }

    /// CSV header line
    static let csvHeader = "timestamp,unix_ms,accX,accY,accZ,quality"
}
