# Code Conventions

## TypeScript

### Style
- Use ES modules (`import`/`export`)
- Async/await over promises
- Template literals over string concatenation
- Explicit return types for exported functions

### Error Handling
```typescript
// GOOD: Specific error messages with 3-part format
return {
  error: 'parse_error',
  message: 'Failed to parse location output'
}

// BAD: Generic errors
throw new Error('Failed')
```

### TypeScript Strict Rules
- `strict: true` in tsconfig.json
- No `@ts-ignore` or `@ts-expect-error`
- No `any` types without explicit comment explaining why
- Explicit return types on exported functions

### Temp File Pattern
All temp file operations must follow this pattern:
```typescript
let tempDir = '';
try {
  tempDir = await mkdtemp(join(tmpdir(), 'mcp-location-'));
  // ... use tempDir ...
} finally {
  if (tempDir) { cleanupTempDir(tempDir); }
}
```

Rules:
- Always create temp dir with `mkdtemp` (unique, safe)
- Always clean up in ALL code paths (success, error, timeout)
- Use `rm(dir, { recursive: true, force: true })` for cleanup
- Set `tempDir = ''` initially to track whether cleanup is needed

## Swift

### Style
- 4-space indentation
- Omit unnecessary `self`
- Use guard statements for early returns
- Debug output via `fputs("...", stderr)` — never `print()` for debug

### Error Handling
```swift
// GOOD: guard for early exit
guard let data = try? JSONEncoder().encode(output) else {
    fputs("Failed to encode output\n", stderr)
    return
}

// GOOD: explicit error handling
do {
    try locationManager.requestLocation()
} catch {
    fputs("Error: \(error)\n", stderr)
}

// BAD: force unwrap in production
let data = try! JSONEncoder().encode(output)
```

### CoreLocation Patterns
- Always check `CLLocationManager.locationServicesEnabled()`
- Use `startUpdatingLocation()` instead of `requestLocation()` for better macOS support
- Handle both authorization failures and location errors
- Set realistic timeout expectations (GPS can take 5-30s)
- Read timeout from `CommandLine.arguments` first, fall back to env var

### RunLoop Pattern
Use RunLoop-based async wait instead of DispatchSemaphore:
```swift
while !isCompleted && Date().timeIntervalSince(startDate) < timeout {
    let limit = Date(timeIntervalSinceNow: 0.1)
    runLoop.run(mode: .default, before: limit)
}
```

## Testing

### TypeScript Tests
- Use Node.js native test runner (`node:test`)
- Test file: `test/index.test.js` (compiled from TS or written in JS)
- Mock child process spawn in all tests
- Test both success and error paths
- Mock `open -W` spawn, not direct binary execution

### Coverage Requirements
- Minimum 80% coverage
- 100% for error handling paths
- All exported functions must have tests

## Git Conventions

### Commit Format
```
type(scope): description

[optional body]
```

Types: `feat`, `fix`, `refactor`, `docs`, `test`, `chore`, `perf`

Examples:
```
feat(mcp): add timeout parameter to location tool
fix(swift): handle permission denial gracefully
refactor: switch to .app bundle architecture for location authorization
```

### Branch per Feature
- Feature branches: `feature/xxx`
- Bugfix branches: `fix/xxx`
- Never commit directly to main

## File Organization

### Maximum File Size
- TypeScript files: Target **150 lines** (project-specific, smaller than global 200)
- Swift files: Target **250 lines** (project-specific)
- Split files when exceeding limits

### Import Order
1. Node.js built-ins
2. External dependencies
3. Internal modules
4. Types (if separate)

## Dependencies

### Adding Dependencies
1. Check if native API can do it
2. Prefer minimal, well-maintained packages
3. Add to both `dependencies` and `devDependencies` appropriately
4. Update `package-lock.json`
5. Document why in commit message

### Allowed Dependencies
- `@modelcontextprotocol/sdk` - MCP protocol
- `@types/node` - TypeScript definitions
- `typescript` - Compiler

### Before Adding New Dependency
- Is it maintained? (check recent commits)
- Is it necessary? (can we do it with stdlib?)
- Is it minimal? (does it pull in too much?)
