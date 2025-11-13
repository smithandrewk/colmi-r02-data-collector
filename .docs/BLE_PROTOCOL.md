# Colmi R02 BLE Protocol Specification

## Overview

The Colmi R02 smart ring uses Bluetooth Low Energy (BLE) for wireless communication. It implements a Nordic UART Service-like pattern, providing bidirectional serial communication over BLE without requiring device pairing or authentication.

---

## BLE Service & Characteristics

### Primary Service
**UUID**: `6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E`

This is the main GATT service used for all ring communication.

### RX Characteristic (Ring Receives)
**UUID**: `6E400002-B5A3-F393-E0A9-E50E24DCCA9E`

- **Direction**: Central → Peripheral (iPhone → Ring)
- **Purpose**: Send commands to the ring
- **Properties**: Write, Write Without Response
- **Usage**: Write command packets to control the ring

### TX Characteristic (Ring Transmits)
**UUID**: `6E400003-B5A3-F393-E0A9-E50E24DCCA9E`

- **Direction**: Peripheral → Central (Ring → iPhone)
- **Purpose**: Receive data from the ring
- **Properties**: Notify
- **Usage**: Subscribe to receive data updates from ring

### Device Information Service (Optional)
**UUID**: `0000180A-0000-1000-8000-00805F9B34FB`

Standard BLE service for device metadata (firmware version, manufacturer, etc.)

---

## Packet Structure

All communication uses **fixed 16-byte packets**.

### Packet Format

```
┌─────────┬──────────────────────────────┬──────────┐
│ Byte 0  │      Bytes 1-14              │ Byte 15  │
│ Command │        Payload               │ Checksum │
│  ID     │        (14 bytes)            │          │
└─────────┴──────────────────────────────┴──────────┘
```

### Field Descriptions

#### Byte 0: Command ID
- Identifies the command type or response type
- Different commands have different IDs
- Examples:
  - `0x03`: Battery query
  - `0x08`: Set time
  - `0xXX`: Enable accelerometer streaming (TBD)

#### Bytes 1-14: Payload
- Command-specific data
- May include parameters, timestamps, sensor data, etc.
- Unused bytes should be zero-padded
- Multi-packet responses may use sequence numbers

#### Byte 15: Checksum
- Simple checksum for error detection
- **Calculation**: `SUM(bytes 0-14) % 255`
- Must be validated on received packets
- Must be calculated on sent packets

### Packet Examples

#### Example 1: Battery Query Request
```
Command:  0x03
Payload:  0x00 0x00 0x00 0x00 0x00 0x00 0x00 0x00 0x00 0x00 0x00 0x00 0x00 0x00
Checksum: 0x03
Full:     03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03
```

#### Example 2: Set Time Command
```
Command:  0x08
Payload:  <year> <month> <day> <hour> <minute> <second> ...
Checksum: (calculated)
```

---

## Command Reference

### Known Commands

#### 1. Battery Level Query
**Command ID**: `0x03`
**Direction**: iPhone → Ring
**Payload**: Zero-padded

**Response Format**:
- Command ID: `0x03`
- Payload contains battery percentage
- Response structure: TBD (requires testing)

---

#### 2. Set Device Time
**Command ID**: `0x08`
**Direction**: iPhone → Ring

**Payload Structure**:
```
Byte 1-2:  Year (little endian)
Byte 3:    Month (1-12)
Byte 4:    Day (1-31)
Byte 5:    Hour (0-23)
Byte 6:    Minute (0-59)
Byte 7:    Second (0-59)
Byte 8-14: Zero-padded
```

---

#### 3. Enable Accelerometer Streaming
**Command ID**: TBD (requires testing)
**Direction**: iPhone → Ring

**Expected Behavior**:
- Ring begins continuous accelerometer data transmission
- Data sent via TX characteristic notifications
- May require keep-alive packets

**Note**: This is the critical command for our use case. Exact format needs verification.

---

#### 4. Disable Accelerometer Streaming
**Command ID**: TBD
**Direction**: iPhone → Ring

**Expected Behavior**:
- Ring stops streaming accelerometer data
- Used to conserve battery when not collecting

---

#### 5. Query Heart Rate (Real-time)
**Command ID**: TBD
**Direction**: iPhone → Ring

**Note**: Available based on research, but not primary focus.

---

#### 6. Query SpO2 (Real-time)
**Command ID**: TBD
**Direction**: iPhone → Ring

**Note**: Available based on research, but not primary focus.

---

#### 7. Device Reboot
**Command ID**: TBD
**Direction**: iPhone → Ring

**Note**: May be useful for recovery scenarios.

---

### Accelerometer Data Format

Based on Edge Impulse implementation:

#### Data Packet Structure
```
Command:  0xXX (accelerometer data marker)
Payload:
  accX:   2 bytes (signed integer, little endian)
  accY:   2 bytes (signed integer, little endian)
  accZ:   2 bytes (signed integer, little endian)
  ...     Additional metadata (timestamp, sequence number?)
```

#### Example Values
- accX: 372
- accY: 291
- accZ: -1859

#### Data Characteristics
- **Format**: Signed 16-bit integers
- **Units**: TBD (likely raw ADC values or mg)
- **Range**: Approximately -2000 to +2000 (estimated)
- **Sample Rate**: Configurable, default ~50Hz

---

## Communication Flow

### Initial Connection Sequence

```
1. iPhone discovers ring via BLE scan
   └─> Look for service UUID: 6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E

2. iPhone connects to ring
   └─> No pairing required

3. iPhone discovers services and characteristics
   └─> Find RX and TX characteristics

4. iPhone subscribes to TX characteristic
   └─> Enable notifications for receiving data

5. iPhone sends time synchronization command
   └─> Write to RX characteristic (0x08)

6. iPhone enables accelerometer streaming
   └─> Write enable command to RX characteristic

7. Data flows continuously
   └─> Receive notifications on TX characteristic
```

### Data Streaming Flow

```
iPhone                                  Ring
  │                                      │
  ├──── Enable Accel Command ──────────>│
  │         (via RX char)                │
  │                                      │
  │<───── Accelerometer Data ────────────┤
  │         (via TX notify)              │
  │                                      │
  │<───── Accelerometer Data ────────────┤
  │         (via TX notify)              │
  │                                      │
  │<───── Accelerometer Data ────────────┤
  │    (continuous stream @ ~50Hz)       │
  │                                      │
  │                                      │
  ├──── Disable Command ────────────────>│
  │                                      │
  └                                      └
```

### Disconnection & Reconnection

```
1. Connection Lost
   ├─> Buffer any pending data
   ├─> Begin reconnection attempts
   └─> Exponential backoff (1s, 2s, 4s, 8s, max 30s)

2. Connection Restored
   ├─> Resubscribe to TX notifications
   ├─> Resend time sync (if needed)
   ├─> Re-enable accelerometer streaming
   └─> Resume data collection

3. Data Continuity
   ├─> Use iPhone timestamps for gaps
   ├─> Mark disconnection periods in data
   └─> No data loss from buffered packets
```

---

## Error Handling

### Invalid Checksum
**Detection**: Received checksum doesn't match calculated checksum
**Action**:
- Discard packet
- Log error
- Do not request retransmission (streaming data)
- Continue processing subsequent packets

### Malformed Packets
**Detection**: Packet size != 16 bytes
**Action**:
- Discard packet
- Log error
- May indicate serious communication issue
- Consider reconnection if persistent

### Connection Timeout
**Detection**: No data received for X seconds (e.g., 5s)
**Action**:
- Check connection state
- Attempt reconnection if disconnected
- Send keep-alive command if connected

### Command Failure
**Detection**: No response to command within timeout
**Action**:
- Retry command (max 3 attempts)
- Log failure
- Alert user if critical command

---

## BLE Best Practices

### Connection Parameters
- **Connection Interval**: Minimize for low latency (7.5-15ms preferred)
- **Peripheral Latency**: 0 (no skipped events)
- **Supervision Timeout**: 4-6 seconds
- **MTU Size**: Negotiate larger MTU if possible (default 23 bytes)

### Data Rate Optimization
- Use "Write Without Response" for commands when possible
- Batch multiple data points if packet allows
- Consider connection interval vs data rate trade-off

### Battery Optimization
- Minimize connection interval during active streaming
- Increase interval when idle
- Disable streaming when not needed
- Use efficient notification handling

### iOS Background Considerations
- Declare `bluetooth-central` background mode
- Handle state preservation and restoration
- Be aware of background execution time limits
- Implement efficient wake-up handling

---

## Testing & Validation

### Required Tests

1. **Checksum Validation**
   - Test with known good packets
   - Test with corrupted checksums
   - Verify rejection of bad packets

2. **Command Execution**
   - Test each command individually
   - Verify expected responses
   - Test timeout handling

3. **Data Streaming**
   - Verify continuous data flow
   - Check data rate consistency
   - Validate data format
   - Test for data loss

4. **Reconnection**
   - Intentional disconnection
   - Out-of-range scenarios
   - iPhone Bluetooth toggle
   - Ring battery depletion

5. **Long-Duration**
   - 8+ hour continuous collection
   - Monitor memory usage
   - Check for data corruption
   - Verify battery impact

---

## Unknown / To Be Determined

The following aspects require testing with actual hardware:

- [ ] Exact command ID for enabling accelerometer streaming
- [ ] Exact command ID for disabling accelerometer streaming
- [ ] Accelerometer data packet format details
- [ ] Whether timestamps are included in accelerometer packets
- [ ] Maximum continuous streaming duration
- [ ] Whether keep-alive packets are needed
- [ ] Actual accelerometer range and units
- [ ] Sample rate configuration options
- [ ] Multi-packet response handling for large data
- [ ] Firmware version differences in protocol

---

## Protocol Version History

**Version**: 1.0 (Inferred from research)
**Ring Firmware**: Unknown (will be detected at runtime)
**Last Updated**: 2025-11-13

---

## References

1. tahnok/colmi_r02_client - Primary protocol reference
2. edgeimpulse/example-data-collection-colmi-r02 - Accelerometer implementation
3. Nordic UART Service Specification
4. Hugging Face Halo - iOS implementation reference

---

## Appendix: Packet Utilities

### Swift Checksum Calculation
```swift
func calculateChecksum(_ bytes: [UInt8]) -> UInt8 {
    let sum = bytes.prefix(15).reduce(0, +)
    return UInt8(sum % 255)
}
```

### Swift Checksum Validation
```swift
func validateChecksum(_ packet: Data) -> Bool {
    guard packet.count == 16 else { return false }
    let bytes = [UInt8](packet)
    let expectedChecksum = calculateChecksum(bytes)
    return bytes[15] == expectedChecksum
}
```

### Swift Packet Builder
```swift
func buildPacket(command: UInt8, payload: [UInt8]) -> Data {
    var packet = [UInt8](repeating: 0, count: 16)
    packet[0] = command

    // Copy payload (max 14 bytes)
    let payloadSize = min(payload.count, 14)
    packet[1...(payloadSize)] = payload[0..<payloadSize]

    // Calculate and set checksum
    packet[15] = calculateChecksum(packet)

    return Data(packet)
}
```

---

**Note**: This specification will be updated as we test with actual hardware and discover additional protocol details.
