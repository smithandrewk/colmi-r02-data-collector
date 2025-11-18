# Quick Flash Guide: RY02 31Hz Patch

## ⚡ Fast Track

1. Download: `RY02_3.00.33_FULL_PATCH_31Hz.bin`
2. Close iOS app completely
3. Go to: https://atc1441.github.io/ATC_RF03_Writer.html
4. Click "Connect" → Select ring → Choose .bin file → Click "Write"
5. Wait 30 seconds
6. Open iOS app → Connect → Start Streaming
7. **Expected: 25-35 Hz** (was 1 Hz)

## 🔧 What This Fixes

This is the **3rd iteration** patch that finally addresses the root cause:

| Patch | What It Did | Result |
|-------|-------------|--------|
| v1 | Changed 1 timer (wrong calculation) | ❌ Still 1 Hz |
| v2 | Changed LIS3DH config (wrong target) | ❌ Still 1 Hz |
| v3 | Changed ALL 4 timers (correct!) | ✅ Should work! |

## 📊 Technical Summary

**Changes**: 4 bytes in firmware + CRC update

| Location | Old | New | Effect |
|----------|-----|-----|--------|
| 0x000538 | 0x7D | 0x04 | 1000ms → 32ms |
| 0x00158E | 0x7D | 0x04 | 1000ms → 32ms |
| 0x001D2A | 0x7D | 0x04 | 1000ms → 32ms |
| 0x006E1E | 0x7D | 0x04 | 1000ms → 32ms |

**Why 4 locations?** RY02 uses multiple rate limiting checkpoints. Previous patches missed some, leaving the ring throttled.

## 🚨 Troubleshooting

### "CRC error" during flash
- Remove ring from charger
- Move ring closer to computer (< 6 inches)
- Ensure battery > 50%
- Retry

### Can't find ring in browser
- **Must use Chrome or Edge** (not Safari)
- Close iOS app completely
- Forget device from iPhone Bluetooth settings
- Select "Unrecognized Device" (this is normal)

### Still showing 1 Hz after flash
If you still see 1 Hz with **identical** accelerometer values:

**Next steps**:
1. Check debug logs - values should vary, not repeat
2. Try parameter sweep in iOS app
3. May need deeper firmware analysis (BLE command handler, LIS3DH init)
4. Post findings to: https://github.com/atc1441/ATC_RF03_Ring/issues/35

### Want different speeds?

We can create alternative patches:

**Conservative (21 Hz)**:
```
Value: 0x06 → 6 × 8 = 48ms
```

**Aggressive (42 Hz)**:
```
Value: 0x03 → 3 × 8 = 24ms
```

**Maximum (125 Hz)**:
```
Value: 0x01 → 1 × 8 = 8ms (may be unstable)
```

## 📁 Files in This Directory

| File | Purpose |
|------|---------|
| `RY02_stock.bin` | Original firmware (backup) |
| `RY02_3.00.33_FULL_PATCH_31Hz.bin` | **Flash this file** |
| `FULL_PATCH_NOTES.md` | Complete technical documentation |
| `REVERSE_ENGINEERING_PROCESS.md` | How we found the solution |
| `QUICK_FLASH_GUIDE.md` | This file |

## 🔄 Revert to Stock

To go back to original firmware:
1. Flash `RY02_stock.bin` using same process
2. Or download fresh from: http://api2.qcwxkjvip.com/download/ota/RY02_V3.0/RY02_3.00.33_250117.bin

## ✅ Success Indicators

After flashing, you should see:
- Hz counter: 25-35 Hz (not 1 Hz)
- **Accelerometer values change** in real-time (not repeating)
- More battery drain (higher sample rate)
- Smoother gesture detection

## ⚠️ Safety

✅ Reversible (can flash stock anytime)
✅ Only timing changes (no structural mods)
⚠️ Experimental (use at own risk)
⚠️ More power consumption

---

**Questions?** Check the detailed docs or GitHub issue #35
