# MCP Location Server 设计文档

**日期:** 2026-04-11
**作者:** Claude
**状态:** 待评审

## 概述

开发一个 MCP (Model Context Protocol) 服务器，允许 MCP 客户端（如 Claude Code）获取当前设备的地理位置（经纬度）。

## 目标平台

- **主要平台:** macOS
- **定位技术:** CoreLocation 框架
- **传输协议:** stdio (JSON-RPC 2.0)

## 架构设计

### 整体架构

```
┌─────────────┐   stdio   ┌──────────────────┐  child_process  ┌──────────────────┐
│  MCP Client │◄────────►│  Node.js MCP      │◄───────────────►│  Swift CLI       │
│ (Claude等)   │  JSON-RPC │  Server (TypeScript)│    stdout       │  (CoreLocation)  │
└─────────────┘           └──────────────────┘                 └──────────────────┘
```

### 组件分解

#### 1. Swift CLI (`swift/LocationTool/`)

**职责:** 调用 CoreLocation 获取设备位置，输出结构化 JSON。

**输入:**
- 可选超时参数（环境变量或命令行参数）

**输出格式:**

成功时:
```json
{
  "latitude": 39.9042,
  "longitude": 116.4074,
  "accuracy": 65.0,
  "timestamp": "2026-04-11T19:30:00+08:00"
}
```

权限被拒绝:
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

其他错误:
```json
{
  "error": "timeout",
  "message": "定位请求超时"
}
```

**关键实现要点:**
- 使用 `CLLocationManager` 请求位置
- 运行 `RunLoop` 等待异步回调
- 处理 `CLAuthorizationStatus` 各种状态
- 实现超时机制（默认 30 秒）

#### 2. Node.js MCP Server (`src/`)

**职责:** 实现 MCP 协议，调用 Swift CLI，返回格式化结果。

**技术栈:**
- `@modelcontextprotocol/sdk` - 官方 MCP SDK
- TypeScript
- `child_process` - 调用 Swift CLI

**MCP Tool 定义:**

```typescript
{
  name: "get_current_location",
  description: "获取当前设备的地理位置（经纬度）",
  inputSchema: {
    type: "object",
    properties: {
      timeout: {
        type: "number",
        description: "定位超时时间（秒），默认 30",
        default: 30
      }
    }
  }
}
```

**返回格式:**

```json
{
  "content": [
    {
      "type": "text",
      "text": "{\"latitude\":39.9042,\"longitude\":116.4074,\"accuracy\":65.0,\"timestamp\":\"2026-04-11T19:30:00+08:00\"}"
    }
  ]
}
```

## 项目结构

```
mcp-location/
├── src/
│   └── index.ts              # MCP Server 主入口
├── swift/
│   └── LocationTool/
│       ├── Package.swift
│       └── Sources/
│           └── main.swift    # CoreLocation CLI
├── package.json
├── tsconfig.json
├── README.md
└── docs/
    └── superpowers/specs/
        └── 2026-04-11-mcp-location-design.md
```

## 授权流程

### 时机
首次调用 `get_current_location` 时触发。

### 流程
1. Swift CLI 创建 `CLLocationManager`
2. 调用 `requestWhenInUseAuthorization()`
3. macOS 弹出系统对话框：「终端 想要访问您的位置」
4. 用户选择「允许」或「拒绝」
5. 系统缓存授权结果

### 授权状态处理

| 状态 | 行为 |
|------|------|
| `notDetermined` | 请求授权，等待用户决定 |
| `authorizedWhenInUse` | 正常获取位置 |
| `denied` | 返回授权拒绝错误 |
| `restricted` | 返回限制错误 |

**注意:** 授权授予给终端应用（Terminal.app / iTerm2），而非 Swift 二进制。更换终端需重新授权。

## 错误处理

| 场景 | Swift CLI 输出 | MCP Server 返回 |
|------|----------------|-----------------|
| 权限被拒绝 | `{"error":"location_access_denied",...}` | 结构化错误 JSON |
| 定位超时 | `{"error":"timeout",...}` | 结构化错误 JSON |
| 服务不可用 | `{"error":"unavailable",...}` | 结构化错误 JSON |
| Swift 二进制未编译 | N/A | 编译提示 + 安装指南 |

## 构建与安装

### 构建步骤

```bash
# 1. 编译 Swift CLI
cd swift/LocationTool
swift build -c release
swift build --copy-to ./.build/release/location-tool

# 2. 安装 Node.js 依赖
npm install

# 3. 编译 TypeScript
npm run build
```

### MCP 客户端配置 (Claude Code CLI)

在 `~/.claude/settings.json` 的 `mcpServers` 部分添加:

```json
{
  "mcpServers": {
    "location": {
      "command": "node",
      "args": ["/path/to/mcp-location/dist/index.js"]
    }
  }
}
```

或通过绝对路径配置:

```json
{
  "mcpServers": {
    "location": {
      "command": "/Users/eddie/projects/mcp-location/dist/index.js",
      "args": []
    }
  }
}
```

## 依赖项

### Swift
- Swift 5.9+
- Foundation
- CoreLocation

### Node.js
- Node.js 18+
- `@modelcontextprotocol/sdk`
- TypeScript

## 安全考虑

1. **权限透明:** 用户首次调用时会看到系统授权提示
2. **隐私保护:** 位置数据仅在本地处理，不发送到外部服务
3. **用户控制:** 可在系统设置中随时撤销权限
4. **超时保护:** 防止无限等待定位

## 后续扩展（非本期）

- 支持持续监听位置变化（streaming）
- 反向地理编码（经纬度 → 地址）
- Linux 平台支持（通过其他定位方式）
