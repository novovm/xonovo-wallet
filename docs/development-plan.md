# XONOVO Wallet 开发计划

## 1. 时间基线
- 起始日期：2026-03-18
- 目标：12 周完成可上线候选版本（RC）

## 2. 里程碑
1. M0 骨架完成（2026-03-18 ~ 2026-03-22）
   - Flutter 工程与三栏导航
   - SDK MethodChannel 骨架
   - 设计/功能/架构/计划文档
2. M1 钱包 MVP（2026-03-23 ~ 2026-04-19）
   - 账户导入/创建
   - 余额查询、资产列表
   - 转账主流程（build/sign/submit/track）
3. M2 DApp 连接能力（2026-04-20 ~ 2026-05-10）
   - DApp 连接协议
   - 授权签名弹窗
   - 会话管理与断连恢复
4. M3 安全与稳定性（2026-05-11 ~ 2026-05-31）
   - 生物识别 + 本地加密存储
   - 风险提示与签名前校验
   - 关键流程异常回退
5. M4 RC 冻结与上线准备（2026-06-01 ~ 2026-06-14）
   - 全链路回归测试
   - 性能优化与崩溃率收敛
   - 上架材料与发布流程

## 2.1 当前进展（2026-03-18）
- 已提前完成：转账签名前风险确认弹窗（原计划属于 M3 的“风险提示与签名前校验”子项）。
- 已开始落地：账户创建/导入 MVP（助记词/私钥，原计划属于 M1“账户导入/创建”子项）。
- 已升级账户派生基线：`BIP39 + BIP32 (m/44'/60'/0'/0/0)`，并完成向量测试。
- 已开始落地：DApp 会话 MVP（连接/断开/本地持久化，原计划属于 M2“会话管理与断连恢复”子项）。
- 已开始落地：DApp 授权 MVP（同意/拒绝、来源校验、风险提示，原计划属于 M2“签名请求弹窗与授权策略”子项）。
- 已补齐：DApp 授权策略记忆（按 origin+请求类型自动同意/拒绝，支持仅本次/10分钟/永久，可按会话清理）。
- 已补齐：DApp 授权后的真实执行链路：
  - `sign_message` 同意后执行真实 signer 签名并回填签名结果。
  - `send_transaction` 同意后执行 `walletTransferWithSigner` 并回填交易提交结果。
- 已补齐：DApp 授权执行测试（Widget）覆盖 `sign_message` 与 `send_transaction` 同意路径。
- 已补齐：DApp 授权回调通道（`onAuthorizationResolved`）用于把结构化授权结果回传上层。
- 已补齐：DApp 授权限额闸门（MVP）：`send_transaction` 的记忆同意仅在小额范围自动放行，超限强制人工确认。
- 已补齐：DApp 回调 Bridge（`authorization_resolved` 事件流 + 最近事件缓存）及页面回调日志展示。
- 已补齐：DApp 回调 outbox（本地持久化待投递队列 + 投递确认标记），为 WebView/WalletConnect 回传做准备。
- 已补齐：DApp 回调 connector 适配层（投递接口 + outbox dispatcher + 页面一键投递）。
- 已补齐：DApp 投递失败治理（重试计数 + 死信队列标记）。
- 已补齐：DApp 回调 MethodChannel connector（可切换 `memory/native`）与 Android/iOS 原生通道 stub。
- 已补齐：敏感操作会话解锁（MVP），支持本地口令保护 + 生物识别优先（失败回退口令）用于转账签名与 DApp 授权执行，并增加连续失败临时锁定机制（阈值/时长可配置）。
- 已补齐：界面视觉统一第一轮（Wallet / Settings / DApp Hub 同步接入 AppTheme 视觉规范，间距/卡片/预警色统一，首轮样式重构完成）。
- 已补齐：iOS 发布脚本骨架（Archive + Export IPA）与发布文档，用于 Mac 环境真机签名导出。
- 已补齐：Android 发布脚本骨架（AAB 打包 + 归档）与发布文档。
- 已补齐：发布预检聚合脚本（Analyze/Test/Debug 包自检 + 可选生产签名 AAB）用于统一发布前流程。
- 已补齐：Android Release 验证打包（apk/aab 均已构建通过），当前产物使用 debug 签名兜底，已归档到 `build/releases/android/xonovo-wallet-20260319_012327.{apk,aab}`。
- 已补齐：App Store Connect 上架检查清单文档。
- 已补齐：GitHub Actions CI/CD 骨架（Flutter CI、Android AAB 发布、iOS 无签名编译验证）。
- 已补齐：DApp/WebView 文案完整性补齐（新增 `test/core/i18n/i18n_key_coverage_test.dart`，统一补齐缺失 `AppStrings` key，防止中文/英文回归）。
- 已补齐：DApp 回调自动投递策略（`method_channel/native` 模式自动投递，`memory` 模式保留手动调试）。
- 已补齐：应用标识统一（Android `applicationId=com.xonovo.wallet`，iOS `PRODUCT_BUNDLE_IDENTIFIER=com.xonovo.wallet`）与应用展示名 `XONOVO Wallet`。
- 已补齐：界面第一轮视觉收口（Wallet/DApp/Settings 统一头部与卡片信息流；新增通用 UI 组件 `XonovoSectionHeader/SectionCard/StatusChip`，用于后续模块化精修）。
- 已补齐：Windows D 盘构建缓存脚本（`scripts/flutter_d_build.ps1`），默认把 `PUB_CACHE/GRADLE/TEMP` 放到 `D:\WEB3_AI\.xonovo-cache`。
- 已补齐：DApp WebView Bridge（MVP）：已连接会话可在钱包内打开，页面可通过 `window.xonovoWallet` 发起 `connect/sign_message/send_transaction` 到现有授权执行链路。
- 已补齐：DApp Bridge 标准错误码语义（`error.code/message/data`）与文档，可按 `USER_REJECTED/INVALID_PARAMS/EXECUTION_FAILED` 等错误码稳定处理前端分支。
- 已补齐：钱包内 WebView Bridge 错误码 UI 策略映射（静默/提示分级），并新增映射单测。
- 已补齐：DApp Bridge 能力协商接口（`get_capabilities`）与能力清单（方法/错误码/权限）单测。
- 已补齐：DApp Bridge 事件订阅（`on/off`）与事件语义（`walletReady/accountChanged/chainChanged/capabilitiesChanged/walletError`）及单测。
- 已补齐：DApp Bridge 运行期状态同步（轮询 + 前台恢复刷新），地址/能力变化自动派发 `accountChanged/capabilitiesChanged`。
- 已补齐：内置 Bridge Demo 本地演示页（DApp Hub 一键打开），用于离线验证桥接方法调用与事件日志。
- 已补齐：内置 Bridge Demo 自动自检入口（自动执行 `getCapabilities + connect` 烟测并输出摘要日志）。
- 已补齐：WebView 同源导航闸门（白名单跨域需用户确认；非白名单与非常规 scheme 拦截）。
- 已补齐：DApp Hub 白名单持久化配置（跨域白名单 host 可编辑、保存、恢复默认）。
- 已补齐：白名单跨域确认“本次会话记住该域名”（会话内免重复确认，不落盘）。
- 已补齐：白名单跨域确认“10分钟内记住该域名”（短期持久化，跨页面生效，到期自动失效）。
- 已补齐：DApp Hub 手动清理跨域确认记忆入口（一键清除短期记忆，立即恢复人工确认）。
- 已补齐：DApp Hub 跨域记忆列表与单条删除（可见可控，便于调试与风控回退）。
- 已补齐：跨域记忆列表自动刷新（前台5秒/后台暂停）与到期自动消失，倒计时展示更准确。
- 已补齐：跨域记忆来源分组与“一键清理该来源”，便于快速回退特定 DApp 的导航记忆。

## 3. 交付清单
- 可运行 Android/iOS 安装包（内测渠道）。
- 接入真实 `novovm-wallet-sdk` 的签名与转账能力。
- DApp 授权、交易状态跟踪、问题诊断日志。
- 技术文档与运维手册。

## 4. 风险与缓解
- 风险：SDK 接口变更频繁。
  - 缓解：在 `novovm_wallet_sdk` 插件包保持稳定 adapter，统一做版本隔离。
- 风险：多平台原生桥行为不一致。
  - 缓解：定义标准返回结构并做集成测试。
- 风险：安全策略不足导致签名误操作。
  - 缓解：默认开启签名前二次确认与策略检查。
