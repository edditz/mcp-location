# Project-Specific Claude Instructions

## Override Global Rules

### Console Logging
- Console statements are ALLOWED in this project for debugging the Swift binary output
- Use `console.error()` for error messages that go to stderr
- Use `console.log()` for debugging (remove before committing if possible)

### File Size
- Smaller project: 150-line target for TypeScript files (vs 200 global)
- Swift files: 250-line target (vs 300 global)

### Testing
- Tests are critical for location handling (permission errors, timeouts, etc.)
- Always add tests when adding new error handling paths
- Mock child process spawn in all tests

## Project-Specific Patterns

### Error Messages Format
When returning errors to users, include:
1. What went wrong (specific)
2. Why it happened (context)
3. How to fix it (actionable)

```typescript
// GOOD
return {
  error: 'location_binary_not_found',
  message: 'Swift location binary not found. Run: npm run build'
}

// BAD
return { error: 'failed' }
```

### Swift Binary Interaction
- Always use absolute path to binary: `path.join(__dirname, '../bin/location-tool')`
- Set timeout: default 30 seconds, configurable via environment
- Parse JSON carefully: handle both valid and malformed output

## Architecture Decisions

### Why Hybrid Architecture?
- Swift needed for native CoreLocation access
- TypeScript needed for MCP SDK compatibility
- stdio chosen for simplicity over HTTP

### Why Not Use npm Packages?
- No maintained TypeScript packages for CoreLocation
- Native Swift is more reliable than bridges
- Binary is small and fast

## Before Adding Features

1. **Check if feature is in scope**: This is a location server, not a general geolocation tool
2. **Consider privacy**: No data should leave the device
3. **Consider permissions**: macOS handles this, don't add your own
4. **Consider complexity**: Keep it simple — this is a utility, not an application

## Common Tasks

### Adding a New Tool to MCP Server
1. Add tool definition in `src/index.ts`
2. Create Swift function in `swift/LocationTool/Sources/main.swift`
3. Add test in `test/index.test.ts`
4. Update `docs/architecture.md` if significant

### Modifying Swift Binary
1. Edit `swift/LocationTool/Sources/main.swift`
2. Run `bash build.sh` to recompile
3. Test with `./bin/location-tool`
4. Update tests if JSON format changes

### Debugging Location Issues
1. Check macOS permission: System Settings → Privacy → Location Services
2. Test Swift binary directly: `./bin/location-tool`
3. Check timeout settings
4. Verify JSON output format
