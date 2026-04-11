# MCP Location Server

Model Context Protocol server that provides current device location for macOS.

## Quick Start

```bash
npm install
npm run build    # Build Swift binary + TypeScript
npm test         # Run tests
```

## Architecture Overview

Hybrid architecture: Swift CLI (CoreLocation) + Node.js MCP Server (stdio transport).

Swift binary `location-tool` fetches location from macOS CoreLocation API. TypeScript MCP server wraps it as stdio MCP server. See `docs/architecture.md` for details.

## Directory Structure

```
mcp-location/
├── src/                    # TypeScript MCP server
│   └── index.ts           # Main entry point
├── swift/
│   └── LocationTool/      # Swift CLI
│       ├── Package.swift
│       └── Sources/main.swift
├── test/                  # Node.js native tests
│   └── index.test.ts
├── bin/                   # Compiled Swift binary (gitignored)
├── dist/                  # Compiled JS (gitignored)
└── docs/                  # Project documentation
```

## Key Conventions

1. **TypeScript Strict Mode** — All code must pass `tsc --strict`
2. **Swift Safety** — Use error handling, never force-unwrap
3. **Location Privacy** — Data never leaves the device, no external calls
4. **MCP Protocol** — Follow `@modelcontextprotocol/sdk` patterns exactly
5. **Test Coverage** — Minimum 80% coverage required

## Documentation Map

| Topic | File |
|-------|------|
| System design | `docs/architecture.md` |
| Code patterns | `docs/conventions.md` |
| Testing | `docs/testing.md` |

## Common Tasks

| Task | Command |
|------|---------|
| Build everything | `npm run build` |
| Dev mode (watch) | `npm run dev` |
| Run tests | `npm test` |
| Rebuild Swift only | `bash build.sh` |
| Type check | `npx tsc --noEmit` |
| Lint | `npm run lint` (if configured) |

## Agent Permissions

**Allowed:**
- Modify `src/`, `swift/`, `test/`
- Run tests and build commands
- Update dependencies (with approval)

**Forbidden:**
- Modify `.gitignore` patterns for `bin/` or `dist/`
- Commit compiled binaries to git
- Remove test files without approval
