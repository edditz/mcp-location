# Testing Strategy

## Test Types

### 1. Unit Tests (TypeScript)
Test individual functions and modules in isolation.

**Location**: `test/*.test.ts`

**What to test**:
- MCP server initialization
- Tool registration
- Child process spawning
- JSON parsing
- Error handling
- Timeout logic

**Example**:
```typescript
import { describe, it, mock } from 'node:test'

describe('get_current_location', () => {
  it('should parse valid JSON output', async () => {
    // Mock child process with valid JSON
    // Assert parsed location data
  })

  it('should handle timeout', async () => {
    // Mock slow child process
    // Assert timeout error
  })

  it('should handle binary not found', async () => {
    // Mock spawn error ENOENT
    // Assert helpful error message
  })
})
```

### 2. Integration Tests
Test the full flow from MCP server to Swift binary.

**What to test**:
- Real binary execution (if location available)
- Permission prompt handling (manual)
- Response format validation

**Running**:
```bash
npm run test:integration  # Requires location permission
```

### 3. Manual Tests
Tests that require human interaction.

**Permission flow**:
1. Revoke location permission in System Settings
2. Run `npm test` - should prompt for permission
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

# Run with coverage (if configured)
npm run test:coverage

# Run specific test file
node --test test/location.test.ts

# Watch mode (if configured)
npm run test:watch
```

## Coverage Requirements

| Module | Minimum Coverage | Notes |
|--------|------------------|-------|
| MCP server | 90% | Critical path |
| Child process | 85% | Error handling heavy |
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

## CI/CD Integration

### GitHub Actions (Example)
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

### Pre-commit Hook (Optional)
```bash
#!/bin/bash
# .husky/pre-commit
npm run typecheck
npm run test -- --changed
```

## Writing Good Tests

### DO:
- Test one thing per test
- Use descriptive test names
- Mock external dependencies
- Test both success and failure paths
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
node --test --verbose test/*.test.ts
```

### Specific Test
```bash
node --test --test-name-pattern="should parse" test/*.test.ts
```

### Watch Mode
```bash
node --test --watch test/*.test.ts
```

## Test Maintenance

### When Tests Break
1. Check if test is still valid
2. Update test if requirements changed
3. Update implementation if test is correct
4. Never just remove a failing test without justification

### Regular Review
- Review tests when functionality changes
- Remove obsolete tests
- Add tests for new features
- Update mock data when schemas change
