# Test-Driven Development Strategy

## Overview

This document outlines the TDD approach for the Colmi R02 accelerometer data collection project.

**TL;DR**: We'll use a **hybrid approach** - TDD for pure logic, manual testing for hardware-dependent code.

---

## Why Hybrid TDD?

### The Challenge
- **BLE requires physical hardware** → Can't fully test in simulator or with mocks
- **Continuous data streaming** → Integration testing needs real ring
- **Time pressure** → Full TDD on everything would slow us down

### The Solution
✅ **TDD for**: Pure logic that can be unit tested
⚠️ **Manual testing for**: Hardware-dependent BLE code
🔄 **Integration tests for**: End-to-end flows after hardware works

---

## What Gets TDD Treatment

### 1. Packet Utilities ✅ FULL TDD
**Why**: Pure logic, no dependencies, critical for data integrity

**Test Coverage**:
- Checksum calculation
- Checksum validation
- Packet building
- Edge cases (empty payloads, max payloads)

**Example**:
```swift
func testChecksumCalculation() {
    let bytes: [UInt8] = [0x03] + [UInt8](repeating: 0, count: 14)
    let checksum = PacketUtilities.calculateChecksum(bytes)
    XCTAssertEqual(checksum, 0x03)
}

func testPacketValidation() {
    let validPacket = Data([0x03] + [UInt8](repeating: 0, count: 14) + [0x03])
    XCTAssertTrue(PacketUtilities.validateChecksum(validPacket))

    let invalidPacket = Data([0x03] + [UInt8](repeating: 0, count: 14) + [0xFF])
    XCTAssertFalse(PacketUtilities.validateChecksum(invalidPacket))
}
```

---

### 2. Data Parsing ✅ FULL TDD
**Why**: Critical for data integrity, pure transformation logic

**Test Coverage**:
- Valid packet parsing
- Invalid checksum rejection
- Malformed packet handling
- Edge case values (min/max accelerometer values)

**Example**:
```swift
func testAccelerometerDataParsing() {
    // Create a known-good packet
    let packet = createTestPacket(accX: 372, accY: 291, accZ: -1859)

    let reading = DataParser.parseAccelerometerData(packet)

    XCTAssertNotNil(reading)
    XCTAssertEqual(reading?.accX, 372)
    XCTAssertEqual(reading?.accY, 291)
    XCTAssertEqual(reading?.accZ, -1859)
}

func testInvalidChecksumRejection() {
    let badPacket = createBadChecksumPacket()
    let reading = DataParser.parseAccelerometerData(badPacket)
    XCTAssertNil(reading)
}
```

---

### 3. Data Models ✅ FULL TDD
**Why**: Foundation of the app, need to ensure correct behavior

**Test Coverage**:
- Model initialization
- Timestamp generation
- Unix millisecond calculation
- Codable encoding/decoding (for CSV export)

**Example**:
```swift
func testAccelerometerReadingCreation() {
    let reading = AccelerometerReading(accX: 100, accY: 200, accZ: 300)

    XCTAssertEqual(reading.accX, 100)
    XCTAssertEqual(reading.accY, 200)
    XCTAssertEqual(reading.accZ, 300)
    XCTAssertEqual(reading.quality, .good)
    XCTAssertNotNil(reading.timestamp)
}
```

---

### 4. Storage Logic ✅ PARTIAL TDD
**Why**: File I/O can be tested, but some aspects need integration testing

**Test Coverage**:
- CSV formatting
- Data buffering
- Directory creation
- File naming

**Manual Testing**:
- Actual file writes (test on device)
- Large file handling
- Disk full scenarios

**Example**:
```swift
func testCSVFormatting() {
    let reading = AccelerometerReading(accX: 100, accY: 200, accZ: 300)
    let csvLine = StorageManager.formatAsCSV(reading)

    XCTAssertTrue(csvLine.contains("100"))
    XCTAssertTrue(csvLine.contains("200"))
    XCTAssertTrue(csvLine.contains("300"))
    XCTAssertTrue(csvLine.contains("good"))
}
```

---

### 5. Reconnection Logic ✅ PARTIAL TDD
**Why**: Timing logic can be tested, actual reconnection needs hardware

**Test Coverage**:
- Exponential backoff calculation
- Delay reset on successful connection
- Max delay capping

**Manual Testing**:
- Actual reconnection with ring
- Range testing
- Bluetooth toggle scenarios

**Example**:
```swift
func testExponentialBackoff() {
    let manager = ReconnectionManager()

    XCTAssertEqual(manager.currentDelay, 1.0)
    manager.increaseDelay()
    XCTAssertEqual(manager.currentDelay, 2.0)
    manager.increaseDelay()
    XCTAssertEqual(manager.currentDelay, 4.0)

    // Test max delay
    for _ in 0..<10 {
        manager.increaseDelay()
    }
    XCTAssertLessThanOrEqual(manager.currentDelay, 30.0)
}
```

---

## What Gets Manual Testing Only

### 1. BLE Manager ⚠️ MANUAL ONLY
**Why**: Requires real Bluetooth hardware

**Testing Approach**:
- Write code
- Test with actual ring
- Add logging for debugging
- Document behavior in LESSONS_LEARNED.md

**What to Test**:
- [ ] Can discover ring
- [ ] Can connect to ring
- [ ] Can discover services
- [ ] Can subscribe to notifications
- [ ] Receives data notifications
- [ ] Handles disconnection
- [ ] Reconnects successfully

---

### 2. Background Execution ⚠️ MANUAL ONLY
**Why**: iOS system behavior, can't mock effectively

**Testing Approach**:
- Test on physical device
- Lock screen while collecting
- Switch apps
- Receive phone call
- Monitor data continuity

**What to Test**:
- [ ] Collection continues when backgrounded
- [ ] No data loss during background
- [ ] Handles app suspension
- [ ] Restores state on foreground

---

### 3. User Interface ⚠️ MANUAL ONLY
**Why**: Visual testing more effective than UI tests for this app

**Testing Approach**:
- Manual testing during development
- Optional: Snapshot tests if desired
- UI Tests for critical flows only

---

## TDD Workflow

### Red-Green-Refactor Cycle

For components with full TDD:

1. **RED**: Write failing test
```swift
func testChecksumCalculation() {
    let bytes: [UInt8] = [0x03] + [UInt8](repeating: 0, count: 14)
    let checksum = PacketUtilities.calculateChecksum(bytes)
    XCTAssertEqual(checksum, 0x03) // FAILS - function doesn't exist yet
}
```

2. **GREEN**: Write minimal code to pass
```swift
struct PacketUtilities {
    static func calculateChecksum(_ bytes: [UInt8]) -> UInt8 {
        let sum = bytes.prefix(15).reduce(0, +)
        return UInt8(sum % 255)
    }
}
```

3. **REFACTOR**: Improve code quality
```swift
struct PacketUtilities {
    static let packetSize = 16
    static let checksumIndex = 15

    static func calculateChecksum(_ bytes: [UInt8]) -> UInt8 {
        guard bytes.count >= checksumIndex else { return 0 }
        let sum = bytes.prefix(checksumIndex).reduce(UInt(0), +)
        return UInt8(sum % 255)
    }
}
```

---

## Test Organization

### Test File Structure

```
colmi-appTests/
├── PacketUtilitiesTests.swift      # Checksum, packet building
├── DataParserTests.swift           # Accelerometer parsing
├── AccelerometerDataTests.swift    # Data models
├── StorageManagerTests.swift       # CSV formatting, buffering
├── ReconnectionManagerTests.swift  # Backoff logic
└── Helpers/
    └── TestHelpers.swift           # Shared test utilities
```

### Test Helpers

Create reusable test utilities:

```swift
// TestHelpers.swift
class TestHelpers {
    static func createTestPacket(
        command: UInt8 = 0x10,
        accX: Int16,
        accY: Int16,
        accZ: Int16
    ) -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        bytes[0] = command

        // Pack accelerometer data (little endian)
        bytes[1] = UInt8(accX & 0xFF)
        bytes[2] = UInt8((accX >> 8) & 0xFF)
        bytes[3] = UInt8(accY & 0xFF)
        bytes[4] = UInt8((accY >> 8) & 0xFF)
        bytes[5] = UInt8(accZ & 0xFF)
        bytes[6] = UInt8((accZ >> 8) & 0xFF)

        // Calculate checksum
        bytes[15] = PacketUtilities.calculateChecksum(bytes)

        return Data(bytes)
    }

    static func createInvalidChecksumPacket() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        bytes[0] = 0x03
        bytes[15] = 0xFF // Wrong checksum
        return Data(bytes)
    }
}
```

---

## Coverage Goals

### Unit Tests (TDD)
- **Target**: 90%+ coverage for:
  - PacketUtilities
  - DataParser
  - AccelerometerData
  - CSV formatting logic

### Integration Tests (Manual)
- **Target**: All critical user flows tested on device
  - Connection flow
  - Data collection flow
  - Reconnection flow
  - Background operation

### Acceptable Gaps
- BLE delegate methods (hardware-dependent)
- UI code (visually tested)
- System-level background behavior

---

## Benefits of This Approach

### ✅ Fast Feedback
- Instant test execution for pure logic
- Catch bugs before running on device
- Safe refactoring with test coverage

### ✅ Better Design
- TDD forces better separation of concerns
- Pure functions easier to test
- Clearer interfaces

### ✅ Documentation
- Tests serve as usage examples
- Self-documenting code behavior
- Easier onboarding

### ✅ Confidence
- Know when code works correctly
- Regression detection
- Safe to refactor

---

## When to Skip Tests

It's OK to skip tests for:

1. **Exploratory code** - Figuring out BLE protocol details
2. **Throwaway code** - Temporary debugging/logging
3. **Trivial getters/setters** - No logic to test
4. **Generated code** - Xcode boilerplate

---

## Testing Tools & Frameworks

### Built-in
- **XCTest** - Apple's testing framework
- **XCTestExpectation** - For async testing (if needed)

### Optional (Not Required)
- Quick/Nimble - BDD-style testing
- Mockingbird - Mocking framework (probably won't need)

For this project, **XCTest is sufficient**.

---

## Implementation Order with TDD

Based on our roadmap, here's the TDD sequence:

### Sprint 1: Foundation (TDD)
1. ✅ Write tests for PacketUtilities
2. ✅ Implement PacketUtilities
3. ✅ Write tests for AccelerometerData model
4. ✅ Implement AccelerometerData model
5. ✅ Write tests for DataParser (with mock packets)
6. ✅ Implement DataParser

### Sprint 2: BLE (Manual)
1. ⚠️ Implement BLE constants
2. ⚠️ Implement BLE Manager
3. ⚠️ Test with real ring
4. ⚠️ Document findings

### Sprint 3: Storage (Partial TDD)
1. ✅ Write tests for CSV formatting
2. ✅ Implement CSV formatting
3. ⚠️ Implement file I/O (manual test)
4. ✅ Write tests for buffering logic
5. ✅ Implement buffering

### Sprint 4: Reconnection (Partial TDD)
1. ✅ Write tests for backoff algorithm
2. ✅ Implement ReconnectionManager
3. ⚠️ Integrate with BLE Manager (manual test)

### Sprint 5: UI & Integration (Manual)
1. ⚠️ Build UI
2. ⚠️ End-to-end testing
3. ⚠️ Long-duration testing

---

## Practical Example: First TDD Cycle

Let's start with PacketUtilities:

### 1. Create Test File First

```swift
// PacketUtilitiesTests.swift
import XCTest
@testable import colmi_app

final class PacketUtilitiesTests: XCTestCase {
    func testChecksumCalculation_AllZeros() {
        let bytes = [UInt8](repeating: 0, count: 15)
        let checksum = PacketUtilities.calculateChecksum(bytes)
        XCTAssertEqual(checksum, 0)
    }

    func testChecksumCalculation_SimpleCase() {
        let bytes: [UInt8] = [0x03] + [UInt8](repeating: 0, count: 14)
        let checksum = PacketUtilities.calculateChecksum(bytes)
        XCTAssertEqual(checksum, 0x03)
    }

    func testChecksumCalculation_Overflow() {
        // Sum = 256, should wrap to 1
        let bytes: [UInt8] = [0xFF, 0x01] + [UInt8](repeating: 0, count: 13)
        let checksum = PacketUtilities.calculateChecksum(bytes)
        XCTAssertEqual(checksum, 1) // (255 + 1) % 255 = 1
    }
}
```

### 2. Run Tests (They Fail - RED)

Compiler error: `PacketUtilities` doesn't exist

### 3. Write Minimal Implementation (GREEN)

```swift
// PacketUtilities.swift
struct PacketUtilities {
    static func calculateChecksum(_ bytes: [UInt8]) -> UInt8 {
        let sum = bytes.prefix(15).reduce(UInt(0), +)
        return UInt8(sum % 255)
    }
}
```

### 4. Run Tests (They Pass - GREEN)

### 5. Add More Tests

```swift
func testPacketValidation_ValidPacket() {
    let packet = Data([0x03] + [UInt8](repeating: 0, count: 14) + [0x03])
    XCTAssertTrue(PacketUtilities.validateChecksum(packet))
}

func testPacketValidation_InvalidChecksum() {
    let packet = Data([0x03] + [UInt8](repeating: 0, count: 14) + [0xFF])
    XCTAssertFalse(PacketUtilities.validateChecksum(packet))
}

func testPacketValidation_WrongSize() {
    let packet = Data([0x03, 0x00, 0x00]) // Only 3 bytes
    XCTAssertFalse(PacketUtilities.validateChecksum(packet))
}
```

### 6. Implement Validation (GREEN)

```swift
static func validateChecksum(_ packet: Data) -> Bool {
    guard packet.count == 16 else { return false }
    let bytes = [UInt8](packet)
    let expectedChecksum = calculateChecksum(bytes)
    return bytes[15] == expectedChecksum
}
```

---

## Continuous Testing During Development

### Run tests frequently:
```bash
# In Xcode: Cmd + U (run all tests)
# Or: Cmd + Ctrl + U (run tests for current file)
```

### Watch for:
- All tests passing ✅
- Fast test execution (<1 second for unit tests)
- Clear failure messages

---

## Success Metrics

### Code Coverage
- Run coverage report in Xcode
- Aim for 90%+ on TDD components
- Don't worry about 100% (diminishing returns)

### Test Speed
- Unit tests should run in <5 seconds total
- If slower, tests might have dependencies (fix it)

### Maintenance
- Tests should be easy to understand
- Tests should be easy to update
- Tests shouldn't be brittle

---

## Summary: What to Do

### ✅ START HERE (TDD):
1. PacketUtilities (checksum, packet building)
2. AccelerometerData model
3. DataParser
4. CSV formatting

### ⚠️ MANUAL TESTING:
1. BLE Manager
2. Background execution
3. UI

### 🔄 INTEGRATION TESTS:
1. After basic features work
2. Test with real hardware
3. Long-duration testing

---

## Questions?

- **Q: Is TDD slower?**
  A: Initially yes, but saves time debugging later. For this project: TDD for logic, manual for hardware.

- **Q: What if tests are hard to write?**
  A: Usually means code needs better design. Refactor to make it testable.

- **Q: Should I test BLE Manager?**
  A: Not with unit tests. Use manual testing with real ring.

- **Q: How much time does TDD add?**
  A: ~30% more upfront, but saves time debugging and refactoring.

---

**Ready to start TDD!** Let's begin with PacketUtilities tests.

---

**Document Version**: 1.0
**Last Updated**: 2025-11-13
**Status**: Active Development Strategy
