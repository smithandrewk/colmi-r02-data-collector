//
//  MainView.swift
//  colmi-app
//
//  Main view for Colmi R02 connection and testing
//

import SwiftUI
import Charts

struct MainView: View {
    @StateObject private var bleManager = BLEManager()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Connection Status Card
                    ConnectionStatusCard(bleManager: bleManager)

                    // Accelerometer Chart (when streaming)
                    if bleManager.isStreaming && !bleManager.recentReadings.isEmpty {
                        AccelerometerChart(bleManager: bleManager)
                    }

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

                // Sweep Results
                if !bleManager.sweepResults.isEmpty {
                    SweepResultsView(bleManager: bleManager)
                }

                    // Log Viewer
                    LogViewer(bleManager: bleManager)
                }
                .padding()
            }
            .navigationTitle("Colmi R02")
            .navigationBarTitleDisplayMode(.inline)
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

            if let firmware = bleManager.firmwareVersion {
                HStack {
                    Image(systemName: "cpu")
                    Text("FW: \(firmware)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if let deviceInfo = bleManager.deviceInfo {
                HStack {
                    Image(systemName: "info.circle")
                    Text("\(deviceInfo)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            // Streaming stats
            if bleManager.isStreaming {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: "waveform.path.ecg")
                            .foregroundColor(.green)
                        Text("Streaming")
                            .font(.subheadline)
                            .foregroundColor(.green)
                    }
                    HStack(spacing: 12) {
                        Text("\(bleManager.packetCount) samples")
                            .font(.caption)
                        Text("•")
                            .font(.caption)
                        Text("\(String(format: "%.1f", bleManager.samplesPerSecond)) Hz")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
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
            Text("Found Devices (\(bleManager.discoveredRings.count))")
                .font(.headline)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(bleManager.discoveredRings, id: \.peripheral.identifier) { item in
                        Button(action: {
                            bleManager.connect(to: item.peripheral)
                        }) {
                            HStack {
                                // Signal strength indicator
                                signalIcon(for: item.rssi)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.peripheral.name ?? "Unknown Device")
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                    HStack(spacing: 4) {
                                        Text("\(item.rssi) dBm")
                                            .font(.caption2)
                                            .foregroundColor(signalColor(for: item.rssi))
                                        Text("•")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                        Text(item.peripheral.identifier.uuidString.prefix(8) + "...")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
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
            .frame(maxHeight: 300)
        }
    }

    private func signalIcon(for rssi: Int) -> some View {
        let icon: String
        if rssi > -50 {
            icon = "antenna.radiowaves.left.and.right"
        } else if rssi > -70 {
            icon = "wifi.circle"
        } else {
            icon = "wifi.slash"
        }
        return Image(systemName: icon)
            .foregroundColor(signalColor(for: rssi))
            .font(.caption)
    }

    private func signalColor(for rssi: Int) -> Color {
        if rssi > -50 {
            return .green  // Strong signal (close)
        } else if rssi > -70 {
            return .orange // Medium signal
        } else {
            return .red    // Weak signal (far)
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

            // Streaming controls
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Button("🎯 Start (Default)") {
                        bleManager.enableSensorStreaming(variant: 0)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .font(.caption)

                    Button("🛑 Stop") {
                        bleManager.disableSensorStreaming()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .font(.caption)
                }

                HStack(spacing: 8) {
                    Button("🧪 Test: 0x01") {
                        bleManager.enableSensorStreaming(variant: 1)
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)

                    Button("🧪 Test: 50Hz") {
                        bleManager.enableSensorStreaming(variant: 2)
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                }

                Text("Experiment with different streaming modes")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Divider()

            // Parameter Sweep
            VStack(spacing: 8) {
                Button(action: { bleManager.startParameterSweep() }) {
                    Label(bleManager.isSweeping ? "🔬 Sweeping..." : "🔬 Find 50Hz Mode", systemImage: "waveform.path")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(bleManager.isSweeping || bleManager.isStreaming)

                Text("Tests 12 configurations × 10s each (~2 mins total)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Divider()

            // Known commands
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Button("Battery") {
                        bleManager.queryBattery()
                    }
                    .buttonStyle(.bordered)

                    Button("Set Time") {
                        bleManager.setTime()
                    }
                    .buttonStyle(.bordered)
                }

                HStack(spacing: 8) {
                    Button("🔍 Firmware Version") {
                        bleManager.queryFirmwareVersion()
                    }
                    .buttonStyle(.bordered)

                    Button("🔍 Device Info") {
                        bleManager.queryDeviceInfo()
                    }
                    .buttonStyle(.bordered)
                }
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

// MARK: - Sweep Results View

struct SweepResultsView: View {
    @ObservedObject var bleManager: BLEManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Sweep Results")
                    .font(.headline)

                Spacer()

                if let best = bleManager.sweepResults.max(by: { $0.averageHz < $1.averageHz }) {
                    if best.success {
                        Label("FOUND!", systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                    }
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(bleManager.sweepResults) { result in
                        HStack {
                            Text(result.configName)
                                .font(.caption)
                                .foregroundColor(.primary)

                            Spacer()

                            Text(String(format: "%.2f Hz", result.averageHz))
                                .font(.caption.monospacedDigit())
                                .foregroundColor(result.success ? .green : .secondary)

                            if result.success {
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundColor(.yellow)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .frame(maxHeight: 200)
        }
        .padding()
        .background(Color.purple.opacity(0.1))
        .cornerRadius(10)
    }
}

// MARK: - Accelerometer Chart

struct AccelerometerChart: View {
    @ObservedObject var bleManager: BLEManager

    // Helper struct for chart data
    struct ChartDataPoint: Identifiable {
        let id = UUID()
        let index: Int
        let value: Int16
        let axis: String
    }

    var chartData: [ChartDataPoint] {
        var points: [ChartDataPoint] = []
        for (index, reading) in bleManager.recentReadings.enumerated() {
            points.append(ChartDataPoint(index: index, value: reading.accX, axis: "X"))
            points.append(ChartDataPoint(index: index, value: reading.accY, axis: "Y"))
            points.append(ChartDataPoint(index: index, value: reading.accZ, axis: "Z"))
        }
        return points
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Accelerometer Data")
                .font(.headline)

            Chart(chartData) { point in
                LineMark(
                    x: .value("Sample", point.index),
                    y: .value("Acceleration", point.value),
                    series: .value("Axis", point.axis)
                )
                .foregroundStyle(by: .value("Axis", point.axis))
                .interpolationMethod(.catmullRom)
            }
            .chartForegroundStyleScale([
                "X": .red,
                "Y": .green,
                "Z": .blue
            ])
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            .frame(height: 200)

            // Legend
            HStack(spacing: 16) {
                Label("X", systemImage: "circle.fill")
                    .foregroundColor(.red)
                    .font(.caption)
                Label("Y", systemImage: "circle.fill")
                    .foregroundColor(.green)
                    .font(.caption)
                Label("Z", systemImage: "circle.fill")
                    .foregroundColor(.blue)
                    .font(.caption)

                Spacer()

                if let latest = bleManager.recentReadings.last {
                    Text("X:\(latest.accX) Y:\(latest.accY) Z:\(latest.accZ)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color.blue.opacity(0.1))
        .cornerRadius(10)
    }
}

// MARK: - Preview

#Preview {
    MainView()
}
