# Windows 构建缓存迁移到 D 盘

为避免 Flutter/Gradle 缓存占满 C 盘，项目提供：

- 脚本：`scripts/flutter_d_build.ps1`
- 默认缓存根目录：`D:\WEB3_AI\.xonovo-cache`
  - `pub-cache`
  - `gradle`
  - `tmp`

## 用法

```powershell
.\scripts\flutter_d_build.ps1 -Command "analyze"
.\scripts\flutter_d_build.ps1 -Command "test"
.\scripts\flutter_d_build.ps1 -Command "build apk --debug"
```

说明：`test` 默认会自动附加 `--concurrency=1` 以降低 OOM 风险。

## 可选配置

- 自定义缓存目录：
  - `XONOVO_CACHE_ROOT=D:\your-cache-root`
- 自定义 Flutter 可执行文件：
  - `FLUTTER_BIN=D:\Flutter\flutter\bin\flutter.bat`
- Gradle daemon（默认开启）：
  - 如遇 daemon 崩溃可临时关闭：`XONOVO_GRADLE_NO_DAEMON=1`
