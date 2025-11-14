# Accelerometer Protocol - Colmi R02

**Source**: edgeimpulse/example-data-collection-colmi-r02
**Confirmed**: From working Python implementation

---

## 🎯 ENABLE/DISABLE COMMANDS

### Enable Raw Sensor Streaming
```
Command: A1 04 00 00 00 00 00 00 00 00 00 00 00 00 00 [CHECKSUM]
```
- Byte 0: `0xA1` - Sensor command
- Byte 1: `0x04` - Enable raw sensors
- Bytes 2-14: Zeros (padding)
- Byte 15: Checksum

**This enables CONTINUOUS streaming** of sensor data (PPG, SpO2, Accelerometer)

### Disable Raw Sensor Streaming
```
Command: A1 02 00 00 00 00 00 00 00 00 00 00 00 00 00 [CHECKSUM]
```
- Byte 0: `0xA1` - Sensor command
- Byte 1: `0x02` - Disable raw sensors
- Bytes 2-14: Zeros
- Byte 15: Checksum

---

## 📦 DATA PACKET FORMAT

Once enabled, the ring continuously sends sensor data packets.

### Packet Structure
```
Byte 0:  0xA1 - Sensor data marker
Byte 1:  Subtype (0x01=SpO2, 0x02=PPG, 0x03=Accelerometer)
Bytes 2-14: Sensor-specific data
Byte 15: Checksum
```

### Accelerometer Packet (Subtype 0x03)
```
Byte 0:  0xA1 - Sensor data marker
Byte 1:  0x03 - Accelerometer subtype
Byte 2-3:  accY (12-bit packed, signed)
Byte 4-5:  accZ (12-bit packed, signed)
Byte 6-7:  accX (12-bit packed, signed)
Byte 8-14: Unknown/unused
Byte 15:   Checksum
```

**IMPORTANT**: The data is **12-bit values**, not 16-bit!

---

## 🔧 PARSING ALGORITHM

### 12-Bit Packed Format

Each axis uses 2 bytes to store a 12-bit signed value:

```python
# Python example from Edge Impulse repo:
accX = ((data[6] << 4) | (data[7] & 0xF)) - (1 << 11) if data[6] & 0x8 else ((data[6] << 4) | (data[7] & 0xF))
accY = ((data[2] << 4) | (data[3] & 0xF)) - (1 << 11) if data[2] & 0x8 else ((data[2] << 4) | (data[3] & 0xF))
accZ = ((data[4] << 4) | (data[5] & 0xF)) - (1 << 11) if data[4] & 0x8 else ((data[4] << 4) | (data[5] & 0xF))
```

### Swift Implementation

```swift
func parse12BitSigned(highByte: UInt8, lowByte: UInt8) -> Int16 {
    // Combine bytes: (highByte << 4) | (lowByte & 0xF)
    let value = (Int16(highByte) << 4) | (Int16(lowByte) & 0xF)

    // Check if negative (bit 11 set)
    if (highByte & 0x08) != 0 {
        // Sign extend: subtract 2^11 (2048)
        return value - 2048
    }

    return value
}

// Parse accelerometer packet
let accY = parse12BitSigned(highByte: data[2], lowByte: data[3])
let accZ = parse12BitSigned(highByte: data[4], lowByte: data[5])
let accX = parse12BitSigned(highByte: data[6], lowByte: data[7])
```

---

## 📊 DATA CHARACTERISTICS

### Range
- **12-bit signed**: -2048 to +2047
- **Typical values**: Similar to what we saw in research (hundreds to low thousands)

### Sample Rate
- **Default**: ~50Hz (based on Edge Impulse resampling to 20ms = 50Hz)
- **Actual**: May be variable, depends on ring firmware

### Units
- Unknown (likely raw ADC values or scaled g-forces)
- Need to determine through testing

---

## 🔄 OTHER SENSOR DATA

The enable command (`A1 04`) enables **ALL sensors**, so you'll also receive:

### SpO2 Packet (Subtype 0x01)
```
Byte 0:  0xA1
Byte 1:  0x01
Byte 2-3:  SpO2 value (16-bit)
Byte 5:    SpO2 max
Byte 7:    SpO2 min
Byte 9:    SpO2 diff
...
```

### PPG Packet (Subtype 0x02)
```
Byte 0:  0xA1
Byte 1:  0x02
Byte 2-3:  PPG value (16-bit)
Byte 4-5:  PPG max (16-bit)
Byte 6-7:  PPG min (16-bit)
Byte 8-9:  PPG diff (16-bit)
...
```

**For our use case**: We only care about subtype 0x03 (accelerometer)

---

## 🎯 IMPLEMENTATION PLAN

### 1. Add Commands to BLEConstants
```swift
static let enableSensorStreamingCommand: [UInt8] = [0xA1, 0x04]
static let disableSensorStreamingCommand: [UInt8] = [0xA1, 0x02]
```

### 2. Create DataParser for Accelerometer
```swift
static func parseAccelerometerPacket(_ data: Data) -> AccelerometerReading? {
    guard data.count == 16 else { return nil }
    guard data[0] == 0xA1 && data[1] == 0x03 else { return nil }

    let accY = parse12BitSigned(highByte: data[2], lowByte: data[3])
    let accZ = parse12BitSigned(highByte: data[4], lowByte: data[5])
    let accX = parse12BitSigned(highByte: data[6], lowByte: data[7])

    return AccelerometerReading(accX: accX, accY: accY, accZ: accZ)
}
```

### 3. Handle Continuous Stream in BLEManager
```swift
func peripheral(_ peripheral: CBPeripheral,
               didUpdateValueFor characteristic: CBCharacteristic,
               error: Error?) {
    guard let data = characteristic.value else { return }

    // Check if it's accelerometer data
    if data[0] == 0xA1 && data[1] == 0x03 {
        if let reading = DataParser.parseAccelerometerPacket(data) {
            onAccelerometerData?(reading)
        }
    }
}
```

---

## ✅ CONFIRMED FACTS

1. ✅ **Command to enable**: `A1 04`
2. ✅ **Command to disable**: `A1 02`
3. ✅ **Accelerometer packet marker**: `A1 03`
4. ✅ **Data format**: 12-bit packed, signed
5. ✅ **Byte order**: accY (2-3), accZ (4-5), accX (6-7)
6. ✅ **Continuous streaming**: Yes, after enable command

---

## 🧪 TESTING PLAN

1. Send `A1 04` command
2. Watch for packets starting with `A1 03`
3. Parse using 12-bit algorithm
4. Move ring and verify values change
5. Collect for 1 minute, verify ~3000 samples (50Hz)
6. Send `A1 02` to stop

---

## 📝 NOTES

- The Python code skips packets where PPG or SpO2 are zero
- We should only process `A1 03` packets (accelerometer)
- Ignore `A1 01` (SpO2) and `A1 02` (PPG) packets
- Default resampling in their code is 20ms = 50Hz

---

**Status**: 🎯 READY TO IMPLEMENT!

All unknowns discovered! We now know:
- Exact command to enable streaming
- Exact packet format
- How to parse 12-bit values
- What to expect when streaming

Next: Implement and test!

---

**Last Updated**: 2025-11-14
**Source**: https://github.com/edgeimpulse/example-data-collection-colmi-r02
