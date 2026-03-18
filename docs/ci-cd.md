# CI/CD 指南

## 1. 已提供工作流
- `.github/workflows/flutter-ci.yml`
  - PR / `main` push 自动执行：`flutter pub get`、`flutter analyze`、`flutter test`
- `.github/workflows/android-release-aab.yml`
  - 手动触发：构建 Android 签名 AAB 并上传 Artifact
- `.github/workflows/ios-build-unsigned.yml`
  - 手动触发：构建 iOS 无签名 `Runner.app` 并上传 Artifact（用于编译验证）

本地发布建议：
- 发布前优先执行 `scripts/release_readiness_check.ps1 -ProjectRoot .`，通过后再进入 `Release AAB` / `iOS` 流程。

## 2. SDK 仓库依赖
- 当前钱包工程依赖本地路径 `../novovm-wallet-sdk/packages/novovm_wallet_sdk`。
- 工作流会尝试 checkout `${owner}/novovm-wallet-sdk`，并创建兼容路径。
- 若 SDK 仓库是私有库，需配置 `NOVOVM_SDK_PAT`（至少 `repo` 读取权限）。

## 3. Android 发布所需 Secrets
在 GitHub 仓库 `Settings -> Secrets and variables -> Actions` 配置：
- `ANDROID_KEYSTORE_BASE64`：keystore 文件的 Base64 内容
- `ANDROID_STORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
- `NOVOVM_SDK_PAT`（可选，私有 SDK 仓库时必需）

### 3.1 生成 keystore Base64（PowerShell）
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("D:\keys\xonovo-wallet-release.jks"))
```

## 4. iOS 签名发布
- 当前仓库已提供本地 macOS 脚本：`scripts/release_ios_ipa.sh`
- 工作流 `ios-build-unsigned.yml` 仅做无签名编译验证。
- 签名导出 IPA 建议在受控 macOS 环境执行（本地或私有 runner），避免把证书材料放在公共 CI。

## 5. 常见问题
- `novovm-wallet-sdk checkout missing`：
  - 检查 SDK 仓库名称是否为 `${owner}/novovm-wallet-sdk`
  - 私有库时配置 `NOVOVM_SDK_PAT`
- Android 发布提示签名失败：
  - 检查四个 Android 签名 Secrets 是否匹配同一 keystore
- iOS 工作流构建失败：
  - 优先检查 Flutter/Xcode 版本兼容，再看插件依赖与 `Podfile.lock`（若后续引入）。
