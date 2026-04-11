# MCP Location Server

A Model Context Protocol (MCP) server for device location services on macOS, providing precise latitude and longitude coordinates through CoreLocation with local processing and stdio transport.

## Features

- **获取经纬度坐标** - Get precise latitude and longitude coordinates
- **CoreLocation精度** - High-precision location data using macOS CoreLocation
- **本地处理** - All location processing happens locally on the device
- **stdio传输** - Efficient stdio transport for MCP communication
- **权限管理** - Automatic permission handling with system dialog
- **错误处理** - Comprehensive error handling for various scenarios

## System Requirements

- **macOS 13.0+** (required for CoreLocation permissions)
- **Swift 5.9+** (for location service compilation)
- **Node.js 18+** (for MCP server runtime)
- **Claude Code CLI** (for MCP integration)

## Installation

### Prerequisites

1. Ensure you have macOS 13.0 or later
2. Install Swift 5.9 or later
3. Install Node.js 18 or later
4. Install Claude Code CLI

### Setup Steps

1. Clone the repository:
```bash
git clone <repository-url>
cd mcp-location
```

2. Install dependencies:
```bash
npm install
```

3. Build the native location service:
```bash
npm run build
```

4. Test the installation:
```bash
npm test
```

## Configuration

### Claude Code CLI Settings

Add the following to your `~/.claude/settings.json`:

```json
{
  "mcpServers": {
    "location": {
      "command": "node",
      "args": ["/path/to/mcp-location/dist/index.js"],
      "env": {}
    }
  }
}
```

Replace `/path/to/mcp-location` with the actual path to your mcp-location directory.

### Environment Variables

Optional environment variables:

```bash
# Enable debug logging
export DEBUG=mcp-location:*

# Set timeout (milliseconds, default: 10000)
export LOCATION_TIMEOUT=15000
```

## Usage

### Basic Usage

Once configured with Claude Code CLI, you can use location services in your prompts:

```
Get my current location coordinates
```

### API Usage

The server provides a single `get_location` method:

```typescript
interface LocationRequest {
  precision?: "high" | "low";  // Optional precision setting
  timeout?: number;           // Optional timeout in milliseconds
}

interface LocationResponse {
  success: boolean;
  data?: {
    latitude: number;
    longitude: number;
    accuracy: number;
    timestamp: number;
  };
  error?: string;
}
```

### Example Usage

```javascript
// Request high-precision location
const location = await tools.get_location({
  precision: "high",
  timeout: 15000
});

if (location.success) {
  console.log(`Latitude: ${location.data.latitude}`);
  console.log(`Longitude: ${location.data.longitude}`);
  console.log(`Accuracy: ${location.data.accuracy} meters`);
} else {
  console.error('Location access denied:', location.error);
}
```

## Return Format

### Success Response

```json
{
  "success": true,
  "data": {
    "latitude": 40.7128,
    "longitude": -74.0060,
    "accuracy": 15.5,
    "timestamp": 1640995200000
  }
}
```

### Error Response (Access Denied)

```json
{
  "success": false,
  "error": "Location access denied by user"
}
```

### Error Response (Timeout)

```json
{
  "success": false,
  "error": "Location request timed out after 10000ms"
}
```

## Permissions

### First-Time Access

When you first request location services, macOS will display a system dialog asking for permission:

```
"Allow 'MCP Location Server' to access your location information?"
```

**Options:**
- **Allow** - Location services will be enabled
- **Don't Allow** - Location access will be denied
- **Only Once** - Single access permission

### Permission Management

Location permissions can be managed in:
1. **System Preferences** → Security & Privacy → Privacy → Location Services
2. **Application permissions** for "MCP Location Server"

### Privacy Considerations

- Location data is processed locally on your device
- No location data is sent to external servers
- All data is ephemeral and not stored
- Location access is user-controlled

## Development

### Project Structure

```
mcp-location/
├── src/
│   ├── index.ts          # MCP server entry point
│   ├── location.ts       # Location service implementation
│   └── types.ts          # TypeScript definitions
├── native/
│   ├── LocationService.swift  # Swift location service
│   ├── Package.swift          # Swift package manifest
│   └── Info.plist            # App configuration
├── test/
│   ├── location.test.ts   # Location service tests
│   └── integration.test.ts # Integration tests
├── package.json          # Node.js dependencies
├── tsconfig.json         # TypeScript configuration
└── README.md             # This file
```

### Development Commands

```bash
# Install dependencies
npm install

# Build native service
npm run build

# Run development mode
npm run dev

# Run tests
npm test

# Run linting
npm run lint

# Build for production
npm run build:prod
```

### Testing

```bash
# Run all tests
npm test

# Run specific test file
npm test -- --testPathPattern=location.test.ts

# Run tests with coverage
npm run test:coverage
```

## Troubleshooting

### Common Issues

#### Binary Not Found

**Error**: `Error: Could not find location service binary`

**Solution**: 
1. Run `npm run build` to compile the Swift service
2. Ensure the binary is in the correct location: `dist/location-service`

#### Permission Denied

**Error**: `Location access denied by user`

**Solutions**:
1. Check System Preferences → Security & Privacy → Location Services
2. Ensure MCP Location Server has location permissions
3. Try running again to trigger permission dialog
4. Check if location services are enabled for the app

#### Location Timeout

**Error**: `Location request timed out`

**Solutions**:
1. Increase timeout: `export LOCATION_TIMEOUT=30000`
2. Check GPS/location services are enabled
3. Move to an area with better GPS reception
4. Check device location settings

#### Build Errors

**Swift compilation errors**:
1. Ensure Swift 5.9+ is installed
2. Run `swift package update`
3. Clean build: `rm -rf .build && npm run build`

#### MCP Connection Issues

**Server not starting**:
1. Check Node.js version: `node --version` (requires 18+)
2. Verify dependencies: `npm install`
3. Check port availability
4. Review MCP CLI configuration

### Debug Mode

Enable debug logging for troubleshooting:

```bash
export DEBUG=mcp-location:*
npm run dev
```

This will provide detailed logs about:
- MCP server startup
- Location service interactions
- Error details
- Performance metrics

## Security

### Data Privacy

- **Local Processing**: All location data is processed locally on your device
- **No External Transmission**: No location data is sent to external servers
- **User Control**: Location access is fully user-controlled
- **Ephemeral Data**: Location data is not stored permanently

### Security Features

- Input validation for all location requests
- Secure stdio communication
- Permission verification
- Error message sanitization
- No logging of sensitive location data

### Best Practices

1. **Review Permissions**: Regularly check location permissions in System Preferences
2. **Use Appropriate Timeout**: Set reasonable timeout values for your use case
3. **Monitor Usage**: Be aware of when location services are active
4. **Keep Updated**: Regularly update to the latest version for security patches

## Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/new-feature`
3. Make your changes
4. Add tests for new functionality
5. Run the test suite: `npm test`
6. Commit changes: `git commit -m "feat: add new feature"`
7. Push to branch: `git push origin feature/new-feature`
8. Create a Pull Request

## License

MIT License

```
MIT License

Copyright (c) 2024 MCP Location Server

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Support

For issues and questions:
1. Check the troubleshooting section above
2. Search existing issues on GitHub
3. Create a new issue with detailed information
4. Include logs and error messages

## Changelog

### v1.0.0
- Initial release
- Basic location services
- MCP server integration
- CoreLocation precision
- Comprehensive documentation

---

This documentation provides complete information for installing, configuring, and using the MCP Location Server. For the latest updates and features, please check the repository.