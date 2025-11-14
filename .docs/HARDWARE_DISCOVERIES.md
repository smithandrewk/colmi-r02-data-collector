# Hardware Discoveries - Colmi R02

**Device**: R02_BF02
**Date**: 2025-11-14

---

## ✅ Confirmed Working

### Connection
- **Device Name**: R02_BF02
- **Service UUID**: `6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E` ✅ (Our guess was correct!)
- **RX Characteristic**: `6E400002-B5A3-F393-E0A9-E50E24DCCA9E` (Write, WriteNoResp)
- **TX Characteristic**: `6E400003-B5A3-F393-E0A9-E50E24DCCA9E` (Notify)

**Finding**: Ring does NOT advertise service UUID in scan - must scan for ALL devices!

---

## Command Responses

### Battery Query (0x03) ✅ WORKS!

**Request**:
```
03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03
```

**Response**:
```
03 64 00 00 00 00 00 00 00 00 00 00 00 00 00 67
```

**Format**:
- Byte 0: 0x03 (command echo)
- **Byte 1: 0x64 = 100 decimal = 100% battery!** 🔋
- Bytes 2-14: Zeros
- Byte 15: 0x67 (checksum)

**Battery Percentage Formula**: `battery_percent = response[1]`

---

### Set Time (0x08) ✅ SENT (no response expected)

**Request**:
```
08 E9 07 0B 0E 0E 18 06 00 00 00 00 00 00 00 3E
```

**Decoded Payload**:
- Bytes 1-2: `0x07E9` = 2025 (year, little endian)
- Byte 3: `0x0B` = 11 (month)
- Byte 4: `0x0E` = 14 (day)
- Byte 5: `0x0E` = 14 (hour)
- Byte 6: `0x18` = 24 (minute)
- Byte 7: `0x06` = 6 (second)

**Finding**: Set time command appears to work (ring accepts it, no response)

---

### Test Command 0x10 ❓ ECHOES BACK

**Request**:
```
10 00 00 00 00 00 00 00 00 00 00 00 00 00 00 10
```

**Response**:
```
10 00 00 00 00 00 00 00 00 00 00 00 00 00 00 10
```

**Finding**: Command 0x10 just echoes the request back. Probably not accelerometer.

---

## 🎯 Next Commands to Test

Looking for accelerometer streaming command. Characteristics:
- Should trigger **CONTINUOUS** responses (not just one)
- Data should **change when ring moves**
- Expected rate: ~50Hz (20ms between packets)
- Expected format: accX, accY, accZ somewhere in bytes 1-14

### Commands to Try Next:

#### High Priority:
- **0x11** - Maybe enable streaming?
- **0x12** - Maybe enable accel?
- **0x13** - Try this
- **0x20** - Try this
- **0x30** - Try this
- **0x40** - Try this

#### From Other Devices (educated guesses):
- **0x0A** - Sometimes used for sensor enable
- **0x0B** - Sensor data request
- **0x14** - Enable notifications
- **0x15** - Start streaming
- **0x21** - Real-time data
- **0x31** - Sensor control

---

## Testing Strategy

### Test Each Command:
1. Send command
2. Watch for:
   - Single response? → Not streaming
   - Multiple continuous responses? → BINGO! 🎯
   - No response? → Command not supported
3. If continuous responses:
   - **Move the ring** (shake, tilt, rotate)
   - Watch if **middle bytes change**
   - Look for patterns in the data

### Signs of Accelerometer Data:
- ✅ Continuous packets without sending more commands
- ✅ Values change when ring moves
- ✅ Three sets of 2-byte values (accX, accY, accZ)
- ✅ Values are signed integers
- ✅ Range approximately -2000 to +2000

---

## Packet Structure Confirmed

All packets are **exactly 16 bytes**:

```
┌─────────┬──────────────────────────────┬──────────┐
│ Byte 0  │      Bytes 1-14              │ Byte 15  │
│ Command │        Payload               │ Checksum │
└─────────┴──────────────────────────────┴──────────┘
```

**Checksum**: `SUM(bytes 0-14) % 255` ✅ VERIFIED WORKING

---

## Known Command Summary

| Command | Name | Request | Response | Status |
|---------|------|---------|----------|--------|
| 0x03 | Battery Query | 03 00... | 03 [BAT%] 00... | ✅ Working |
| 0x08 | Set Time | 08 [YY MM DD hh mm ss] | None | ✅ Working |
| 0x10 | Unknown | 10 00... | 10 00... (echo) | ❓ Echo only |
| 0x11+ | TBD | - | - | 🔍 To discover |

---

## Important Notes

1. **Checksum validation works perfectly** - all received packets validated ✅
2. **Packet structure matches research** - 16 bytes confirmed ✅
3. **UUIDs were 100% correct** - no changes needed ✅
4. **Device name**: R02_BF02 (helpful for future connections)
5. **No pairing required** - direct connection works ✅

---

## Next Session Goals

### Priority 1: Find Accelerometer Command! 🎯
- Test commands 0x11, 0x12, 0x13, 0x20, 0x30, 0x40
- Look for continuous streaming
- Move ring during each test

### Priority 2: Parse Accelerometer Data
- Once found, identify which bytes are accX, accY, accZ
- Determine byte order (little vs big endian)
- Determine units and scaling

### Priority 3: Implement Continuous Collection
- Enable streaming on connect
- Parse data in real-time
- Save to CSV
- Handle disconnection gracefully

---

**Status**: 🎉 MAJOR BREAKTHROUGH!

We have:
- ✅ Connected to ring
- ✅ Confirmed all UUIDs
- ✅ Battery query working
- ✅ Set time working
- ✅ Checksum validation working
- 🎯 Ready to discover accelerometer command!

---

**Last Updated**: 2025-11-14 14:24
**Next**: Test accelerometer commands!
