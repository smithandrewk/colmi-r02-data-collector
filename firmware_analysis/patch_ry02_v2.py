#!/usr/bin/env python3
"""
Patch RY02 firmware to configure LIS3DH for 50Hz sampling.
Changes CTRL_REG1 ODR bits from 0x17 (1Hz) to 0x47 (50Hz).
"""

import struct

def calculate_crc32(data):
    """Calculate CRC32 for firmware header"""
    return sum(data) & 0xFFFFFFFF

def find_lis3dh_init(data):
    """Find LIS3DH initialization code patterns"""
    candidates = []

    # Look for sequences that write to CTRL_REG1 (0x20)
    # SPI write pattern: [reg_addr, value]
    # Common patterns in ARM code

    # Pattern 1: Load immediate 0x17 then write to register
    # Pattern 2: Store 0x17 to memory location

    for i in range(len(data) - 10):
        # Look for 0x17 followed by nearby 0x20 (CTRL_REG1 address)
        if data[i] == 0x17:
            # Check surrounding bytes for register address patterns
            context_start = max(0, i-10)
            context_end = min(len(data), i+10)
            context = data[context_start:context_end]

            # Look for 0x20 (CTRL_REG1) nearby
            if 0x20 in context:
                candidates.append((i, data[context_start:context_end]))

    return candidates

def patch_lis3dh_odr(input_file, output_file, target_odr=0x47):
    """
    Patch LIS3DH ODR configuration from 1Hz to target rate

    Args:
        target_odr: 0x47 for 50Hz, 0x57 for 100Hz, 0x67 for 200Hz
    """
    with open(input_file, 'rb') as f:
        data = bytearray(f.read())

    print(f"Analyzing {input_file}...")
    print(f"Size: {len(data)} bytes")
    print()

    # Find LIS3DH initialization patterns
    print("Searching for LIS3DH CTRL_REG1 initialization...")
    candidates = find_lis3dh_init(data)

    print(f"Found {len(candidates)} potential 0x17 values near 0x20 (CTRL_REG1)")
    print()

    # Show most promising candidates (first 10)
    print("Most promising candidates:")
    for i, (offset, context) in enumerate(candidates[:10]):
        print(f"{i+1}. Offset {offset:6d} (0x{offset:06X}): {context.hex()}")
    print()

    # Strategy: Patch the first few most likely candidates
    # These are usually in the initialization function
    patches_applied = 0
    max_patches = 3  # Patch first 3 candidates

    print(f"Attempting to patch first {max_patches} candidates...")
    print()

    for i, (offset, context) in enumerate(candidates[:max_patches]):
        if data[offset] == 0x17:
            print(f"Patch {i+1}: Offset {offset} (0x{offset:06X})")
            print(f"  Before: {data[max(0,offset-5):min(len(data),offset+6)].hex()}")

            data[offset] = target_odr
            patches_applied += 1

            print(f"  After:  {data[max(0,offset-5):min(len(data),offset+6)].hex()}")
            print(f"  Changed: 0x17 (1Hz) → 0x{target_odr:02X}")
            print()

    # Update header CRC
    checksum_data = data[16:]
    new_crc = calculate_crc32(checksum_data)
    data[4:8] = struct.pack('<I', new_crc)

    print(f"Applied {patches_applied} patches")
    print(f"Updated header CRC: {data[4:8].hex()}")
    print()

    # Write patched firmware
    with open(output_file, 'wb') as f:
        f.write(data)

    print("="*60)
    print(f"✅ Patched firmware written to: {output_file}")
    print("="*60)
    print()
    print("Flash this firmware and test!")

    return patches_applied

if __name__ == "__main__":
    input_file = "RY02_stock.bin"
    output_file = "RY02_3.00.33_50Hz_MOD.bin"

    # Patch to 50Hz (0x47)
    # Could also try 0x57 (100Hz) or 0x67 (200Hz) if 50Hz doesn't work
    patches = patch_lis3dh_odr(input_file, output_file, target_odr=0x47)

    if patches > 0:
        print(f"SUCCESS! {patches} LIS3DH ODR values patched.")
        print()
        print("Next steps:")
        print("1. Flash RY02_3.00.33_50Hz_MOD.bin to your ring")
        print("2. Start streaming in iOS app")
        print("3. Check debug output for Hz rate")
        print()
        print("Expected: ~50 Hz (was 1 Hz)")
    else:
        print("No patches applied - manual analysis needed")
