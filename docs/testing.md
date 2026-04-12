# Testing Strategy

## Test Types

### 1. Unit Tests (TypeScript)
Test individual functions and modules in isolation.

**Location**: `test/index.test.js`

**What to test**:
- MCP server initialization
- Tool registration
- Child process spawning (`open -W` pattern)
- JSON parsing from temp file
- Error handling (all error types)
- Timeout logic
- Temp directory cleanup

**Example**:
```javascript
import { describe, it, mock } from 'node:test'
import { readFile } from 'node:fs/promises'

describe('get_current_location', () => {
  it('should parse valid JSON output from temp file', async () => {
    // Mock open -W spawn
    // Write valid JSON to temp file
    // Assert parsed location data
  })

  it('should handle timeout and clean up temp dir', async () => {
    // Mock slow open -W process
    // Assert timeout error
    // Verify temp dir was cleaned up
  })

  it('should handle .app bundle not found', async () => {
    // Mock spawn error ENOENT
    // Assert helpful error message
  })

  it('should clean up temp dir on all error paths', async () => {
    // Test each error scenario
    // Verify rm() called for temp dir
  })
})
```

### 2. Integration Tests
Test the full flow from MCP server to Swift binary.

**What to test**:
- Real .app bundle execution (if location available)
- Permission prompt handling (manual)
- Response format validation

### 3. Manual Tests
Tests that require human interaction.

**Permission flow**:
1. Revoke location permission in System Settings
2. Run `open -W bin/LocationTool.app` - should prompt for permission
3. Grant permission
4. Should return valid location

**Location accuracy**:
1. Run from different locations
2. Verify coordinates match actual location
3. Check accuracy radius is reasonable

## Test Commands

```bash
# Run all tests
npm test

# Run with coverage
npm run test:coverage

# Run specific test
node --test test/index.test.js

# Verbose output
node --test --verbose test/*.test.js

# Run by name pattern
node --test --test-name-pattern="should parse" test/*.test.js
```

## Coverage Requirements

| Module | Minimum Coverage | Notes |
|--------|------------------|-------|
| MCP server | 90% | Critical path |
| Child process launch | 85% | Error handling heavy |
| Temp file cleanup | 100% | All code paths |
| Error handlers | 100% | All branches |
| Overall | 80% | Baseline |

## Test Data

### Mock Location Data
```json
{
  "latitude": 39.9042,
  "longitude": 116.4074,
  "accuracy": 65.0,
  "timestamp": "2026-04-11T12:00:00Z"
}
```

### Mock Error Responses
```json
{
  "latitude": null,
  "longitude": null,
  "accuracy": null,
  "timestamp": null,
  "error": "location_access_denied",
  "message": "Location permission denied"
}
```

## Mock Strategy

### What to Mock
- `child_process.spawn` — mock the `open -W` launch
- `fs/promises.mkdtemp` — mock temp dir creation
- `fs/promises.readFile` — mock reading location output
- `fs/promises.rm` — verify cleanup calls

### What NOT to Mock
- JSON.parse — use real parsing
- Path operations — use real paths
- Timeout logic — test with real timers

## CI/CD Integration

### GitHub Actions (macOS only)
```yaml
name: Test
on: [push, pull_request]
jobs:
  test:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
      - run: npm install
      - run: npm run build
      - run: npm test
      # Skip integration tests (no location in CI)
```

## Writing Good Tests

### DO:
- Test one thing per test
- Use descriptive test names
- Mock `open -W` spawn, not direct binary execution
- Test both success and failure paths
- Verify temp directory cleanup in every test
- Clean up after tests (unmock, close handles)

### DON'T:
- Test implementation details
- Skip error path tests
- Make tests depend on execution order
- Use hardcoded timeouts without retry logic
- Leave test files in broken state

## Debugging Tests

### Verbose Output
```bash
node --test --verbose test/*.test.js
```

### Specific Test
```bash
node --test --test-name-pattern="should parse" test/*.test.js
```

## Test Maintenance

### When Tests Break
1. Check if test is still valid (especially after .app bundle changes)
2. Update test if requirements changed
3. Update implementation if test is correct
4. Never just remove a failing test without justification

### Regular Review
- Review tests when functionality changes
- Remove obsolete tests
- Add tests for new features
- Update mock data when JSON schema changes
