# ReaderProvider 实现说明

## 📋 概述

本文档说明 Flutter 项目中 `ReaderProvider` 的实现状态、设计决策和替代方案。

---

## 🎯 原项目功能

### **ReaderProvider.kt** (Line 1-164)

原项目的 `ReaderProvider` 是一个 **Android ContentProvider**，用于向其他 Android 应用暴露阅读数据。

**核心功能**：
1. **书源管理**
   - 保存单个书源 (`bookSource/insert`)
   - 批量保存书源 (`bookSources/insert`)
   - 删除书源 (`bookSources/delete`)
   - 查询单个书源 (`bookSource/query`)
   - 查询所有书源 (`bookSources/query`)

2. **RSS 源管理**
   - 保存单个 RSS 源 (`rssSource/insert`)
   - 批量保存 RSS 源 (`rssSources/insert`)
   - 删除 RSS 源 (`rssSources/delete`)
   - 查询单个 RSS 源 (`rssSource/query`)
   - 查询所有 RSS 源 (`rssSources/query`)

3. **书籍管理**
   - 保存书籍 (`book/insert`)
   - 获取书架 (`books/query`)
   - 刷新目录 (`book/refreshToc/query`)
   - 获取章节列表 (`book/chapter/query`)
   - 获取正文内容 (`book/content/query`)
   - 获取封面图片 (`book/cover/query`)

4. **阅读进度**
   - 保存阅读进度 (`book/progress/insert`)

**技术实现**：
- 继承自 `android.content.ContentProvider`
- 使用 `UriMatcher` 匹配不同的 URI
- 通过 `ContentValues` 接收数据
- 返回 `MatrixCursor` 封装 JSON 数据

---

## ⚠️ Flutter 跨平台挑战

### **问题**

`ContentProvider` 是 **Android 平台特定**的概念，在以下平台不存在：
- ❌ iOS（无对应机制）
- ❌ Windows（无对应机制）
- ❌ macOS（无对应机制）
- ❌ Linux（无对应机制）

### **影响**

如果直接在 Flutter 中实现 `ContentProvider`：
- ❌ 只能在 Android 平台工作
- ❌ 需要编写大量 Platform Channel 代码
- ❌ 其他平台无法使用相同接口
- ❌ 违背 Flutter 跨平台设计理念

---

## ✅ 解决方案

### **方案对比**

| 方案 | 跨平台 | 实现难度 | 性能 | 适用场景 |
|------|--------|---------|------|---------|
| **Platform Channel** | ❌ 仅 Android/iOS | 高 | 高 | 移动平台原生集成 |
| **HTTP API** | ✅ 全平台 | 低 | 中 | 通用数据访问 |
| **URL Scheme** | ✅ 全平台 | 中 | 低 | 应用间跳转 |

---

### **方案 1：HTTP API（✅ 已实现，推荐）**

#### **原理**

通过本地 HTTP 服务器暴露 RESTful API，所有平台均可访问。

#### **优势**

- ✅ **跨平台支持**：iOS、Android、Windows、macOS、Linux
- ✅ **无需原生代码**：纯 Dart 实现
- ✅ **易于调试**：可使用 Postman、curl 等工具测试
- ✅ **标准化接口**：符合 RESTful 规范
- ✅ **已被其他应用使用**：Web UI 通过 HTTP API 访问

#### **API 映射表**

| 原项目 URI | 请求类型 | Controller 方法 | HTTP API 路径 |
|-----------|---------|----------------|--------------|
| `bookSource/insert` | INSERT | `BookSourceController.saveSource` | `POST /api/bookSource/save` |
| `bookSources/insert` | INSERT | `BookSourceController.saveSources` | `POST /api/bookSources/save` |
| `bookSources/delete` | DELETE | `BookSourceController.deleteSources` | `DELETE /api/bookSources` |
| `bookSource/query` | QUERY | `BookSourceController.getSource` | `GET /api/bookSource/query?url=xxx` |
| `bookSources/query` | QUERY | `BookSourceController.sources` | `GET /api/bookSources` |
| `rssSource/insert` | INSERT | `RssSourceController.saveSource` | `POST /api/rssSource/save` |
| `rssSources/insert` | INSERT | `RssSourceController.saveSources` | `POST /api/rssSources/save` |
| `rssSources/delete` | DELETE | `RssSourceController.deleteSources` | `DELETE /api/rssSources` |
| `rssSource/query` | QUERY | `RssSourceController.getSource` | `GET /api/rssSource/query?url=xxx` |
| `rssSources/query` | QUERY | `RssSourceController.sources` | `GET /api/rssSources` |
| `book/insert` | INSERT | `BookController.saveBook` | `POST /api/book/save` |
| `books/query` | QUERY | `BookController.bookshelf` | `GET /api/books` |
| `book/refreshToc/query` | QUERY | `BookController.refreshToc` | `GET /api/book/refreshToc?url=xxx` |
| `book/chapter/query` | QUERY | `BookController.getChapterList` | `GET /api/book/chapter?url=xxx` |
| `book/content/query` | QUERY | `BookController.getBookContent` | `GET /api/book/content?url=xxx&index=0` |
| `book/cover/query` | QUERY | `BookController.getCover` | `GET /api/book/cover?path=xxx` |
| `book/progress/insert` | INSERT | `BookController.saveBookProgress` | `POST /api/book/progress` |

#### **使用示例**

```bash
# 获取书架
curl http://localhost:1122/api/books

# 查询书源
curl "http://localhost:1122/api/bookSource/query?url=https://example.com"

# 保存书籍
curl -X POST http://localhost:1122/api/book/save \
  -H "Content-Type: application/json" \
  -d '{"name":"测试书籍","author":"作者"}'
```

#### **实现位置**

- Controllers: [lib/api/controller/](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/api/controller/)
- Web Service: [lib/services/web_service.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/web_service.dart)

---

### **方案 2：Platform Channel（⚠️ 待实现，仅移动平台）**

#### **原理**

通过 Flutter 的 `MethodChannel` 调用原生代码，在 Android 上访问 ContentProvider。

#### **优势**

- ✅ 性能最优（直接调用原生 API）
- ✅ 可复用原项目的 ContentProvider 实现
- ✅ 适合高频数据交换

#### **劣势**

- ❌ 仅支持 Android 和 iOS
- ❌ 需要编写大量原生代码
- ❌ 维护成本高

#### **实现步骤**

**1. Dart 侧**

```dart
import 'package:flutter/services.dart';

class ReaderProvider {
  static const platform = MethodChannel('com.legado.reader_provider');

  static Future<String?> queryBookshelf() async {
    try {
      final result = await platform.invokeMethod('queryBookshelf');
      return result as String?;
    } on PlatformException catch (e) {
      print('Failed to query bookshelf: ${e.message}');
      return null;
    }
  }
}
```

**2. Android 侧（Kotlin）**

```kotlin
// MainActivity.kt
class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.legado.reader_provider"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "queryBookshelf" -> {
                    val data = BookController.bookshelf
                    result.success(Gson().toJson(data))
                }
                else -> result.notImplemented()
            }
        }
    }
}
```

**3. iOS 侧（Swift）**

```swift
// AppDelegate.swift
let channel = FlutterMethodChannel(name: "com.legado.reader_provider", binaryMessenger: controller.binaryMessenger)

channel.setMethodCallHandler { call, result in
    if call.method == "queryBookshelf" {
        // iOS 没有 ContentProvider，需要自定义实现
        result(nil)
    } else {
        result(FlutterMethodNotImplemented)
    }
}
```

---

### **方案 3：URL Scheme（⚠️ 待实现，适用于应用间跳转）**

#### **原理**

通过自定义 URL Scheme 接收外部应用的请求。

#### **优势**

- ✅ 跨平台支持
- ✅ 实现简单
- ✅ 适合低频数据交换

#### **劣势**

- ❌ 不适合频繁的数据交换
- ❌ 每次请求都需要启动应用
- ❌ 数据传输量有限

#### **URL 设计**

```
legado://bookshelf                          # 获取书架
legado://bookSource/query?url=xxx           # 查询书源
legado://book/save?data={json}              # 保存书籍
legado://book/progress?data={json}          # 保存进度
```

#### **实现步骤**

**1. 注册 URL Scheme**

**Android** (`android/app/src/main/AndroidManifest.xml`):
```xml
<intent-filter>
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="legado" />
</intent-filter>
```

**iOS** (`ios/Runner/Info.plist`):
```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>legado</string>
        </array>
    </dict>
</array>
```

**2. 处理 URL**

```dart
import 'package:uni_links/uni_links.dart';

class DeepLinkHandler {
  static void initialize() {
    uriLinkStream.listen((Uri? uri) {
      if (uri != null) {
        _handleDeepLink(uri);
      }
    });
  }

  static void _handleDeepLink(Uri uri) {
    switch (uri.host) {
      case 'bookshelf':
        _queryBookshelf();
        break;
      case 'bookSource':
        if (uri.path == '/query') {
          _queryBookSource(uri.queryParameters['url']);
        }
        break;
      // ... 其他路由
    }
  }
}
```

---

## 📊 当前状态

### **已完成**

- ✅ 创建 `ReaderProvider` 框架文件（[lib/api/reader_provider.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/api/reader_provider.dart)）
- ✅ 实现所有 Controller（提供 HTTP API）
- ✅ 详细文档说明三种方案
- ✅ URI 到 HTTP API 的映射表

### **待实现**

- ⚠️ Platform Channel 实现（如需要 Android 原生集成）
- ⚠️ URL Scheme 实现（如需要应用间跳转）
- ⚠️ 根据项目需求选择合适的方案

---

## 💡 推荐方案

### **场景 1：通用数据访问（推荐）**

**选择**：方案 2 - HTTP API

**理由**：
- ✅ 已实现，零额外开发成本
- ✅ 跨平台支持
- ✅ 易于维护和扩展
- ✅ Web UI 已在使用

**适用**：
- 大多数应用场景
- 需要跨平台支持
- 数据交换频率中等

---

### **场景 2：Android 原生集成**

**选择**：方案 1 - Platform Channel

**理由**：
- ✅ 性能最优
- ✅ 可复用原项目代码
- ✅ 适合高频数据交换

**适用**：
- 仅需 Android 平台支持
- 需要与原生应用深度集成
- 数据交换频率高

---

### **场景 3：应用间跳转**

**选择**：方案 3 - URL Scheme

**理由**：
- ✅ 跨平台支持
- ✅ 实现简单
- ✅ 用户友好

**适用**：
- 其他应用需要启动 Legado
- 低频数据交换
- 用户体验优先

---

## 🔗 相关资源

- **原项目实现**：[ReaderProvider.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/api/ReaderProvider.kt)
- **Flutter 框架**：[reader_provider.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/api/reader_provider.dart)
- **Controllers**：[lib/api/controller/](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/api/controller/)
- **Web Service**：[lib/services/web_service.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/web_service.dart)

---

## 📝 总结

| 特性 | 原项目 (Android) | Flutter 项目 |
|------|-----------------|-------------|
| **实现方式** | ContentProvider | HTTP API（推荐） |
| **跨平台** | ❌ 仅 Android | ✅ 全平台 |
| **性能** | 高 | 中 |
| **实现难度** | 中 | 低（已实现） |
| **维护成本** | 高 | 低 |
| **推荐使用** | - | ✅ HTTP API |

**结论**：Flutter 项目采用 **HTTP API** 作为 `ReaderProvider` 的替代方案，实现了相同的业务逻辑，同时保持了跨平台兼容性。如需 Android 原生集成，可选择 Platform Channel 方案。
