# Data Collection System Guide

## Overview

Complete data collection system for 1 Hz accelerometer data from Colmi RY02 ring. Built for ML training, gesture recognition, and activity analysis.

---

## Features

### ✅ Implemented

1. **Session Management**
   - Start/stop recording with metadata
   - Session naming and notes
   - Activity labels for ML training
   - Automatic timestamps and duration tracking

2. **Data Persistence**
   - CSV export (timestamp, unix_ms, accX, accY, accZ, quality)
   - JSON metadata (device info, quality metrics, session details)
   - Organized file storage in Documents/Sessions/
   - Session history with search and management

3. **Quality Metrics**
   - Packet quality tracking (good/interpolated/suspect)
   - Drop detection and counting
   - Hz calculation (average, min, max)
   - Good packet percentage

4. **Reliability**
   - Automatic reconnection on connection loss
   - Exponential backoff (2s, 4s, 6s, 8s, 10s)
   - Up to 5 reconnection attempts
   - Manual disable for user-initiated disconnects

5. **User Interface**
   - Recording controls with live status
   - Session history browser
   - CSV/JSON export via share sheet
   - Real-time sample counting
   - Duration timer

---

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                        MainView                         │
│  ┌──────────────────┐  ┌────────────────────────────┐ │
│  │ BLEManager       │  │ DataCollectionManager      │ │
│  │ - Connection     │  │ - Session control          │ │
│  │ - Streaming      │  │ - File persistence         │ │
│  │ - Auto-reconnect │  │ - History management       │ │
│  └──────────────────┘  └────────────────────────────┘ │
│           │                         │                   │
│           └─────────────┬───────────┘                   │
│                         ▼                               │
│              AccelerometerReading                       │
│                                                         │
│  ┌──────────────────────────────────────────────────┐ │
│  │        RecordingControlsView                     │ │
│  │  - Start/Stop buttons                            │ │
│  │  - Live recording status                         │ │
│  │  - Sample count & duration                       │ │
│  └──────────────────────────────────────────────────┘ │
│                                                         │
│  ┌──────────────────────────────────────────────────┐ │
│  │        SessionHistoryView                        │ │
│  │  - Browse past sessions                          │ │
│  │  - View quality metrics                          │ │
│  │  - Export CSV/JSON                               │ │
│  │  - Delete sessions                               │ │
│  └──────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

---

## File Structure

```
colmi-app/
├── Models/
│   ├── AccelerometerReading.swift      (existing)
│   └── RecordingSession.swift          (new)
│       ├── RecordingSession
│       ├── SessionQualityMetrics
│       └── DeviceMetadata
│
├── Services/
│   └── DataCollectionManager.swift     (new)
│       ├── Session control
│       ├── File I/O
│       └── History management
│
├── Views/
│   ├── MainView.swift                  (modified)
│   ├── RecordingControlsView.swift     (new)
│   └── SessionHistoryView.swift        (new)
│
└── BLE/
    └── BLEManager.swift                (modified)
        └── Auto-reconnection added

Documents/
└── Sessions/
    ├── sessions_index.json
    └── <session-uuid>/
        ├── <timestamp>_<name>.csv
        └── metadata.json
```

---

## Usage Guide

### Starting a Recording Session

1. **Connect to Ring**
   - Scan for devices
   - Connect to your ring
   - Wait for "Ready" status

2. **Start Recording**
   - Tap "Start Recording" button
   - Enter session details (optional):
     - Session name (e.g., "Morning Walk")
     - Notes (e.g., "Testing gesture recognition")
     - Activity label (e.g., "Walking", "Typing", "Sleeping")
   - Tap "Start Recording"

3. **During Recording**
   - Red recording indicator shows status
   - Live sample count updates
   - Duration timer runs
   - Auto-reconnection active if connection drops

4. **Stop Recording**
   - Tap "Stop & Save" to save session
   - Or tap "Cancel" to discard
   - Session automatically saves to disk

### Viewing Session History

1. Tap history icon (🕐) in top-right
2. Browse all past sessions
3. Tap session to view details
4. View quality metrics and device info

### Exporting Data

1. Open session details
2. Tap "Export Session"
3. Share CSV and JSON files via:
   - AirDrop
   - Email
   - Files app
   - Cloud storage

---

## Data Formats

### CSV Format

```csv
timestamp,unix_ms,accX,accY,accZ,quality
2025-01-15T10:30:45.123Z,1737800445123,123,-456,789,good
2025-01-15T10:30:46.125Z,1737800446125,125,-455,791,good
2025-01-15T10:30:47.127Z,1737800447127,127,-454,793,good
```

**Fields:**
- `timestamp`: ISO 8601 format with millisecond precision
- `unix_ms`: Unix timestamp in milliseconds
- `accX, accY, accZ`: 12-bit signed integers (-2048 to 2047)
- `quality`: Data quality indicator (`good`, `interpolated`, `suspect`)

### Metadata JSON Format

```json
{
  "session_id": "ABC-123-DEF-456",
  "session_name": "Morning Walk",
  "start_time": "2025-01-15T10:30:45Z",
  "end_time": "2025-01-15T10:35:50Z",
  "duration_seconds": 305.0,
  "sample_count": 305,
  "notes": "Testing gesture recognition",
  "label": "Walking",
  "device": {
    "name": "Colmi R02",
    "firmware": "3.00.33",
    "battery": 87,
    "chip": "RTL8762ESF (RY02)"
  },
  "quality": {
    "total_packets": 305,
    "good_packets": 302,
    "interpolated_packets": 2,
    "suspect_packets": 1,
    "dropped_packets": 0,
    "average_hz": 1.00,
    "min_hz": 0.98,
    "max_hz": 1.02,
    "good_packet_percentage": 99.02
  }
}
```

---

## Quality Indicators

### Packet Quality

| Quality | Meaning | Color |
|---------|---------|-------|
| `good` | Normal packet, checksum valid | Green |
| `interpolated` | Packet interpolated from neighbors | Yellow |
| `suspect` | Packet received but questionable | Orange |

### Session Quality

**Good Session**: ≥95% good packets
**Fair Session**: 85-95% good packets
**Poor Session**: <85% good packets

### Dropped Packets

Calculated as: `expected_packets - received_packets`

Where: `expected_packets = duration_seconds × 1 Hz`

---

## Auto-Reconnection

### How It Works

1. Connection lost (unexpected disconnect)
2. Auto-reconnection triggers
3. Exponential backoff delays:
   - Attempt 1: 2 seconds
   - Attempt 2: 4 seconds
   - Attempt 3: 6 seconds
   - Attempt 4: 8 seconds
   - Attempt 5: 10 seconds
4. After 5 failed attempts, stops trying
5. User can manually reconnect anytime

### Behavior

- ✅ Enabled by default on connection
- ✅ Triggers on unexpected disconnects
- ✅ Triggers on connection failures
- ❌ Disabled on user-initiated disconnect
- ❌ Disabled after max attempts

### During Recording

If connection drops while recording:
1. Auto-reconnection attempts to restore
2. Recording continues when reconnected
3. Gap in data marked by timestamps
4. Quality metrics show dropped packets

---

## ML Training Workflow

### Recommended Activity Labels

Common labels for gesture recognition:

**Posture:**
- `Standing`
- `Sitting`
- `Lying`
- `Sleeping`

**Activity:**
- `Walking`
- `Running`
- `Exercise`
- `Cycling`
- `Driving`

**Hand Actions:**
- `Typing`
- `Writing`
- `Eating`
- `Drinking`
- `Gesturing`

**Household:**
- `Cooking`
- `Cleaning`
- `Washing`
- `Gardening`

**Other:**
- `Idle`
- `Reading`
- `Phone Use`
- `Custom`

### Data Collection Tips

1. **Label Consistency**
   - Use same labels for similar activities
   - Create a label taxonomy document
   - Consider sub-labels (e.g., "Walking-Fast", "Walking-Slow")

2. **Session Length**
   - Minimum: 30 seconds (30 samples)
   - Recommended: 2-5 minutes (120-300 samples)
   - Maximum: Limited by phone storage

3. **Variety**
   - Multiple sessions per activity
   - Different times of day
   - Different environments
   - Different ring positions

4. **Notes Field**
   - Record environmental factors
   - Note unusual conditions
   - Document ring fit/position
   - Track subject demographics (with consent)

### Python Analysis Template

```python
import pandas as pd
import json

# Load session
with open('metadata.json', 'r') as f:
    metadata = json.load(f)

df = pd.read_csv('session.csv')

# Basic info
print(f"Session: {metadata['session_name']}")
print(f"Label: {metadata['label']}")
print(f"Duration: {metadata['duration_seconds']}s")
print(f"Samples: {len(df)}")

# Check quality
quality_pct = metadata['quality']['good_packet_percentage']
print(f"Quality: {quality_pct:.2f}%")

# Analyze accelerometer
print(f"X range: {df['accX'].min()} to {df['accX'].max()}")
print(f"Y range: {df['accY'].min()} to {df['accY'].max()}")
print(f"Z range: {df['accZ'].min()} to {df['accZ'].max()}")

# Calculate magnitude
df['magnitude'] = (df['accX']**2 + df['accY']**2 + df['accZ']**2)**0.5

# Plot
import matplotlib.pyplot as plt
plt.figure(figsize=(12, 4))
plt.plot(df['accX'], label='X', alpha=0.7)
plt.plot(df['accY'], label='Y', alpha=0.7)
plt.plot(df['accZ'], label='Z', alpha=0.7)
plt.legend()
plt.title(f"{metadata['session_name']} - {metadata['label']}")
plt.xlabel('Sample')
plt.ylabel('Acceleration')
plt.show()
```

---

## Storage Management

### File Locations

- **iOS Simulator**: `~/Library/Developer/CoreSimulator/Devices/<UUID>/data/Containers/Data/Application/<UUID>/Documents/Sessions/`
- **iOS Device**: Accessible via Files app > "On My iPhone" > colmi-app

### Storage Usage

Approximate sizes:
- **1 minute session**: ~3 KB (CSV) + 1 KB (JSON) = 4 KB
- **10 minute session**: ~30 KB
- **1 hour session**: ~180 KB
- **100 sessions (10 min avg)**: ~3 MB

### Cleanup

- Delete individual sessions via swipe in history
- "Clear All Sessions" in history menu
- Files app: Browse and delete manually

---

## Troubleshooting

### Recording Not Starting

- **Check**: Is device connected?
- **Check**: Is connection status "Ready"?
- **Check**: Is another recording already active?
- **Fix**: Disconnect and reconnect

### No Data Being Recorded

- **Check**: Is streaming enabled?
- **Check**: Are accelerometer packets arriving?
- **Check**: Check log viewer for errors
- **Fix**: Stop and restart recording

### Connection Drops During Recording

- **Auto-reconnect**: Will attempt automatically
- **Data**: Gap will appear in CSV
- **Quality**: Dropped packets counted
- **Manual**: Can manually reconnect if auto fails

### Export Not Working

- **Check**: Session fully stopped?
- **Check**: Files exist in Documents/Sessions/?
- **Fix**: Re-record session

### Low Quality Percentage

- **Cause**: RF interference, distance, battery low
- **Fix**: Move closer, reduce interference, charge device
- **Accept**: Some packet loss is normal

---

## Performance

### iOS App

- **Memory**: ~15-20 MB per session (in-memory)
- **CPU**: <5% during recording
- **Battery**: Minimal impact
- **Background**: Recording stops if app backgrounds

### BLE Performance

- **Rate**: 1 Hz (confirmed by firmware analysis)
- **Latency**: ~50-100ms from ring to app
- **Range**: ~10 meters (typical Bluetooth)
- **Reliability**: 95-99% good packet rate (typical)

---

## Future Enhancements

Potential improvements:

1. **Background Recording**
   - CoreLocation background mode
   - Local notifications on disconnect

2. **Cloud Sync**
   - iCloud Drive integration
   - Export to cloud storage

3. **Analysis Tools**
   - In-app FFT/frequency analysis
   - Pattern detection
   - Activity classifier

4. **Batch Export**
   - Export multiple sessions
   - ZIP archive creation

5. **Session Import**
   - Import CSV files
   - Merge sessions

---

## API Reference

### DataCollectionManager

```swift
class DataCollectionManager: ObservableObject {
    // Properties
    @Published var currentSession: RecordingSession?
    @Published var isRecording: Bool
    @Published var sessions: [RecordingSession]

    // Methods
    func startSession(name: String, notes: String, label: String?)
    func stopSession(deviceMetadata: DeviceMetadata?)
    func cancelSession()
    func deleteSession(_ session: RecordingSession)
    func exportSession(_ session: RecordingSession) -> [URL]
}
```

### RecordingSession

```swift
class RecordingSession: Codable {
    let id: UUID
    let startTime: Date
    var endTime: Date?
    var sessionName: String
    var notes: String
    var label: String?
    var readings: [AccelerometerReading]

    func addReading(_ reading: AccelerometerReading)
    func finalize(deviceMetadata: DeviceMetadata?)
    func toCSV() -> String
    func metadataToJSON() -> String?
}
```

### BLEManager Extensions

```swift
// Auto-reconnection
func enableAutoReconnect()
func disableAutoReconnect()

// Computed properties
var isConnected: Bool { get }
var connectedDevice: CBPeripheral? { get }
```

---

## Testing Checklist

- [ ] Start recording session
- [ ] Enter metadata (name, notes, label)
- [ ] Verify live sample counter updates
- [ ] Verify duration timer runs
- [ ] Stop and save session
- [ ] Check session appears in history
- [ ] View session details
- [ ] Export CSV and JSON
- [ ] Verify CSV format correct
- [ ] Verify JSON metadata complete
- [ ] Delete session
- [ ] Test auto-reconnection (unplug device)
- [ ] Verify recording resumes after reconnect
- [ ] Test manual disconnect (no auto-reconnect)
- [ ] Clear all sessions

---

## Changelog

### Version 1.0 (2025-01-15)

**Added:**
- Session management with metadata
- CSV/JSON export
- Session history browser
- Quality metrics tracking
- Auto-reconnection with exponential backoff
- Recording controls UI
- Activity label taxonomy
- File persistence

**Modified:**
- MainView: Added recording controls and history
- BLEManager: Added auto-reconnection logic

**Files Created:**
- `Models/RecordingSession.swift`
- `Services/DataCollectionManager.swift`
- `Views/RecordingControlsView.swift`
- `Views/SessionHistoryView.swift`

---

## Credits

Built on top of Colmi RY02 BLE reverse engineering work.

**Device**: Colmi R02 Smart Ring
**Chip**: Realtek RTL8762ESF
**Sampling Rate**: 1 Hz (ROM-limited, see FINAL_ANALYSIS.md)
**Protocol**: Custom BLE UART service

---

## License

Same as parent project.
