#!/usr/bin/env python3
"""
Analyze RF03 patch location to understand what code does.
This will help us find the equivalent in RY02.
"""

# RF03 Stock at offset 39691 (0x9B0B):
stock_pattern = bytes.fromhex("0394 4078 7d27 284d ff00 0128 19d0 0228 42d0 0328 3cd0 0428 2dd0")

# RF03 Patched at offset 39691 (0x9B0B):
patched_pattern = bytes.fromhex("0394 4078 2027 284d ff00 0128 19d0 0228 42d0 0328 3cd0 0428 2dd0")

print("RF03 Patch Analysis")
print("=" * 60)
print()
print("Stock bytes:  ", stock_pattern.hex())
print("Patched bytes:", patched_pattern.hex())
print()

# The change is at byte 6: 0x7D -> 0x20
changed_offset = 6
print(f"Changed byte offset: {changed_offset}")
print(f"  Stock:   0x{stock_pattern[changed_offset]:02X} ({stock_pattern[changed_offset]} decimal)")
print(f"  Patched: 0x{patched_pattern[changed_offset]:02X} ({patched_pattern[changed_offset]} decimal)")
print()

# ARM Thumb-2 disassembly (approximate - would need proper disassembler)
# But we can recognize patterns:
print("ARM Thumb-2 Code Analysis:")
print("-" * 60)
print()

# Common ARM Thumb patterns:
# MOV Rn, #imm8 = 0x20-0x27 prefix
# CMP Rn, #imm8 = 0x28-0x2F prefix
# 0x7D = 125 decimal
# 0x20 = 32 decimal

print("Pattern recognition:")
print("  0x40 0x78 = LDRB r0, [r0, #1]  (load byte)")
print("  0x7D 0x27 = MOVS r7, #125      (move 125 into register 7)")
print("  0x20 0x27 = MOVS r7, #32       (move 32 into register 7) <- PATCHED")
print("  0x28 0x4D = CMP r0, #77        (compare)")
print()

print("Interpretation:")
print("-" * 60)
print("This code is loading the value 125 (0x7D) into a register.")
print("The patch changes this to 32 (0x20).")
print()
print("125ms interval = ~8 Hz maximum")
print("32ms interval  = ~31 Hz maximum")
print()
print("This is likely a delay/interval constant used in a polling loop.")
print()

# Now create search patterns for RY02
print("=" * 60)
print("Search Strategy for RY02:")
print("=" * 60)
print()
print("We need to find similar code patterns in RY02 firmware.")
print()
print("Search for:")
print("  1. Byte sequence: 40 78 [XX] 27 28 4D")
print("     Where [XX] could be 7D, 64, 50, 32, etc.")
print()
print("  2. Look for context around accelerometer driver (lis3dh_spi.c)")
print()
print("  3. Search for delay constants near sensor read loops")
print()

# Generate search patterns
search_patterns = []

# Pattern 1: Exact context match with different delay value
for delay in [0x7D, 0x64, 0x50, 0x32, 0x28, 0x19]:
    pattern = bytes([0x40, 0x78, delay, 0x27, 0x28, 0x4D])
    search_patterns.append((pattern, f"ARM code with {delay}ms delay"))

# Pattern 2: Broader context
pattern_before = bytes([0x03, 0x94, 0x40, 0x78])
pattern_after = bytes([0x27, 0x28, 0x4D, 0xFF, 0x00])

print("Specific byte sequences to search for in RY02:")
print()
for i, (pattern, desc) in enumerate(search_patterns, 1):
    print(f"{i}. {pattern.hex()} - {desc}")
print()

print("Also search for broader context:")
print(f"  Before: {pattern_before.hex()}")
print(f"  After:  {pattern_after.hex()}")
