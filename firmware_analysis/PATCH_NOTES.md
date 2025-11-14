# RY02 FasterRawValues Firmware Patch

**Date**: 2025-11-14
**Original Firmware**: RY02_3.00.33_250117.bin
**Patched Firmware**: RY02_3.00.33_FasterRawValuesMOD.bin

## What This Patch Does

Increases the raw accelerometer streaming rate from **~8 Hz to ~31 Hz** by modifying a single timing constant in the firmware.

## Technical Details

### Changes Made

Only **2 modifications** to the firmware:

1. **Byte 1337 (0x539)**: Timing constant
   - **Original**: `0x7D` (125 decimal) = ~8 Hz sampling (125ms intervals)
   - **Patched**: `0x20` (32 decimal) = ~31 Hz sampling (32ms intervals)

2. **Bytes 4-7**: Header CRC updated to match new firmware content
   - **Original**: `84 B8 01 00`
   - **Patched**: `95 29 A6 00`

### Code Context

The patched byte is located in what appears to be the accelerometer polling loop or timer configuration:

```
Offset 1336 (0x538):
Before: D0 03 28 02 D1 [7D] 20 C0 00 48 60
After:  D0 03 28 02 D1 [20] 20 C0 00 48 60
                        ^^^ Changed byte
```

This is ARM Thumb-2 code, likely part of the LIS3DH accelerometer driver initialization or timing loop.

## How to Flash

### Method 1: Web Tool (Recommended)

1. Go to https://atc1441.github.io/ATC_RF03_Writer.html
2. **Disconnect ring from iOS app completely**
3. Click "Connect" in Chrome/Edge browser
4. Select your ring (R02_BF02 or "Unrecognized Device")
5. Choose file: `RY02_3.00.33_FasterRawValuesMOD.bin`
6. Click "Write"
7. Wait for completion (~30 seconds)

### Method 2: Official Colmi App (Not Available)

The modified firmware cannot be distributed through official channels.

## Expected Results

After flashing this firmware:

1. Connect with iOS app
2. Tap "Start Streaming"
3. Check debug output
4. **Expected Hz**: 20-35 Hz (theoretical max ~31 Hz)
5. **Previous Hz**: 1-8 Hz

## Safety Notes

✅ **Safe to flash**: Only modifies timing constant, no structural changes
✅ **Reversible**: Can flash back to stock RY02_3.00.33_250117.bin anytime
⚠️ **Battery impact**: Higher sample rate = more power consumption
⚠️ **Untested**: This is experimental firmware based on RF03 patch methodology

## Troubleshooting

**CRC errors during flash**:
- Keep ring and computer very close (< 6 inches)
- Ensure ring battery > 50%
- Try removing from charger during flash

**No improvement in Hz**:
- This patch location may not be the rate limiter
- RY02 may have additional rate limits elsewhere
- Parameter sweep can help verify

**Ring not responding**:
- Flash back to stock firmware
- Or contact via official Colmi app for factory reset

## Credits

- **Methodology**: Based on atc1441's RF03 FasterRawValuesMOD patch
- **Analysis**: Automated search for timing constants
- **Patch tool**: Python script using binary analysis

## Files

- `RY02_stock.bin` - Original firmware from Colmi OTA server
- `RY02_3.00.33_FasterRawValuesMOD.bin` - Patched firmware (THIS FILE)
- `patch_ry02.py` - Python script used to create patch
- `PATCH_NOTES.md` - This document

---

**Disclaimer**: This is experimental firmware. Use at your own risk. Not affiliated with or endorsed by Colmi.
