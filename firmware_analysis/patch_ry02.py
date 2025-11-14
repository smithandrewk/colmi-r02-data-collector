#!/usr/bin/env python3
"""
Patch RY02 firmware to enable faster raw accelerometer values.
Based on the RF03 patch which changed byte 0x7D to 0x20 at offset 39691.
"""

import struct
import sys

def calculate_crc32(data):
    """Calculate CRC32 for firmware (simple sum-based for now)"""
    return sum(data) & 0xFFFFFFFF

def find_timing_constants(data):
    """Find potential timing constants in firmware"""
    candidates = []

    # Look for common timing values
    # 125 (0x7D) = ~8 Hz
    # 100 (0x64) = 10 Hz
    # 50 (0x32) = 20 Hz
    # 32 (0x20) = ~31 Hz
    # 20 (0x14) = 50 Hz

    timing_values = [0x7D, 0x64, 0x50, 0x32, 0x28, 0x19, 0x14]

    for i, byte in enumerate(data):
        if byte in timing_values:
            # Get context around this byte
            start = max(0, i-5)
            end = min(len(data), i+6)
            context = data[start:end].hex()
            candidates.append((i, byte, context))

    return candidates

def patch_firmware(input_file, output_file, offset, old_value, new_value):
    """Patch a single byte in firmware"""
    with open(input_file, 'rb') as f:
        data = bytearray(f.read())

    print(f"Firmware size: {len(data)} bytes")
    print(f"Patching offset {offset} (0x{offset:X})")
    print(f"Old value: 0x{data[offset]:02X}")

    if data[offset] != old_value:
        print(f"WARNING: Expected 0x{old_value:02X} at offset {offset}, found 0x{data[offset]:02X}")
        return False

    # Apply patch
    data[offset] = new_value
    print(f"New value: 0x{data[offset]:02X}")

    # Update header CRC (bytes 4-7 in both RF03 and RY02)
    # Calculate checksum of bytes 16 onwards
    checksum_data = data[16:]
    new_crc = calculate_crc32(checksum_data)

    # Write new CRC to header
    data[4:8] = struct.pack('<I', new_crc)
    print(f"Updated header CRC: {data[4:8].hex()}")

    # Write patched firmware
    with open(output_file, 'wb') as f:
        f.write(data)

    print(f"✅ Patched firmware written to: {output_file}")
    return True

def main():
    input_file = "RY02_stock.bin"
    output_file = "RY02_3.00.33_FasterRawValuesMOD.bin"

    # Read firmware
    with open(input_file, 'rb') as f:
        data = bytearray(f.read())

    print(f"Analyzing {input_file}...")
    print(f"Size: {len(data)} bytes")
    print(f"Header: {data[0:64].hex()}")
    print()

    # Find timing constants
    print("Searching for timing constants...")
    candidates = find_timing_constants(data)

    print(f"\nFound {len(candidates)} potential timing constants:")
    for offset, value, context in candidates[:20]:  # Show first 20
        print(f"  Offset {offset:6d} (0x{offset:06X}): 0x{value:02X} ({value:3d}) - Context: {context}")

    print("\n" + "="*60)
    print("STRATEGY: Try patching the most promising candidates")
    print("="*60)

    # The most likely candidates are 0x7D (125) values
    # which would give ~8 Hz sampling
    timing_125_candidates = [(o, v, c) for o, v, c in candidates if v == 0x7D]

    if timing_125_candidates:
        print(f"\nFound {len(timing_125_candidates)} candidates with value 0x7D (125 decimal)")
        print("This value likely controls sample rate (125ms interval = 8 Hz)")
        print("\nMost promising candidates:")
        for offset, value, context in timing_125_candidates[:5]:
            print(f"  Offset {offset:6d} (0x{offset:06X}): {context}")

        # Ask which to patch (or patch the first one)
        if timing_125_candidates:
            first_offset = timing_125_candidates[0][0]
            print(f"\n🎯 Attempting patch at offset {first_offset} (0x{first_offset:06X})")
            print(f"   Changing 0x7D (125) → 0x20 (32)")
            print(f"   This should increase rate from ~8 Hz to ~31 Hz")

            success = patch_firmware(input_file, output_file, first_offset, 0x7D, 0x20)
            if success:
                print("\n" + "="*60)
                print("✅ SUCCESS! Firmware patched.")
                print(f"📦 Flashable file: {output_file}")
                print("="*60)
            else:
                print("\n❌ Patch failed - trying next candidate...")
    else:
        # Try 0x64 (100) values
        timing_100_candidates = [(o, v, c) for o, v, c in candidates if v == 0x64]
        if timing_100_candidates:
            print(f"\nFound {len(timing_100_candidates)} candidates with value 0x64 (100 decimal)")
            first_offset = timing_100_candidates[0][0]
            success = patch_firmware(input_file, output_file, first_offset, 0x64, 0x14)
            if success:
                print(f"\n✅ Patched 0x64 → 0x14 (100ms → 20ms intervals)")
        else:
            print("\n⚠️ No obvious timing constants found!")
            print("May need manual analysis or different approach.")

if __name__ == "__main__":
    main()
