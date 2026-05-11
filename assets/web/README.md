# Web UI 静态资源部署说明

## 概述

此目录用于存放 Legado Flutter 的 Web UI 静态资源文件。这些文件将被 `AssetsWeb` 服务提供，支持通过 HTTP 访问 Web 界面。

## 部署方式

### 方式 1：从 modules/web 构建（推荐）

1. **进入 web 模块目录**：
   ```bash
   cd c:\Users\yuyuy\Desktop\legado\legado\modules\web
   ```

2. **安装依赖**：
   ```bash
   npm install
   # 或
   yarn install
   ```

3. **构建项目**：
   ```bash
   npm run build
   # 或
   yarn build
   ```

4. **复制构建产物**：
   - 构建后的文件位于 `modules/web/dist/` 目录
   - 将所有文件复制到 `legado_flutter/assets/web/` 目录
   ```bash
   # Windows PowerShell
   Copy-Item -Path "c:\Users\yuyuy\Desktop\legado\legado\modules\web\dist\*" -Destination "c:\Users\yuyuy\Desktop\legado\legado_flutter\assets\web\" -Recurse -Force
   ```

5. **重新构建 Flutter 应用**：
   ```bash
   cd c:\Users\yuyuy\Desktop\legado\legado_flutter
   flutter clean
   flutter pub get
   flutter build [platform]
   ```

### 方式 2：使用文件系统加载（开发模式）

在开发过程中，可以将 Web UI 文件直接放入应用文档目录，无需重新构建 Flutter 应用：

1. **获取应用文档目录路径**：
   - Android: `/data/data/[package_name]/files/`
   - iOS: `~/Library/Application Support/[bundle_id]/`
   - Windows: `%APPDATA%/[app_name]/`

2. **创建 web 目录**：
   ```
   {app_documents_dir}/legado/web/
   ```

3. **复制 Web UI 文件**：
   将 `modules/web/dist/` 的内容复制到上述目录

4. **重启应用**：
   AssetsWeb 会自动从文件系统加载最新文件

## 文件结构

```
assets/web/
├── index.html          # 主页面
├── css/                # 样式文件
│   └── *.css
├── js/                 # JavaScript 文件
│   └── *.js
├── fonts/              # 字体文件
│   └── *.woff, *.woff2
└── images/             # 图片资源
    └── *.png, *.jpg, *.svg
```

## 注意事项

1. **MIME 类型支持**：
   AssetsWeb 已配置常见 MIME 类型映射，包括：
   - HTML/CSS/JavaScript
   - 图片（PNG/JPG/GIF/SVG/WebP）
   - 字体（WOFF/WOFF2/TTF/OTF）
   - 数据格式（JSON/XML）
   - 媒体文件（MP4/MP3/WAV）

2. **缓存策略**：
   - 文件系统加载：缓存 1 小时
   - Flutter assets 加载：缓存 24 小时

3. **优先级**：
   AssetsWeb 会按以下顺序尝试加载资源：
   1. 文件系统（优先，支持动态更新）
   2. Flutter assets（备用，打包在应用中）
   3. 返回 404

4. **根路径处理**：
   访问 `/` 会自动重定向到 `/index.html`

## 原项目对比

| 特性 | 原项目 (Kotlin) | Flutter 实现 |
|------|----------------|-------------|
| 资源来源 | Android AssetManager | 文件系统 + Flutter assets |
| MIME 类型 | 5 种基础类型 | 25+ 种完整类型 |
| 缓存控制 | 无 | 支持 Cache-Control |
| 错误处理 | IOException | try-catch + 详细提示 |
| 路径处理 | File.separator | path.join (跨平台) |
| 动态更新 | ❌ 不支持 | ✅ 文件系统支持 |

## 验证部署

启动应用后，访问以下地址验证：

```
http://localhost:[port]/web/index.html
```

如果看到 Web UI 界面，说明部署成功。
