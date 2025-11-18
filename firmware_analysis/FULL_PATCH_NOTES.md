# RY02 Full Rate Limiter Patch - 31 Hz Streaming

**Date**: 2025-11-15
**Original Firmware**: RY02_3.00.33_250117.bin
**Patched Firmware**: RY02_3.00.33_FULL_PATCH_31Hz.bin

## What This Patch Does

Removes **ALL 4 rate limiting points** in the RY02 firmware to enable ~31 Hz accelerometer streaming (up from 1 Hz).

## Why Previous Patches Failed

The RY02 firmware has **4 separate rate limiting locations**, not just 1. Our previous patches only modified 1-3 locations, leaving other limiters active. This comprehensive patch removes all 4.

## Technical Analysis

### ARM Thumb-2 Code Pattern

Each rate limiter uses this ARM instruction sequence:

```assembly
MOVS r0, #125        ; Load 125 into register 0
LSLS r0, r0, #3      ; Shift left by 3 (multiply by 8)
STR r0, [r1, #4]     ; Store to memory
```

This calculates: **125 × 8 = 1000ms (1 second interval)**

### The 4 Rate Limiting Locations

| Offset | Hex Address | Original | Patched | Result |
|--------|-------------|----------|---------|--------|
| 1336   | 0x000538    | 0x7D (125) | 0x04 (4) | 32ms |
| 5518   | 0x00158E    | 0x7D (125) | 0x04 (4) | 32ms |
| 7466   | 0x001D2A    | 0x7D (125) | 0x04 (4) | 32ms |
| 28190  | 0x006E1E    | 0x7D (125) | 0x04 (4) | 32ms |

Each changed from:
- **Original**: 125 × 8 = 1000ms (1 Hz)
- **Patched**: 4 × 8 = 32ms (~31 Hz)

### Code Context Examples

**Location 1 (Offset 1336):**
```
Before: 09d0032802d1 7d20 c000486070476420
After:  09d0032802d1 0420 c000486070476420
                     ^^^^
```

**Location 2 (Offset 5518):**
```
Before: 7efd00f04df9 7d20 c00005f01bfb10bd
After:  7efd00f04df9 0420 c00005f01bfb10bd
                     ^^^^
```

**Location 3 (Offset 7466):**
```
Before: c2d13c28c0d3 7d20 c0002865bce7f0b5
After:  c2d13c28c0d3 0420 c0002865bce7f0b5
                     ^^^^
```

**Location 4 (Offset 28190):**
```
Before: 44fbfcf708fa 7d20 c000fff7d3fe00f0
After:  44fbfcf708fa 0420 c000fff7d3fe00f0
                     ^^^^
```

## Changes Made

**Total modifications**: 5 bytes
1. **Byte 1336**: 0x7D → 0x04
2. **Byte 5518**: 0x7D → 0x04
3. **Byte 7466**: 0x7D → 0x04
4. **Byte 28190**: 0x7D → 0x04
5. **Bytes 4-7**: Header CRC updated (84 B8 01 00 → 0E 28 A6 00)

## How to Flash

### Web OTA Tool (Recommended)

1. **Disconnect** ring from iOS app completely
2. Go to https://atc1441.github.io/ATC_RF03_Writer.html
3. Use **Chrome or Edge** browser (Safari doesn't support Web Bluetooth)
4. Click "Connect"
5. Select your ring (R02_BF02 or "Unrecognized Device")
6. Choose file: `RY02_3.00.33_FULL_PATCH_31Hz.bin`
7. Click "Write"
8. Wait for completion (~30 seconds)

### Troubleshooting Flash Issues

**CRC errors during flash:**
- Keep ring and computer very close (< 6 inches)
- Ensure ring battery > 50%
- Try removing from charger during flash
- Ensure iOS app is completely closed

**Can't find ring:**
- Close iOS app completely
- Forget device from iPhone Bluetooth settings
- Must use Chrome/Edge (not Safari)
- "Unrecognized Device" is normal for some rings

## Expected Results

After flashing this firmware:

1. Connect with iOS app
2. Tap "Start Streaming"
3. **Expected Hz**: 25-35 Hz (theoretical max ~31 Hz)
4. **Previous Hz**: 1 Hz

### Why This Should Work

Unlike previous attempts that patched 1-3 locations, this removes **all 4 rate limiters** simultaneously:

- ✗ **Patch 1** (offset 1336 only): Still limited by 3 other points
- ✗ **Patch 2** (3 LIS3DH locations): Wrong target (ODR config, not rate limiter)
- ✅ **Patch 3** (all 4 locations): Removes entire rate limiting chain

## Comparison with RF03 Mod

| Aspect | RF03 Mod | RY02 Full Patch |
|--------|----------|-----------------|
| Rate limiters | 1 location | 4 locations |
| Patch strategy | Change timer constant | Change all timer constants |
| Target Hz | ~31 Hz | ~31 Hz |
| Pattern | Different ARM code | Similar multiply-by-8 pattern |

## Alternative Patch Speeds

If 31 Hz doesn't work or is too fast, we can create variants:

**Conservative (21 Hz):**
```
Value: 0x06
Calculation: 6 × 8 = 48ms
Result: ~21 Hz
```

**Aggressive (42 Hz):**
```
Value: 0x03
Calculation: 3 × 8 = 24ms
Result: ~42 Hz
```

**Maximum (125 Hz):**
```
Value: 0x01
Calculation: 1 × 8 = 8ms
Result: ~125 Hz (may be unstable)
```

## Safety Notes

✅ **Safe to flash**: Only modifies timing constants, no structural changes
✅ **Reversible**: Can flash back to stock RY02_3.00.33_250117.bin anytime
⚠️ **Battery impact**: Higher sample rate = more power consumption
⚠️ **BLE bandwidth**: 31 Hz × 16 bytes = ~500 bytes/sec (well within BLE limits)

## What If It Still Doesn't Work?

If this comprehensive patch still shows 1 Hz:

1. **Additional rate limiters exist** - Need deeper firmware analysis
2. **BLE command limits rate** - The streaming command itself may have a rate cap
3. **LIS3DH ODR still 1Hz** - Hardware sensor config overrides software timers
4. **Ring uses different architecture** - Fundamentally different from RF03

Next steps would be:
- Examine BLE command handler (0xA1 0x04 processing)
- Find LIS3DH initialization code
- Check for additional timing loops
- Community help (GitHub issue #35)

## Files

- `RY02_stock.bin` - Original firmware from Colmi OTA server
- `RY02_3.00.33_FULL_PATCH_31Hz.bin` - Patched firmware (THIS FILE)
- `analyze_rf03_patch.py` - ARM code analysis tool
- `FULL_PATCH_NOTES.md` - This document

## Credits

- **Methodology**: Based on atc1441's RF03 FasterRawValuesMOD patch
- **Analysis**: ARM Thumb-2 disassembly and pattern matching
- **Discovery**: Found 4 rate limiting points via systematic search

---

**Disclaimer**: This is experimental firmware. Use at your own risk. Not affiliated with or endorsed by Colmi.
