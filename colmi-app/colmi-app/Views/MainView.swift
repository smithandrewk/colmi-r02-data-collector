//
//  MainView.swift
//  colmi-app
//
//  Main view for Colmi R02 connection and testing
//

import SwiftUI

struct MainView: View {
    @StateObject private var bleManager = BLEManager()

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Connection Status Card
                ConnectionStatusCard(bleManager: bleManager)

                // Action Buttons
                ActionButtons(bleManager: bleManager)

                // Discovered Rings List
                if !bleManager.discoveredRings.isEmpty {
                    DiscoveredRingsList(bleManager: bleManager)
                }

                // Test Commands (when ready)
                if bleManager.connectionState == .ready {
                    TestCommandsSection(bleManager: bleManager)
                }

                // Log Viewer
                LogViewer(bleManager: bleManager)

                Spacer()
            }
            .padding()
            .navigationTitle("Colmi R02 Debug")
        }
    }
}

// MARK: - Connection Status Card

struct ConnectionStatusCard: View {
    @ObservedObject var bleManager: BLEManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 12, height: 12)

                Text(bleManager.connectionState.description)
                    .font(.headline)

                Spacer()

                if let rssi = bleManager.rssi {
                    Text("Signal: \(rssi) dBm")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if let battery = bleManager.batteryLevel {
                HStack {
                    Image(systemName: "battery.75")
                    Text("\(battery)%")
                        .font(.subheadline)
                }
            }

            if !bleManager.lastReceivedData.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Last Data:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(bleManager.lastReceivedData)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.blue)
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(10)
    }

    private var statusColor: Color {
        switch bleManager.connectionState {
        case .ready:
            return .green
        case .connected, .discovering:
            return .blue
        case .scanning, .connecting:
            return .orange
        case .disconnected:
            return .gray
        case .poweredOff, .error:
            return .red
        }
    }
}

// MARK: - Action Buttons

struct ActionButtons: View {
    @ObservedObject var bleManager: BLEManager

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                if bleManager.connectionState == .disconnected ||
                   bleManager.connectionState == .poweredOff {
                    Button(action: { bleManager.startScanning() }) {
                        Label("Scan for Ring", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(bleManager.connectionState == .poweredOff)
                }

                if bleManager.connectionState == .scanning {
                    Button(action: { bleManager.stopScanning() }) {
                        Label("Stop Scan", systemImage: "stop.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                if bleManager.connectionState == .ready ||
                   bleManager.connectionState == .connected {
                    Button(action: { bleManager.disconnect() }) {
                        Label("Disconnect", systemImage: "xmark.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
            }

            // Debug: Scan All Devices button
            if bleManager.connectionState == .disconnected ||
               bleManager.connectionState == .poweredOff {
                Button(action: { bleManager.startScanning(scanAll: true) }) {
                    Label("🔍 Scan ALL Devices (Debug)", systemImage: "antenna.radiowaves.left.and.right")
                        .font(.caption)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(bleManager.connectionState == .poweredOff)
            }
        }
    }
}

// MARK: - Discovered Rings List

struct DiscoveredRingsList: View {
    @ObservedObject var bleManager: BLEManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Found Rings (\(bleManager.discoveredRings.count))")
                .font(.headline)

            ForEach(bleManager.discoveredRings, id: \.identifier) { peripheral in
                Button(action: {
                    bleManager.connect(to: peripheral)
                }) {
                    HStack {
                        Image(systemName: "circle.fill")
                            .foregroundColor(.blue)
                            .font(.caption)

                        VStack(alignment: .leading) {
                            Text(peripheral.name ?? "Unknown Ring")
                                .font(.subheadline)
                            Text(peripheral.identifier.uuidString)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Test Commands Section

struct TestCommandsSection: View {
    @ObservedObject var bleManager: BLEManager
    @State private var testCommandId: String = "10"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Test Commands")
                .font(.headline)

            // Known commands
            HStack(spacing: 8) {
                Button("Battery Query") {
                    bleManager.queryBattery()
                }
                .buttonStyle(.bordered)

                Button("Set Time") {
                    bleManager.setTime()
                }
                .buttonStyle(.bordered)
            }

            Divider()

            // Command discovery
            VStack(alignment: .leading, spacing: 8) {
                Text("Command Discovery")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                HStack {
                    Text("0x")
                    TextField("ID", text: $testCommandId)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                        .keyboardType(.asciiCapable)

                    Button("Send") {
                        if let commandId = UInt8(testCommandId, radix: 16) {
                            bleManager.sendTestCommand(commandId)
                        }
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()
                }

                Text("Try: 0x10, 0x20, 0x30, 0x40, etc.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color.green.opacity(0.1))
        .cornerRadius(10)
    }
}

// MARK: - Log Viewer

struct LogViewer: View {
    @ObservedObject var bleManager: BLEManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Log")
                    .font(.headline)

                Spacer()

                Button("Clear") {
                    bleManager.logMessages.removeAll()
                }
                .font(.caption)
                .buttonStyle(.bordered)
            }

            ScrollView {
                ScrollViewReader { proxy in
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(bleManager.logMessages.enumerated()), id: \.offset) { index, message in
                            Text(message)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(.primary)
                                .id(index)
                        }
                    }
                    .onChange(of: bleManager.logMessages.count) { _ in
                        if let last = bleManager.logMessages.indices.last {
                            withAnimation {
                                proxy.scrollTo(last, anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .frame(height: 200)
            .padding(8)
            .background(Color.black.opacity(0.05))
            .cornerRadius(8)
        }
    }
}

// MARK: - Preview

#Preview {
    MainView()
}
