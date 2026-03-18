# XONOVO Wallet 架构文档

## 1. 总体架构
```text
Flutter UI (features/*)
    |
SDK Client Layer (novovm_wallet_sdk package)
    |
MethodChannel: com.novovm.wallet/sdk
    |
Plugin Native Bridge (packages/novovm_wallet_sdk/android+ios)
    |
NOVOVM Wallet SDK (D:\WEB3_AI\novovm-wallet-sdk)
    |- TS SDK / Rust SDK / AOEM FFI
```

## 2. 代码分层
- `lib/app`：应用入口与路由壳层。
- `lib/core`：主题、常量、配置。
- `lib/features`：页面模块（home/dapp/settings）。
- `novovm_wallet_sdk`：独立 Flutter 插件包（path 依赖）。
- DApp 会话本地层：`LocalDappSessionVault`（`flutter_secure_storage`，origin 归一化后持久化）。
- DApp WebView 桥层（MVP）：`DappWebviewPage` 注入 `window.xonovoWallet`，通过 JS channel 把 `connect/sign_message/send_transaction` 请求转给 Flutter 授权链路。
- DApp 能力协商层：`get_capabilities` 返回 `protocol/bridgeVersion/methods/errors/permissions`，供 DApp 启动时做兼容判断。
- DApp 事件分发层：桥接支持 `on/off` 订阅，输出 `walletReady/accountChanged/chainChanged/capabilitiesChanged/walletError` 事件。
- DApp 状态快照同步层：WebView 运行期按定时轮询 + App 恢复前台触发快照对比，自动派发 `accountChanged/capabilitiesChanged` 差分事件。
- DApp WebView 导航策略层：`dapp_webview_navigation_policy.dart` 按同源规则拦截跨域/非常规 scheme 跳转；白名单跨域返回“需用户确认”决策。
- DApp 导航策略存储层：`LocalDappNavigationPolicyVault` 持久化跨域白名单 host，供 DApp Hub 动态配置并下发到 WebView。
- DApp 导航确认会话态：`DappWebviewPage` 维护会话内已确认 host 集合，支持“本次会话记住”减少重复弹窗。
- DApp 导航确认短期态：`LocalDappNavigationPolicyVault` 支持按 `sessionOrigin + host` 记录 TTL 记忆项，跨页面短期生效并自动过期，且支持 Hub 手动清空。
- DApp 导航确认观测与清理层：Hub 页面读取 `readRememberedCrossOriginApprovals` 展示 TTL 记忆列表，并支持按 `sessionOrigin + host` 单条删除、按 `origin` 一键清理；前台每 5 秒自动刷新，后台暂停，用于倒计时与过期回收展示。
- DApp 内置演示层：`Bridge Demo` 本地 HTML 页面复用同一桥接管线，便于离线验证方法调用、事件与错误码行为。
- DApp 自检层：内置 Demo 支持 `auto smoke`（`getCapabilities + connect`）快速验证桥接可用性并生成 `smoke.summary` 日志。
- DApp Bridge 错误语义层：统一返回 `error.code/message/data`（例如 `USER_REJECTED`、`INVALID_PARAMS`、`EXECUTION_FAILED`），供 DApp 端按错误码分流处理。
- DApp Bridge 错误 UI 策略层：`dapp_bridge_error.dart` 按错误码映射 `silent/notify`，统一钱包内提示行为。
- DApp 授权请求层：`DappAuthorizationRequest` + 页面弹窗审批（来源校验、风险提示、同意/拒绝）。
- DApp 授权策略层：`LocalDappAuthorizationPolicyVault`（按 `origin + type` 记忆 `ask/allow/deny`，支持 `10分钟 TTL` 与永久策略）。
- DApp 授权执行层：`DappHubPage` 在授权通过后执行真实动作：
  - `sign_message` -> signer 实签
  - `send_transaction` -> `walletTransferWithSigner`
- DApp 授权回调层：`DappHubPage.onAuthorizationResolved` 把结构化结果回传给上层（后续可对接 WebView/WalletConnect 桥）。
- DApp 限额闸门层（MVP）：对 `send_transaction` 的“记忆同意”自动放行增加金额上限控制，超限强制人工确认。
- DApp 回调桥层：`DappCallbackBridge` + `InMemoryDappCallbackBridge`，统一输出 `authorization_resolved` 事件流与最近事件缓存。
- DApp 回调 outbox 层：`LocalDappCallbackOutboxVault` 持久化待投递事件，供后续 WebView/WalletConnect connector 拉取与确认投递。
- DApp 回调 connector 层：`DappCallbackConnector` + `DappCallbackOutboxDispatcher`，负责 outbox 批量投递与 ACK 落库。
- DApp 回调 native connector：`MethodChannelDappCallbackConnector` 通过 `com.xonovo.wallet/dapp_callback` 把授权结果投递到 App 原生层。
- DApp 失败治理层：dispatcher 维护 `retryCount`，超过阈值后将事件标记为 `deadLettered`，避免无限重试阻塞。
- DApp 投递触发策略：`method_channel/native` 模式在启动与授权完成后自动投递；`memory` 模式默认手动触发。

## 3. SDK 集成策略
- 统一接口：`NovovmWalletSdk`
  - `healthCheck()`
  - `getSurfaceMap()`
  - `submitTransfer(...)`
- 当前实现：`PlatformNovovmWalletSdk`（来自插件包）
  - `endpoint` 配置存在时，优先走 JSON-RPC (HTTP)。
  - 未配置 endpoint 时，通过 `MethodChannel` 调用插件 native。
  - 转账流程由 `walletTransferWithSigner` 统一编排（build/sign/submit/status）。
  - 钱包页与 DApp 授权页复用同一 signer 策略与转账编排链路。
  - 插件 native 已支持 `aoemSignDigest/aoemVerifyDigest` 开发兼容实现（非生产密码实现）。
- 后续实现：
  - 插件 native 层接入真实 `novovm-wallet-sdk` 执行器。
  - 将签名、交易、状态跟踪逐步迁移到 SDK 调用链。

## 4. 配置与环境
- 默认 SDK 根路径：`D:\WEB3_AI\novovm-wallet-sdk`
- 可覆盖：`--dart-define NOVOVM_SDK_ROOT=<path>`
- DApp 回调连接器模式：`--dart-define NOVOVM_DAPP_CALLBACK_CONNECTOR=memory|method_channel|native`（默认 `memory`）。
- 支持域：`novovm_mainnet`, `evm_plugin`
- 应用标识：
  - Android `applicationId / namespace`: `com.xonovo.wallet`
  - iOS `PRODUCT_BUNDLE_IDENTIFIER`: `com.xonovo.wallet`

## 5. 安全边界
- Flutter 层不持久化明文私钥（目标约束）。
- 签名能力走 SDK/secure module，不直接在 UI 层实现。
- 当前已实现转账签名前风险确认弹窗（Domain/Chain/Asset/Amount/From/To + signer 策略与算法）。
- 当前已引入本地密钥材料存储：`flutter_secure_storage`（pseudo signer 阶段）。
- 当前已引入本地账户存储：`LocalWalletAccountVault`（助记词/私钥 MVP）。
- 当前账户派生基线：`BIP39 + BIP32`，默认路径 `m/44'/60'/0'/0/0`（EVM address）。
- 当前已引入账户与签名器自动绑定：`AccountSignerBinding`（账户私钥自动同步到 `LocalSignerVault`）。
- 当前设置页可展示绑定状态并支持手动重绑（用于修复历史密钥或切换账户后的不一致）。
- 当前钱包页转账入口增加绑定闸门：检测到不一致时先执行“一键重绑并继续”确认。
- 当前钱包页提供常驻提醒卡：未绑定时可直接“立即重绑”。
- 当前已引入敏感操作会话解锁闸门：可在设置页启用本地口令，并支持“优先生物识别（失败回退口令）”；连续口令失败会触发临时锁定，且阈值与时长可配置，转账签名与 DApp 授权执行前需先解锁。
- 当前已接入 `MethodChannelAoemBridge`，默认 `AOEM-first`，失败降级 `local_fallback`。
- 当前启动链路：`FfiAoemLiteBridge(可用时) -> MethodChannelAoemBridge -> local_fallback`。
- 当前 AOEM FFI Lite 真实签名路径是 `mldsa_sign_v1`，`AOEM only` 模式需配合 `algorithm=mldsa`。
- 当前 DApp 会话为本地授权记录（连接/断开），后续可替换为 WalletConnect/内置 WebView 会话源。
- 当前 DApp 授权通过后会先做账户-签名器一致性闸门，再执行签名或转账，执行结果回填 UI。
- 当前 Android/iOS 主工程已提供 `dapp_callback` 原生通道最小处理器（stub），用于后续接入真实 WebView/WalletConnect 回调桥。
- 当前提供 Android 发布脚本 `scripts/release_android_aab.ps1`：从 `android/key.properties` 读取签名并输出 release AAB。
- 当前提供 iOS 发布脚本 `scripts/release_ios_ipa.sh`：在 macOS 通过 `xcodebuild archive/export` 输出签名 IPA。
- 当前提供 CI 工作流：`flutter-ci`（静态检查+测试）、`android-release-aab`（签名 AAB）、`ios-build-unsigned`（iOS 编译验证）。

## 6. 测试策略
- 单元测试：SDK adapter 参数映射、状态转换。
- Widget 测试：主页渲染、状态卡片展示。
- 集成测试：真实设备上调用 native bridge（后续接入）。
