# Android 发布指南（AAB）

## 1. 目标
- 在 Windows 环境通过脚本完成：
  - 写入 `android/key.properties`
  - 执行 `flutter build appbundle --release`
  - 归档 AAB 产物到统一目录

## 2. 脚本位置
- [release_android_aab.ps1](D:/WEB3_AI/xonovo-wallet/scripts/release_android_aab.ps1)
- [release_readiness_check.ps1](D:/WEB3_AI/xonovo-wallet/scripts/release_readiness_check.ps1)

## 3. 前置条件
- Flutter 环境可用（默认 `D:\Flutter\flutter\bin\flutter.bat`）。
- 已准备 Android 发布 keystore（`.jks`）。
- 项目 Android 配置已支持从 `android/key.properties` 读取 release 签名。

## 4. 生成 keystore（示例）
```powershell
keytool -genkey -v `
  -keystore D:\keys\xonovo-wallet-release.jks `
  -keyalg RSA `
  -keysize 2048 `
  -validity 10000 `
  -alias xonovo_wallet_release
```

## 5. 发布命令（示例）
```powershell
.\scripts\release_android_aab.ps1 `
  -KeystorePath "D:\keys\xonovo-wallet-release.jks" `
  -StorePassword "your_store_password" `
  -KeyAlias "xonovo_wallet_release" `
  -KeyPassword "your_key_password" `
  -BuildName "1.0.0" `
  -BuildNumber "100"
```

带 `dart-define` 示例：
```powershell
.\scripts\release_android_aab.ps1 `
  -KeystorePath "D:\keys\xonovo-wallet-release.jks" `
  -StorePassword "your_store_password" `
  -KeyAlias "xonovo_wallet_release" `
  -KeyPassword "your_key_password" `
  -DartDefine @(
    "NOVOVM_RPC_ENDPOINT=https://rpc.example.com",
    "NOVOVM_DAPP_CALLBACK_CONNECTOR=method_channel"
  )
```

## 6. 产物路径
- Flutter 默认输出：`build/app/outputs/bundle/release/app-release.aab`
- 脚本归档输出：`build/releases/android/xonovo-wallet-<timestamp>.aab`

## 7. 参数说明
- `-KeystorePath`：keystore 文件路径（必填）
- `-StorePassword`：keystore 密码（必填）
- `-KeyAlias`：密钥别名（必填）
- `-KeyPassword`：密钥密码（必填）
- `-BuildName`：版本号（可选）
- `-BuildNumber`：构建号（可选）
- `-DartDefine`：可重复的 Dart Define 列表（可选）
- `-OutputDir`：归档输出目录（可选）
- `-Clean`：构建前先执行 `flutter clean`（可选）

## 8. 注意事项
- `android/key.properties` 包含敏感信息，不应提交到远程仓库。
- 发布前建议在 Google Play Console 执行内部测试轨道验证。
- 如需 CI 自动化，可在 CI secret 中注入 keystore 和密码后复用该脚本逻辑。

## 9. 今日发布打勾清单（可直接执行）

使用以下清单从开始到提交商店，每一步执行完即打勾。若失败，记录截图与日志后停在该步。

### 9.0 统一预检（推荐）
- [ ] 先执行统一预检（可复现）：
  ```powershell
  .\scripts\release_readiness_check.ps1 `
    -ProjectRoot . `
    -BuildReleaseArtifacts
  ```
- [ ] 若出现报错，按顺序修复并记录日志
- [ ] 脚本已完成 `flutter analyze`、`flutter test`、`flutter build apk --debug`、`flutter build appbundle --debug`

若需要联动签名打包，请追加 keystore 参数：
```powershell
.\scripts\release_readiness_check.ps1 `
  -ProjectRoot . `
  -BuildName "1.0.0" `
  -BuildNumber "100" `
  -KeystorePath "D:\keys\xonovo-wallet-release.jks" `
  -StorePassword "your_store_password" `
  -KeyAlias "xonovo_wallet_release" `
  -KeyPassword "your_key_password" `
  -BuildReleaseArtifacts `
  -DartDefine @(
    "NOVOVM_RPC_ENDPOINT=https://rpc.example.com",
    "NOVOVM_DAPP_CALLBACK_CONNECTOR=method_channel"
  )
```

### 9.1 版本与配置冻结
- [ ] `pubspec.yaml` 已更新版本号（示例：`version: X.Y.Z+BUILD`）
- [ ] `BUILD_NAME` 与脚本参数 `-BuildName` 一致
- [ ] `BUILD_NUMBER` 与脚本参数 `-BuildNumber` 一致
- [ ] 环境变量和 RPC 配置确认无误（`-DartDefine`）
- [ ] 禁止提交包含秘钥的 `android/key.properties`（确保已在 `.gitignore`）

### 9.2 预检
- [ ] `flutter --version` 与本地 CI/团队约定一致
- [ ] `flutter clean`
- [ ] `flutter pub get`
- [ ] `flutter analyze`
- [ ] 运行一轮关键用例（登录、转账签名、DApp 授权、清理授权）

### 9.3 打包执行
- [ ] 执行 release AAB：
  ```powershell
  .\scripts\release_android_aab.ps1 \
    -KeystorePath "<path>\your-release.jks" \
    -StorePassword "<store-password>" \
    -KeyAlias "<alias>" \
    -KeyPassword "<key-password>" \
    -BuildName "<version>" \
    -BuildNumber "<build-number>"
  ```
- [ ] 构建命令成功返回 `BUILD SUCCESSFUL`
- [ ] 产物存在：`build/releases/android/xonovo-wallet-<timestamp>.aab`
- [ ] 产物 SHA-256 已记录（便于回溯）

### 9.4 发布前本地校验
- [ ] 在 1 台真机安装测试分发版本（或通过应用商店内部测试道）
- [ ] 验证核心链路：钱包解锁、主界面、转账、交易确认、历史记录、DApp 授权列表
- [ ] 回归关键异常场景（无网、签名失败、超时）

### 9.5 商店提交
- [ ] Google Play Console 新建/更新发布版本
- [ ] 提交项目信息（版本说明、版本号、隐私策略）
- [ ] 选择内部测试 -> 邀请测试用户 -> 验证安装成功
- [ ] 无紧急问题后提交生产/灰度

### 9.6 归档
- [ ] 记录 `app-release.aab` 路径、构建时间、构建人
- [ ] 记录测试结论与未修复问题
- [ ] 更新 `docs/release-android.md` 的发布记录（如有）

### 9.7 最新一次验证记录
- 时间：2026-03-19 00:18:51
- 命令：`release_readiness_check.ps1 -ProjectRoot .`
- 结果：`flutter analyze`、`flutter test`、`flutter build apk --debug`、`flutter build appbundle --debug` 均通过
- 产物：
  - `build/app/outputs/flutter-apk/app-debug.apk`
  - `build/app/outputs/bundle/debug/app-debug.aab`
- SHA256：
  - APK：`83CC0DA9E75BC0EB77E8C563B921BA10D9448C1DB520D097E40680B3B8C8757B`
  - AAB：`4146D2F4D3B651414D4C86AF457B0DE8A606415C88F53CE73C698C2E1C8095D9`
- 说明：`flutter analyze` 输出 19 条 `info`（主要为 context 生命周期与排序建议），均为非阻断性问题；未执行签名打包阶段（未传入 keystore 参数）。

### 9.8 最近一次官方发行构建（无签名）
- 时间：2026-03-19 01:23:27（北京时间）
- 命令：
  - `flutter build apk --release`
  - `flutter build appbundle --release`
- 结果：`assembleRelease` 与 `bundleRelease` 均成功
- 产物：
  - `build/app/outputs/flutter-apk/app-release.apk`
  - `build/app/outputs/bundle/release/app-release.aab`
  - 已归档：
    - `build/releases/android/xonovo-wallet-20260319_012327.apk`
    - `build/releases/android/xonovo-wallet-20260319_012327.aab`
- SHA256：
  - Release APK：`9FB5197C909CC83B219616E3D02CA9FCD6E173F823B024BAA51BD435E4E10F55`
  - Release AAB：`8869434A13E498FB940B988A516958D50F6F391666F419B6FDEEADA001719CBE`
- 说明：当前构建使用 debug 签名兜底（未传 keystore），产物适合作为验证用途，正式上架前补齐 keystore 后执行 `release_android_aab.ps1` 进行签名打包。
