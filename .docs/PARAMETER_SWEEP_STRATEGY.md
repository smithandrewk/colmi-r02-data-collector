# Parameter Sweep Strategy for 50Hz Accelerometer Streaming

## Research Findings Summary

**Root Cause**: Sample rate is firmware-controlled, NOT configurable via command payload.

- Edge Impulse observed: ~4Hz (240-250ms intervals)
- Current observation: ~1Hz
- STK8321 hardware capable of: 14-2000 Hz
- Modified firmware exists: `R02_3.00.06_FasterRawValuesMOD.bin`

## Sweep Strategy

Despite research indicating firmware control, we will systematically test all possibilities:

### Test Matrix

#### 1. Command Byte Variations
- `A1 04` (current - confirmed correct)
- `A1 05` through `A1 0F` (test higher sub-commands)

#### 2. Payload Byte 2 (Potential Rate Configuration)
Test these specific values in byte 2:
- `0x01` - Mode 1
- `0x0A` (10 decimal)
- `0x14` (20 decimal)
- `0x19` (25 decimal)
- `0x32` (50 decimal) - already tested
- `0x64` (100 decimal)
- `0xC8` (200 decimal)
- `0xFF` - Max value

#### 3. Payload Byte 3 (Potential Quality/Resolution)
- `0x00` - Default
- `0x01` - High quality
- `0x02` - Medium quality
- `0x03` - Low quality (might trade quality for speed)

#### 4. Multi-Byte Configurations
Test 16-bit rate values (little endian):
- Bytes 2-3: `0x32 0x00` (50 Hz as uint16)
- Bytes 2-3: `0x64 0x00` (100 Hz as uint16)

### Automated Test Procedure

For each configuration:
1. Stop any active streaming
2. Wait 1 second
3. Send enable command with test configuration
4. Collect data for 10 seconds
5. Calculate actual Hz from packet timestamps
6. Log results
7. Stop streaming
8. Wait 1 second before next test

### Success Criteria

- Hz calculation shows > 5 Hz
- Consistent packet intervals < 200ms
- No packet corruption

### Results Format

```
Config: A1 04 [XX] [YY] 00 00 00 00 00 00 00 00 00 00 00
Result: X.XX Hz (average over 10 seconds)
Interval: XXX ms (average between packets)
Status: PASS/FAIL
```

## Alternative Investigation: Big Data Service

**Service UUID**: `DE5BF728-D711-4E47-AF26-65E3012A5DC7`

Test if this service provides:
- Higher frequency data
- Different accelerometer access
- Buffered/batched readings

## Firmware Update Option

If sweep fails, firmware update is likely required:
- Firmware: `R02_3.00.06_FasterRawValuesMOD.bin`
- Tool: https://atc1441.github.io/ATC_RF03_Writer.html
- Source: https://github.com/edgeimpulse/example-data-collection-colmi-r02

**WARNING**: Flashing firmware may:
- Void warranty
- Brick device if interrupted
- Require hardware debugging pins if failed

## Expected Outcome

Based on research: **Sweep will likely show all configurations produce 1-4 Hz**

This would confirm firmware limitation and justify firmware update as ONLY solution.
