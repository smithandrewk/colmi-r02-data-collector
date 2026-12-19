"""Build activatable test images for the Colmi R02 RY02 variant (RTL8762, RY02_3.00.33_250117).

Why the Nov 2025 images never ran: none of them refreshed the nested Realtek header. The vendor
file ships with control flags 0x0981 (`not_ready` bit set) and a payload SHA-256 at 0x1C4 that
does not match the payload, so the bootloader keeps the old image after an OTA transfer. The
2025 timer patches also targeted 0x0538/0x158E/0x1D2A/0x6E1E, none of which is the raw-mode
timer. The raw-mode (`A1 04`) timer is `movs r2,#0x7d ; movs r3,#1 ; lsls r2,r2,#3` at file
0x1E0E, the same instruction shape lachlanmcalpine/colmi-ring patches at 0x2248 on RT02R.

Container recipe (lachlanmcalpine/colmi-ring, proven on RT02R/RT02CR whose header layout is
byte-identical to RY02 apart from load addresses and lengths):
  * flags @0x52 -> 0x0901 (clear not_ready)
  * SHA-256 @0x1C4 = sha256(file[0x450:])
  * body sum @0x0C = sum(file[0x50:]) mod 2**32
  * counter @0xB0 left at 0x1041 (lachlan's images kept it and booted; bumping it may block a
    later downgrade, which covdetbaba could not rule out)
Version text "3.00.33" -> "3.00.9N" everywhere so Device Information proves which image runs.

Run:  python3 build.py   (needs only the stdlib)
"""
import hashlib, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "firmware_analysis", "RY02_stock.bin")
STOCK_SHA = "3eaad32f25a1734b93b63b86c6a0032c3444b68e7027faf3724bd5148dd4dbcd"
OUT = os.path.join(HERE, "images")

TIMER = 0x1E0E          # movs r2,#imm  (period = imm * 8 ms)
DFU_REASSEMBLY = 0x6910 # same 125<<3 shape, but it is OTA frame reassembly: never touch
VERSION_SITES = [0x15, 0x1CF0, 0x6179]  # "3.00.33" in wrapper, DIS string, full fw string

# (version suffix, timer immediate or None for stock code, label)
IMAGES = [
    ("90", None, "stock code, repackaged: proves the OTA activates (also the recovery image)"),
    ("91", 0x19, "raw tick 200 ms -> 5 Hz"),
    ("92", 0x05, "raw tick 40 ms -> 25 Hz"),
    ("93", 0x02, "raw tick 16 ms -> 62.5 Hz"),
    ("94", 0x01, "raw tick 8 ms -> 125 Hz"),
]


def finalize(d):
    d[0x52], d[0x53] = 0x01, 0x09
    d[0x1C4:0x1E4] = hashlib.sha256(bytes(d[0x450:])).digest()
    d[0x0C:0x10] = (sum(d[0x50:]) & 0xFFFFFFFF).to_bytes(4, "little")


def crc16_modbus(b):
    c = 0xFFFF
    for x in b:
        c ^= x
        for _ in range(8):
            c = (c >> 1) ^ 0xA001 if c & 1 else c >> 1
    return c


def main():
    stock = open(SRC, "rb").read()
    assert hashlib.sha256(stock).hexdigest() == STOCK_SHA, "not the vendor RY02_3.00.33_250117 file"
    assert stock[TIMER:TIMER + 6] == bytes.fromhex("7d220123d200"), "timer site moved"
    for s in VERSION_SITES:
        assert stock[s:s + 7] == b"3.00.33", hex(s)
    assert stock.count(b"3.00.33") == len(VERSION_SITES)
    os.makedirs(OUT, exist_ok=True)
    rows = []
    for suffix, imm, label in IMAGES:
        d = bytearray(stock)
        for s in VERSION_SITES:
            d[s:s + 7] = ("3.00." + suffix).encode()
        if imm is not None:
            d[TIMER] = imm
        finalize(d)
        changed = [i for i in range(len(d)) if d[i] != stock[i]]
        allowed = set(range(0x0C, 0x10)) | {0x52} | set(range(0x1C4, 0x1E4)) | {TIMER}
        for s in VERSION_SITES:
            allowed |= set(range(s, s + 7))
        assert set(changed) <= allowed, [hex(i) for i in changed if i not in allowed]
        assert d[DFU_REASSEMBLY:DFU_REASSEMBLY + 2] == stock[DFU_REASSEMBLY:DFU_REASSEMBLY + 2]
        assert hashlib.sha256(bytes(d[0x450:])).digest() == bytes(d[0x1C4:0x1E4])
        name = f"RY02_3.00.{suffix}_250117.bin"
        open(os.path.join(OUT, name), "wb").write(d)
        sha = hashlib.sha256(d).hexdigest()
        rows.append((name, label, sha, crc16_modbus(d), sum(d) & 0xFFFF))
        print(f"{name}  sha256 {sha[:12]}  crc16 0x{rows[-1][3]:04x}  sum16 0x{rows[-1][4]:04x}  {label}")
    return rows


if __name__ == "__main__":
    main()
