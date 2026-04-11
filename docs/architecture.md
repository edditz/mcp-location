# Architecture

## System Overview

MCP Location Server uses a hybrid architecture combining native macOS capabilities with Node.js ecosystem integration.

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
│                           │ spawn                           │
│                           ▼                                 │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  Child Process Management                            │  │
│  │  ├─ Spawn swift binary                              │  │
│  │  ├─ Capture stdout (JSON)                           │  │
│  │  └─ Timeout handling                                │  │
│  └──────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│           Swift CLI (location-tool)                         │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  CoreLocation Framework                              │  │
│  │  ├─ CLLocationManager                               │  │
│  │  ├─ Request location                                 │  │
│  │  └─ Wait for callback                               │  │
│  └──────────────────────────────────────────────────────┘  │
│                           │                                 │
│                           ▼                                 │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  JSON Output (stdout)                                │  │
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
- Spawn Swift binary as child process
- Parse JSON output from Swift
- Handle timeouts and errors
- Format responses per MCP protocol

### Swift CLI (`swift/LocationTool/`)
- Native access to CoreLocation framework
- Request location permission if needed
- Wait for location callback (max timeout)
- Emit JSON to stdout on success or error

## Data Flow

1. **Request**: Claude Code calls `get_current_location` tool
2. **Spawn**: MCP server spawns `./bin/location-tool`
3. **Permission**: macOS prompts user (first time only)
4. **Location**: CoreLocation fetches coordinates
5. **Response**: Swift outputs JSON to stdout
6. **Parse**: MCP server parses and returns to Claude
7. **Display**: Claude shows location to user

## Error Handling

| Error Type | Source | Handling |
|------------|--------|----------|
| Permission denied | macOS | Return error with system settings instructions |
| Timeout | Swift | Return timeout error after default 30s |
| Invalid JSON | Swift | Catch parse error, return malformed response |
| Binary not found | Node.js | Return helpful error with build command |
| Location unavailable | CoreLocation | Return null coordinates with error message |

## Security & Privacy

- **Local-only**: No network requests, all data stays on device
- **Permission model**: macOS system-level permission prompt
- **User control**: Permission can be revoked in System Settings anytime
- **No persistence**: Location data is not cached or stored

## Technology Choices

| Choice | Rationale |
|--------|-----------|
| Swift for CoreLocation | Native framework access, no bridges needed |
| TypeScript for MCP | Better ecosystem support, easier maintenance |
| stdio transport | Simpler than HTTP for single-machine use |
| JSON for IPC | Human-readable, easy to debug |
