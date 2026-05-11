# UI 模块 - 放置与界面有关的类

## 模块说明

本目录包含所有用户界面相关的代码，按照功能模块组织。

## 子模块列表

* **about** - 关于界面
* **association** - 导入书源/RSS/替换规则界面
* **book/audio** - 音频播放界面
* **book/arrange** - 书架整理界面
* **book/info** - 书籍信息查看
* **book/read** - 书籍阅读界面
* **book/search** - 搜索书籍界面
* **book/source** - 书源界面
* **book/changeCover** - 封面换源界面
* **book/changeSource** - 换源界面
* **book/toc** - 目录界面
* **book/download** - 下载界面
* **book/explore** - 发现界面
* **book/local** - 书籍导入界面
* **document** - 文件选择界面（对应原项目 file 模块）
* **config** - 配置界面
* **main** - 主界面
* **qrCode** - 二维码扫描界面（对应 qrcode 模块）
* **replaceRule** - 替换净化界面（对应 replace 模块）
* **rss/article** - 订阅条目界面
* **rss/read** - 订阅阅读界面
* **rss/source** - 订阅源界面
* **welcome** - 欢迎界面
* **widget** - 自定义组件

## 架构说明

### 路由系统
- 使用 `go_router` 进行路由管理
- 路由配置在 `app_router.dart`

### 主题系统
- 使用 `theme_adapter.dart` 适配 Material Design 3
- 支持亮色/暗色主题切换

### 国际化
- 使用 `localization_config.dart` 配置多语言支持

## 开发规范

1. **命名规范**：
   - Screen/Activity 使用 `xxx_screen.dart` 或 `xxx_activity.dart`
   - Dialog 使用 `xxx_dialog.dart`
   - ViewModel 使用 `xxx_view_model.dart`

2. **导入路径**：
   - 超过 3 层 `../` 时，使用 `package:legado_flutter/...` 绝对路径

3. **BuildContext 安全**：
   - async/await 后必须检查 `if (!mounted) return;`

4. **DAO 引用**：
   - 必须使用 `appDb.xxxDao`
   - 禁止使用 `XxxDao.instance`

## 完成度追踪

各模块的完成度请参考 `docs/` 目录下的相关文档。
