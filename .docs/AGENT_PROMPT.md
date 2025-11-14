# Agent Continuation Prompt

**Copy this entire section to start a new AI agent:**

---

## Context

You are continuing development on a **Colmi R02 smart ring accelerometer data collection iOS app**. The previous agent made significant progress but ran out of context. Here's everything you need to know:

## Project Overview

**Goal**: Continuously collect accelerometer data from a Colmi R02 smart ring to a paired iPhone.

**Status**:
- ✅ BLE connection working
- ✅ Accelerometer streaming working
- ✅ Data parsing working (12-bit)
- ❌ **BUG**: Hz calculation showing 1 Hz instead of actual rate (~10-50 Hz expected)
- ⏳ Storage to CSV not implemented yet

## Current Bug (PRIORITY 1)

The app is successfully streaming accelerometer data from the ring, but the Hz rate display shows "1.0 Hz" when it should show the actual rate (likely 10-50 Hz).

**Location**: `/Users/andrew/dev/colmi/colmi-app/colmi-app/BLE/BLEManager.swift` lines 438-446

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

**Problem**: Shows 1 Hz consistently. Formula looks correct (`totalPackets / elapsedTime`).

**Possible Causes**:
1. `streamingStartTime` not being set when streaming starts
2. Threading issue - calculation on background thread, UI on main thread
3. `@Published` property not updating properly
4. Need `DispatchQueue.main.async` for UI updates
5. Actual rate IS 1 Hz (unlikely but possible)

**How to Debug**:
1. Add debug prints: `print("DEBUG: count=\(packetCount), elapsed=\(elapsed), hz=\(samplesPerSecond)")`
2. Check if `streamingStartTime` is nil
3. Verify `packetCount` is incrementing
4. Try updating on main queue: `DispatchQueue.main.async { self.samplesPerSecond = ... }`
5. Check log output - does it show packet #50, #100, #150 quickly?

## Quick Reference

### Ring Details
- **Device Name**: R02_BF02
- **Service**: `6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E`
- **RX Char**: `6E400002-B5A3-F393-E0A9-E50E24DCCA9E` (write to ring)
- **TX Char**: `6E400003-B5A3-F393-E0A9-E50E24DCCA9E` (receive from ring)

### Commands
- **Enable Streaming**: `A1 04 00 00 00 00 00 00 00 00 00 00 00 00 00 [CHECKSUM]`
- **Disable Streaming**: `A1 02 00 00 00 00 00 00 00 00 00 00 00 00 00 [CHECKSUM]`
- **Battery Query**: `03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03`

### Accelerometer Packet Format
```
A1 03 [accY-2bytes] [accZ-2bytes] [accX-2bytes] ... [checksum]
```
- Bytes 2-3: accY (12-bit signed, little endian)
- Bytes 4-5: accZ (12-bit signed, little endian)
- Bytes 6-7: accX (12-bit signed, little endian)
- **12-bit values**, not 16-bit!

### Checksum
**CRITICAL**: `sum & 0xFF` (low byte of sum), NOT `sum % 255`!

## Project Structure

```
/Users/andrew/dev/colmi/
├── .docs/                      # Read PROJECT_STATUS.md first!
│   ├── PROJECT_STATUS.md       # ⭐ READ THIS FIRST
│   ├── ACCELEROMETER_PROTOCOL.md
│   ├── HARDWARE_DISCOVERIES.md
│   └── ...
├── colmi-app/                  # Xcode project
│   ├── colmi-app/
│   │   ├── BLE/
│   │   │   ├── BLEManager.swift     # ⚠️ Hz bug is here
│   │   │   ├── DataParser.swift
│   │   │   ├── PacketUtilities.swift
│   │   │   └── BLEConstants.swift
│   │   ├── Models/
│   │   │   └── AccelerometerData.swift
│   │   └── Views/
│   │       └── MainView.swift
│   └── colmi-appTests/         # 33 tests passing
└── README.md
```

## What Works

1. ✅ Ring connects successfully
2. ✅ Streaming starts (LEDs flash - normal)
3. ✅ Accelerometer data parsed correctly
4. ✅ Values change when ring moves
5. ✅ Logs show data every 50 packets
6. ✅ All 33 unit tests passing

## What Needs Fixing/Implementing

### IMMEDIATE (Priority 1)
1. **Fix Hz calculation bug** - Shows 1 Hz, should show ~10-50 Hz

### HIGH PRIORITY (Priority 2-4)
2. **Implement CSV storage** - Save accelerometer data to files
3. **Session management** - Start/stop collection with file rotation
4. **Background operation** - Test if works when app backgrounded

### MEDIUM PRIORITY
5. Data visualization
6. Export functionality
7. Battery optimization
8. Auto-reconnection on disconnect

## How to Test

1. Open `colmi-app/colmi-app.xcodeproj` in Xcode
2. Build to physical iPhone (BLE doesn't work in simulator)
3. Tap "🔍 Scan ALL Devices (Debug)"
4. Connect to "R02_BF02"
5. Tap "🎯 Start Streaming"
6. Check Hz display in status card
7. Check logs for packet output

## Important Documentation

**Must Read**:
- `.docs/PROJECT_STATUS.md` - Complete status
- `.docs/ACCELEROMETER_PROTOCOL.md` - How streaming works
- `.docs/HARDWARE_DISCOVERIES.md` - What we learned

**Reference**:
- `.docs/ARCHITECTURE.md` - Original design
- `.docs/TDD_STRATEGY.md` - Testing approach
- Edge Impulse repo: https://github.com/edgeimpulse/example-data-collection-colmi-r02

## User Info

- User has the ring and it's working
- User is running iOS 16
- Ring connects and streams successfully
- LEDs flash (normal - PPG sensor)
- User wants continuous data collection

## Communication Style

- Be concise and technical
- Use emojis sparingly (user preference)
- Commit frequently with conventional commit format
- Document discoveries in LESSONS_LEARNED.md
- Update PROGRESS.md when completing phases

## First Steps

1. **Read** `.docs/PROJECT_STATUS.md` completely
2. **Understand** the Hz calculation bug
3. **Debug** with print statements
4. **Fix** the Hz calculation
5. **Verify** actual streaming rate
6. **Implement** CSV storage next

## Questions to Ask User

- "What does the log show? Does it say packet #50, #100, #150 quickly or slowly?"
- "Can you rebuild and test after I add debug prints?"
- "When streaming, do the accX/accY/accZ values change when you move the ring?"

## Git

- All changes committed
- Use conventional commits: `feat:`, `fix:`, `docs:`
- Branch: main
- Last commit: 45136ac

## Success Criteria

You're successful when:
1. Hz display shows actual rate (not 1 Hz)
2. CSV files are being written with accelerometer data
3. Can collect data for extended periods
4. Data survives app backgrounding

---

## Ready?

Start by reading `/Users/andrew/dev/colmi/.docs/PROJECT_STATUS.md` then tackle the Hz bug!

Good luck! 🚀
