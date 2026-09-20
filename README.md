# 新阅 Legava

新阅（Legava）的 Flutter 跨平台实现，参考项目 [Legado](https://github.com/gedoor/legado) 的设计思路与功能。

**本项目仅供学习交流，请勿用于商业和非法用途。**

## 📚 项目文档

各模块说明文档随模块存放（暂无统一的 `docs/` 目录）：

- [📦 数据层](./lib/data/README.md) - Entities / DAOs / Database
- [🧩 第三方库封装](./lib/libs/README.md) - UMD / MOBI / WebDAV
- [🌐 WebDAV 模块](./lib/libs/webdav/README.md) - WebDAV 客户端实现
- [📱 UI 模块](./lib/ui/README.md) - 界面模块与路由
- [🎨 资源模块](./lib/res/README.md) - 字符串 / 颜色 / 主题等资源
- [📄 UMD 模块](./lib/libs/umd/README.md) - UMD 解析实现

## 🎯 项目特性

- ✅ 完整的阅读器核心（文本/漫画）
- ✅ 多格式支持（TXT/EPUB/PDF/UMD）
- ✅ TTS朗读和音频播放
- ✅ 书源管理和规则解析
- ✅ RSS订阅功能
- ✅ WebDAV云端同步
- ✅ 系统事件监听（网络/电量/媒体按钮/分享）
- ✅ 跨平台支持（Android / iOS / Windows）

## 🎯 支持平台

当前**已适配并验证构建**的平台：

| 平台 | 最低版本 | 构建要求 | 产物 |
|---|---|---|---|
| Android | Android 7.0（API 24，minSdk 24） | JDK 17、Android SDK（compileSdk 37） | `app-debug.apk` |
| iOS | iOS 15.0 | Xcode + CocoaPods；无证书时可构建未签名包 | `Runner.xcarchive`（未签名，无法安装） |
| Windows | Windows 10 | Visual Studio 生成工具 | Release 目录（打包为 zip） |

> **不支持 Linux / macOS / Web**：三个平台的脚手架目录均已移除
> （Linux 上 `flutter test` 依赖的 quickjs 原生库没有对应版本）。
> 将来若要适配，用 `flutter create --platforms=macos,web .` 即可重新生成脚手架；
> 代码中的 `Platform.isMacOS` 分支保留，届时可直接生效。

## 🛠️ 技术栈

- **框架**: Flutter 3.47 / Dart 3.12（`environment.sdk: ^3.12.2`）
- **状态管理**: Riverpod（`flutter_riverpod` + `riverpod_annotation`）
- **数据库**: **Drift**（类型安全 SQLite ORM，非 sqflite）+ `sqlite3_flutter_libs`
- **网络**: Dio + HTTP（含 SOCKS5 代理）
- **路由**: go_router
- **电子书解析**: `epub_plus`(EPUB) / `pdfrx`(PDF) / 自研 UMD、MOBI
- **JS 引擎**: `quickjs_engine`（书源规则，全平台统一）
- **UI**: Material Design 3

> 数据层含代码生成（Drift / Riverpod / json_serializable）。
> 生成的 `.g.dart` 已提交仓库，**拉取即可直接构建**；
> 若改动了带注解的模型，需重新生成（务必全量执行，勿加 `--build-filter`，
> 否则会删除其他未重新生成的 `.g.dart`）：
> ```bash
> dart run build_runner build
> ```

## 📦 快速开始

```bash
# 克隆项目
git clone https://github.com/yuyuy44/legava.git
cd legava

# 安装依赖
flutter pub get

# 运行项目
flutter run
```

### 质量门禁

```bash
flutter analyze lib     # 静态检查
flutter test            # 单元测试（--concurrency=1 用于规避文件库锁冲突）
```

### 各平台构建

| 平台 | 命令 | 产物 |
|---|---|---|
| Windows | `flutter build windows --release` | `build/windows/x64/runner/Release/` |
| Android | `flutter build apk --debug`（需 JDK 17） | `build/app/outputs/flutter-apk/app-debug.apk` |
| iOS（无证书） | `flutter build ios --release --no-codesign` | `build/ios/archive/Runner.xcarchive` |

> iOS 的 `--no-codesign` 会跳过 IPA 打包（该步骤才需要签名证书），
> 仅产出未签名的 `.xcarchive`，因此在无证书环境下也能构建。
> Android 构建要求 JDK 17（AGP 8.11 + `JavaVersion.VERSION_17`）。

## 🚀 发布版本

版本号以 `pubspec.yaml` 的 `version` 为**唯一数据源**——Android
（`flutter.versionName` / `flutter.versionCode`）、iOS
（`$(FLUTTER_BUILD_NAME)` / `$(FLUTTER_BUILD_NUMBER)`）、Windows
均在构建时从它读取，无需逐个平台维护。

```bash
# 1. 更新版本（build number 自动自增；也可显式指定 1.0.1+5）
.\scripts\bump_version.ps1 1.0.1

# 2. 提交、打标签、推送
git add pubspec.yaml && git commit -m 'chore: bump version to 1.0.1'
git tag -a v1.0.1 -m 'v1.0.1'
git push && git push origin v1.0.1
```

推送 `v*` 标签会自动构建三平台并创建 GitHub Release（含产物）。
一步到位可加参数：`.\scripts\bump_version.ps1 1.0.1 -Tag -Push`

## 📁 项目结构

```
legava/
├── lib/               # 💻 源代码
│   ├── data/         # 数据层（Entities, DAOs, Database）
│   ├── models/       # 业务层（Models）
│   ├── services/     # 服务层（Services）
│   ├── receivers/    # 系统事件监听（网络/电量/媒体按钮/分享）
│   ├── libs/         # 第三方库封装（UMD/MOBI/WebDAV）
│   ├── ui/           # 表现层（Screens, Widgets）
│   └── utils/        # 工具类
├── android/          # Android 平台代码
├── ios/              # iOS 平台代码
└── windows/          # Windows 平台代码
```

## 🔗 相关链接

- [原项目 Legado](https://github.com/gedoor/legado) - Android 版开源阅读（参考实现）
- [Flutter官方文档](https://docs.flutter.dev/)
- [Riverpod文档](https://riverpod.dev/)

---

**模块文档**: [数据层](./lib/data/README.md) · [第三方库](./lib/libs/README.md) · [UI](./lib/ui/README.md) · [资源](./lib/res/README.md)
