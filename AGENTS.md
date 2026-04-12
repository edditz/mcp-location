# MCP Location Server

Model Context Protocol server that provides current device location for macOS.

## Quick Start

```bash
npm install
npm run build    # Build Swift binary + .app bundle + TypeScript
npm test         # Run tests
```

## Architecture Overview

Hybrid architecture: Swift CLI (CoreLocation via .app bundle) + Node.js MCP Server (stdio transport).

Swift binary is compiled and packaged into a `.app` bundle (`bin/LocationTool.app`). The TypeScript MCP server launches it via `open -W` so macOS correctly handles location authorization. Output is captured via temp files. See `docs/architecture.md` for details.

## Directory Structure

```
mcp-location/
├── src/                    # TypeScript MCP server
│   └── index.ts           # Main entry point (MCP server + child process mgmt)
├── swift/
│   └── LocationTool/      # Swift CLI
│       ├── Package.swift  # SPM config (for IDE support only)
│       ├── Sources/
│       │   ├── main.swift      # CoreLocation logic
│       │   └── Info.plist      # Embedded in binary via -Xlinker
│       └── request_auth.scpt   # AppleScript helper for auth
├── test/                  # Node.js native tests
│   └── index.test.js      # Compiled test file
├── bin/                   # Compiled output (gitignored)
│   ├── location-tool              # Raw Swift binary
│   └── LocationTool.app/          # .app bundle (used by MCP server)
├── dist/                  # Compiled TypeScript (gitignored)
├── docs/                  # Project documentation
│   ├── architecture.md
│   ├── conventions.md
│   ├── testing.md
│   └── decisions/         # Architecture Decision Records
└── build.sh               # Swift compilation + .app bundle generation
```

## Key Conventions

1. **TypeScript Strict Mode** — All code must pass `tsc --strict`
2. **Swift Safety** — Use error handling, never force-unwrap
3. **Location Privacy** — Data never leaves the device, no external calls
4. **MCP Protocol** — Follow `@modelcontextprotocol/sdk` patterns exactly
5. **Test Coverage** — Minimum 80% coverage required
6. **.app Bundle Required** — Never launch Swift binary directly; always use `open -W` on `.app` bundle
7. **Temp File Pattern** — Location output goes to temp file, cleaned up after reading

## Documentation Map

| Topic | File |
|-------|------|
| System design & data flow | `docs/architecture.md` |
| Code patterns & style | `docs/conventions.md` |
| Testing strategy | `docs/testing.md` |
| Design decisions | `docs/decisions/` |

## Common Tasks

| Task | Command |
|------|---------|
| Build everything | `npm run build` |
| Dev mode (watch) | `npm run dev` |
| Run tests | `npm test` |
| Rebuild Swift only | `bash build.sh` |
| Type check | `npx tsc --noEmit` |
| Lint | `npm run lint` |

### Adding a New Tool to MCP Server

1. Add tool definition in `src/index.ts`
2. Create Swift function in `swift/LocationTool/Sources/main.swift`
3. Add test in `test/index.test.js`
4. Update `docs/architecture.md` if significant

### Modifying Swift Binary

1. Edit `swift/LocationTool/Sources/main.swift`
2. Run `bash build.sh` to recompile + rebuild .app bundle
3. Test with `open -W bin/LocationTool.app`
4. Update tests if JSON format changes

### Debugging Location Issues

1. Check macOS permission: System Settings → Privacy → Location Services
2. Test .app bundle directly: `open -W bin/LocationTool.app`
3. Check timeout settings
4. Verify JSON output format

## Agent Permissions

**Allowed:**
- Modify `src/`, `swift/`, `test/`
- Run tests and build commands
- Update dependencies (with approval)

**Forbidden:**
- Modify `.gitignore` patterns for `bin/` or `dist/`
- Commit compiled binaries to git
- Remove test files without approval
