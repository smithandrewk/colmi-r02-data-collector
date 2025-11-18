//
//  DataCollectionManager.swift
//  colmi-app
//
//  Manages recording sessions and data persistence
//

import Foundation
import Combine

/// Manager for data collection sessions
class DataCollectionManager: ObservableObject {
    @Published var currentSession: RecordingSession?
    @Published var isRecording = false
    @Published var sessions: [RecordingSession] = []
    @Published var lastError: String?

    private let fileManager = FileManager.default
    private let sessionsFileName = "sessions_index.json"

    init() {
        loadSessions()
    }

    // MARK: - Session Control

    /// Start a new recording session
    func startSession(name: String = "", notes: String = "", label: String? = nil) {
        guard currentSession == nil else {
            lastError = "A session is already recording"
            return
        }

        let session = RecordingSession(sessionName: name, notes: notes, label: label)
        currentSession = session
        isRecording = true
        lastError = nil

        print("📝 Started recording session: \(session.sessionName)")
    }

    /// Add a reading to the current session
    func addReading(_ reading: AccelerometerReading) {
        guard let session = currentSession else { return }
        session.addReading(reading)
    }

    /// Stop the current session and save it
    func stopSession(deviceMetadata: DeviceMetadata?) {
        guard let session = currentSession else {
            lastError = "No active session to stop"
            return
        }

        session.finalize(deviceMetadata: deviceMetadata)
        isRecording = false
        currentSession = nil

        // Add to sessions list
        sessions.insert(session, at: 0)

        // Save to disk
        saveSession(session)
        saveSessions()

        print("✅ Stopped session: \(session.sessionName) - \(session.sampleCount) samples")
    }

    /// Cancel the current session without saving
    func cancelSession() {
        guard currentSession != nil else { return }
        currentSession = nil
        isRecording = false
        lastError = nil
        print("❌ Cancelled recording session")
    }

    // MARK: - File Persistence

    /// Get the documents directory URL
    private func getDocumentsDirectory() -> URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Get the sessions directory URL (creates if needed)
    private func getSessionsDirectory() -> URL {
        let url = getDocumentsDirectory().appendingPathComponent("Sessions", isDirectory: true)
        try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Save a session to disk (CSV + metadata JSON)
    private func saveSession(_ session: RecordingSession) {
        let sessionsDir = getSessionsDirectory()
        let sessionFolder = sessionsDir.appendingPathComponent(session.id.uuidString, isDirectory: true)

        do {
            // Create session folder
            try fileManager.createDirectory(at: sessionFolder, withIntermediateDirectories: true)

            // Save CSV data
            let csvURL = sessionFolder.appendingPathComponent("\(session.filenameSafeName).csv")
            try session.toCSV().write(to: csvURL, atomically: true, encoding: .utf8)

            // Save metadata JSON
            if let metadataJSON = session.metadataToJSON() {
                let metadataURL = sessionFolder.appendingPathComponent("metadata.json")
                try metadataJSON.write(to: metadataURL, atomically: true, encoding: .utf8)
            }

            print("💾 Saved session to: \(sessionFolder.path)")
        } catch {
            lastError = "Failed to save session: \(error.localizedDescription)"
            print("❌ Error saving session: \(error)")
        }
    }

    /// Save sessions index to disk
    private func saveSessions() {
        let indexURL = getDocumentsDirectory().appendingPathComponent(sessionsFileName)

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(sessions)
            try data.write(to: indexURL)
            print("💾 Saved sessions index: \(sessions.count) sessions")
        } catch {
            lastError = "Failed to save sessions index: \(error.localizedDescription)"
            print("❌ Error saving sessions index: \(error)")
        }
    }

    /// Load sessions from disk
    private func loadSessions() {
        let indexURL = getDocumentsDirectory().appendingPathComponent(sessionsFileName)

        guard fileManager.fileExists(atPath: indexURL.path) else {
            print("ℹ️ No existing sessions index found")
            return
        }

        do {
            let data = try Data(contentsOf: indexURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            sessions = try decoder.decode([RecordingSession].self, from: data)
            print("📂 Loaded \(sessions.count) sessions from disk")
        } catch {
            lastError = "Failed to load sessions: \(error.localizedDescription)"
            print("❌ Error loading sessions: \(error)")
        }
    }

    // MARK: - Session Management

    /// Delete a session
    func deleteSession(_ session: RecordingSession) {
        // Remove from list
        sessions.removeAll { $0.id == session.id }

        // Delete from disk
        let sessionFolder = getSessionsDirectory().appendingPathComponent(session.id.uuidString)
        try? fileManager.removeItem(at: sessionFolder)

        // Update index
        saveSessions()

        print("🗑️ Deleted session: \(session.sessionName)")
    }

    /// Export a session (returns file URLs for sharing)
    func exportSession(_ session: RecordingSession) -> [URL] {
        let sessionFolder = getSessionsDirectory().appendingPathComponent(session.id.uuidString)
        var urls: [URL] = []

        // CSV file
        let csvURL = sessionFolder.appendingPathComponent("\(session.filenameSafeName).csv")
        if fileManager.fileExists(atPath: csvURL.path) {
            urls.append(csvURL)
        }

        // Metadata JSON
        let metadataURL = sessionFolder.appendingPathComponent("metadata.json")
        if fileManager.fileExists(atPath: metadataURL.path) {
            urls.append(metadataURL)
        }

        return urls
    }

    /// Get session file size in bytes
    func getSessionSize(_ session: RecordingSession) -> Int64 {
        let sessionFolder = getSessionsDirectory().appendingPathComponent(session.id.uuidString)
        var totalSize: Int64 = 0

        if let enumerator = fileManager.enumerator(at: sessionFolder, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let fileURL as URL in enumerator {
                if let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                   let fileSize = resourceValues.fileSize {
                    totalSize += Int64(fileSize)
                }
            }
        }

        return totalSize
    }

    /// Format bytes to human-readable string
    static func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    /// Get total storage used by all sessions
    var totalStorageUsed: Int64 {
        sessions.reduce(0) { $0 + getSessionSize($1) }
    }

    /// Clear all sessions (with confirmation)
    func clearAllSessions() {
        for session in sessions {
            let sessionFolder = getSessionsDirectory().appendingPathComponent(session.id.uuidString)
            try? fileManager.removeItem(at: sessionFolder)
        }
        sessions.removeAll()
        saveSessions()
        print("🗑️ Cleared all sessions")
    }
}
