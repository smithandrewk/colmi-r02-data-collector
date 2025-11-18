//
//  RecordingControlsView.swift
//  colmi-app
//
//  Recording controls UI for data collection
//

import SwiftUI

struct RecordingControlsView: View {
    @ObservedObject var bleManager: BLEManager
    @ObservedObject var dataManager: DataCollectionManager

    @State private var showingStartSheet = false
    @State private var sessionName = ""
    @State private var sessionNotes = ""
    @State private var sessionLabel = ""
    @State private var elapsedTime: TimeInterval = 0
    @State private var timer: Timer?

    var body: some View {
        VStack(spacing: 16) {
            if dataManager.isRecording {
                recordingStatusCard
            } else {
                startRecordingCard
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
        .onChange(of: dataManager.isRecording) { isRecording in
            if isRecording {
                startTimer()
            } else {
                stopTimer()
            }
        }
        .sheet(isPresented: $showingStartSheet) {
            StartRecordingSheet(
                sessionName: $sessionName,
                sessionNotes: $sessionNotes,
                sessionLabel: $sessionLabel,
                onStart: {
                    startRecording()
                }
            )
        }
    }

    private var startRecordingCard: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "record.circle")
                    .font(.title2)
                Text("Data Collection")
                    .font(.headline)
                Spacer()
            }

            if bleManager.isConnected {
                Button(action: {
                    showingStartSheet = true
                }) {
                    HStack {
                        Image(systemName: "play.circle.fill")
                        Text("Start Recording")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
            } else {
                Text("Connect to device to start recording")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(10)
            }
        }
    }

    private var recordingStatusCard: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 12, height: 12)
                        .opacity(pulseOpacity())
                    Text("RECORDING")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.red)
                }
                Spacer()
            }

            if let session = dataManager.currentSession {
                VStack(spacing: 8) {
                    HStack {
                        Text(session.sessionName)
                            .font(.title3)
                            .fontWeight(.semibold)
                        Spacer()
                    }

                    HStack(spacing: 16) {
                        Label(formatDuration(elapsedTime), systemImage: "clock")
                            .font(.subheadline)
                            .monospacedDigit()

                        Label("\(session.sampleCount)", systemImage: "chart.line.uptrend.xyaxis")
                            .font(.subheadline)

                        Spacer()
                    }
                    .foregroundColor(.secondary)

                    if !session.label.isNilOrEmpty {
                        HStack {
                            Text(session.label!)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.2))
                                .cornerRadius(4)
                            Spacer()
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                Button(action: {
                    cancelRecording()
                }) {
                    HStack {
                        Image(systemName: "xmark.circle.fill")
                        Text("Cancel")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray5))
                    .foregroundColor(.primary)
                    .cornerRadius(10)
                }

                Button(action: {
                    stopRecording()
                }) {
                    HStack {
                        Image(systemName: "stop.circle.fill")
                        Text("Stop & Save")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
            }
        }
    }

    // MARK: - Actions

    private func startRecording() {
        // Start BLE streaming if not already streaming (accelerometer only, no LEDs!)
        if !bleManager.isStreaming {
            bleManager.enableAccelerometerOnly()
        }

        // Start recording session
        dataManager.startSession(
            name: sessionName.isEmpty ? "Session \(Date().formatted(.dateTime.month().day().hour().minute()))" : sessionName,
            notes: sessionNotes,
            label: sessionLabel.isEmpty ? nil : sessionLabel
        )

        // Reset form
        sessionName = ""
        sessionNotes = ""
        sessionLabel = ""
        elapsedTime = 0

        showingStartSheet = false
    }

    private func stopRecording() {
        // Collect device metadata
        let deviceMetadata = DeviceMetadata(
            deviceName: bleManager.connectedDevice?.name ?? "Unknown",
            firmwareVersion: bleManager.firmwareVersion,
            batteryLevel: bleManager.batteryLevel,
            chipType: "RTL8762ESF (RY02)"
        )

        // Stop session and streaming
        dataManager.stopSession(deviceMetadata: deviceMetadata)
        bleManager.disableSensorStreaming()
    }

    private func cancelRecording() {
        // Cancel session and stop streaming
        dataManager.cancelSession()
        bleManager.disableSensorStreaming()
    }

    // MARK: - Timer

    private func startTimer() {
        elapsedTime = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            if let session = dataManager.currentSession {
                elapsedTime = Date().timeIntervalSince(session.startTime)
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        elapsedTime = 0
    }

    // MARK: - Helpers

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) / 60 % 60
        let seconds = Int(duration) % 60

        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    private func pulseOpacity() -> Double {
        // Simple pulse animation for recording indicator
        return 1.0
    }
}

struct StartRecordingSheet: View {
    @Binding var sessionName: String
    @Binding var sessionNotes: String
    @Binding var sessionLabel: String
    let onStart: () -> Void

    @Environment(\.dismiss) private var dismiss

    // Common activity labels
    private let suggestedLabels = [
        "Walking", "Running", "Sitting", "Standing",
        "Sleeping", "Typing", "Writing", "Eating",
        "Exercise", "Driving", "Cooking", "Cleaning"
    ]

    var body: some View {
        NavigationView {
            Form {
                Section("Session Details") {
                    TextField("Session Name (optional)", text: $sessionName)
                    TextField("Notes (optional)", text: $sessionNotes, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("Activity Label (for ML training)") {
                    TextField("Label (optional)", text: $sessionLabel)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(suggestedLabels, id: \.self) { label in
                                Button(action: {
                                    sessionLabel = label
                                }) {
                                    Text(label)
                                        .font(.caption)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(sessionLabel == label ? Color.blue : Color(.systemGray6))
                                        .foregroundColor(sessionLabel == label ? .white : .primary)
                                        .cornerRadius(16)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    Button(action: {
                        onStart()
                        dismiss()
                    }) {
                        HStack {
                            Image(systemName: "record.circle.fill")
                            Text("Start Recording")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .foregroundColor(.white)
                    }
                    .listRowBackground(Color.green)
                }
            }
            .navigationTitle("New Recording")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// Helper extension
extension Optional where Wrapped == String {
    var isNilOrEmpty: Bool {
        return self == nil || self?.isEmpty == true
    }
}

#Preview {
    RecordingControlsView(
        bleManager: BLEManager(),
        dataManager: DataCollectionManager()
    )
    .padding()
}
