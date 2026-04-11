# Code Conventions

## TypeScript

### Style
- Use ES modules (`import`/`export`)
- Async/await over promises
- Template literals over string concatenation
- Explicit return types for exported functions

### Error Handling
```typescript
// GOOD: Specific error messages
throw new Error('Location binary not found. Run: npm run build')

// BAD: Generic errors
throw new Error('Failed')
```

### TypeScript Strict Rules
- `strict: true` in tsconfig.json
- No `@ts-ignore` or `@ts-expect-error`
- No `any` types without explicit comment explaining why
- Explicit return types on exported functions

## Swift

### Style
- SwiftLint formatting (if available)
- 4-space indentation
- Omit unnecessary `self`
- Use guard statements for early returns

### Error Handling
```swift
// GOOD: guard for early exit
guard let data = try? JSONEncoder().encode(output) else {
    fatalError("Failed to encode output")
}

// GOOD: explicit error handling
do {
    try locationManager.requestLocation()
} catch {
    // Handle error
}

// BAD: force unwrap in production
let data = try! JSONEncoder().encode(output)
```

### CoreLocation Patterns
- Always check `CLLocationManager.locationServicesEnabled()`
- Handle both authorization failures and location errors
- Set realistic timeout expectations (GPS can take 5-30s)

## Testing

### TypeScript Tests
- Use Node.js native test runner (`node:test`)
- Test file naming: `*.test.ts`
- Mock child processes in tests
- Test both success and error paths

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
test(server): add child process error tests
docs(readme): clarify permission setup steps
```

### Branch per Feature
- Feature branches: `feature/xxx`
- Bugfix branches: `fix/xxx`
- Never commit directly to main

## File Organization

### Maximum File Size
- TypeScript files: Target <200 lines
- Swift files: Target <300 lines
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
