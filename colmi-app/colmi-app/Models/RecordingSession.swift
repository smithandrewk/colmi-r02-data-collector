//
//  RecordingSession.swift
//  colmi-app
//
//  Data model for accelerometer recording sessions
//

import Foundation

/// Quality metrics for a recording session
struct SessionQualityMetrics: Codable {
    let totalPackets: Int
    let goodPackets: Int
    let interpolatedPackets: Int
    let suspectPackets: Int
    let droppedPackets: Int
    let averageHz: Double
    let minHz: Double
    let maxHz: Double

    var goodPacketPercentage: Double {
        guard totalPackets > 0 else { return 0 }
        return Double(goodPackets) / Double(totalPackets) * 100.0
    }
}

/// Metadata about the device during recording
struct DeviceMetadata: Codable {
    let deviceName: String
    let firmwareVersion: String?
    let batteryLevel: Int?
    let chipType: String
}

/// A complete recording session with metadata and data
class RecordingSession: Codable, Identifiable {
    let id: UUID
    let startTime: Date
    var endTime: Date?
    var sessionName: String
    var notes: String
    var label: String? // For ML training labels (e.g., "walking", "sleeping")
    var readings: [AccelerometerReading]
    var deviceMetadata: DeviceMetadata?
    var qualityMetrics: SessionQualityMetrics?

    /// Session duration in seconds
    var duration: TimeInterval {
        let end = endTime ?? Date()
        return end.timeIntervalSince(startTime)
    }

    /// Number of samples collected
    var sampleCount: Int {
        return readings.count
    }

    /// Whether the session is currently recording
    var isRecording: Bool {
        return endTime == nil
    }

    init(sessionName: String = "", notes: String = "", label: String? = nil) {
        self.id = UUID()
        self.startTime = Date()
        self.sessionName = sessionName.isEmpty ? "Session \(Self.dateFormatter.string(from: Date()))" : sessionName
        self.notes = notes
        self.label = label
        self.readings = []
    }

    /// Add a reading to the session
    func addReading(_ reading: AccelerometerReading) {
        readings.append(reading)
    }

    /// Complete the session and calculate quality metrics
    func finalize(deviceMetadata: DeviceMetadata?) {
        self.endTime = Date()
        self.deviceMetadata = deviceMetadata
        self.qualityMetrics = calculateQualityMetrics()
    }

    /// Calculate quality metrics from collected readings
    private func calculateQualityMetrics() -> SessionQualityMetrics {
        guard !readings.isEmpty else {
            return SessionQualityMetrics(
                totalPackets: 0,
                goodPackets: 0,
                interpolatedPackets: 0,
                suspectPackets: 0,
                droppedPackets: 0,
                averageHz: 0,
                minHz: 0,
                maxHz: 0
            )
        }

        let goodCount = readings.filter { $0.quality == .good }.count
        let interpolatedCount = readings.filter { $0.quality == .interpolated }.count
        let suspectCount = readings.filter { $0.quality == .suspect }.count

        // Calculate expected packets based on duration
        let expectedPackets = Int(duration)
        let droppedPackets = max(0, expectedPackets - readings.count)

        // Calculate Hz statistics
        var hzValues: [Double] = []
        for i in 1..<readings.count {
            let timeDiff = readings[i].timestamp.timeIntervalSince(readings[i-1].timestamp)
            if timeDiff > 0 {
                hzValues.append(1.0 / timeDiff)
            }
        }

        let avgHz = hzValues.isEmpty ? 0 : hzValues.reduce(0, +) / Double(hzValues.count)
        let minHz = hzValues.min() ?? 0
        let maxHz = hzValues.max() ?? 0

        return SessionQualityMetrics(
            totalPackets: readings.count,
            goodPackets: goodCount,
            interpolatedPackets: interpolatedCount,
            suspectPackets: suspectCount,
            droppedPackets: droppedPackets,
            averageHz: avgHz,
            minHz: minHz,
            maxHz: maxHz
        )
    }

    /// Export session to CSV format
    func toCSV() -> String {
        var csv = "timestamp,unix_ms,accX,accY,accZ,quality\n"
        for reading in readings {
            csv += reading.toCSVLine() + "\n"
        }
        return csv
    }

    /// Export session metadata to JSON
    func metadataToJSON() -> String? {
        let metadata: [String: Any] = [
            "session_id": id.uuidString,
            "session_name": sessionName,
            "start_time": ISO8601DateFormatter().string(from: startTime),
            "end_time": endTime.map { ISO8601DateFormatter().string(from: $0) } ?? "",
            "duration_seconds": duration,
            "sample_count": sampleCount,
            "notes": notes,
            "label": label ?? "",
            "device": deviceMetadata.map { [
                "name": $0.deviceName,
                "firmware": $0.firmwareVersion ?? "",
                "battery": $0.batteryLevel ?? 0,
                "chip": $0.chipType
            ] } ?? [:],
            "quality": qualityMetrics.map { [
                "total_packets": $0.totalPackets,
                "good_packets": $0.goodPackets,
                "interpolated_packets": $0.interpolatedPackets,
                "suspect_packets": $0.suspectPackets,
                "dropped_packets": $0.droppedPackets,
                "average_hz": $0.averageHz,
                "min_hz": $0.minHz,
                "max_hz": $0.maxHz,
                "good_packet_percentage": $0.goodPacketPercentage
            ] } ?? [:]
        ]

        guard let jsonData = try? JSONSerialization.data(withJSONObject: metadata, options: .prettyPrinted),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return nil
        }

        return jsonString
    }

    /// File-safe name for exports
    var filenameSafeName: String {
        let dateStr = Self.filenameFormatter.string(from: startTime)
        let safeName = sessionName
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        return "\(dateStr)_\(safeName)"
    }

    // MARK: - Formatters

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()

    private static let filenameFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return formatter
    }()
}
