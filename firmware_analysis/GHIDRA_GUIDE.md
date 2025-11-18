# Ghidra Reverse Engineering Guide for RY02

This guide will walk you through finding the actual rate limiter in the RY02 firmware.

---

## Part 1: Installation & Setup

### Step 1.1: Install Ghidra

**Download**: https://ghidra-sre.org/

1. Download the latest release (10.4 or newer)
2. Extract the ZIP file
3. You'll also need Java JDK 17+ installed

**On macOS**:
```bash
# Check if you have Java
java -version

# If not, install via Homebrew:
brew install openjdk@17

# Or download from: https://www.oracle.com/java/technologies/downloads/
```

### Step 1.2: Launch Ghidra

```bash
cd ~/Downloads/ghidra_10.4_PUBLIC  # Or wherever you extracted it
./ghidraRun
```

First launch will take a minute to initialize.

---

## Part 2: Create Project & Import Firmware

### Step 2.1: Create New Project

1. **File** → **New Project**
2. Select **Non-Shared Project**
3. Name it: `RY02_Firmware`
4. Location: Choose anywhere convenient

### Step 2.2: Import Firmware Binary

1. **File** → **Import File**
2. Navigate to: `/Users/andrew/dev/colmi/firmware_analysis/RY02_stock.bin`
3. Click **Select File to Import**

### Step 2.3: Configure Import Settings

Ghidra will ask about the format. Configure as follows:

**Format**: `Raw Binary`

Click **Options** and set:
- **Language**: `ARM` → `Cortex` → **`ARM Cortex (Little Endian)`**
- **Variant**: `v7` or `v8` (try v7 first)
- **Base Address**: `0x00000000` (we'll adjust if needed)

Click **OK**, then **OK** again to import.

### Step 2.4: Analyze the Firmware

1. Double-click `RY02_stock.bin` in the project window
2. Ghidra will ask: **"Would you like to analyze now?"**
3. Click **Yes**
4. In the analysis options:
   - ✅ Check **Decompiler Parameter ID** (important!)
   - ✅ Check **Embedded Media**
   - ✅ Check **Function Start Search**
   - ✅ Keep all defaults checked
5. Click **Analyze**

⏱️ **This will take 2-5 minutes.** Let it finish completely.

---

## Part 3: Finding the Rate Limiter

Once analysis is complete, you'll see the main Ghidra CodeBrowser window with multiple panes.

### Understanding the Ghidra Interface

**Main Panes**:
- **Left**: Program Tree (file structure)
- **Center**: Disassembly Listing (ARM assembly code)
- **Right**: Decompiler (C-like pseudocode - this is the magic!)
- **Bottom**: Various tabs (Functions, Data Types, etc.)

### Step 3.1: Search for String References

Let's start by looking for debug strings or identifiers.

1. **Search** → **For Strings...**
2. Set **Minimum Length**: 4
3. Click **Search**

A new window will open with all strings found in the firmware.

**Look for strings like**:
- "sensor"
- "accel"
- "lis3dh"
- "task"
- "delay"
- "RY02"
- Anything related to timing or sensors

**Share with me**: What interesting strings do you see? Take a screenshot or list them.

### Step 3.2: Find the Version String

We know the firmware has "RY02_3.00.33_250117" at offset 0x000010 (bytes 16-47).

1. Press **G** (Go to address)
2. Type: `0x10`
3. Press Enter

You should see the version string. Click on it.

4. Right-click on the version string → **References** → **Show References to Address**

This shows where the firmware reads its own version. This will help us understand the code structure.

**Share**: What functions reference the version string?

### Step 3.3: Search for the 0xA1 Byte Pattern

We know 0xA1 is the sensor data packet marker.

1. **Search** → **Memory...**
2. Set **Search Format**: `Hex`
3. Enter: `A1 03` (0xA1 followed by accelerometer subtype 0x03)
4. Click **Search All**

**Alternative**: Search for just `A1 04` (the streaming command)

This will show you code that handles sensor data packets.

**Share**: How many matches? What do the surrounding instructions look like?

### Step 3.4: Find Multiply-by-8 Patterns

We know offsets 0x000538, 0x00158E, 0x001D2A, 0x006E1E have the pattern.

Let's examine one:

1. Press **G** (Go to)
2. Type: `0x538`
3. Press Enter

You should see:
```assembly
MOVS r0, #0x4    ; (We changed from 0x7d to 0x4)
LSLS r0, r0, #0x3
```

4. Click on this instruction
5. Look at the **Decompiler pane** (right side)

The decompiler will show you the C-like code for the function containing this instruction.

**Share**:
- What does the decompiled function look like?
- Is there a function name?
- What else is in this function?

### Step 3.5: Find Function Calls to This Code

With the instruction selected at 0x538:

1. Right-click → **References** → **Show References to Address**

This shows what code calls this function.

**Share**: What calls this function? Any recognizable patterns?

---

## Part 4: Tracing the BLE Command Handler

### Step 4.1: Find Where 0xA1 0x04 Is Processed

The iOS app sends `0xA1 0x04` to start streaming. We need to find where firmware handles this.

1. **Search** → **Memory...**
2. Search for: `A1 04`
3. For each match:
   - Look at the decompiled code
   - Look for conditional checks (if statements)
   - Look for function calls after the check

**What to look for**:
```c
if (command[0] == 0xa1) {
    if (command[1] == 0x04) {
        // Start streaming
        start_sensor_streaming();
    }
}
```

**Share**: Do you see code that looks like command handling?

### Step 4.2: Follow the Call Chain

Once you find the command handler:

1. Look for function calls in the decompiled code
2. Right-click on function names → **Go to Function**
3. Keep following the chain until you find sensor-related code

**Goal**: Find the task or loop that reads the sensor and sends BLE packets.

---

## Part 5: Finding the Actual Rate Limiter

### What We're Looking For

The actual rate limiter will be ONE of these:

**Pattern 1: Task Delay**
```c
while (1) {
    read_sensor();
    send_ble_packet();
    vTaskDelay(1000);  // ← This is the culprit!
}
```

**Pattern 2: DelayUntil**
```c
TickType_t wake_time = xTaskGetTickCount();
while (1) {
    read_sensor();
    send_ble_packet();
    vTaskDelayUntil(&wake_time, 1000);  // ← This!
}
```

**Pattern 3: Timer Callback**
```c
void timer_callback() {
    read_sensor();
    send_ble_packet();
}
// Timer configured for 1 Hz
```

### Step 5.1: Search for vTaskDelay

1. **Search** → **Functions...**
2. In the filter box, type: `delay`
3. Look for functions named like:
   - `vTaskDelay`
   - `vTaskDelayUntil`
   - `osDelay`
   - `HAL_Delay`

**Share**: Do you see any of these functions?

### Step 5.2: Find Cross-References

If you find `vTaskDelay`:

1. Double-click to go to the function
2. Right-click on the function name
3. **References** → **Show References to Address**

This shows EVERYWHERE that calls the delay function.

**Share**: How many places call vTaskDelay? Can you identify which one is related to sensors?

### Step 5.3: Examine the Sensor Task

Look for a function that:
- Calls sensor read functions (I2C/SPI)
- Has 0xA1 in it (packet marker)
- Has a loop (while/for)
- Has a delay call

**In the decompiler, you'll see something like**:
```c
void sensor_task(void) {
    while (true) {
        // Read accelerometer
        accel_data = lis3dh_read();

        // Build packet
        packet[0] = 0xa1;
        packet[1] = 0x03;
        // ... fill data

        // Send BLE
        uart_send(packet, 16);

        // DELAY HERE ← This is what we need to change!
        vTaskDelay(some_value);
    }
}
```

**Share**: When you find this, tell me:
- What's the offset of the delay call?
- What value is being passed to the delay?
- What does the surrounding code look like?

---

## Part 6: Finding the Magic Number

Once you find the delay call in the sensor task:

### Step 6.1: Trace the Delay Value

The delay might be:
1. **Immediate value**: `vTaskDelay(1000)` - easy!
2. **Variable**: `vTaskDelay(delay_ms)` - need to find where delay_ms is set
3. **Calculated**: `vTaskDelay(pdMS_TO_TICKS(1000))` - need to find the constant

### Step 6.2: Find Where It's Defined

In the decompiler:
- Click on the variable name
- Look for where it's assigned (=)
- Right-click → **Find Uses**

### Step 6.3: Find the Memory Location

Once you know what needs to change:

1. In the disassembly pane, find the exact instruction
2. Note the **address** (left column)
3. Look at the **bytes** (middle column)

**Example**:
```
00001234   7d 20        MOV r0, #0x7d
```

Address: 0x001234
Current byte: 0x7d
Change to: 0x04 (or whatever we determine)

---

## Tips & Tricks

### Navigation
- **G**: Go to address
- **Ctrl+E**: Search for instruction pattern
- **Ctrl+Shift+E**: Search for byte pattern
- **L**: Rename label/function
- **;**: Add comment

### Understanding Decompiled Code
- Green = function names
- Yellow = variables
- Blue = types
- Red = undefined (Ghidra isn't sure)

### If You Get Stuck

**Take screenshots of**:
1. The disassembly view
2. The decompiler view
3. Any interesting strings
4. The function list

And share them with me - I'll help interpret!

---

## Quick Start Checklist

- [ ] Download and install Ghidra
- [ ] Create project and import RY02_stock.bin
- [ ] Run auto-analysis (wait for completion)
- [ ] Search for strings (look for "sensor", "accel", etc.)
- [ ] Go to address 0x538 and check decompiled function
- [ ] Search for 0xA1 byte pattern
- [ ] Search for vTaskDelay function
- [ ] Find sensor task with loop + delay
- [ ] Identify exact delay value and location
- [ ] Report findings!

---

**Ready to start? Begin with installation and let me know when you've imported the firmware!**
