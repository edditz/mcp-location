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
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';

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

// 清理临时目录
function cleanupTempDir(dir: string): void {
  rm(dir, { recursive: true, force: true }).catch(() => {});
}

// 调用 Swift CLI 获取位置（通过 .app 包启动以获取 macOS 定位授权）
function getLocation(timeout: number = 30): Promise<LocationData> {
  return new Promise((resolve) => {
    const appPath = join(__dirname, '../bin/LocationTool.app');

    let childProcess: ChildProcess;
    let timedOut = false;
    let tempDir = '';

    const timeoutTimer = setTimeout(() => {
      timedOut = true;
      childProcess?.kill('SIGTERM');
      if (tempDir) { cleanupTempDir(tempDir); }
      resolve({
        latitude: null,
        longitude: null,
        accuracy: null,
        timestamp: null,
        error: 'timeout',
        message: '定位请求超时',
      });
    }, (timeout + 10) * 1000); // Swift 内部超时 + 10秒缓冲（含 open 命令开销）

    (async () => {
      try {
        tempDir = await mkdtemp(join(tmpdir(), 'mcp-location-'));
        const stdoutFile = join(tempDir, 'stdout.txt');

        // 使用 open -W 启动 .app 包，macOS 会正确处理定位授权
        // --stdout 将输出重定向到临时文件
        // --args 传递超时参数（open 不传递环境变量）
        childProcess = spawn('open', [
          '-W',
          appPath,
          '--stdout', stdoutFile,
          '--args', timeout.toString(),
        ]);

        childProcess.on('close', async () => {
          clearTimeout(timeoutTimer);

          if (timedOut) { return; }

          try {
            const output = await readFile(stdoutFile, 'utf-8');
            const result = JSON.parse(output.trim());
            resolve(result);
          } catch {
            resolve({
              latitude: null,
              longitude: null,
              accuracy: null,
              timestamp: null,
              error: 'parse_error',
              message: 'Failed to parse location output',
            });
          } finally {
            cleanupTempDir(tempDir);
          }
        });

        childProcess.on('error', (err) => {
          clearTimeout(timeoutTimer);
          if (timedOut) { return; }
          if (tempDir) { cleanupTempDir(tempDir); }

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
        if (tempDir) { cleanupTempDir(tempDir); }
        resolve({
          latitude: null,
          longitude: null,
          accuracy: null,
          timestamp: null,
          error: 'unknown_error',
          message: err instanceof Error ? err.message : 'Unknown error',
        });
      }
    })();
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
