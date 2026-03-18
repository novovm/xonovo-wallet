# DApp WebView Bridge（MVP）

钱包内置 WebView 页面会自动注入：

- `window.xonovoWallet.connect(params?)`
- `window.xonovoWallet.getCapabilities(params?)`
- `window.xonovoWallet.capabilities(params?)`（别名）
- `window.xonovoWallet.signMessage({ message })`
- `window.xonovoWallet.sendTransaction({ to, amount, domain?, chain?, standard?, assetId?, memo? })`
- 通用：`window.xonovoWallet.request(method, params)`
- 事件订阅：
  - `window.xonovoWallet.on(eventName, handler)`
  - `window.xonovoWallet.off(eventName, handler)`

## 返回机制

每次调用返回 Promise。

- 成功：`resolve(result)`
- 失败/拒绝：`reject(error)`

失败对象统一结构：

- `error.code`
- `error.message`
- `error.data`（可选，附加上下文）

底层通过事件回传：

- 事件名：`xonovo_wallet_response`
- 载荷字段：
  - `id`
  - `ok`
  - `result`（成功时）
  - `error`（失败时）

## 标准错误码（MVP）

- `INVALID_ORIGIN`: 页面 origin 非法
- `SESSION_NOT_FOUND`: 未找到已连接会话
- `UNSUPPORTED_METHOD`: 不支持的请求方法
- `INVALID_PARAMS`: 请求参数不完整或格式错误
- `PERMISSION_DENIED`: 会话权限不允许该请求类型
- `AUTH_FLOW_ABORTED`: 授权流程被中断
- `USER_REJECTED`: 用户拒绝授权
- `EXECUTION_FAILED`: 已同意但执行失败（例如签名/发送失败）
- `BRIDGE_INVALID_PAYLOAD`: JS -> Flutter 桥消息不是合法 JSON 对象
- `BRIDGE_HANDLER_EXCEPTION`: Flutter 侧处理桥消息异常
- `UNKNOWN_ERROR`: 未分类错误

## 前端处理建议

- `USER_REJECTED`：静默处理，不建议弹出系统级错误提示。
- `INVALID_PARAMS` / `UNSUPPORTED_METHOD`：提示开发接入参数或方法名问题。
- `SESSION_NOT_FOUND` / `PERMISSION_DENIED`：提示用户先连接会话或开启权限。
- `EXECUTION_FAILED`：提示“可重试”，并展示失败明细。

## 事件模型（MVP）

事件名：

- `walletReady`：桥接初始化完成
- `accountChanged`：账户地址变更/可用（含运行期自动同步）
- `chainChanged`：链上下文变更（当前来自 send_transaction 请求链）
- `capabilitiesChanged`：能力清单更新（含运行期自动同步）
- `walletError`：钱包侧错误事件

钱包在 WebView 运行期间会做两类状态同步：
- 定时轮询（默认每 4 秒）读取当前会话账户与能力快照。
- App 从后台恢复到前台时立即刷新一次。

当检测到地址或能力清单变更时，会自动派发 `accountChanged`/`capabilitiesChanged`。

示例：

```javascript
const unsubscribeError = window.xonovoWallet.on('walletError', (event) => {
  console.warn('walletError', event.code, event.message);
});

const unsubscribeAccount = window.xonovoWallet.on('accountChanged', (event) => {
  console.log('accountChanged', event.address);
});

// 适当时机取消监听
unsubscribeError();
unsubscribeAccount();
```

## 示例

```javascript
async function demo(walletAddress) {
  try {
    const capabilities = await window.xonovoWallet.getCapabilities();
    console.log('capabilities', capabilities);

    const connected = await window.xonovoWallet.connect();
    console.log('connected', connected);

    const signResult = await window.xonovoWallet.signMessage({
      message: 'Sign in to XONOVO DApp',
    });
    console.log('signResult', signResult);

    const txResult = await window.xonovoWallet.sendTransaction({
      to: walletAddress,
      amount: '0.01',
      domain: 'evm_plugin',
      chain: '1',
      standard: 'native',
      assetId: 'NOVO',
    });
    console.log('txResult', txResult);
  } catch (error) {
    console.error('wallet error', error.code, error.message, error.data);
    if (error.code === 'USER_REJECTED') {
      // 用户拒绝，按业务提示即可
    }
  }
}
```

## 内置 Bridge Demo（钱包内）

`DApp Hub -> 推荐入口 -> 打开内置 Bridge Demo` 可直接进入本地演示页：

- 不依赖外部网站，可离线验证桥接注入与事件模型。
- 提供按钮直接触发 `connect/getCapabilities/signMessage/sendTransaction`。
- 页面会实时打印 `walletReady/accountChanged/capabilitiesChanged/walletError` 日志。
- 提供 `run smoke`，自动执行 `getCapabilities + connect` 并输出 `smoke.summary`。
- 也可通过 `DApp Hub -> 打开并自动自检` 启动后自动执行同一烟测流程。

## 当前约束（MVP）

- 仅处理已连接会话的 origin，请先在 DApp Hub 完成连接。
- `send_transaction` 仍走现有授权策略与风险确认链路。
- 会话权限（Sign/SendTx）与记忆策略继续生效。
- 建议先调用 `getCapabilities` 再选择可用方法与错误处理策略。
- WebView 默认启用同源导航闸门：仅允许会话 origin 内跳转。
- 对白名单域名的跨域跳转会弹出用户确认；未在白名单或非常规 scheme（如 `javascript:`）会直接拦截。
- 白名单 host 可在 DApp Hub 里配置并持久化（支持每行 host，或直接粘贴 URL 自动提取 host）。
- 跨域确认弹窗支持“本次会话记住该域名”，同一 WebView 会话内再次跳转可免重复确认（不落盘）。
- 跨域确认弹窗支持“10分钟内记住该域名”，可短期持久化并跨页面生效（到期自动失效）。
- DApp Hub 提供“清除跨域记忆”按钮，可手动清空短期记忆并恢复逐次确认。
- DApp Hub 会显示当前跨域记忆列表（host/origin/剩余时间），并支持单条删除。
- 记忆列表在 Hub 页面前台每 5 秒自动刷新，后台暂停；过期项会自动从列表移除。
- 记忆列表按来源 `origin` 分组展示，可“一键清理该来源”或逐条删除单个 host。
