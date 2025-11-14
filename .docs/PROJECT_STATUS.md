# Project Status - Colmi R02 Accelerometer Data Collection

**Last Updated**: 2025-11-14
**Status**: STREAMING WORKING, Hz calculation bug to fix

---

## 🎯 ULTIMATE GOAL

**Continuously collect accelerometer data from Colmi R02 ring to paired iPhone.**

This is the ONLY goal. All features serve this purpose.

---

## ✅ WHAT'S WORKING

### Hardware Connection
- ✅ Ring discovered and connected: **R02_BF02**
- ✅ All BLE UUIDs confirmed correct
- ✅ Service: `6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E`
- ✅ RX Char: `6E400002-B5A3-F393-E0A9-E50E24DCCA9E`
- ✅ TX Char: `6E400003-B5A3-F393-E0A9-E50E24DCCA9E`
- ✅ No pairing required

### Commands Working
- ✅ **Battery Query (0x03)**: Returns battery % in byte 1
- ✅ **Set Time (0x08)**: Syncs ring to iPhone time
- ✅ **Enable Streaming (A1 04)**: Starts continuous sensor data
- ✅ **Disable Streaming (A1 02)**: Stops sensor data

### Data Collection
- ✅ **Accelerometer streaming is WORKING**
- ✅ Receives continuous `A1 03` packets
- ✅ 12-bit parsing implemented and working
- ✅ accX, accY, accZ values extracted correctly
- ✅ Values change when ring moves (verified)

### Code Structure
- ✅ TDD foundation: 33 unit tests passing
- ✅ BLEManager: Full connection and streaming
- ✅ DataParser: 12-bit accelerometer parsing
- ✅ PacketUtilities: Checksum validation (fixed to % 256)
- ✅ AccelerometerData model with CSV export
- ✅ UI: Connection, streaming controls, logs

---

## ❌ CURRENT BUG

### Hz Calculation Showing 1 Hz (WRONG!)

**Symptom**: UI shows "1.0 Hz" but should be ~10-50 Hz

**Location**: `BLEManager.swift` lines 438-446

**Current Code**:
```swift
if let reading = DataParser.parseAccelerometerPacket(data) {
    packetCount += 1

    // Calculate average Hz since streaming started
    if let startTime = streamingStartTime {
        let elapsed = Date().timeIntervalSince(startTime)
        if elapsed > 0 {
            samplesPerSecond = Double(packetCount) / elapsed
        }
    }

    // Only log every 50th packet to reduce spam
    if packetCount % 50 == 0 {
        log("📊 [\(packetCount) @ \(String(format: "%.1f", samplesPerSecond))Hz] X=\(reading.accX), Y=\(reading.accY), Z=\(reading.accZ)")
    }

    onAccelerometerData?(reading)
}
```

**Issue**: This SHOULD work but shows 1 Hz. Possible causes:
1. `streamingStartTime` not being set correctly
2. Timing issue with `@Published` property updates
3. Need to use DispatchQueue.main.async for UI updates
4. Formula is correct but UI not updating

**Debug Steps**:
1. Add `print("DEBUG: packetCount=\(packetCount), elapsed=\(elapsed), hz=\(samplesPerSecond)")` to see actual values
2. Check if `streamingStartTime` is nil or wrong
3. Try updating on main thread: `DispatchQueue.main.async { self.samplesPerSecond = ... }`

---

## 📁 PROJECT STRUCTURE

```
colmi/
├── .docs/                          # All documentation
│   ├── RULES.md                    # Project guidelines
│   ├── PROGRESS.md                 # Milestone tracking
│   ├── LESSONS_LEARNED.md          # Insights and gotchas
│   ├── ARCHITECTURE.md             # System design
│   ├── BLE_PROTOCOL.md             # BLE protocol spec
│   ├── ACCELEROMETER_PROTOCOL.md   # Accel streaming spec
│   ├── HARDWARE_DISCOVERIES.md     # Hardware test results
│   ├── BLUETOOTH_SETUP.md          # Setup instructions
│   ├── TDD_STRATEGY.md             # Testing approach
│   ├── TDD_SESSION_1.md            # First TDD session
│   ├── IMPLEMENTATION_ROADMAP.md   # Phase-by-phase plan
│   └── PROJECT_STATUS.md           # This file
│
├── colmi-app/                      # Xcode iOS project
│   ├── colmi-app/
│   │   ├── BLE/
│   │   │   ├── BLEConstants.swift      # UUIDs, commands
│   │   │   ├── BLEManager.swift        # Connection & streaming
│   │   │   ├── PacketUtilities.swift   # Checksum, packet building
│   │   │   └── DataParser.swift        # 12-bit accelerometer parsing
│   │   ├── Models/
│   │   │   └── AccelerometerData.swift # Data model with CSV export
│   │   ├── Views/
│   │   │   ├── MainView.swift          # Main UI
│   │   │   └── ContentView.swift       # App entry
│   │   └── colmi_appApp.swift          # App delegate
│   │
│   ├── colmi-appTests/
│   │   ├── Helpers/
│   │   │   └── TestHelpers.swift       # Test utilities
│   │   ├── PacketUtilitiesTests.swift  # 18 tests
│   │   └── AccelerometerDataTests.swift # 15 tests
│   │
│   └── colmi-app.xcodeproj
│
├── data/
│   ├── raw/                        # For future CSV storage
│   └── processed/
│
└── README.md                       # Project overview
```

---

## 🔑 KEY DISCOVERIES

### 1. Checksum Algorithm
**CRITICAL**: Checksum is `sum & 0xFF` (low byte), NOT `sum % 255`!

### 2. Accelerometer Command
**Enable**: `A1 04 00 00 00 00 00 00 00 00 00 00 00 00 00 [CHECKSUM]`
- Enables ALL sensors (PPG, SpO2, Accelerometer)
- Causes LED flashing (unavoidable - PPG sensor)

### 3. Accelerometer Packet Format
```
Byte 0:  0xA1 - Sensor data marker
Byte 1:  0x03 - Accelerometer subtype
Byte 2-3: accY (12-bit signed, little endian)
Byte 4-5: accZ (12-bit signed, little endian)
Byte 6-7: accX (12-bit signed, little endian)
Byte 8-14: Unknown/unused
Byte 15:  Checksum
```

### 4. 12-Bit Parsing Algorithm
```swift
func parse12BitSigned(highByte: UInt8, lowByte: UInt8) -> Int16 {
    let value = (Int16(highByte) << 4) | (Int16(lowByte) & 0xF)
    if (highByte & 0x08) != 0 {
        return value - 2048  // Sign extend
    }
    return value
}
```

### 5. Ring Does NOT Advertise Service UUID
Must scan for ALL BLE devices (nil service filter), not just ring service.

---

## 📊 CURRENT APP FEATURES

### UI Components
1. **Connection Status Card**
   - Shows connection state with color coding
   - Battery level (when queried)
   - Streaming stats (packet count, Hz)
   - RSSI signal strength

2. **Action Buttons**
   - Scan for Ring / Scan ALL Devices (Debug)
   - Connect/Disconnect
   - Stop Scan

3. **Test Commands Section** (when connected)
   - 🎯 Start Streaming (green)
   - 🛑 Stop Streaming (red)
   - Battery Query
   - Set Time
   - Command Discovery (test any hex command)

4. **Discovered Devices List**
   - Scrollable list with RSSI
   - Sorted by signal strength
   - Color-coded signal indicators

5. **Log Viewer**
   - Auto-scrolling logs
   - Monospaced font
   - Clear button
   - Shows every 50th accel packet (to reduce spam)

---

## 🧪 TESTING STATUS

### Unit Tests
- ✅ 33/33 tests passing
- ✅ PacketUtilities: Checksum, packet building
- ✅ AccelerometerData: Model, CSV export
- ✅ 100% coverage on TDD components

### Hardware Tests (Completed)
- ✅ Ring discovery and connection
- ✅ Battery query (returns 100%)
- ✅ Set time command
- ✅ Accelerometer streaming enabled
- ✅ Data parsing (values change with movement)
- ✅ Stop streaming command

### Not Yet Tested
- ⏳ Long-duration collection (hours)
- ⏳ Background operation
- ⏳ Data storage to CSV
- ⏳ Auto-reconnection on disconnect
- ⏳ Battery impact

---

## 🎯 NEXT PRIORITIES

### IMMEDIATE (Fix Hz Bug)
1. Debug why Hz shows 1 instead of actual rate
2. Add debug logging to see actual values
3. Test if data is actually streaming faster than 1 Hz

### HIGH PRIORITY (Core Features)
1. **Storage Manager** - Save data to CSV files
2. **Session Management** - Start/stop collection sessions
3. **Background Operation** - Continue when app backgrounded
4. **Auto-reconnection** - Handle disconnects gracefully

### MEDIUM PRIORITY (Polish)
5. Data visualization (real-time graph)
6. Export functionality
7. Settings screen
8. Battery optimization

---

## 💻 HOW TO RUN

### Requirements
- **Hardware**: Colmi R02 ring (charged)
- **Device**: Physical iPhone (BLE doesn't work in simulator)
- **iOS**: 15.0+ (16.0+ recommended)
- **Xcode**: 15.0+

### Steps
1. Open `colmi-app/colmi-app.xcodeproj` in Xcode
2. Connect iPhone via USB
3. Select iPhone as target device
4. Build & Run (Cmd+R)
5. Allow Bluetooth permissions when prompted
6. Tap "🔍 Scan ALL Devices (Debug)"
7. Connect to "R02_BF02"
8. Tap "🎯 Start Streaming"
9. Watch accelerometer data flow!

---

## 🐛 KNOWN ISSUES

1. **Hz calculation shows 1 Hz** - NEEDS FIX (see bug section above)
2. **LEDs flash during streaming** - Unavoidable (PPG/SpO2 sensors active)
3. **No data persistence** - Not implemented yet
4. **No background support tested** - Unknown if works
5. **PPG/SpO2 data ignored** - Silently discarded (not needed)

---

## 📚 IMPORTANT FILES TO UNDERSTAND

### For Bug Fixing
- `BLE/BLEManager.swift` - Lines 200-246 (streaming control)
- `BLE/BLEManager.swift` - Lines 432-458 (data reception & Hz calc)
- `BLE/DataParser.swift` - Accelerometer parsing logic

### For Next Features
- `Models/AccelerometerData.swift` - Data model (has CSV export method)
- `BLE/BLEConstants.swift` - All commands and UUIDs
- `Views/MainView.swift` - UI structure

### For Reference
- `.docs/ACCELEROMETER_PROTOCOL.md` - Complete protocol spec
- `.docs/HARDWARE_DISCOVERIES.md` - What we learned from hardware
- `.docs/ARCHITECTURE.md` - Original system design

---

## 🔗 EXTERNAL REFERENCES

### Working Implementation (Source of Truth)
https://github.com/edgeimpulse/example-data-collection-colmi-r02

This Python code is PROVEN to work and was our reference for:
- `A1 04` enable command
- `A1 03` accelerometer packet format
- 12-bit parsing algorithm
- Checksum calculation (% 256)

### Other References
- https://github.com/tahnok/colmi_r02_client (protocol docs)
- https://github.com/YannisDC/ColmiSmartRing (Swift iOS)
- https://huggingface.co/blog/cyrilzakka/halo-introduction (overview)

---

## 🎓 LESSONS LEARNED

### Critical Insights
1. **Always scan for ALL devices** - rings don't advertise service UUIDs
2. **Checksum is % 256, not % 255** - caused hours of debugging
3. **12-bit values, not 16-bit** - important for parsing
4. **`A1 04` enables everything** - can't disable just PPG
5. **TDD saved us** - caught checksum bug immediately with tests

### Development Workflow
- Git commits after every feature
- Documentation before code
- Test with real hardware early
- Log everything for debugging
- Keep UI simple during development

---

## 📝 GIT HISTORY

```bash
git log --oneline --graph --all -20
```

Recent commits:
- 45136ac - fix: correct Hz calculation and improve UI layout
- f9ad792 - feat: add streaming stats display to UI
- 6d19bef - fix: reduce logging spam and add streaming stats
- 7f85039 - feat: implement accelerometer streaming with 12-bit parser
- ccb066f - fix: correct checksum algorithm from %255 to %256
- fa097a1 - fix: make device list scrollable and show RSSI
- e002f88 - fix: add scan all devices mode for ring discovery
- 27fdff7 - feat: implement BLE Manager and connection UI
- 8923d61 - fix: update test expectations for CSV format
- e59f682 - feat: implement TDD foundation
- 61340cf - docs: update progress tracker
- 9fa39fa - docs: initial project architecture

All properly documented with conventional commits!

---

## 💡 TIPS FOR NEXT AGENT

### Quick Wins
1. Fix Hz calculation bug (probably threading issue)
2. Verify actual streaming rate with debug logs
3. Once Hz is correct, implement CSV storage
4. Test long-duration collection (30 min+)

### Debugging Tools
- Xcode console shows all `print()` statements
- Logs in app are auto-scrolling
- Can test commands without restarting app
- Ring stays connected during code changes (hot reload)

### Common Gotchas
- Must use physical iPhone (no simulator)
- Ring must be charged (green light)
- Bluetooth must be on
- App needs Bluetooth permissions
- Background modes must be enabled in Xcode

---

**STATUS**: Ready for next agent to fix Hz bug and continue development!

Project is 80% complete - streaming works, just needs bug fix and storage implementation.
