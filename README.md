# Colmi R02 Continuous Accelerometer Data Collection

A native iOS application for continuously collecting accelerometer data from the Colmi R02 smart ring to a paired iPhone.

## Project Goal

**Continuously collect accelerometer data from the Colmi R02 ring while the user is wearing it.**

This is the ULTIMATE and ONLY goal. All features, optimizations, and design decisions serve this singular purpose.

## Project Status

🔄 **Current Phase**: Architecture & Design
📅 **Last Updated**: 2025-11-13
📊 **Completion**: ~9%

See [PROGRESS.md](.docs/PROGRESS.md) for detailed status.

## Features

### Core Functionality
- ✅ Continuous accelerometer data streaming (50Hz)
- ✅ Automatic reconnection on disconnection
- ✅ Background execution support
- ✅ Local CSV data storage
- ✅ Real-time data validation
- ✅ Battery-optimized BLE communication

### Data Collection
- Three-axis accelerometer data (X, Y, Z)
- High-precision timestamps
- Configurable sampling rates
- Data quality indicators
- Gap marking during disconnections

### User Experience
- Minimal user intervention required
- Real-time connection status
- Live data visualization
- Simple export functionality
- Automatic session management

## Technical Stack

- **Platform**: iOS 15.0+ (16.0+ recommended)
- **Language**: Swift 5
- **Framework**: Core Bluetooth
- **UI**: SwiftUI
- **Storage**: CSV files (local)
- **Hardware**: Colmi R02 Smart Ring

## Project Structure

```
colmi/
├── .docs/                      # Project documentation
│   ├── ARCHITECTURE.md         # System architecture & design
│   ├── BLE_PROTOCOL.md         # BLE protocol specification
│   ├── RULES.md                # Project rules & guidelines
│   ├── PROGRESS.md             # Progress tracking
│   └── LESSONS_LEARNED.md      # Insights & gotchas
│
├── src/
│   └── iOS/                    # iOS application source
│       ├── App/                # App entry & state
│       ├── Views/              # SwiftUI views
│       ├── ViewModels/         # View models
│       ├── BLE/                # Bluetooth management
│       ├── Data/               # Data models & processing
│       ├── Storage/            # File I/O & export
│       ├── Services/           # Background services
│       └── Utils/              # Utilities
│
├── data/
│   ├── raw/                    # Raw collected data
│   └── processed/              # Processed datasets
│
├── tests/                      # Test files
│
└── README.md                   # This file
```

## Documentation

### Core Documents
- **[ARCHITECTURE.md](.docs/ARCHITECTURE.md)** - Complete system architecture, component design, and data flow
- **[BLE_PROTOCOL.md](.docs/BLE_PROTOCOL.md)** - Detailed BLE protocol specification and packet structure
- **[RULES.md](.docs/RULES.md)** - Project rules, guidelines, and development workflow
- **[PROGRESS.md](.docs/PROGRESS.md)** - Current status, milestones, and metrics
- **[LESSONS_LEARNED.md](.docs/LESSONS_LEARNED.md)** - Insights, gotchas, and best practices

### Quick Links
- [Getting Started](#getting-started)
- [BLE Communication](#ble-communication)
- [Data Format](#data-format)
- [Development Workflow](#development-workflow)

## BLE Communication

### Service & Characteristics

The Colmi R02 uses a Nordic UART Service-like pattern:

- **Service UUID**: `6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E`
- **RX Characteristic** (Write): `6E400002-B5A3-F393-E0A9-E50E24DCCA9E`
- **TX Characteristic** (Notify): `6E400003-B5A3-F393-E0A9-E50E24DCCA9E`

### Packet Structure

All communication uses fixed 16-byte packets:

```
┌─────────┬──────────────────────────────┬──────────┐
│ Byte 0  │      Bytes 1-14              │ Byte 15  │
│ Command │        Payload               │ Checksum │
└─────────┴──────────────────────────────┴──────────┘
```

**Checksum**: `SUM(bytes 0-14) % 255`

See [BLE_PROTOCOL.md](.docs/BLE_PROTOCOL.md) for complete specification.

## Data Format

### CSV Output

```csv
timestamp,unix_ms,accX,accY,accZ,quality
2025-11-13T14:30:22.123Z,1699886422123,372,291,-1859,good
2025-11-13T14:30:22.143Z,1699886422143,380,285,-1862,good
```

### Fields
- `timestamp`: ISO 8601 format with milliseconds
- `unix_ms`: Unix timestamp in milliseconds
- `accX`, `accY`, `accZ`: Three-axis accelerometer values (signed 16-bit)
- `quality`: Data quality indicator (good, interpolated, suspect)

## Getting Started

### Prerequisites

- **Hardware**: Colmi R02 Smart Ring
- **Device**: iPhone 8 or newer
- **iOS**: 15.0 or later (16.0+ recommended)
- **Xcode**: 15.0 or later (for development)

### Setup (Coming Soon)

```bash
# Clone repository
git clone <repo-url>
cd colmi

# Open Xcode project
open src/iOS/ColmiAccelerometer.xcodeproj

# Build and run on device (BLE requires physical device)
```

**Note**: Bluetooth Low Energy does not work in iOS Simulator. Physical device required for testing.

## Development Workflow

### Commit Guidelines

Follow conventional commit format:

```
type(scope): description

Examples:
feat(ble): implement ring connection manager
fix(data): resolve accelerometer parsing issue
docs(architecture): add system design diagrams
```

See [RULES.md](.docs/RULES.md) for complete guidelines.

### Development Phases

1. ✅ **Research & Planning** - COMPLETED
2. 🔄 **Architecture & Design** - IN PROGRESS
3. ⏳ **iOS Foundation** - Not Started
4. ⏳ **BLE Protocol** - Not Started
5. ⏳ **Data Collection** - Not Started
6. ⏳ **Storage** - Not Started
7. ⏳ **Reliability** - Not Started
8. ⏳ **Background Execution** - Not Started
9. ⏳ **UI** - Not Started
10. ⏳ **Testing** - Not Started

See [PROGRESS.md](.docs/PROGRESS.md) for detailed tracking.

## Known Limitations

### iOS Constraints
- Background execution may be suspended by system
- BLE range limited to ~10 meters
- App requires physical device (no simulator support)

### Ring Constraints
- Fixed 16-byte packet size
- Battery limits continuous operation
- Firmware capabilities (TBD during testing)

See [ARCHITECTURE.md](.docs/ARCHITECTURE.md#system-constraints) for details.

## Testing Strategy

### Required Tests
1. Connection stability (8+ hours)
2. Automatic reconnection
3. Background execution
4. Battery impact
5. Data integrity
6. Range testing

See [ARCHITECTURE.md](.docs/ARCHITECTURE.md#testing-strategy) for complete testing plan.

## Performance Targets

- **Uptime**: 99%+ connection stability
- **Data Integrity**: <0.1% data loss
- **Battery Impact**: <5% per hour
- **Latency**: <100ms sensor to storage
- **User Friction**: Zero intervention needed

## References

### Research Sources
- [Gadgetbridge Colmi Support](https://gadgetbridge.org/gadgets/wearables/colmi/)
- [Hugging Face Halo Introduction](https://huggingface.co/blog/cyrilzakka/halo-introduction)
- [YannisDC/ColmiSmartRing](https://github.com/YannisDC/ColmiSmartRing)
- [tahnok/colmi_r02_client](https://github.com/tahnok/colmi_r02_client)
- [Edge Impulse Data Collection](https://github.com/edgeimpulse/example-data-collection-colmi-r02)

### Apple Documentation
- [Core Bluetooth Programming Guide](https://developer.apple.com/library/archive/documentation/NetworkingInternetWeb/Conceptual/CoreBluetooth_concepts/)
- [Background Execution](https://developer.apple.com/documentation/uikit/app_and_environment/scenes/preparing_your_ui_to_run_in_the_background)

## Contributing

This is currently a personal project. See [RULES.md](.docs/RULES.md) for development guidelines.

## License

TBD

## Support

For issues, questions, or suggestions:
- Check [LESSONS_LEARNED.md](.docs/LESSONS_LEARNED.md) for common issues
- Review [ARCHITECTURE.md](.docs/ARCHITECTURE.md) for design decisions
- Check [BLE_PROTOCOL.md](.docs/BLE_PROTOCOL.md) for protocol details

## Acknowledgments

This project builds upon the excellent work of:
- [tahnok](https://github.com/tahnok) - Protocol documentation
- [Edge Impulse](https://edgeimpulse.com/) - Reference implementation
- [Gadgetbridge community](https://gadgetbridge.org/) - Device support
- [Cyril Zakka](https://huggingface.co/cyrilzakka) - Halo project

---

**Status**: Architecture Complete | Implementation Starting Soon

**Last Updated**: 2025-11-13
