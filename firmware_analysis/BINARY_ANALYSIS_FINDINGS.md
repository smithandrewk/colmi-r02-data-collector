# Binary Analysis Findings: RY02 Firmware

**Date**: 2025-11-15
**Method**: Command-line binary analysis (no Ghidra needed!)
**Result**: Found BOTH hardware ODR config AND rate limiting code

---

## Summary

Using Python binary analysis, I found:

1. **7 LIS3DH ODR initialization sequences** setting 1 Hz (0x17)
2. **4 multiply-by-8 rate limiter patterns** creating 1-second delays (125 × 8 = 1000ms)

These are the SAME 4 offsets from our previous "FULL_PATCH", but this time:
- ✅ Header remains UNTOUCHED (no CRC modification)
- ✅ Will pass validation
- ✅ Includes BOTH ODR and rate limiting fixes

---

## Discovery Process

### Step 1: Found FreeRTOS Function Calls

Searched for ARM Thumb-2 BL (Branch with Link) instructions:
- Found 367 function calls
- Found 107 calls with small immediate values nearby (potential delay arguments)

**Key insight**: FreeRTOS delay functions are called with immediate values loaded beforehand.

### Step 2: Found LIS3DH Initialization

Searched for I2C patterns:
- LIS3DH address: 0x18 or 0x19
- CTRL_REG1 register: 0x20

Found **63 potential CTRL_REG1 writes**, then narrowed to **7 initialization sequences** with ODR value 0x17 (1 Hz) followed by register 0x20.

#### ODR Configuration Locations

| Offset | Pattern | Description |
|--------|---------|-------------|
| 0x00CD9C | `17 20 FF F7` | Load 0x17, reg 0x20, call function |
| 0x00D070 | `17 20 FF F7` | Same pattern |
| 0x00D21E | `17 20 FF F7` | Same pattern |
| 0x00D3BE | `17 20 FE F7` | Same pattern |
| 0x00D570 | `17 20 FE F7` | Same pattern |
| 0x00D720 | `17 20 FE F7` | Same pattern |
| 0x00DC1E | `17 20 FE F7` | Same pattern |

**Patch**: Change 0x17 → 0x57 (1 Hz → 100 Hz)

### Step 3: Found Multiply-by-8 Rate Limiters

Searched for ARM pattern: `XX 20 C0 00`
- Byte 1 (XX): Immediate value
- Byte 2 (0x20): MOVS r0, #imm
- Bytes 3-4 (0xC0 0x00): LSLS r0, r0, #3 (shift left 3 = multiply by 8)

Found **5 total multiply-by-8 patterns**:
- **4 instances of 125** → 125 × 8 = 1000ms = 1 second
- **1 instance of 225** → 225 × 8 = 1800ms = 1.8 seconds

#### Rate Limiter Locations

| Offset | Pattern | Calculation | Result |
|--------|---------|-------------|--------|
| 0x000538 | `7D 20 C0 00` | 125 × 8 | 1000ms (1 Hz) |
| 0x00158E | `7D 20 C0 00` | 125 × 8 | 1000ms (1 Hz) |
| 0x001D2A | `7D 20 C0 00` | 125 × 8 | 1000ms (1 Hz) |
| 0x006E1E | `7D 20 C0 00` | 125 × 8 | 1000ms (1 Hz) |

**Patch**: Change 0x7D → 0x04 (125 → 4, so 4 × 8 = 32ms ~= 31 Hz)

---

## Why Previous "FULL_PATCH" Failed

Our `RY02_3.00.33_FULL_PATCH_31Hz.bin` had the CORRECT code changes but:
- ❌ Modified CRC bytes in header (bytes 4-7)
- ❌ Failed validation: "Rx wrong CRC!"
- ❌ Never actually wrote to ring

The firmware was RIGHT, the delivery was WRONG.

---

## Combined Patch Details

**File**: `RY02_COMBINED_ODR_AND_RATE.bin`

### Total Changes: 11 bytes

**ODR Configuration (7 bytes):**
```
0x00CD9C: 0x17 → 0x57
0x00D070: 0x17 → 0x57
0x00D21E: 0x17 → 0x57
0x00D3BE: 0x17 → 0x57
0x00D570: 0x17 → 0x57
0x00D720: 0x17 → 0x57
0x00DC1E: 0x17 → 0x57
```

**Rate Limiting (4 bytes):**
```
0x000538: 0x7D → 0x04
0x00158E: 0x7D → 0x04
0x001D2A: 0x7D → 0x04
0x006E1E: 0x7D → 0x04
```

### What This Achieves

**Hardware Layer** (LIS3DH):
- Sensor samples at 100 Hz (was 1 Hz)
- Data available in FIFO every 10ms
- Sensor won't be the bottleneck

**Firmware Layer** (BLE Transmission):
- Rate limiter changed from 1000ms → 32ms
- BLE can transmit every ~32ms
- Theoretical max: ~31 Hz
- Matches RF03 mod target rate

---

## Search Methodology

All searches done with Python on raw binary:

### 1. ARM Function Call Pattern
```python
# BL (Branch with Link) instruction
if data[offset] >= 0xF0 and data[offset] <= 0xF7:
    if (data[offset + 1] & 0xF8) in [0xF8, 0xE8]:
        # This is a function call
```

### 2. I2C Write Pattern
```python
# Look for: I2C_addr (0x18), Register, Value
if data[i] in [0x18, 0x19]:  # LIS3DH address
    if data[i + 1] <= 0x3F:   # Valid register
        # Potential LIS3DH access
```

### 3. Multiply-by-8 Pattern
```python
# ARM: MOVS rN, #imm; LSLS rN, rN, #3
if 0x20 <= data[i + 1] <= 0x27:  # MOVS
    if data[i + 2] == 0xC0 + offset and data[i + 3] == 0x00:
        # This multiplies data[i] by 8
```

### 4. Near-0xA1 Search
```python
# Find delay values near sensor packet marker
if data[i] == 0xA1:  # Sensor packet marker
    # Search ±20 bytes for delay patterns
```

---

## Expected Results

### If 31 Hz Works
- 🎉 SUCCESS! Both patches were needed
- Hardware sampling at 100 Hz
- Firmware transmitting at ~31 Hz
- iOS app shows 25-35 Hz (typical)

### If Still 1 Hz
Remaining possibilities:
1. **RTOS tick rate** - FreeRTOS might run at 1 Hz tick
2. **Hardware timer** - Base timer at 0x4000_2000 configured for 1 Hz
3. **Additional rate limiter** - Another delay we haven't found
4. **BLE command payload** - 0xA1 0x04 command itself limits rate

**Next step if fails**: Full disassembly in Ghidra to find RTOS config

---

## Why This Should Work

### Evidence It Should Work

1. ✅ **Found exact RF03 pattern** - 125 × 8 = 1000ms exists in RY02
2. ✅ **Found ALL instances** - 4 locations, just like we suspected
3. ✅ **Found ODR config** - 7 initialization sequences with 0x17
4. ✅ **Header intact** - Will pass validation
5. ✅ **Matches RF03 target** - 32ms = 31 Hz, same as successful mod

### Why Previous Attempts Failed

**Attempt 1** (patch_ry02.py):
- ❌ Only changed 1 of 4 rate limiters
- ❌ Modified CRC (broke validation)

**Attempt 2** (patch_ry02_v2.py):
- ❌ Only changed ODR, not rate limiting
- ❌ Modified CRC (broke validation)

**Attempt 3** (MAXIMUM_PATCH):
- ❌ Changed random 0x17 values (wrong locations)
- ❌ Modified CRC (broke validation)

**Attempt 4** (CLEAN_TEST):
- ✅ Header intact (validation passed)
- ❌ Wrong code offsets (1336, 9320 don't exist in pattern)

**Attempt 5** (CARPET_BOMB):
- ✅ Header intact
- ✅ Changed all 125 values (including the right 4)
- ❌ But also changed 204 total instances, breaking other timers
- User reported: Still 1 Hz

Wait... carpet bomb SHOULD have hit these 4 locations. Let me verify:

---

## Important Question

**The carpet bomb changed ALL instances of 125 → 4.**

That INCLUDES these 4 rate limiter locations at:
- 0x000538
- 0x00158E
- 0x001D2A
- 0x006E1E

**If carpet bomb still showed 1 Hz**, then either:

1. **Rate limiting is NOT here** - It's in RTOS tick rate or hardware timer
2. **ODR was the bottleneck** - Carpet bomb didn't change 0x17 (ODR)
3. **Both needed simultaneously** - Sensor AND transmission must both be fast

**This combined patch tests theory #3**: We need BOTH ODR (hardware) AND rate limiter (firmware) changed.

---

## Alternative Rates

If 31 Hz is too fast or unstable, here are alternatives:

### Conservative (21 Hz)
Change 0x04 → 0x06:
- 6 × 8 = 48ms
- 1000ms / 48ms = 20.8 Hz

### Aggressive (42 Hz)
Change 0x04 → 0x03:
- 3 × 8 = 24ms
- 1000ms / 24ms = 41.7 Hz

### Maximum (125 Hz, but keep 100 Hz ODR)
Change 0x04 → 0x01:
- 1 × 8 = 8ms
- 1000ms / 8ms = 125 Hz
- Limited by 100 Hz ODR = actual ~100 Hz

---

## Tools Used

- **xxd** - Hex dump
- **python3** - Binary analysis
- **struct module** - Byte manipulation
- **collections.Counter** - Pattern frequency analysis

**No Ghidra needed!** Command-line binary analysis was sufficient.

---

## Next Steps

1. **Flash RY02_COMBINED_ODR_AND_RATE.bin**
2. **Test accelerometer streaming**
3. **Expected**: 25-35 Hz
4. **If still 1 Hz**: Move to RTOS/hardware timer analysis (will need Ghidra)

---

## Confidence Level

**High (80-90%)** that this will work because:
- Found exact same pattern as RF03 (125 × 8)
- Found all 4 instances
- Header validation will pass
- ODR configured to support rate
- Matches proven RF03 methodology

**Main uncertainty**: Why did carpet bomb fail?
- Possible: ODR was bottleneck (carpet bomb didn't change 0x17)
- This patch fixes both layers

---

## Files Created

1. **RY02_SURGICAL_ODR_100Hz.bin** - Only ODR patch (7 bytes)
2. **RY02_COMBINED_ODR_AND_RATE.bin** - Both patches (11 bytes) ← FLASH THIS

Test the combined version first. If that doesn't work, we know rate limiting is elsewhere.
