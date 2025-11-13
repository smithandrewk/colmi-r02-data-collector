# Project Rules & Guidelines

## Core Principles

### 1. ULTIMATE GOAL
**Continuously collect accelerometer data from Colmi R02 ring to paired iPhone.**

All decisions, designs, and implementations must serve this primary objective.

### 2. Documentation Standards
- **No markdown file exceeds 25,000 lines**
- If a file grows too large: split into logical components or summarize older content
- Always maintain clear, searchable documentation
- Use proper headings and sections for easy navigation

### 3. Version Control
- **Always use git for tracking changes**
- Commit frequently with descriptive messages
- Each feature/fix should be a separate commit
- Enable rollback capability for any change
- Follow conventional commit format: `type(scope): description`

### 4. Code Quality
- Write clean, maintainable code
- Follow Swift/iOS best practices
- Prioritize reliability over features
- Handle all error cases gracefully
- Log important events for debugging

## Technical Requirements

### BLE Communication
- Must maintain stable connection to ring
- Implement automatic reconnection on disconnection
- Handle background execution properly (iOS limitations)
- Buffer data to prevent loss during transmission issues

### Data Collection
- **Continuous streaming is mandatory**
- Target 50Hz sampling rate (adjustable)
- Three-axis accelerometer data: X, Y, Z
- Timestamp all data with high precision
- Store data efficiently (CSV or binary format)

### Battery Management
- Optimize for minimal battery drain on both devices
- Monitor ring battery level
- Implement efficient data transmission protocols
- Use BLE efficiently (minimize reconnections)

### User Experience
- App should "just work" - minimal user interaction required
- Clear status indicators (connected, collecting, error states)
- Background operation support
- Data export capabilities

## Development Workflow

### Phase 1: Foundation
1. BLE protocol implementation
2. Basic ring connection and communication
3. Command packet structure implementation

### Phase 2: Data Collection
1. Accelerometer data streaming
2. Data parsing and validation
3. Local storage implementation

### Phase 3: Reliability
1. Reconnection logic
2. Background execution
3. Error handling and recovery
4. Data buffering

### Phase 4: Optimization
1. Battery optimization
2. Performance tuning
3. Storage optimization

### Phase 5: Polish
1. User interface refinement
2. Data export features
3. Settings and configuration

## File Organization

```
colmi/
├── .docs/              # All documentation
│   ├── RULES.md
│   ├── PROGRESS.md
│   ├── LESSONS_LEARNED.md
│   ├── ARCHITECTURE.md
│   └── BLE_PROTOCOL.md
├── src/
│   └── iOS/            # iOS application
├── data/
│   ├── raw/            # Raw collected data
│   └── processed/      # Processed data
├── tests/              # Test files
└── README.md
```

## Commit Guidelines

### Commit Types
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation changes
- `refactor`: Code refactoring
- `test`: Test additions or changes
- `perf`: Performance improvements
- `chore`: Maintenance tasks

### Example Commits
```
feat(ble): implement ring connection manager
fix(data): resolve accelerometer data parsing issue
docs(architecture): add system design diagrams
refactor(storage): optimize data buffering mechanism
```

## Code Review Checklist

Before committing:
- [ ] Code compiles without warnings
- [ ] No force unwrapping (use proper optional handling)
- [ ] Error cases handled
- [ ] Memory leaks checked
- [ ] Battery impact considered
- [ ] Documentation updated
- [ ] Tests pass (when implemented)

## Security & Privacy

- No hardcoded credentials
- Secure data storage
- User consent for data collection
- Privacy policy compliance
- Data encryption for sensitive information

## Testing Strategy

- Unit tests for data parsing
- Integration tests for BLE communication
- Real device testing (no simulator for BLE)
- Long-duration testing (8+ hours)
- Battery drain testing
- Background mode testing

## Known Constraints

### iOS Limitations
- Background BLE access limited
- Must use Core Bluetooth framework
- Background execution time restrictions
- App may be suspended by system

### Ring Limitations
- Battery capacity limits continuous operation
- BLE range limitations
- Packet size constraints (16 bytes)
- Potential firmware limitations

## Success Metrics

1. **Uptime**: 99%+ connection stability during wear
2. **Data Integrity**: <0.1% data loss
3. **Battery Life**: Minimal impact on iPhone battery (<5% per hour)
4. **Latency**: <100ms from sensor to storage
5. **User Friction**: Zero intervention needed during normal operation

## Change Log

- 2025-11-13: Initial rules document created
