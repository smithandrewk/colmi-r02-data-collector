# Flash Instructions: Combined ODR + Rate Patch

**File**: `RY02_COMBINED_ODR_AND_RATE.bin`
**Changes**: 11 bytes (7 for sensor ODR, 4 for rate limiting)
**Expected Result**: ~31 Hz accelerometer streaming

---

## Quick Start

1. Close iOS app completely
2. Go to: https://atc1441.github.io/ATC_RF03_Writer.html
3. Use Chrome or Edge (NOT Safari)
4. Click "Connect" → Select ring → Choose `RY02_COMBINED_ODR_AND_RATE.bin`
5. Click "Write" → Wait 30 seconds
6. Open iOS app → Connect → Start Streaming

**Expected Hz**: 25-35 Hz (was 1 Hz)

---

## What This Patch Does

### Hardware Layer (LIS3DH Sensor)
- Changes sensor sampling rate from 1 Hz → 100 Hz
- Modifies 7 initialization sequences
- Sensor now provides fresh data every 10ms

### Firmware Layer (BLE Transmission)
- Changes rate limiter from 1000ms → 32ms
- Modifies 4 multiply-by-8 delay patterns
- BLE can now transmit every ~32ms (~31 Hz)

### Why Both Are Needed

Previous patches only changed ONE layer:
- **ODR only**: Sensor samples fast, but firmware still throttles to 1 Hz
- **Rate limiter only**: Firmware ready for fast data, but sensor only updates 1/sec

This patch fixes **both layers simultaneously**.

---

## Why This Is Different From Previous Attempts

| Patch | ODR | Rate Limiter | Header | Result |
|-------|-----|--------------|--------|--------|
| v1 (patch_ry02.py) | ❌ | ✅ 1/4 locations | ❌ CRC broken | Validation failed |
| v2 (patch_ry02_v2.py) | ✅ Wrong locs | ❌ | ❌ CRC broken | Validation failed |
| MAXIMUM_PATCH | ✅ Wrong locs | ✅ 4/4 locations | ❌ CRC broken | Validation failed |
| CLEAN_TEST | ❌ | ❌ Wrong offsets | ✅ Intact | 1 Hz (wrong code) |
| CARPET_BOMB | ❌ | ✅ + 646 others | ✅ Intact | 1 Hz (ODR bottleneck?) |
| **COMBINED** | ✅ 7/7 correct | ✅ 4/4 correct | ✅ Intact | **Should work!** |

---

## Troubleshooting

### Still showing 1 Hz after flash

If you still see 1 Hz with this combined patch, the rate limiting is in:
1. **FreeRTOS tick rate** - OS configured for 1 Hz ticks
2. **Hardware timer** - RTL8762 base timer set to 1 Hz
3. **BLE stack** - Nordic UART or ATT layer limiting rate
4. **Different mechanism** - Not using these delay values at all

**Next step**: Full Ghidra disassembly to find RTOS configuration.

### Can't flash / CRC errors

- Ensure ring is NOT on charger
- Move ring close to computer (< 6 inches)
- Battery should be > 50%
- Completely close iOS app
- Use Chrome or Edge browser

### Accelerometer values not changing

Check debug logs - values should vary in real-time, not repeat.

If values are changing but Hz still shows 1:
- The Hz counter might be wrong
- Check timestamp delta between packets
- Calculate actual rate manually

---

## Success Indicators

After flashing, you should see:

✅ **Hz counter**: 25-35 Hz (not 1 Hz)
✅ **Accelerometer values**: Real-time changes (not repeating)
✅ **Battery drain**: Slightly higher (more frequent sampling)
✅ **Gestures**: More responsive and smoother

---

## Technical Details

### Exact Changes Made

**ODR Configuration** (sensor hardware):
```
0x00CD9C: 0x17 → 0x57  (1 Hz → 100 Hz)
0x00D070: 0x17 → 0x57
0x00D21E: 0x17 → 0x57
0x00D3BE: 0x17 → 0x57
0x00D570: 0x17 → 0x57
0x00D720: 0x17 → 0x57
0x00DC1E: 0x17 → 0x57
```

**Rate Limiter** (firmware transmission):
```
0x000538: 0x7D → 0x04  (125×8=1000ms → 4×8=32ms)
0x00158E: 0x7D → 0x04
0x001D2A: 0x7D → 0x04
0x006E1E: 0x7D → 0x04
```

**Total**: 11 bytes changed, header untouched

### ARM Assembly Context

Rate limiter pattern (multiply-by-8):
```assembly
MOVS r0, #125    ; Load 125 into r0  (0x7D 0x20)
LSLS r0, r0, #3  ; Shift left 3 = ×8 (0xC0 0x00)
                 ; Result: 125 × 8 = 1000ms

After patch:
MOVS r0, #4      ; Load 4 into r0    (0x04 0x20)
LSLS r0, r0, #3  ; Shift left 3 = ×8 (0xC0 0x00)
                 ; Result: 4 × 8 = 32ms (~31 Hz)
```

---

## Reverting to Stock

To restore original firmware:

**Option 1**: Flash `RY02_stock.bin`
**Option 2**: Download fresh from:
```
http://api2.qcwxkjvip.com/download/ota/RY02_V3.0/RY02_3.00.33_250117.bin
```

Both are identical to original firmware.

---

## Alternative Versions

If 31 Hz is too fast or unstable:

### Conservative 21 Hz
```
Rate limiter: 0x7D → 0x06 (6 × 8 = 48ms)
ODR: Keep 0x57 (100 Hz)
Result: ~21 Hz
```

### Aggressive 42 Hz
```
Rate limiter: 0x7D → 0x03 (3 × 8 = 24ms)
ODR: Keep 0x57 (100 Hz)
Result: ~42 Hz
```

### Match Sensor Rate (100 Hz)
```
Rate limiter: 0x7D → 0x01 (1 × 8 = 8ms)
ODR: 0x57 (100 Hz)
Result: ~100 Hz (may be unstable, test carefully)
```

Let me know if you want any of these variants created.

---

## Safety

✅ **Reversible** - Can flash stock anytime
✅ **Non-destructive** - Only timing changes
✅ **Header intact** - Passes validation
⚠️ **Experimental** - Test at own risk
⚠️ **Battery impact** - Higher sample rate = more power

---

## What We Learned

This patch combines two separate discoveries:

1. **Binary pattern analysis** - Found multiply-by-8 delays without Ghidra
2. **ODR initialization** - Found all 7 sensor config sequences
3. **Two-layer throttle** - Both hardware AND firmware limit rate
4. **Validation mechanism** - Header bytes 0-79 must stay pristine

**Breakthrough**: Used command-line Python to find ARM patterns that would normally require full disassembly.

---

**Ready to flash? Let me know the results!**
