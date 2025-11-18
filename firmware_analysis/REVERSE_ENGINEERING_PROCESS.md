# Reverse Engineering Process: RY02 Firmware Rate Limiting

This document explains how we analyzed the RY02 firmware to find and patch all rate limiting points.

## Background

**Goal**: Increase accelerometer streaming rate from 1 Hz to 50 Hz
**Challenge**: Previous patches failed because they only modified 1-3 locations
**Solution**: Systematic reverse engineering to find ALL rate limiters

## Step 1: Analyze the RF03 Reference

### What We Knew

The RF03 mod (by atc1441) changed a single byte:
- **Offset**: 39691 (0x9B0B)
- **Change**: 0x7D → 0x20
- **Result**: ~8 Hz → ~31 Hz

### ARM Code at RF03 Patch Location

```
Stock:   03 94 40 78 7d 27 28 4d ff 00 01 28 19 d0 ...
Patched: 03 94 40 78 20 27 28 4d ff 00 01 28 19 d0 ...
                      ^^
```

Disassembly:
```assembly
0x40 0x78 = LDRB r0, [r0, #1]   ; Load byte from memory
0x7D 0x27 = MOVS r7, #125       ; Move 125 into register 7
0x28 0x4D = CMP r0, #77         ; Compare with 77
```

**Interpretation**: Direct load of timing constant (125ms → 32ms)

## Step 2: Search RY02 for Same Pattern

### First Attempt: Exact Pattern Match

Searched RY02 for `40 78 7D 27 28 4D`:
```bash
grep -o "40787d27284d" ry02_hex.txt
# Result: NOT FOUND
```

**Conclusion**: RY02 uses different ARM code structure than RF03

## Step 3: Find Timing Constants

### Search Strategy

Instead of exact pattern, search for timing values:
```python
timing_values = [0x7D, 0x64, 0x50, 0x32, 0x28, 0x19, 0x14]
# 125, 100, 80, 50, 40, 25, 20 (common timing constants)
```

Found **204 instances** of 0x7D in firmware.

### First Patch Attempt

Patched offset 1336 (first 0x7D found):
- Context: `09 D0 03 28 02 D1 7D 20 C0 00 48 60`
- Changed: 0x7D → 0x20
- **Result**: FAILED - Still 1 Hz

## Step 4: ARM Disassembly Analysis

### Analyzing Offset 1336 Context

```
Raw bytes: 09d0012809d0022809d0032802d17d20c0004860

Disassembly:
  09 d0  : BNE #0x12              (branch if not equal)
  01 28  : CMP r0, #1             (compare r0 with 1)
  09 d0  : BNE #0x12
  02 28  : CMP r0, #2
  09 d0  : BNE #0x12
  03 28  : CMP r0, #3
  02 d1  : BNE #0x4
  7d 20  : MOVS r0, #125          <- TARGET
  c0 00  : LSLS r0, r0, #3        <- MULTIPLY BY 8!
  48 60  : STR r0, [r1, #4]       (store to memory)
```

### Key Discovery

The code **multiplies by 8**:
- 125 × 8 = 1000ms (1 second)
- This is a switch/case default that sets 1-second interval

**Why First Patch Failed**:
- Changed 0x7D (125) → 0x20 (32)
- Result: 32 × 8 = 256ms (~4 Hz)
- NOT the target 32ms (~31 Hz)!

## Step 5: Find ALL Multiply-by-8 Patterns

### Pattern Recognition

Searched for the multiply-by-8 instruction sequence:
```
Pattern: ?? 20 C0 00
         ^^ = immediate value
            ^^ = MOVS r0, #imm
               ^^ ^^ = LSLS r0, r0, #3 (shift left 3 = multiply by 8)
```

### Results

Found **5 instances**:

| Offset | Value | Calculation | Result | Hz |
|--------|-------|-------------|--------|-----|
| 1336   | 125   | 125 × 8     | 1000ms | 1.0 |
| 5518   | 125   | 125 × 8     | 1000ms | 1.0 |
| 7466   | 125   | 125 × 8     | 1000ms | 1.0 |
| 28190  | 125   | 125 × 8     | 1000ms | 1.0 |
| 85014  | 225   | 225 × 8     | 1800ms | 0.6 |

**Discovery**: There are **4 separate 1-second rate limiters**!

## Step 6: Comprehensive Patch

### Target Calculation

For ~31 Hz (matching RF03 mod):
- Target interval: 32ms
- Divided by 8: 32ms ÷ 8 = 4
- **New value**: 0x04

Verification:
- 4 × 8 = 32ms
- 1000ms ÷ 32ms = 31.25 Hz ✓

### Patch All 4 Locations

```python
patch_locations = [
    1336,   # 0x000538
    5518,   # 0x00158E
    7466,   # 0x001D2A
    28190,  # 0x006E1E
]

for offset in patch_locations:
    data[offset] = 0x04  # Change 0x7D (125) → 0x04 (4)
```

## Lessons Learned

### Why Previous Patches Failed

**Patch 1 (Timer constant)**:
- ✗ Only changed 1 of 4 locations
- ✗ Didn't account for multiply-by-8
- **Result**: Still rate-limited by other 3 locations

**Patch 2 (LIS3DH ODR)**:
- ✗ Wrong target (sensor config, not rate limiter)
- ✗ Changed hardware sample rate, not firmware throttle
- **Result**: Firmware still throttles to 1 Hz

**Patch 3 (Comprehensive)**:
- ✅ Changes all 4 rate limiters
- ✅ Accounts for multiply-by-8
- ✅ Matches RF03 mod target (31 Hz)
- **Expected**: Should work!

### Key Insights

1. **Multiple rate limiters**: Firmware uses defense-in-depth with 4 separate limiters
2. **Shift-left multiplier**: Code uses `LSLS r0, r0, #3` to multiply by 8
3. **Switch/case structure**: Rate limiter is in default case of mode selector
4. **Different architectures**: RY02 and RF03 use different code patterns

## Tools Used

### Binary Analysis
```bash
# Create hex dump
xxd -p RY02_stock.bin | tr -d '\n' > ry02_hex.txt

# Search for patterns
grep -o "pattern" ry02_hex.txt

# Compare binaries
cmp -l file1.bin file2.bin
```

### ARM Disassembly

Manual disassembly using ARM Thumb-2 instruction set reference:
- `20-27 XX` = `MOVS r0-r7, #imm`
- `C0 00` = `LSLS r0, r0, #3`
- `28-2F XX` = `CMP r0-r7, #imm`
- `D0-D1 XX` = `BNE/BEQ offset`

### Python Scripts

1. **analyze_rf03_patch.py**: Analyze RF03 mod to understand what it does
2. **patch_ry02.py**: First attempt (timer constant search)
3. **patch_ry02_v2.py**: Second attempt (LIS3DH ODR)
4. **Final patch script**: Comprehensive 4-point patch

## Next Steps If This Fails

If the 4-point patch still shows 1 Hz:

### 1. BLE Command Analysis
- Examine how firmware processes 0xA1 0x04 command
- Check if command payload limits rate
- Try parameter sweep with new firmware

### 2. LIS3DH Configuration
- Find sensor initialization code
- Verify ODR (Output Data Rate) register
- Ensure hardware samples faster than 1 Hz

### 3. Additional Rate Limiters
- Search for other timing patterns
- Check for FreeRTOS/RTOS task delays
- Look for DMA/interrupt throttling

### 4. Community Resources
- Post findings to GitHub issue #35
- Share with atc1441 (original RF03 modder)
- Contact Edge Impulse team (documented RF03 mod)

## Alternative Approaches

### Parameter Sweep
Test different immediate values:
- 0x03 (3 × 8 = 24ms = ~42 Hz)
- 0x06 (6 × 8 = 48ms = ~21 Hz)
- 0x01 (1 × 8 = 8ms = ~125 Hz)

### Hybrid Patch
Combine timer changes with LIS3DH ODR:
- Set sensor to 100 Hz (CTRL_REG1 = 0x57)
- Set firmware timers to 20ms (value = 0x03)
- Result: Potential 50 Hz streaming

## References

- ARM Thumb-2 Instruction Set Architecture
- LIS3DH Accelerometer Datasheet
- RF03 FasterRawValuesMOD by atc1441
- Edge Impulse RF03 Documentation

---

**Success Criteria**: iOS app shows 25-35 Hz streaming rate with real-time varying accelerometer values (not cached/repeated values).
