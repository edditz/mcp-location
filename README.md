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
