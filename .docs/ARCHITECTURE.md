# System Architecture: Colmi R02 Continuous Accelerometer Data Collection

## Executive Summary

This document outlines the system architecture for continuously collecting accelerometer data from a Colmi R02 smart ring to a paired iPhone. The design prioritizes reliability, battery efficiency, and continuous data capture above all else.

**Ultimate Goal**: Continuous, uninterrupted accelerometer data collection while the user wears the ring.

---

## System Overview

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        User's iPhone                        │
│                                                             │
│  ┌──────────────────────────────────────────────────────┐  │
│  │              iOS Application                         │  │
│  │                                                      │  │
│  │  ┌────────────┐  ┌────────────┐  ┌──────────────┐  │  │
│  │  │     UI     │  │   Data     │  │   Storage    │  │  │
│  │  │   Layer    │  │ Processing │  │   Manager    │  │  │
│  │  └──────┬─────┘  └──────┬─────┘  └───────┬──────┘  │  │
│  │         │               │                 │         │  │
│  │         └───────────────┼─────────────────┘         │  │
│  │                         │                           │  │
│  │                  ┌──────┴─────┐                     │  │
│  │                  │    BLE     │                     │  │
│  │                  │  Manager   │                     │  │
│  │                  └──────┬─────┘                     │  │
│  └─────────────────────────┼───────────────────────────┘  │
│                            │                              │
│                     ┌──────┴─────┐                        │
│                     │Core        │                        │
│                     │Bluetooth   │                        │
│                     └──────┬─────┘                        │
└────────────────────────────┼──────────────────────────────┘
                             │
                    ╔════════╧═════════╗
                    ║  BLE Connection  ║
                    ╚════════╤═════════╝
                             │
┌────────────────────────────┼──────────────────────────────┐
│                     ┌──────┴─────┐                        │
│                     │    BLE     │                        │
│                     │ GATT Stack │                        │
│                     └──────┬─────┘                        │
│                            │                              │
│                     ┌──────┴─────┐                        │
│                     │ Firmware   │                        │
│                     │ Controller │                        │
│                     └──────┬─────┘                        │
│                            │                              │
│                     ┌──────┴─────┐                        │
│                     │Accelero-   │                        │
│                     │meter       │                        │
│                     │Sensor      │                        │
│                     └────────────┘                        │
│                                                           │
│                   Colmi R02 Smart Ring                    │
└───────────────────────────────────────────────────────────┘
```

---

## Component Architecture

### 1. iOS Application Layer

The iOS app is built using Swift and SwiftUI with a modular architecture.

#### 1.1 App Structure

```
ColmiAccelerometerApp/
├── App/
│   ├── ColmiAccelerometerApp.swift    # App entry point
│   └── AppState.swift                  # Global app state
│
├── Views/
│   ├── MainView.swift                  # Primary UI
│   ├── ConnectionStatusView.swift      # Connection status
│   ├── DataVisualizationView.swift     # Real-time graphs
│   ├── SettingsView.swift              # Configuration
│   └── ExportView.swift                # Data export UI
│
├── ViewModels/
│   ├── MainViewModel.swift             # Main view logic
│   └── SettingsViewModel.swift         # Settings logic
│
├── BLE/
│   ├── BLEManager.swift                # Core BLE management
│   ├── RingConnection.swift            # Ring-specific logic
│   ├── PacketBuilder.swift             # Command packet creation
│   ├── PacketParser.swift              # Response parsing
│   └── BLEConstants.swift              # UUIDs and constants
│
├── Data/
│   ├── AccelerometerData.swift         # Data model
│   ├── DataBuffer.swift                # In-memory buffering
│   ├── DataValidator.swift             # Data validation
│   └── DataProcessor.swift             # Processing pipeline
│
├── Storage/
│   ├── StorageManager.swift            # File I/O management
│   ├── CSVExporter.swift               # CSV export
│   └── DataArchiver.swift              # Data cleanup/rotation
│
├── Services/
│   ├── ConnectionMonitor.swift         # Connection health
│   ├── ReconnectionManager.swift       # Auto-reconnection
│   └── BackgroundTaskManager.swift     # Background handling
│
└── Utils/
    ├── Logger.swift                    # Logging utility
    ├── Extensions.swift                # Swift extensions
    └── Constants.swift                 # App constants
```

---

### 2. BLE Manager Architecture

The BLE Manager is the core component responsible for all ring communication.

#### 2.1 State Machine

```
                    ┌──────────────┐
                    │ Uninitialized│
                    └──────┬───────┘
                           │
                    ┌──────▼───────┐
                    │   Powered    │
                    │     Off      │
                    └──────┬───────┘
                           │
                    ┌──────▼───────┐
              ┌─────┤   Scanning   │
              │     └──────┬───────┘
              │            │
              │     ┌──────▼───────┐
              │     │  Connecting  │
              │     └──────┬───────┘
              │            │
              │     ┌──────▼───────┐
              │     │  Connected   │
              │     └──────┬───────┘
              │            │
              │     ┌──────▼───────┐
              │     │ Discovering  │
              │     │  Services    │
              │     └──────┬───────┘
              │            │
              │     ┌──────▼───────┐
              │     │Subscribed to │
              │     │Notifications │
              │     └──────┬───────┘
              │            │
              │     ┌──────▼───────┐
              │     │  Streaming   │◄─────┐
              │     │    Data      │      │
              │     └──────┬───────┘      │
              │            │              │
              │     ┌──────▼───────┐      │
              │     │Disconnected  │      │
              │     └──────┬───────┘      │
              │            │              │
              └────────────┴──────────────┘
                   (Reconnection Loop)
```

#### 2.2 BLE Manager Responsibilities

1. **Device Discovery**
   - Scan for ring with known service UUID
   - Filter for Colmi R02 devices
   - Cache discovered peripherals

2. **Connection Management**
   - Establish and maintain BLE connection
   - Handle connection state changes
   - Manage connection parameters

3. **Service Discovery**
   - Discover GATT services
   - Discover characteristics (RX/TX)
   - Subscribe to TX notifications

4. **Command Handling**
   - Build command packets
   - Send commands to ring
   - Handle command responses

5. **Data Reception**
   - Receive notification callbacks
   - Validate packet checksums
   - Parse accelerometer data
   - Forward to data processing pipeline

6. **Error Recovery**
   - Detect disconnections
   - Implement reconnection logic
   - Handle BLE errors gracefully

---

### 3. Data Processing Pipeline

```
Ring TX Notification
       │
       ▼
┌──────────────┐
│   Receive    │  ← Raw 16-byte packet
│   Packet     │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│   Validate   │  ← Checksum verification
│   Checksum   │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│    Parse     │  ← Extract accX, accY, accZ
│     Data     │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│  Timestamp   │  ← Add iPhone timestamp
│     Data     │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│   Validate   │  ← Range checking
│    Values    │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│   Buffer     │  ← In-memory buffer
│     Data     │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│  Batch Write │  ← Write to disk periodically
│   to Disk    │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│   Archive    │  ← Optional: real-time visualization
│   Complete   │
└──────────────┘
```

#### 3.1 Data Model

```swift
struct AccelerometerReading {
    let timestamp: Date           // iPhone timestamp
    let accX: Int16              // X-axis acceleration
    let accY: Int16              // Y-axis acceleration
    let accZ: Int16              // Z-axis acceleration
    let sequenceNumber: UInt32?  // Optional sequence tracking
    let ringTimestamp: UInt32?   // Optional ring timestamp
}
```

#### 3.2 Buffering Strategy

- **In-Memory Buffer**: Circular buffer of 1000 readings (configurable)
- **Batch Write**: Flush to disk every 100 readings or 2 seconds
- **Overflow Protection**: Drop oldest data if buffer full (log warning)
- **Crash Recovery**: Periodic flush ensures minimal data loss

---

### 4. Storage Architecture

#### 4.1 File Organization

```
iPhone Documents/
└── ColmiAccelerometer/
    ├── active/
    │   └── session_20251113_143022.csv    # Active collection file
    ├── completed/
    │   ├── session_20251113_080000.csv
    │   ├── session_20251113_100000.csv
    │   └── ...
    ├── exported/
    │   └── export_20251113.zip
    └── logs/
        └── app_log_20251113.txt
```

#### 4.2 CSV Format

```csv
timestamp,unix_ms,accX,accY,accZ,quality
2025-11-13T14:30:22.123Z,1699886422123,372,291,-1859,good
2025-11-13T14:30:22.143Z,1699886422143,380,285,-1862,good
2025-11-13T14:30:22.163Z,1699886422163,375,290,-1860,good
...
```

**Fields**:
- `timestamp`: ISO 8601 format
- `unix_ms`: Unix milliseconds for easy processing
- `accX`, `accY`, `accZ`: Three-axis accelerometer values
- `quality`: Data quality indicator (good, interpolated, suspect)

#### 4.3 Storage Management

- **Active Session**: Single active CSV file
- **Session Rotation**: New file every 12 hours or 1M readings
- **Compression**: Optionally compress completed sessions
- **Auto-cleanup**: Delete sessions older than 30 days (configurable)
- **Export**: Bundle sessions into ZIP for export

---

### 5. Reconnection Strategy

Critical for continuous data collection.

#### 5.1 Reconnection Logic

```
Disconnection Detected
       │
       ▼
┌──────────────┐
│ Stop Active  │
│  Streaming   │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│  Mark Gap in │
│   Data Log   │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│Wait: Backoff │  ← Exponential: 1s, 2s, 4s, 8s, 30s (max)
│   Period     │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│Scan for Ring │
└──────┬───────┘
       │
       ├─ Found ──────┐
       │              ▼
       │     ┌──────────────┐
       │     │  Reconnect   │
       │     └──────┬───────┘
       │            │
       │            ▼
       │     ┌──────────────┐
       │     │ Resubscribe  │
       │     │    to TX     │
       │     └──────┬───────┘
       │            │
       │            ▼
       │     ┌──────────────┐
       │     │ Sync Time    │
       │     └──────┬───────┘
       │            │
       │            ▼
       │     ┌──────────────┐
       │     │ Re-enable    │
       │     │  Streaming   │
       │     └──────┬───────┘
       │            │
       │            ▼
       │     ┌──────────────┐
       │     │   Resume     │
       │     │ Data Flow    │
       │     └──────────────┘
       │
       └─ Not Found ─┘
           (Retry)
```

#### 5.2 Reconnection Parameters

- **Initial Delay**: 1 second
- **Max Delay**: 30 seconds
- **Backoff Factor**: 2x
- **Max Attempts**: Infinite (continuous)
- **Scan Duration**: 5 seconds per attempt
- **Timeout**: 10 seconds for connection attempt

---

### 6. Background Execution

iOS has strict background limitations for BLE apps.

#### 6.1 Background Modes

**Required Info.plist Entry**:
```xml
<key>UIBackgroundModes</key>
<array>
    <string>bluetooth-central</string>
</array>
```

#### 6.2 Background Behavior

```
App Enters Background
       │
       ▼
┌──────────────┐
│ Continue BLE │  ← iOS allows BLE in background
│  Operations  │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│ Reduce UI    │  ← Stop UI updates
│   Updates    │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│ Keep Data    │  ← Continue buffering
│ Collection   │
└──────┬───────┘
       │
       ├─ BLE Event ──────┐
       │                  ▼
       │          ┌──────────────┐
       │          │ Wake App to  │
       │          │Process Data  │
       │          └──────┬───────┘
       │                 │
       │                 ▼
       │          ┌──────────────┐
       │          │ Return to    │
       │          │  Suspended   │
       │          └──────────────┘
       │
       └─ App Suspended ─┘
             (iOS decision)
```

#### 6.3 State Preservation

Implement state preservation to survive app termination:

```swift
// Preserve
- Connection state
- Ring identifier (UUID)
- Current session file
- Buffer contents
- Collection settings

// Restore on launch
- Reconnect to ring
- Resume data collection
- Continue session file
```

---

### 7. User Interface Design

#### 7.1 Main View

```
┌─────────────────────────────────────┐
│  Colmi Accelerometer Collector     │
├─────────────────────────────────────┤
│                                     │
│  ┌────────────────────────────┐    │
│  │ Connection Status          │    │
│  │  ● Connected               │    │
│  │  Ring Battery: 85%         │    │
│  │  Signal: -65 dBm (Good)    │    │
│  └────────────────────────────┘    │
│                                     │
│  ┌────────────────────────────┐    │
│  │ Data Collection            │    │
│  │  Status: Active            │    │
│  │  Duration: 02:45:33        │    │
│  │  Samples: 495,000          │    │
│  │  Rate: 50.2 Hz             │    │
│  └────────────────────────────┘    │
│                                     │
│  ┌────────────────────────────┐    │
│  │ Live Preview               │    │
│  │  [Real-time graph]         │    │
│  │                            │    │
│  └────────────────────────────┘    │
│                                     │
│  [Stop Collection]  [Settings]     │
│                                     │
└─────────────────────────────────────┘
```

#### 7.2 Settings View

- Sampling rate configuration
- Auto-reconnection settings
- Storage location
- Auto-cleanup settings
- Export options
- Debug logging toggle

---

### 8. Error Handling Strategy

#### 8.1 Error Categories

1. **BLE Errors** (recoverable)
   - Connection lost → Auto-reconnect
   - Service discovery failed → Retry
   - Characteristic not found → Reconnect

2. **Data Errors** (tolerable)
   - Invalid checksum → Discard packet
   - Out-of-range values → Log warning
   - Parse failure → Skip packet

3. **Storage Errors** (critical)
   - Disk full → Alert user, stop collection
   - Write failure → Retry, then alert
   - File corruption → Create new file

4. **System Errors** (informational)
   - Bluetooth powered off → Inform user
   - Background execution suspended → Log event
   - Low battery → Suggest charging

#### 8.2 Error Logging

All errors logged to file with:
- Timestamp
- Error type
- Error context
- Stack trace (if applicable)
- Recovery action taken

---

### 9. Performance Considerations

#### 9.1 Memory Management

- **Buffer Size**: Limited to 1000 readings (~10KB)
- **Batch Processing**: Process data in batches
- **Lazy Loading**: Don't load historical data unnecessarily
- **Auto-cleanup**: Remove old files automatically

#### 9.2 CPU Optimization

- **Efficient Parsing**: Minimize allocations
- **Background Queues**: Process data off main thread
- **Throttled UI Updates**: Update UI at 1Hz max
- **Lazy Evaluation**: Parse only when needed

#### 9.3 Battery Optimization

- **Optimized Connection Intervals**: Balance latency vs power
- **Efficient Notifications**: Minimize wakeups
- **Display Sleep**: Allow screen to sleep during collection
- **Background Efficiency**: Minimize background processing

---

### 10. Testing Strategy

#### 10.1 Unit Tests

- Packet checksum calculation
- Data parsing logic
- Buffer management
- File I/O operations

#### 10.2 Integration Tests

- BLE connection flow
- Reconnection logic
- Data pipeline end-to-end
- State preservation

#### 10.3 Real-World Tests

1. **Connection Stability** (8 hours)
   - Continuous operation
   - Monitor disconnections
   - Verify auto-reconnection

2. **Range Testing**
   - Walk away scenarios
   - Verify reconnection
   - Check data gaps

3. **Battery Impact**
   - Measure iPhone battery drain
   - Monitor ring battery
   - Optimize if needed

4. **Background Testing**
   - Lock screen
   - Switch apps
   - Receive calls
   - Verify continued collection

5. **Data Integrity**
   - Verify no data corruption
   - Check timestamp accuracy
   - Validate file format

---

### 11. Deployment Considerations

#### 11.1 Minimum Requirements

- **iOS Version**: 15.0+ (16.0+ recommended)
- **iPhone Models**: iPhone 8 and newer
- **Bluetooth**: 4.0+ (5.0+ preferred)
- **Storage**: 1GB free minimum
- **Ring**: Colmi R02 (firmware version TBD)

#### 11.2 Optional Features

- **iOS 18+**: AccessorySetupKit for better pairing UX
- **iOS 16+**: Live Activities for status updates
- **iPad Support**: Universal app (if desired)

---

### 12. Future Enhancements

Potential improvements (not in initial scope):

1. **Cloud Sync**: Upload data to cloud storage
2. **Advanced Analytics**: On-device activity recognition
3. **Multi-Ring Support**: Connect to multiple rings
4. **Watch App**: Apple Watch companion app
5. **Data Visualization**: Advanced graphing and analysis
6. **Machine Learning**: Activity classification
7. **Health Kit Integration**: Export to Apple Health
8. **Sharing**: Share data with researchers/apps

---

### 13. Security & Privacy

#### 13.1 Data Security

- Local storage only (initially)
- No cloud transmission
- Encrypted storage (iOS file encryption)
- User consent for data collection

#### 13.2 Privacy Considerations

- No personally identifiable information collected
- Data stays on device
- User controls data retention
- Clear data deletion options
- Privacy policy (if distributing)

---

### 14. Architecture Decision Records

#### ADR-001: Use Native iOS (Swift) vs Cross-Platform
**Decision**: Native iOS with Swift
**Rationale**: Best BLE performance, native background support, optimal battery life
**Trade-offs**: iOS-only, but matches requirements

#### ADR-002: CSV vs Binary Storage
**Decision**: CSV for initial version
**Rationale**: Easier debugging, human-readable, widely compatible
**Trade-offs**: Larger file sizes, but acceptable for accelerometer data

#### ADR-003: Real-Time Processing vs Buffered
**Decision**: Buffered batch processing
**Rationale**: Better performance, battery efficiency, data integrity
**Trade-offs**: Slight delay in data availability, but meets requirements

#### ADR-004: Auto-Reconnection Strategy
**Decision**: Infinite retry with exponential backoff
**Rationale**: Continuous operation is priority, user shouldn't need intervention
**Trade-offs**: May drain battery if ring unavailable, but acceptable

---

### 15. System Constraints

#### 15.1 Known Limitations

1. **iOS Background**: App may be suspended after extended time
2. **BLE Range**: Limited to ~10 meters typical
3. **Packet Size**: Fixed 16-byte packets
4. **Sample Rate**: Limited by ring firmware and BLE throughput
5. **Battery**: Continuous operation drains both devices

#### 15.2 Acceptable Trade-offs

- **Brief disconnections**: Acceptable if automatically recovered
- **Data gaps during disconnections**: Marked in output
- **Battery impact**: Acceptable given continuous operation goal
- **Storage space**: User responsible for management

---

## Conclusion

This architecture provides a robust, reliable foundation for continuous accelerometer data collection from the Colmi R02 ring to iPhone. The design prioritizes the ultimate goal of continuous data capture while balancing battery life, storage efficiency, and user experience.

### Next Steps

1. Implement BLE Manager and basic connection
2. Implement packet parsing and validation
3. Create data processing pipeline
4. Add storage management
5. Implement reconnection logic
6. Build minimal UI
7. Test with real hardware
8. Iterate based on findings

---

**Document Version**: 1.0
**Last Updated**: 2025-11-13
**Status**: Design Complete, Ready for Implementation
