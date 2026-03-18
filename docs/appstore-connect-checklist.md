# App Store Connect 上架检查清单

## 1. 账号与权限
- Apple Developer Program 账号有效。
- App Store Connect 具备 `App Manager` 或更高权限。
- Team ID、Bundle ID 与项目配置一致。

## 2. 应用记录
- 在 App Store Connect 创建 App 记录（若首次上架）。
- Bundle ID 与 Xcode/脚本构建时使用值一致。
- SKU、主语言、应用名称确认无误。

## 3. 版本与构建
- `build-name`（CFBundleShortVersionString）递增。
- `build-number`（CFBundleVersion）递增且未重复。
- 通过 iOS 发布脚本导出 IPA 并上传到 App Store Connect。
- 在 TestFlight 中确认构建状态为 `Ready to Submit`。

## 4. 元数据
- 应用副标题、描述、关键词已填写。
- 支持 URL、营销 URL、隐私政策 URL 已填写。
- 联系信息（审核联系人、电话、邮箱）完整可达。

## 5. 截图与素材
- iPhone 尺寸截图齐全（按当前要求尺寸）。
- 如需 iPad 上架，提供 iPad 截图。
- App Icon 已满足 1024x1024 要求（无透明背景）。

## 6. 合规与声明
- App Privacy（数据收集声明）完整并与实际一致。
- Encryption Export Compliance（加密出口）问题已回答。
- 第三方 SDK/服务的隐私条款与跟踪声明一致。

## 7. 测试与质量
- 核心路径自测通过：启动、账户、签名、转账、DApp 授权。
- 崩溃与 ANR/卡死问题已排查。
- 关键文案、语言、本地化检查通过。

## 8. 提交前核对
- 选择目标构建版本。
- 填写 What’s New（版本更新说明）。
- 审核备注提供测试账号/路径（如有登录门槛）。
- 最终点击 `Submit for Review` 前进行一轮字段复核。

## 9. 提交后跟踪
- 关注审核状态变化（In Review / Rejected / Approved）。
- 如被拒，按拒绝原因逐项修复并记录变更。
- 上线后观察崩溃率、关键链路日志和用户反馈。
