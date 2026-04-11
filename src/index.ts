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
  return new Promise((resolve) => {
    const toolPath = join(__dirname, '../bin/location-tool');

    let childProcess: ChildProcess;
    let stdout = '';
    let stderr = '';
    let timedOut = false;

    // 设置超时定时器
    const timeoutTimer = setTimeout(() => {
      timedOut = true;
      childProcess?.kill('SIGTERM');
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
      childProcess = spawn(toolPath, [], {
        env: {
          ...process.env,
          LOCATION_TIMEOUT: timeout.toString(),
        },
      });

      childProcess.stdout?.on('data', (data) => {
        stdout += data.toString();
      });

      childProcess.stderr?.on('data', (data) => {
        stderr += data.toString();
      });

      childProcess.on('close', (code) => {
        clearTimeout(timeoutTimer);

        if (timedOut) {return;}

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

      childProcess.on('error', (err) => {
        clearTimeout(timeoutTimer);
        if (timedOut) {return;}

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
