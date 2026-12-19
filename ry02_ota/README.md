# RY02 OTA retry (Dec 2026)

Second attempt at raising the raw accelerometer rate on our two R02 rings (RY02 variant,
Realtek RTL8762, firmware `RY02_3.00.33_250117`). The Nov 2025 attempt (`../firmware_analysis/`)
concluded the 1 Hz limit lived in ROM. That conclusion was wrong.

## Why the 2025 images never ran

1. **None was activatable.** The Realtek header inside the file (offset 0x50) ships with control
   flags 0x0981 (`not_ready` set) and a payload SHA-256 at 0x1C4 that does not match the payload.
   The bootloader keeps the old image unless the flags read 0x0901 and the SHA is refreshed.
   lachlanmcalpine/colmi-ring found this on RT02R: "refreshed SHA but `not_ready` still set
   transferred but did not boot". All 25 of our images kept 0x0981 and a stale SHA, which is why a
   650 byte carpet bomb neither crashed nor changed anything.
2. **The real timer was never patched.** The `A1 04` raw-mode timer is
   `movs r2,#0x7d ; movs r3,#1 ; lsls r2,r2,#3` at file **0x1E0E** (VMA 0x825DBE), the direct
   analogue of RT02R's 0x2248. The 2025 patches hit 0x0538, 0x158E, 0x1D2A and 0x6E1E instead.
3. 0x6910 has the same `125 << 3` shape but is the DFU frame reassembly timer (RT02R 0x7ED4).
   Never patch it: it can break future OTA recovery.

The flasher was not the problem: atc1441's ATC_RF03_Writer speaks this ring's DFU service
(`de5bf728-...`) with init type 0x01, the same protocol `lab.html` uses.

## Images (`python3 build.py`)

| File | Change | Expect |
|---|---|---|
| `RY02_3.00.90_250117.bin` | stock code, repackaged | Firmware reads 3.00.90, still 1 Hz. Proves OTA activation. Also the recovery image. |
| `RY02_3.00.91_250117.bin` | timer 0x7D to 0x19 (200 ms) | 5 Hz |
| `RY02_3.00.92_250117.bin` | timer to 0x05 (40 ms) | 25 Hz |
| `RY02_3.00.93_250117.bin` | timer to 0x02 (16 ms) | 62.5 Hz |
| `RY02_3.00.94_250117.bin` | timer to 0x01 (8 ms) | 125 Hz |

Every image: flags 0x0901, SHA-256 of `file[0x450:]` at 0x1C4, body sum at 0x0C, counter left at
0x1041 (as lachlan's working images did), and "3.00.33" rewritten at all three sites so Device
Information proves which image is running. `build.py` asserts nothing else changed.

The tick rate is an upper bound: if the accelerometer's own output rate is lower, faster ticks
resend the same sample. `lab.html` counts distinct samples separately for that reason.

## Running the test

Chrome on a Mac, ring charged, QRing app closed. Open `lab.html` from an https or localhost
origin (served on the mini at `https://pip.tail06507a.ts.net:19150/lab.html`, tailnet only, by
launchd job `co.entrpy.ry02-lab`).

1. Connect, note Firmware (expect `3.00.33`).
2. Flash 3.00.90. Wait for the reboot, Connect again. **Firmware must read 3.00.90.** If it still
   reads 3.00.33, stop: activation failed and no rate result means anything.
3. Flash 3.00.91, reconnect, confirm 3.00.91, Start raw, read the rate for 30 s, Download CSV.
4. Repeat with 3.00.92, 3.00.93, 3.00.94 while distinct samples/s keeps rising.
5. To go back to stock behaviour, flash 3.00.90.

If the ring stops advertising after a flash: leave it off the charger until the battery drains
(this resets the MCU), then recharge and flash 3.00.90.
