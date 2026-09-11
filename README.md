# 新阅 Legava

新阅（Legava）的 Flutter 跨平台实现，参考原项目 [Legado](https://github.com/gedoor/legado) 的设计思路与功能。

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
- ✅ 跨平台支持（Android/iOS/Windows/macOS/Linux/Web）

## 🛠️ 技术栈

- **框架**: Flutter 3.x
- **状态管理**: Riverpod
- **数据库**: SQLite (sqflite)
- **网络**: Dio + HTTP
- **UI**: Material Design 3

## 📦 快速开始

```bash
# 克隆项目
git clone <repository-url>
cd legava_flutter

# 安装依赖
flutter pub get

# 运行项目
flutter run
```

## 📁 项目结构

```
legava_flutter/
├── lib/               # 💻 源代码
│   ├── data/         # 数据层（Entities, DAOs, Database）
│   ├── models/       # 业务层（Models）
│   ├── services/     # 服务层（Services）
│   ├── receivers/    # 系统事件监听（网络/电量/媒体按钮/分享）
│   ├── libs/         # 第三方库封装（UMD/MOBI/WebDAV）
│   ├── ui/           # 表现层（Screens, Widgets）
│   └── utils/        # 工具类
├── android/          # Android平台代码
├── ios/              # iOS平台代码
├── windows/          # Windows平台代码
├── macos/            # macOS平台代码
├── linux/            # Linux平台代码
└── web/              # Web平台代码
```

## 🔗 相关链接

- [原项目 Legado](https://github.com/gedoor/legado) - Android 版开源阅读（参考实现）
- [Flutter官方文档](https://docs.flutter.dev/)
- [Riverpod文档](https://riverpod.dev/)

---

**模块文档**: [数据层](./lib/data/README.md) · [第三方库](./lib/libs/README.md) · [UI](./lib/ui/README.md) · [资源](./lib/res/README.md)
