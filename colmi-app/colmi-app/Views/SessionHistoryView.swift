//
//  SessionHistoryView.swift
//  colmi-app
//
//  View for managing past recording sessions
//

import SwiftUI

struct SessionHistoryView: View {
    @ObservedObject var dataManager: DataCollectionManager
    @State private var showingExportSheet = false
    @State private var selectedSession: RecordingSession?
    @State private var showingDeleteConfirmation = false
    @State private var sessionToDelete: RecordingSession?

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if dataManager.sessions.isEmpty {
                    emptyStateView
                } else {
                    sessionsList
                }
            }
            .navigationTitle("Session History")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !dataManager.sessions.isEmpty {
                        Menu {
                            Button(role: .destructive, action: {
                                showingDeleteConfirmation = true
                            }) {
                                Label("Clear All Sessions", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .sheet(item: $selectedSession) { session in
                SessionDetailView(session: session, dataManager: dataManager)
            }
            .alert("Delete All Sessions?", isPresented: $showingDeleteConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Delete All", role: .destructive) {
                    dataManager.clearAllSessions()
                }
            } message: {
                Text("This will permanently delete all \(dataManager.sessions.count) sessions. This action cannot be undone.")
            }
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            Text("No Sessions Yet")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Start recording to collect accelerometer data")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var sessionsList: some View {
        List {
            Section {
                Text("Total: \(dataManager.sessions.count) sessions • \(DataCollectionManager.formatBytes(dataManager.totalStorageUsed))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            ForEach(dataManager.sessions) { session in
                SessionRowView(session: session)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedSession = session
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            sessionToDelete = session
                            dataManager.deleteSession(session)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
            }
        }
    }
}

struct SessionRowView: View {
    let session: RecordingSession

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(session.sessionName)
                    .font(.headline)
                Spacer()
                if let label = session.label {
                    Text(label)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.2))
                        .cornerRadius(4)
                }
            }

            HStack(spacing: 12) {
                Label("\(session.sampleCount) samples", systemImage: "chart.line.uptrend.xyaxis")
                    .font(.caption)

                Label(formatDuration(session.duration), systemImage: "clock")
                    .font(.caption)

                if let metrics = session.qualityMetrics {
                    Label(String(format: "%.1f%%", metrics.goodPacketPercentage), systemImage: "checkmark.circle")
                        .font(.caption)
                        .foregroundColor(metrics.goodPacketPercentage >= 95 ? .green : .orange)
                }
            }
            .foregroundColor(.secondary)

            Text(formatDate(session.startTime))
                .font(.caption2)
                .foregroundColor(.secondary)

            if !session.notes.isEmpty {
                Text(session.notes)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) / 60 % 60
        let seconds = Int(duration) % 60

        if hours > 0 {
            return String(format: "%dh %dm %ds", hours, minutes, seconds)
        } else if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%ds", seconds)
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct SessionDetailView: View {
    let session: RecordingSession
    let dataManager: DataCollectionManager

    @Environment(\.dismiss) private var dismiss
    @State private var showingShareSheet = false

    var body: some View {
        NavigationView {
            List {
                Section("Session Info") {
                    InfoRow(label: "Name", value: session.sessionName)
                    InfoRow(label: "Duration", value: formatDuration(session.duration))
                    InfoRow(label: "Samples", value: "\(session.sampleCount)")
                    InfoRow(label: "Started", value: formatDate(session.startTime))
                    if let endTime = session.endTime {
                        InfoRow(label: "Ended", value: formatDate(endTime))
                    }
                    if let label = session.label {
                        InfoRow(label: "Label", value: label)
                    }
                }

                if !session.notes.isEmpty {
                    Section("Notes") {
                        Text(session.notes)
                            .font(.body)
                    }
                }

                if let device = session.deviceMetadata {
                    Section("Device") {
                        InfoRow(label: "Name", value: device.deviceName)
                        InfoRow(label: "Chip", value: device.chipType)
                        if let firmware = device.firmwareVersion {
                            InfoRow(label: "Firmware", value: firmware)
                        }
                        if let battery = device.batteryLevel {
                            InfoRow(label: "Battery", value: "\(battery)%")
                        }
                    }
                }

                if let metrics = session.qualityMetrics {
                    Section("Quality Metrics") {
                        InfoRow(label: "Total Packets", value: "\(metrics.totalPackets)")
                        InfoRow(label: "Good Packets", value: "\(metrics.goodPackets) (\(String(format: "%.1f%%", metrics.goodPacketPercentage)))")
                        InfoRow(label: "Interpolated", value: "\(metrics.interpolatedPackets)")
                        InfoRow(label: "Suspect", value: "\(metrics.suspectPackets)")
                        InfoRow(label: "Dropped", value: "\(metrics.droppedPackets)")
                        InfoRow(label: "Average Hz", value: String(format: "%.2f Hz", metrics.averageHz))
                        InfoRow(label: "Hz Range", value: String(format: "%.2f - %.2f Hz", metrics.minHz, metrics.maxHz))
                    }
                }

                Section("Storage") {
                    InfoRow(label: "File Size", value: DataCollectionManager.formatBytes(dataManager.getSessionSize(session)))
                }

                Section {
                    Button(action: {
                        showingShareSheet = true
                    }) {
                        Label("Export Session", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .navigationTitle("Session Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingShareSheet) {
                if let urls = dataManager.exportSession(session) as? [Any] {
                    ActivityViewController(activityItems: urls)
                }
            }
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) / 60 % 60
        let seconds = Int(duration) % 60

        if hours > 0 {
            return String(format: "%dh %dm %ds", hours, minutes, seconds)
        } else if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%ds", seconds)
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
    }
}

// UIKit wrapper for share sheet
struct ActivityViewController: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    let dataManager = DataCollectionManager()
    return SessionHistoryView(dataManager: dataManager)
}
