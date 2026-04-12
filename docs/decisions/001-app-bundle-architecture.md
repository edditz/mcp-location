# ADR 001: .app Bundle Architecture for Location Authorization

**Date**: 2026-04-12
**Status**: Accepted

## Context

The MCP Location Server needs to access macOS CoreLocation to get the device's current position. Initially, we compiled Swift code into a raw binary (`bin/location-tool`) and executed it directly via Node.js `child_process.spawn()`.

This approach failed: the raw binary never received location authorization from macOS, even when the user granted permission. The binary would either timeout or return `location_access_denied`.

## Decision

Package the Swift binary into a macOS `.app` bundle and launch it via `open -W` instead of executing the binary directly.

### Key Changes

1. **Build**: `build.sh` now uses `swiftc` direct compilation + generates `LocationTool.app/` bundle structure
2. **Launch**: TypeScript spawns `open -W bin/LocationTool.app` instead of `./bin/location-tool`
3. **Output**: Captured via `--stdout` flag to temp file (since `open` manages the process differently)
4. **Timeout**: Passed as CLI argument (`--args`) since `open` doesn't forward environment variables

## Rationale

macOS location authorization is tied to LaunchServices-registered applications, not raw executables. The system identifies apps by their `.app` bundle structure and `Info.plist`:

- `CFBundleIdentifier` — unique app identity for permission tracking
- `NSLocationWhenInUseUsageDescription` — required privacy description
- `LSUIElement` — prevents dock icon while running as background process

Without the `.app` bundle, macOS treats the process as an unregistered executable and denies CoreLocation access.

## Consequences

### Positive
- Location authorization works correctly on macOS
- Standard macOS permission flow (System Settings integration)
- Background app behavior (no dock icon via LSUIElement)

### Negative
- More complex build pipeline (swiftc + .app structure generation)
- Output capture requires temp files (cannot use pipe to stdout directly)
- `open -W` adds slight overhead to process startup
- Timeout must be passed as CLI argument (not env var)

## Alternatives Considered

1. **Direct binary execution** — Original approach. Doesn't work for location authorization.
2. **XPC Service** — Overly complex for a CLI tool. Requires full Xcode project.
3. **AppleScript wrapper** — Fragile, slow, hard to debug.
4. **Electron/Tauri app** — Massive overkill for a location utility.
