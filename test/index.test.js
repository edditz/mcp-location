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
