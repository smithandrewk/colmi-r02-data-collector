# Bluetooth Setup Instructions

## Adding Bluetooth Permissions to Your Xcode Project

Since you're using iOS 16+, the Info.plist is managed through Xcode's project settings.

### Step 1: Add Bluetooth Usage Description

1. Open **colmi-app.xcodeproj** in Xcode
2. Select the **colmi-app** target
3. Go to the **Info** tab
4. Look for **Custom iOS Target Properties**
5. Click the **+** button to add a new key
6. Add this key:
   ```
   Key: Privacy - Bluetooth Always Usage Description
   Type: String
   Value: This app needs Bluetooth to connect to your Colmi R02 ring and collect accelerometer data.
   ```

7. Click **+** again and add:
   ```
   Key: Privacy - Bluetooth Peripheral Usage Description
   Type: String
   Value: This app needs Bluetooth to connect to your Colmi R02 ring and collect accelerometer data.
   ```

### Step 2: Add Background Modes

1. Still in the **colmi-app** target settings
2. Go to **Signing & Capabilities** tab
3. Click **+ Capability**
4. Select **Background Modes**
5. Check these boxes:
   - ✅ **Uses Bluetooth LE accessories**
   - ✅ **Background fetch** (optional, for data processing)

### Alternative: Edit Info.plist Directly (if file exists)

If you have an Info.plist file, add these keys:

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app needs Bluetooth to connect to your Colmi R02 ring and collect accelerometer data.</string>

<key>NSBluetoothPeripheralUsageDescription</key>
<string>This app needs Bluetooth to connect to your Colmi R02 ring and collect accelerometer data.</string>

<key>UIBackgroundModes</key>
<array>
    <string>bluetooth-central</string>
</array>
```

---

## Step 3: Build and Run

1. Make sure you've added the new Swift files to your Xcode project:
   - **BLE/BLEManager.swift**
   - **Views/MainView.swift**

2. Connect a **physical iPhone** (BLE doesn't work in simulator)

3. Build and run (Cmd+R)

4. When prompted, **allow Bluetooth access**

---

## What You Should See

When you launch the app:

1. **"Bluetooth state: Powered On"** in the log
2. A **"Scan for Ring"** button
3. Status showing "Disconnected"

---

## Testing Steps

### Test 1: Scan for Ring
1. Make sure your **Colmi R02 is charged** and nearby
2. Tap **"Scan for Ring"**
3. Watch the log - you should see:
   ```
   Starting scan for Colmi R02 rings...
   Discovered: [Ring Name] (RSSI: -XX)
   ```
4. Your ring should appear in the **"Found Rings"** list

### Test 2: Connect to Ring
1. Tap on the ring in the list
2. Watch the log for:
   ```
   Attempting to connect to [Ring Name]
   Connected to [Ring Name]
   Discovered X service(s)
   Found ring service! Discovering characteristics...
   Found RX characteristic (write to ring)
   Found TX characteristic (receive from ring)
   ✅ Ready to communicate!
   ```
3. Status should change to **"Ready"**

### Test 3: Battery Query
1. Once connected and ready, tap **"Battery Query"**
2. Watch the log for:
   ```
   Sending battery query command: 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03
   ✅ Command sent successfully
   📥 Received 16 bytes: [HEX DATA]
   ✅ Checksum valid
   ```
3. You should see the response data!

### Test 4: Set Time
1. Tap **"Set Time"**
2. Watch the log for command sent and response

---

## Troubleshooting

### "Bluetooth not authorized"
- Go to Settings → Privacy → Bluetooth
- Enable for colmi-app

### "Bluetooth Powered Off"
- Enable Bluetooth in Control Center
- Or Settings → Bluetooth

### No rings discovered
- Make sure ring is charged
- Make sure ring is not connected to another device
- Try turning ring off and on
- Check ring battery

### Can't connect
- Ring might be paired with another device
- Try forgetting ring in iOS Settings → Bluetooth (if paired)
- Move closer to ring (within 1 meter)

### Connected but not "Ready"
- Check logs for service/characteristic discovery errors
- Ring might have different service UUIDs
- We may need to scan for all services

---

## Command Discovery

Once connected and ready, use the **Command Discovery** section:

### Known Commands:
- **0x03** - Battery query (we know this works)
- **0x08** - Set time

### Unknown (Try These):
- **0x10** - Maybe accelerometer?
- **0x11** - Maybe enable streaming?
- **0x12** - Maybe disable streaming?
- **0x20** - Try this
- **0x30** - Try this
- **0x40** - Try this

### How to Test:
1. Enter command hex (without 0x), e.g., "10"
2. Tap **"Send"**
3. Watch log for:
   - Command sent confirmation
   - Any response data
4. Try to identify patterns in responses

### Signs of Accelerometer Command:
- Continuous data packets (not just one response)
- Data that changes when you move the ring
- 16-byte packets with varying middle bytes
- High frequency responses (50Hz = 20ms between packets)

---

## What to Look For

### In the logs, we need to discover:

1. **Accelerometer enable command**
   - What command ID starts streaming?
   - Does it need a payload?

2. **Accelerometer data format**
   - Which bytes are accX, accY, accZ?
   - Are they little-endian or big-endian?
   - What's the data range?

3. **Accelerometer disable command**
   - What stops the streaming?

---

## Next Steps After Connection

Once you can connect and see battery query working:

1. **Document the battery response format** in LESSONS_LEARNED.md
2. **Test various command IDs** to find accelerometer
3. **Log all responses** for analysis
4. **Try moving the ring** while testing commands
5. **Look for continuous data streams**

---

## Emergency: If Something Goes Wrong

### Reset BLE:
1. Disconnect from ring
2. Force quit the app
3. Turn Bluetooth off/on
4. Restart the app

### Reset Ring:
1. Check Colmi R02 manual for reset procedure
2. Usually: Long press button or specific gesture

---

Good luck! 🎉 Let's find those accelerometer commands!
