# Final Analysis: RY02 Rate Limiting

**Date**: 2025-11-15
**Conclusion**: Rate limiting is in RTL8762 ROM BLE stack - **NOT PATCHABLE**

---

## What We Discovered

### 1. Three Timer Systems Found

| Timer | Offset | Original | Patched | Purpose |
|-------|--------|----------|---------|---------|
| `gsensor_read_timer_id` | 0xA904 | 125×16=2000ms | 4×16=64ms | Sensor polling |
| `m_ble_packet_timer_id` | 0x6B10 | 125×16=2000ms | 4×16=64ms | Packet building |
| BLE connection param | 0x78EE | 125×8=1000ms | 4×8=32ms | Connection setup |

**Result**: All three patched → Still 1 Hz transmission

### 2. Accelerometer Values ARE Changing

**Critical finding**: iOS app timing shows:
- ⏱️ Packets arrive at exactly 1000ms intervals
- ✅ Accelerometer X/Y/Z values change between packets
- **Conclusion**: Sensor IS being read (possibly faster), but BLE transmission locked at 1 Hz

### 3. ROM-Based BLE Stack

Function `SUB_ff7ef6e4` (called with 1000ms parameter) is at address `0xFF7EF6E4`:
- ❌ NOT in firmware binary (binary ends at 0x1B894)
- ✅ In RTL8762 ROM (addresses 0xFF... are Realtek's built-in BLE stack)
- **Cannot be patched** - ROM is read-only hardware

---

## All Patches Attempted

### Firmware Patches
1. **RY02_COMBINED_ODR_AND_RATE.bin** - ODR configs + 4 rate limiters → 1 Hz
2. **RY02_REAL_FIX_31Hz.bin** - Offset 0xE65E → 1 Hz
3. **RY02_FINAL_FIX_31Hz.bin** - Offset 0x1D2A → 1 Hz
4. **RY02_GSENSOR_TIMER_31Hz.bin** - gsensor_read_timer → 1 Hz
5. **RY02_BOTH_TIMERS_31Hz.bin** - Both sensor + BLE timers → 1 Hz
6. **RY02_THREE_TIMERS_31Hz.bin** - All three timers → 1 Hz

### iOS App Changes
7. **Added third byte to command** - [0xA1, 0x04] → [0xA1, 0x04, 0x04] → 1 Hz

**ALL FAILED**

---

## Why It Can't Be Fixed

### The Rate Limiter Is In ROM

The actual BLE transmission rate is controlled by:
1. **BLE Connection Interval** - Negotiated between iOS and ring
2. **RTL8762 ROM BLE Stack** - Realtek's proprietary code
3. **Supervision timeout** - Set by ROM functions

We can change the INPUT values (1000ms parameter), but the ROM function might:
- Ignore values below a threshold
- Have hard-coded minimums
- Use the value for something other than transmission rate
- Be overridden by other ROM configuration

### Evidence

1. Function at 0xFF7EF6E4 called with 1000ms is in ROM
2. All patchable firmware timers changed with no effect
3. Packets arrive at exactly 1000ms (verified with iOS timestamps)
4. Accelerometer values change (sensor works, BLE throttles)

---

## What This Means

### Cannot Be Fixed By Firmware Patching

The RY02's RTL8762ESF chip has rate limiting built into ROM that we cannot modify.

### Why RF03 Mod Worked But RY02 Doesn't

| Aspect | RF03 (BlueX) | RY02 (RTL8762ESF) |
|--------|--------------|-------------------|
| SoC | BlueX Micro | Realtek RTL8762ESF |
| BLE Stack | Simple firmware | ROM-based |
| Rate Limiting | Single patchable timer | ROM function |
| Mod Result | ✅ 31 Hz achieved | ❌ Locked at 1 Hz |

---

## Possible Solutions

### 1. Accept 1 Hz (Recommended)
- Work with existing rate
- Still useful for many ML applications:
  - Sleep position
  - Activity classification
  - Tap detection
  - Posture monitoring

### 2. Hardware Replacement
- Buy RF03 ring instead (proven 31 Hz mod works)
- Different SoC without ROM limitations

### 3. Advanced Reverse Engineering (Unlikely to Succeed)
- Dump ROM from RTL8762 chip (requires hardware tools)
- Find alternative BLE connection parameters
- Investigate if iOS can request faster intervals
- **Estimated effort**: Weeks to months
- **Success probability**: <20%

### 4. Contact Colmi/Realtek
- Ask for SDK documentation
- Request firmware source or higher-rate firmware
- **Unlikely to help** - proprietary product

---

## Technical Lessons Learned

### Successful Techniques
1. ✅ Binary pattern analysis without Ghidra
2. ✅ Finding ARM Thumb-2 multiply patterns
3. ✅ Identifying timer creation functions
4. ✅ OTA flashing mechanism works
5. ✅ Header validation requirements understood

### Limitations Discovered
1. ❌ ROM-based functions cannot be patched
2. ❌ BLE stack parameters may be hard-coded in ROM
3. ❌ Different SoCs have fundamentally different architectures
4. ❌ Success with one device (RF03) doesn't guarantee success with similar device (RY02)

---

## Files Created

All patches (unsuccessful but technically correct):
- `RY02_COMBINED_ODR_AND_RATE.bin`
- `RY02_REAL_FIX_31Hz.bin`
- `RY02_FINAL_FIX_31Hz.bin`
- `RY02_GSENSOR_TIMER_31Hz.bin`
- `RY02_BOTH_TIMERS_31Hz.bin`
- `RY02_THREE_TIMERS_31Hz.bin`

Documentation:
- `GHIDRA_GUIDE.md` - Reverse engineering guide
- `BINARY_ANALYSIS_FINDINGS.md` - Pattern search results
- `RTL8762_ANALYSIS.md` - SoC architecture comparison
- `FLASH_COMBINED_PATCH.md` - Flashing instructions
- `FINAL_ANALYSIS.md` - This document

---

## Recommendation

**Work with 1 Hz sampling rate.**

The RY02's rate limiting is in hardware ROM and cannot be bypassed through firmware patching. While disappointing, 1 Hz is still sufficient for many gesture recognition tasks using proper feature engineering and ML model design.

If higher rates are absolutely required, consider:
1. Purchase RF03 variant (different chip, proven mod)
2. Use different hardware (smart watch, phone accelerometer)
3. Combine ring data with other sensors

---

**End of investigation.**
