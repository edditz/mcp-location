# Architecture

## System Overview

MCP Location Server uses a hybrid architecture combining native macOS capabilities with Node.js ecosystem integration. The Swift binary runs inside a `.app` bundle to receive proper macOS location authorization.

```
┌─────────────────────────────────────────────────────────────┐
│                     Claude Code CLI                        │
└──────────────────────────┬──────────────────────────────────┘
                           │ stdio
                           ▼
┌─────────────────────────────────────────────────────────────┐
│              TypeScript MCP Server (index.js)               │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  MCP SDK                                              │  │
│  │  ├─ Server initialization                            │  │
│  │  ├─ Tool: get_current_location                      │  │
│  │  └─ Response formatting                             │  │
│  └──────────────────────────────────────────────────────┘  │
│                           │                                 │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  .app Bundle Launch                                  │  │
│  │  ├─ mkdtemp() → temp directory                       │  │
│  │  ├─ spawn('open', ['-W', appPath, '--stdout', ...])  │  │
│  │  ├─ Read temp file on close                          │  │
│  │  ├─ Parse JSON output                                │  │
│  │  └─ Cleanup temp directory                            │  │
│  └──────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
                           │
                     open -W (LaunchServices)
                           ▼
┌─────────────────────────────────────────────────────────────┐
│           LocationTool.app (macOS .app Bundle)              │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  Info.plist                                          │  │
│  │  ├─ CFBundleIdentifier: com.mcp.locationtool3       │  │
│  │  ├─ LSUIElement: true (background app)              │  │
│  │  └─ NSLocationWhenInUseUsageDescription             │  │
│  └──────────────────────────────────────────────────────┘  │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  CoreLocation Framework                              │  │
│  │  ├─ CLLocationManager                               │  │
│  │  ├─ startUpdatingLocation()                          │  │
│  │  ├─ Authorization request (if needed)                │  │
│  │  └─ RunLoop-based async wait                         │  │
│  └──────────────────────────────────────────────────────┘  │
│                           │                                 │
│                           ▼                                 │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  JSON Output (stdout → temp file)                    │  │
│  │  {                                                  │  │
│  │    "latitude": 39.9042,                            │  │
│  │    "longitude": 116.4074,                          │  │
│  │    "accuracy": 65.0,                               │  │
│  │    "timestamp": "2026-04-11T..."                   │  │
│  │  }                                                  │  │
│  └──────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## Component Responsibilities

### TypeScript MCP Server (`src/index.ts`)
- Initialize MCP server with stdio transport
- Expose `get_current_location` tool
- Create temp directory for output capture
- Launch `.app` bundle via `open -W`
- Read and parse JSON from temp file
- Handle timeouts and errors
- Clean up temp directory in all code paths
- Format responses per MCP protocol

### Swift CLI (`swift/LocationTool/`)
- Native access to CoreLocation framework
- Request location permission if needed (first launch)
- Use `startUpdatingLocation()` for reliable macOS support
- Read timeout from CLI arguments (not environment variables)
- RunLoop-based async wait (no DispatchSemaphore)
- Emit JSON to stdout on success or error
- Debug output to stderr via `fputs()`

### Build System (`build.sh`)
- Compile Swift via `swiftc` with embedded Info.plist
- Generate `.app` bundle structure with proper Info.plist
- Set `LSUIElement=true` for background app behavior
- Output to `bin/location-tool` (raw) and `bin/LocationTool.app/` (bundle)

## Data Flow

1. **Request**: Claude Code calls `get_current_location` tool
2. **Temp Dir**: MCP server creates temp directory (`mkdtemp`)
3. **Launch**: MCP server runs `open -W LocationTool.app --stdout <tempfile> --args <timeout>`
4. **Permission**: macOS prompts user (first time only, via LaunchServices)
5. **Location**: CoreLocation fetches coordinates via `startUpdatingLocation()`
6. **Output**: Swift writes JSON to stdout → redirected to temp file
7. **Read**: MCP server reads temp file, parses JSON
8. **Cleanup**: Temp directory removed in all code paths
9. **Response**: MCP server returns location to Claude

## Error Handling

| Error Type | Source | Handling |
|------------|--------|----------|
| Permission denied | macOS | Return error with system settings instructions |
| Timeout | TypeScript | Kill process, clean temp dir, return timeout error |
| Invalid JSON | TypeScript | Catch parse error, return malformed response |
| .app bundle not found | TypeScript | Return helpful error with build command |
| Location unavailable | CoreLocation | Return null coordinates with error message |
| Spawn error | TypeScript | Clean temp dir, return spawn error |
| Temp dir failure | TypeScript | Return unknown_error with message |

## Security & Privacy

- **Local-only**: No network requests, all data stays on device
- **Permission model**: macOS system-level permission prompt via LaunchServices
- **User control**: Permission can be revoked in System Settings anytime
- **No persistence**: Location data is not cached or stored
- **Temp files**: Created in system temp dir, cleaned up immediately after use
- **Background app**: `LSUIElement=true` prevents dock icon

## Technology Choices

| Choice | Rationale |
|--------|-----------|
| Swift for CoreLocation | Native framework access, no bridges needed |
| TypeScript for MCP | Better ecosystem support, easier maintenance |
| stdio transport | Simpler than HTTP for single-machine use |
| JSON for IPC | Human-readable, easy to debug |
| .app bundle | Required for macOS location authorization |
| `open -W` launch | Triggers LaunchServices permission flow |
| Temp file capture | `open` command stdout redirection via `--stdout` |
| `swiftc` direct compile | Avoids SPM overhead, enables Info.plist embedding |
