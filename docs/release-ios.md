# iOS 发布指南（IPA）

## 1. 目标
- 在 macOS 上一条命令完成：
  - Flutter Release 产物准备
  - Xcode Archive
  - 导出签名 IPA

## 2. 前置条件
- macOS（安装 Xcode + Command Line Tools）。
- Flutter 环境可用（建议与项目当前版本一致）。
- 已登录有效 Apple Developer 账号。
- Runner target 可被自动签名（或账号有权限自动创建/更新 Provisioning Profile）。

## 3. 脚本位置
- [release_ios_ipa.sh](D:/WEB3_AI/xonovo-wallet/scripts/release_ios_ipa.sh)

## 4. 常用命令
在项目根目录执行：

```bash
chmod +x ./scripts/release_ios_ipa.sh
./scripts/release_ios_ipa.sh \
  --team-id ABC123DEF4 \
  --bundle-id com.xonovo.wallet
```

指定导出方式、版本号、构建号：

```bash
./scripts/release_ios_ipa.sh \
  --team-id ABC123DEF4 \
  --bundle-id com.xonovo.wallet \
  --method app-store \
  --build-name 1.0.0 \
  --build-number 100
```

可选导出方式：
- `app-store`
- `ad-hoc`
- `enterprise`
- `development`

## 5. 产物路径
- Archive：`build/ios/archive/Runner.xcarchive`
- IPA：`build/ios/ipa/*.ipa`
- 导出参数：`build/ios/export_options_<method>.plist`
- 版本清单：`build/ios/ipa/release_manifest_<timestamp>.txt`（包含 SHA256）

## 6. 参数说明
- `--team-id`：Apple Team ID（必填）
- `--bundle-id`：iOS Bundle Identifier（必填）
- `--method`：导出方法，默认 `app-store`
- `--build-name`：版本号（可选）
- `--build-number`：构建号（可选）
- `--clean`：执行前先 `flutter clean`（可选）

## 7. 常见问题
- `No signing certificate`：
  - 在 Xcode 的 Accounts 中登录 Apple ID，并确保证书可用。
- `No profiles for ... were found`：
  - 检查 Bundle ID 是否与 Apple Developer 后台配置一致。
  - 确认 Team 对该 Bundle ID 具有签名权限。
- `xcodebuild: error: SDK ... cannot be located`：
  - 执行 `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`。

## 8. 备注
- 该脚本使用自动签名策略，并通过 `DEVELOPMENT_TEAM` / `PRODUCT_BUNDLE_IDENTIFIER` 覆盖构建参数。
- Windows 无法本地执行 iOS 打包，需在 Mac 机器或 CI macOS runner 运行。

## 9. 今日发布打勾清单（可直接执行）

### 9.1 版本与配置冻结
- [ ] `pubspec.yaml` 已更新版本号（示例：`version: X.Y.Z+BUILD`）
- [ ] `--build-name` 与 `--build-number` 与项目版本一致
- [ ] `--team-id`、`--bundle-id` 与 Apple 开发者账户一致
- [ ] 指定导出方式 `--method` 与发布目标一致（`app-store` / `ad-hoc` / `enterprise` / `development`）
- [ ] App Store 信息项（App name / Bundle ID / 权限说明）与现网一致

### 9.2 预检
- [ ] macOS 系统已登录 Apple Developer 账号
- [ ] `xcode-select -p` 指向有效 Xcode 路径
- [ ] `flutter clean`
- [ ] `flutter pub get`
- [ ] `flutter analyze`
- [ ] 执行 Dart 端关键用例（登录、转账签名、DApp 授权、清理授权）

- 建议先在 Windows 端使用 `release_readiness_check.ps1` 验证 Android 端预检与基础编译通过，再转到 macOS 进行签名导出。

### 9.3 打包执行
- [ ] 执行 mac 编译与打包：
  ```bash
  ./scripts/release_ios_ipa.sh \
    --team-id ABC123DEF4 \
    --bundle-id com.xonovo.wallet \
    --method app-store \
    --build-name X.Y.Z \
    --build-number BUILD
  ```
- [ ] 命令成功输出 `Export completed`（或等价成功提示）
- [ ] `build/ios/ipa/*.ipa` 存在且可上传
- [ ] 记录归档文件与导出参数文件（例如 `export_options_app-store.plist`）

### 9.4 发布前本地校验
- [ ] 用 TestFlight 安装到至少 1 台测试设备
- [ ] 验证启动页、钱包操作、交易签名、资产列表、DApp 授权流程
- [ ] 验证崩溃与日志无新高危问题（重点看签名失败、网络超时）

### 9.5 发布提交
- [ ] App Store Connect 上传 IPA（或通过 Xcode Organizer 上传）
- [ ] 上传后等待处理完成（无 Processing 失败）
- [ ] 提交 TestFlight 内测（含变更说明）
- [ ] 确认测试反馈无阻断问题后提交生产提审

### 9.6 归档
- [ ] 记录 `.ipa` 产物路径、构建时间、构建人
- [ ] 记录测试结论与未修复问题
- [ ] 更新 `docs/release-ios.md` 的发布记录（如有）

### 9.7 运行记录（每次发布）
- [ ] 记录清单文件路径（`release_manifest_*.txt`）与构建时间
- [ ] 记录 `Export completed` 是否出现且 `.ipa` 在预期目录
- 示例（当前环境）：
  - 时间：2026-03-19 00:18:51（北京时间）
  - 说明：在 Windows 侧完成统一预检（`release_readiness_check.ps1 -ProjectRoot .`），完成 Flutter 单测/分析与 Android 构建；iOS 打包仍需在 macOS 上执行。

### 9.8 MacOS 一键执行（复制可直接跑）
- 在 macOS 上执行前先确认当前在 mac 项目目录：
  - `cd /path/to/WEB3_AI/xonovo-wallet`
  - `chmod +x ./scripts/release_ios_ipa.sh`
- 先做最小环境兜底（可选）：
  - `xcode-select -p`
  - `flutter doctor`
  - `xcodebuild -version`
- 推荐执行序列：
  ```bash
  ./scripts/release_ios_ipa.sh \
    --team-id YOUR_TEAM_ID \
    --bundle-id com.xonovo.wallet \
    --method app-store \
    --build-name 1.0.0 \
    --build-number 100
  ```
- 预期输出：
  - 成功日志包含 `Export completed`
  - 存在 `build/ios/archive/Runner.xcarchive`
  - 存在 `build/ios/ipa/*.ipa`
- 若出现证书/签名问题，按第7节逐条处理后重试同一命令。
- 当前 Windows 侧执行结果（已确认）：
  - 触发 `Missing required command: xcodebuild`，说明环境缺少 macOS 端打包链路，需切换到 macOS 执行。
