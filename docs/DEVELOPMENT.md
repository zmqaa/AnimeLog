# 开发与构建

AnimeLog 使用 Flutter，共用 Android 和 Windows 的业务逻辑。项目入口为 [lib/main.dart](../lib/main.dart)，模块职责见[源码地图](README.md)。

## 环境

使用包含 Dart 3.13.5 或兼容 3.x 版本的 Flutter stable，具体约束见 [pubspec.yaml](../pubspec.yaml)。Android 需 Android SDK 和匹配的 JDK，Windows 需 Visual Studio 的「使用 C++ 的桌面开发」工作负载及 Windows SDK。

在项目根目录执行以下命令，查看可用设备和缺失的工具链。

```powershell
flutter doctor
flutter pub get
flutter devices
```

用 `flutter run -d windows` 启动桌面版。Android 用 `flutter run -d <设备 ID>`，将占位符替换成设备列表中的实际值。开发时适合使用独立测试设备或系统账户，避免调试版本写入日常使用的数据目录。

## 检查与构建

```powershell
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```

Windows 构建在 Windows 主机上执行。分发时保留 `build/windows/x64/runner/Release/` 的完整内容，并确认目标机具备所需 VC++ 运行库。Android 输出通常位于 `build/app/outputs/flutter-apk/app-release.apk`。

直接调用 Gradle 时，先运行 [prepare_android.ps1](../scripts/prepare_android.ps1) 刷新插件注册。准备脚本默认使用本地依赖缓存，首次使用可先运行 `flutter pub get`。Windows 脚本从 PATH 查找 Flutter，也可传入 `-FlutterPath` 指定可执行文件。

### Android 签名

当前 [Gradle 配置](../android/app/build.gradle.kts) 的 release 构建使用本机 debug 签名配置。不同开发环境的签名可能不同，自行构建的 APK 不保证能覆盖安装发布版。独立分发前请配置并妥善备份自己的发布密钥。不要提交签名文件、密码或本机配置。

## 数据与兼容性

- SQLite 结构见 [schema.drift](../lib/data/local/schema.drift)，升级逻辑见 [app_database.dart](../lib/data/local/app_database.dart)。变更结构时保留已有记录、关联和设置，提供显式迁移。
- 双端各自保存数据，通过 [JSON 备份](BACKUP.md) 迁移。调整字段时同时检查导出、追加、完整恢复与旧格式兼容。
- AI 服务配置与密钥分开保存。排查网络问题时只记录必要的错误类型和复现步骤，使用虚构样例。
- 修改界面时检查窄屏、宽屏、深色模式、键盘与大字体，详见[验收清单](ACCEPTANCE.md)。

## 发布检查

同步应用版本、Bangumi 请求标识和[版本变化](../CHANGELOG.md)。核对程序版本、Android 包名和签名，验证安装包内容与校验值。构建产物通过 Releases 分发，源码仓库中只保留构建所需的工程和资源。
