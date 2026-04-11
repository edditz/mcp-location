# MCP Location Server 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 构建一个 MCP 服务器，允许 Claude Code CLI 获取当前 macOS 设备的地理位置（经纬度）

**Architecture:** Swift CLI 调用 CoreLocation 获取位置 → Node.js MCP Server 通过 child_process 调用 Swift CLI → 通过 stdio 返回结构化 JSON 给 MCP 客户端

**Tech Stack:** Swift 5.9+ (CoreLocation), Node.js 18+, TypeScript, @modelcontextprotocol/sdk

---

## 文件结构

```
mcp-location/
├── src/
│   └── index.ts              # MCP Server 主入口
├── swift/
│   └── LocationTool/
│       ├── Package.swift     # Swift package 配置
│       └── Sources/
│           └── main.swift    # CoreLocation CLI
├── test/
│   └── index.test.ts         # MCP Server 测试
├── package.json              # Node.js 配置
├── tsconfig.json             # TypeScript 配置
├── README.md                 # 使用文档
└── build.sh                  # 构建脚本
```

---

## Task 1: 初始化项目基础文件

**Files:**
- Create: `package.json`
- Create: `tsconfig.json`

- [ ] **Step 1: 创建 package.json**

```bash
cat > package.json << 'EOF'
{
  "name": "mcp-location",
  "version": "0.1.0",
  "description": "MCP server for getting current device location on macOS",
  "type": "module",
  "main": "dist/index.js",
  "bin": {
    "mcp-location": "dist/index.js"
  },
  "scripts": {
    "build": "tsc",
    "dev": "tsc --watch",
    "test": "node --test test/*.test.js",
    "prebuild": "bash build.sh"
  },
  "keywords": ["mcp", "location", "corelocation", "macos"],
  "author": "",
  "license": "MIT",
  "dependencies": {
    "@modelcontextprotocol/sdk": "^1.0.4"
  },
  "devDependencies": {
    "@types/node": "^22.10.2",
    "typescript": "^5.7.2"
  },
  "engines": {
    "node": ">=18.0.0"
  }
}
EOF
```

- [ ] **Step 2: 创建 tsconfig.json**

```bash
cat > tsconfig.json << 'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "Node16",
    "moduleResolution": "Node16",
    "outDir": "./dist",
    "rootDir": "./src",
    "strict": true,
    "esModuleInterop": true,
    "skipLibCheck": true,
    "forceConsistentCasingInFileNames": true,
    "resolveJsonModule": true,
    "declaration": true
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
}
EOF
```

- [ ] **Step 3: 提交基础配置**

```bash
git add package.json tsconfig.json
git commit -m "chore: initialize project with package.json and tsconfig.json"
```

---

## Task 2: 创建 Swift CLI - Package 配置

**Files:**
- Create: `swift/LocationTool/Package.swift`

- [ ] **Step 1: 创建 Swift Package.swift**

```bash
mkdir -p swift/LocationTool/Sources
cat > swift/LocationTool/Package.swift << 'EOF'
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LocationTool",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "LocationTool",
            dependencies: []
        )
    ]
)
EOF
```

- [ ] **Step 2: 提交 Package.swift**

```bash
git add swift/LocationTool/Package.swift
git commit -m "feat: add Swift package manifest for LocationTool"
```

---

## Task 3: 实现 Swift CLI - CoreLocation 集成

**Files:**
- Create: `swift/LocationTool/Sources/main.swift`

- [ ] **Step 1: 实现 Swift CLI 主逻辑**

```bash
cat > swift/LocationTool/Sources/main.swift << 'EOF'
import Foundation
import CoreLocation

// 位置结果结构
struct LocationResult: Codable {
    let latitude: Double?
    let longitude: Double?
    let accuracy: Double?
    let timestamp: String?
    let error: String?
    let message: String?

    static func success(latitude: Double, longitude: Double, accuracy: Double) -> LocationResult {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return LocationResult(
            latitude: latitude,
            longitude: longitude,
            accuracy: accuracy,
            timestamp: formatter.string(from: Date()),
            error: nil,
            message: nil
        )
    }

    static func denied() -> LocationResult {
        return LocationResult(
            latitude: nil,
            longitude: nil,
            accuracy: nil,
            timestamp: nil,
            error: "location_access_denied",
            message: "位置权限被拒绝。请在 系统设置 → 隐私与安全 → 定位服务 中开启权限"
        )
    }

    static func timeout() -> LocationResult {
        return LocationResult(
            latitude: nil,
            longitude: nil,
            accuracy: nil,
            timestamp: nil,
            error: "timeout",
            message: "定位请求超时"
        )
    }

    static func unavailable(_ message: String) -> LocationResult {
        return LocationResult(
            latitude: nil,
            longitude: nil,
            accuracy: nil,
            timestamp: nil,
            error: "unavailable",
            message: message
        )
    }
}

// 位置管理器
class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager: CLLocationManager
    private var completionHandler: ((LocationResult) -> Void)?
    private var timeoutTimer: DispatchSourceProtocol?
    private let timeout: TimeInterval

    init(timeout: TimeInterval = 30) {
        self.manager = CLLocationManager()
        self.timeout = timeout
        super.init()

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.pausesLocationUpdatesAutomatically = false
    }

    func fetchLocation(completion: @escaping (LocationResult) -> Void) {
        self.completionHandler = completion

        // 设置超时
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + timeout)
        timer.setEventHandler { [weak self] in
            self?.handleTimeout()
        }
        self.timeoutTimer = timer
        timer.resume()

        // 检查授权状态
        let status = manager.authorizationStatus

        switch status {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            cleanup()
            completionHandler?(.denied())
        @unknown default:
            cleanup()
            completionHandler?(.unavailable("未知的位置授权状态"))
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.first else {
            cleanup()
            completionHandler?(.unavailable("无法获取位置数据"))
            return
        }

        cleanup()
        completionHandler?(.success(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            accuracy: location.horizontalAccuracy
        ))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let cleError = error as? CLError

        switch cleError?.code {
        case .denied:
            cleanup()
            completionHandler?(.denied())
        case .locationUnknown:
            // 忽略，等待下次更新
            break
        default:
            cleanup()
            completionHandler?(.unavailable(error.localizedDescription))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus

        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            cleanup()
            completionHandler?(.denied())
        case .notDetermined:
            break // 等待用户响应
        @unknown default:
            cleanup()
            completionHandler?(.unavailable("未知的位置授权状态"))
        }
    }

    private func handleTimeout() {
        cleanup()
        completionHandler?(.timeout())
    }

    private func cleanup() {
        timeoutTimer?.cancel()
        timeoutTimer = nil
        manager.stopUpdatingLocation()
    }
}

// 从环境变量读取超时时间
let timeoutValue = ProcessInfo.processInfo.environment["LOCATION_TIMEOUT"]
let timeout = TimeInterval(timeoutValue) ?? 30

let locationManager = LocationManager(timeout: timeout)

// 使用信号量阻塞等待异步结果
let semaphore = DispatchSemaphore(value: 0)
var finalResult: LocationResult?

locationManager.fetchLocation { result in
    finalResult = result
    semaphore.signal()
}

// 运行 RunLoop 处理异步事件
let runLoop = RunLoop.current
let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
    // 保持 RunLoop 活跃
}

// 等待结果（带超时保护）
let timeoutResult = semaphore.wait(timeout: .now() + timeout + 1)

runLoop.run(until: Date())
timer.invalidate()

let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

do {
    let jsonData = try encoder.encode(finalResult ?? .timeout())
    if let jsonString = String(data: jsonData, encoding: .utf8) {
        print(jsonString)
    }
} catch {
    let errorResult = LocationResult.unavailable("JSON 编码失败: \(error.localizedDescription)")
    let jsonData = try? encoder.encode(errorResult)
    if let jsonString = String(data: jsonData ?? Data(), encoding: .utf8) {
        print(jsonString)
    }
}
EOF
```

- [ ] **Step 2: 提交 Swift CLI 实现**

```bash
git add swift/LocationTool/Sources/main.swift
git commit -m "feat: implement Swift CLI with CoreLocation integration"
```

---

## Task 4: 创建构建脚本

**Files:**
- Create: `build.sh`

- [ ] **Step 1: 创建构建脚本**

```bash
cat > build.sh << 'EOF'
#!/bin/bash
set -e

echo "Building Swift LocationTool..."

cd swift/LocationTool

# 检查 swift 是否可用
if ! command -v swift &> /dev/null; then
    echo "Error: Swift not found. Please install Swift from https://swift.org"
    exit 1
fi

# 构建 release 版本
swift build -c release

# 获取架构
ARCH=$(uname -m)
BUILD_PATH=".build/release/${ARCH}-apple-macosx/LocationTool"

if [ -f "$BUILD_PATH" ]; then
    mkdir -p ../../bin
    cp "$BUILD_PATH" ../../bin/location-tool"
    echo "Swift binary built: ../../bin/location-tool"
else
    echo "Warning: Expected binary not found at $BUILD_PATH"
    echo "Trying alternative path..."
    # Swift 6+ 可能使用不同的路径
    swift build -c release --copy-to ../../bin/
fi

cd ../..
EOF

chmod +x build.sh
```

- [ ] **Step 2: 测试构建脚本**

```bash
bash build.sh
```

预期输出: 看到 "Swift binary built: ../../bin/location-tool"

- [ ] **Step 3: 提交构建脚本**

```bash
git add build.sh
git commit -m "feat: add build script for Swift CLI"
```

---

## Task 5: 实现 MCP Server 主逻辑

**Files:**
- Create: `src/index.ts`

- [ ] **Step 1: 实现 MCP Server**

```bash
cat > src/index.ts << 'EOF'
import { Server } from '@modelcontextprotocol/sdk/server/index.js';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import {
  CallToolRequestSchema,
  ListToolsRequestSchema,
  Tool,
} from '@modelcontextprotocol/sdk/types.js';
import { spawn, ChildProcess } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

// 定位结果接口
interface LocationData {
  latitude: number | null;
  longitude: number | null;
  accuracy: number | null;
  timestamp: string | null;
  error?: string;
  message?: string;
}

// 调用 Swift CLI 获取位置
function getLocation(timeout: number = 30): Promise<LocationData> {
  return new Promise((resolve, reject) => {
    const toolPath = join(__dirname, '../bin/location-tool');

    let process: ChildProcess;
    let stdout = '';
    let stderr = '';
    let timedOut = false;

    // 设置超时定时器
    const timeoutTimer = setTimeout(() => {
      timedOut = true;
      process?.kill('SIGTERM');
      resolve({
        latitude: null,
        longitude: null,
        accuracy: null,
        timestamp: null,
        error: 'timeout',
        message: '定位请求超时',
      });
    }, (timeout + 5) * 1000); // Swift 内部超时 + 5秒缓冲

    try {
      process = spawn(toolPath, [], {
        env: {
          ...process.env,
          LOCATION_TIMEOUT: timeout.toString(),
        },
      });

      process.stdout?.on('data', (data) => {
        stdout += data.toString();
      });

      process.stderr?.on('data', (data) => {
        stderr += data.toString();
      });

      process.on('close', (code) => {
        clearTimeout(timeoutTimer);

        if (timedOut) return;

        if (code !== 0 && !stdout) {
          // 检查是否是 Swift 二进制不存在
          if (stderr.includes('not found') || code === 127) {
            resolve({
              latitude: null,
              longitude: null,
              accuracy: null,
              timestamp: null,
              error: 'binary_not_found',
              message: 'Swift binary not found. Please run: npm run prebuild',
            });
            return;
          }
        }

        try {
          const result = JSON.parse(stdout.trim());
          resolve(result);
        } catch {
          resolve({
            latitude: null,
            longitude: null,
            accuracy: null,
            timestamp: null,
            error: 'parse_error',
            message: `Failed to parse output: ${stdout}`,
          });
        }
      });

      process.on('error', (err) => {
        clearTimeout(timeoutTimer);
        if (timedOut) return;

        resolve({
          latitude: null,
          longitude: null,
          accuracy: null,
          timestamp: null,
          error: 'spawn_error',
          message: `Failed to execute location tool: ${err.message}`,
        });
      });
    } catch (err) {
      clearTimeout(timeoutTimer);
      resolve({
        latitude: null,
        longitude: null,
        accuracy: null,
        timestamp: null,
        error: 'unknown_error',
        message: err instanceof Error ? err.message : 'Unknown error',
      });
    }
  });
}

// MCP Tool 定义
const GET_LOCATION_TOOL: Tool = {
  name: 'get_current_location',
  description: '获取当前设备的地理位置（经纬度）',
  inputSchema: {
    type: 'object',
    properties: {
      timeout: {
        type: 'number',
        description: '定位超时时间（秒），默认 30',
        default: 30,
      },
    },
  },
};

// 创建 MCP Server
const server = new Server(
  {
    name: 'mcp-location',
    version: '0.1.0',
  },
  {
    capabilities: {
      tools: {},
    },
  }
);

// 注册 ListTools handler
server.setRequestHandler(ListToolsRequestSchema, async () => {
  return {
    tools: [GET_LOCATION_TOOL],
  };
});

// 注册 CallTool handler
server.setRequestHandler(CallToolRequestSchema, async (request) => {
  const { name, arguments: args } = request.params;

  if (name === 'get_current_location') {
    const timeout = typeof args?.timeout === 'number' ? args.timeout : 30;
    const location = await getLocation(timeout);

    // 格式化为 JSON 字符串返回
    const resultJson = JSON.stringify(location, null, 2);

    return {
      content: [
        {
          type: 'text',
          text: resultJson,
        },
      ],
    };
  }

  return {
    content: [
      {
        type: 'text',
        text: JSON.stringify({ error: 'Unknown tool' }),
      },
    ],
    isError: true,
  };
});

// 启动服务器
async function main() {
  const transport = new StdioServerTransport();
  await server.connect(transport);
  console.error('MCP Location Server running on stdio');
}

main().catch((err) => {
  console.error('Fatal error:', err);
  process.exit(1);
});
EOF
```

- [ ] **Step 2: 提交 MCP Server 实现**

```bash
git add src/index.ts
git commit -m "feat: implement MCP Server with location tool"
```

---

## Task 6: 编写测试

**Files:**
- Create: `test/index.test.ts`

- [ ] **Step 1: 创建测试文件**

```bash
cat > test/index.test.ts << 'EOF'
import { describe, it, mock } from 'node:test';
import assert from 'node:assert';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

describe('MCP Location Server', () => {
  const serverPath = join(__dirname, '../dist/index.js');

  it('should respond to initialize request', async () => {
    const server = spawn('node', [serverPath], {
      stdio: ['pipe', 'pipe', 'pipe'],
    });

    // 发送 initialize 请求
    const initRequest = JSON.stringify({
      jsonrpc: '2.0',
      id: 1,
      method: 'initialize',
      params: {
        protocolVersion: '2024-11-05',
        capabilities: {},
        clientInfo: {
          name: 'test-client',
          version: '1.0.0',
        },
      },
    });

    server.stdin?.write(initRequest + '\n');

    let response = '';
    const timeout = setTimeout(() => {
      server.kill();
      assert.fail('Timeout waiting for response');
    }, 5000);

    server.stdout?.on('data', (data) => {
      response += data.toString();
      try {
        const parsed = JSON.parse(response.trim());
        if (parsed.id === 1) {
          clearTimeout(timeout);
          server.kill();
          assert.equal(parsed.result?.protocolVersion, '2024-11-05');
        }
      } catch {
        // 继续等待完整响应
      }
    });

    await new Promise((resolve) => setTimeout(resolve, 1000));
  });

  it('should list available tools', async () => {
    const server = spawn('node', [serverPath], {
      stdio: ['pipe', 'pipe', 'pipe'],
    });

    // 先初始化
    server.stdin?.write(
      JSON.stringify({
        jsonrpc: '2.0',
        id: 1,
        method: 'initialize',
        params: {
          protocolVersion: '2024-11-05',
          capabilities: {},
          clientInfo: { name: 'test', version: '1.0' },
        },
      }) + '\n'
    );

    await new Promise((resolve) => setTimeout(resolve, 100));

    // 请求工具列表
    server.stdin?.write(
      JSON.stringify({
        jsonrpc: '2.0',
        id: 2,
        method: 'tools/list',
      }) + '\n'
    );

    let response = '';
    const timeout = setTimeout(() => {
      server.kill();
      assert.fail('Timeout waiting for tools/list response');
    }, 5000);

    server.stdout?.on('data', (data) => {
      response += data.toString();
      try {
        const lines = response.trim().split('\n');
        for (const line of lines) {
          const parsed = JSON.parse(line);
          if (parsed.id === 2) {
            clearTimeout(timeout);
            server.kill();
            assert.ok(Array.isArray(parsed.result?.tools));
            assert.equal(parsed.result.tools[0]?.name, 'get_current_location');
          }
        }
      } catch {
        // 继续等待
      }
    });

    await new Promise((resolve) => setTimeout(resolve, 1000));
  });
});
EOF
```

- [ ] **Step 2: 提交测试文件**

```bash
git add test/index.test.ts
git commit -m "test: add MCP Server tests"
```

---

## Task 7: 创建 README 文档

**Files:**
- Create: `README.md`

- [ ] **Step 1: 创建 README**

```bash
cat > README.md << 'EOF'
# MCP Location Server

一个 MCP (Model Context Protocol) 服务器，允许 Claude Code CLI 获取当前 macOS 设备的地理位置（经纬度）。

## 功能

- 📍 获取当前设备的经纬度坐标
- 🎯 基于 CoreLocation，精度可达 10-100 米
- 🔒 完全本地处理，不发送数据到外部服务
- ⚡️ stdio 传输，高效轻量

## 系统要求

- macOS 13.0+
- Swift 5.9+
- Node.js 18+

## 安装

### 1. 克隆仓库

```bash
cd /path/to/mcp-location
```

### 2. 安装依赖并构建

```bash
npm install
npm run build
```

这将自动：
- 编译 Swift CLI 到 `bin/location-tool`
- 编译 TypeScript 到 `dist/index.js`

### 3. 配置 Claude Code CLI

在 `~/.claude/settings.json` 中添加：

```json
{
  "mcpServers": {
    "location": {
      "command": "node",
      "args": ["/absolute/path/to/mcp-location/dist/index.js"]
    }
  }
}
```

或使用绝对路径直接调用编译后的 JS：

```json
{
  "mcpServers": {
    "location": {
      "command": "/absolute/path/to/mcp-location/dist/index.js",
      "args": []
    }
  }
}
```

## 使用

在 Claude Code CLI 中：

```
请帮我获取当前位置
```

或直接调用工具：

```
使用 get_current_location 工具获取位置
```

## 返回格式

成功时：

```json
{
  "latitude": 39.9042,
  "longitude": 116.4074,
  "accuracy": 65.0,
  "timestamp": "2026-04-11T19:30:00+08:00"
}
```

权限被拒绝时：

```json
{
  "latitude": null,
  "longitude": null,
  "accuracy": null,
  "timestamp": null,
  "error": "location_access_denied",
  "message": "位置权限被拒绝。请在 系统设置 → 隐私与安全 → 定位服务 中开启权限"
}
```

## 权限说明

首次调用时，macOS 会弹出系统对话框：

> "终端 想要访问您的位置"

点击「允许」后，服务器将获取位置信息。授权授予给终端应用（Terminal.app / iTerm2），可在系统设置中随时撤销。

## 开发

```bash
# 安装依赖
npm install

# 开发模式（监听文件变化）
npm run dev

# 运行测试
npm test

# 构建
npm run build
```

## 项目结构

```
mcp-location/
├── src/
│   └── index.ts              # MCP Server 主入口
├── swift/
│   └── LocationTool/
│       ├── Package.swift     # Swift package 配置
│       └── Sources/
│           └── main.swift    # CoreLocation CLI
├── test/
│   └── index.test.ts         # MCP Server 测试
├── bin/
│   └── location-tool         # 编译后的 Swift 二进制
├── dist/
│   └── index.js              # 编译后的 JavaScript
└── README.md
```

## 安全与隐私

- ✅ 位置数据仅在本地处理
- ✅ 不发送任何数据到外部服务
- ✅ 用户可在系统设置中随时撤销权限
- ✅ 请求超时保护，防止无限等待

## 故障排查

### Swift binary not found

如果看到错误 "Swift binary not found"，运行：

```bash
npm run prebuild
# 或
bash build.sh
```

### 权限被拒绝

前往 **系统设置 → 隐私与安全 → 定位服务**，确保终端应用有权限。

### 定位超时

增加超时时间（秒）：

```
get_current_location 工具，timeout 设置为 60
```

## 许可证

MIT
EOF
```

- [ ] **Step 2: 提交 README**

```bash
git add README.md
git commit -m "docs: add comprehensive README"
```

---

## Task 8: 更新设计文档状态

**Files:**
- Modify: `docs/superpowers/specs/2026-04-11-mcp-location-design.md`

- [ ] **Step 1: 更新设计文档状态**

```bash
sed -i '' 's/\*\*状态:\*\* 待评审/\*\*状态:\*\* 已实现/' docs/superpowers/specs/2026-04-11-mcp-location-design.md
```

或手动编辑，将第 5 行的 `**状态:** 待评审` 改为 `**状态:** 已实现`

- [ ] **Step 2: 提交状态更新**

```bash
git add docs/superpowers/specs/2026-04-11-mcp-location-design.md
git commit -m "docs: mark design spec as implemented"
```

---

## Task 9: 完整构建与测试

**Files:**
- None (integration task)

- [ ] **Step 1: 完整构建项目**

```bash
npm install
npm run build
```

预期输出:
- Swift 编译成功
- TypeScript 编译成功
- `bin/location-tool` 存在
- `dist/index.js` 存在

- [ ] **Step 2: 测试 Swift CLI**

```bash
./bin/location-tool
```

预期输出: JSON 格式的位置数据或权限错误

- [ ] **Step 3: 运行测试**

```bash
npm test
```

预期输出: 测试通过

- [ ] **Step 4: 最终提交**

```bash
git add -A
git commit -m "chore: final build artifacts and verification"
```

---

## 验证清单

完成后确认以下内容：

- [ ] `package.json` 和 `tsconfig.json` 正确配置
- [ ] Swift Package.swift 配置正确
- [ ] Swift CLI 可以独立运行并返回 JSON
- [ ] MCP Server 可以响应 `initialize` 请求
- [ ] MCP Server 可以响应 `tools/list` 请求
- [ ] `get_current_location` 工具存在且可调用
- [ ] 返回格式符合设计文档规范
- [ ] README 文档完整可用
- [ ] 构建脚本正确编译 Swift 二进制
- [ ] 所有测试通过

---

## 下一步

实现完成后，将 MCP 服务器添加到 `~/.claude/settings.json` 并在 Claude Code CLI 中测试。

在 Claude Code 中尝试：
```
请使用 get_current_location 工具获取我当前的位置
```

或：
```
我在哪里？请使用位置工具帮我定位
```
