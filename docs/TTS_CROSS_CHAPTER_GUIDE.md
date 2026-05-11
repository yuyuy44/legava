# TTS 朗读服务 - 跨章节朗读实现指南

## 📋 概述

本文档说明如何在 Flutter 项目中使用 `TtsReadAloudService` 实现跨章节连续朗读功能。

---

## 🎯 核心功能

### **已实现**

- ✅ TTS 引擎初始化和配置
- ✅ 文本分段朗读
- ✅ 播放控制（暂停/继续/停止）
- ✅ 语速、音调、音量调整
- ✅ **跨章节连续朗读**（下一章/上一章自动加载）
- ✅ 进度跟踪和事件通知

### **关键改进**

通过回调机制实现跨平台兼容的章节加载：
- ✅ 不依赖 Riverpod Provider（Service 是单例）
- ✅ 支持 iOS、Android、Windows 全平台
- ✅ 灵活的章节加载策略

---

## 🔧 使用方法

### **1. 初始化 TTS 服务**

```dart
import 'package:legado_flutter/services/tts_read_aloud_service.dart';

// 获取单例实例
final ttsService = TtsReadAloudService();

// 初始化 TTS 引擎
await ttsService.initialize();
```

---

### **2. 设置章节加载回调**

**重要**：必须在使用前设置回调函数，否则无法实现跨章节朗读。

#### **方式 1：在 Widget 中设置（推荐）**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/models/read_book.dart';
import 'package:legado_flutter/services/tts_read_aloud_service.dart';

class ReadingPage extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readBook = ref.read(readBookProvider.notifier);
    final ttsService = TtsReadAloudService();

    // 设置加载下一章回调
    ttsService.onLoadNextChapter = () async {
      final success = await readBook.moveToNextChapter(false);
      if (success) {
        return readBook.contentList; // 返回新章节的内容列表
      }
      return null; // 没有下一章
    };

    // 设置加载上一章回调
    ttsService.onLoadPrevChapter = () async {
      final success = await readBook.moveToPrevChapter(false);
      if (success) {
        return readBook.contentList; // 返回新章节的内容列表
      }
      return null; // 没有上一章
    };

    return Scaffold(
      // ... UI 代码
    );
  }
}
```

#### **方式 2：在 Service 层设置**

```dart
class ReadAloudManager {
  final TtsReadAloudService _ttsService = TtsReadAloudService();
  
  void initialize(WidgetRef ref) {
    final readBook = ref.read(readBookProvider.notifier);
    
    _ttsService.onLoadNextChapter = () async {
      final success = await readBook.moveToNextChapter(false);
      return success ? readBook.contentList : null;
    };
    
    _ttsService.onLoadPrevChapter = () async {
      final success = await readBook.moveToPrevChapter(false);
      return success ? readBook.contentList : null;
    };
  }
}
```

---

### **3. 开始朗读**

```dart
// 准备待朗读的文本列表（通常是当前章节的分段内容）
final contentList = [
  '第一段文本...',
  '第二段文本...',
  '第三段文本...',
];

// 开始朗读
await ttsService.play(
  contentList: contentList,
  startIndex: 0,   // 从第一段开始
  startPos: 0,     // 从头开始
);
```

---

### **4. 播放控制**

```dart
// 暂停
await ttsService.pause();

// 继续
await ttsService.resume();

// 停止
await ttsService.stop();

// 下一段
await ttsService.nextParagraph();

// 上一段
await ttsService.prevParagraph();

// 跳转到指定位置
await ttsService.seek(5, position: 100); // 第6段，第100字符
```

---

### **5. 监听状态变化**

```dart
// 监听朗读状态
ttsService.statusStream.listen((status) {
  switch (status) {
    case TtsStatus.speaking:
      print('正在朗读');
      break;
    case TtsStatus.paused:
      print('已暂停');
      break;
    case TtsStatus.idle:
      print('空闲');
      break;
    case TtsStatus.error:
      print('错误');
      break;
  }
});
```

---

### **6. 调整参数**

```dart
// 调整语速（0.5 - 2.0）
await ttsService.setSpeechRate(1.5);

// 调整音调（0.5 - 2.0）
await ttsService.setPitch(1.2);

// 调整音量（0.0 - 1.0）
await ttsService.setVolume(0.8);

// 更新完整配置
await ttsService.updateConfig(TtsConfig(
  speechRate: 1.5,
  pitch: 1.2,
  volume: 0.8,
  language: 'zh-CN',
));
```

---

## 🔄 跨章节朗读流程

### **自动加载下一章**

```
当前章节朗读完毕
    ↓
触发 _nextParagraph()
    ↓
检测到 _currentIndex >= contentList.length
    ↓
调用 _loadNextChapter()
    ↓
执行 onLoadNextChapter 回调
    ↓
ReadBook.moveToNextChapter()
    ↓
获取新章节内容列表
    ↓
更新 _contentList、_currentIndex、_paragraphStartPos
    ↓
继续朗读 _speakNextParagraph()
```

### **自动加载上一章**

```
用户点击"上一段"
    ↓
触发 prevParagraph()
    ↓
调用 _prevParagraph()
    ↓
检测到 _currentIndex < 0
    ↓
调用 _loadPrevChapter()
    ↓
执行 onLoadPrevChapter 回调
    ↓
ReadBook.moveToPrevChapter()
    ↓
获取新章节内容列表
    ↓
更新 _contentList、_currentIndex（最后一段）、_paragraphStartPos
    ↓
继续朗读 _speakNextParagraph()
```

---

## 📊 与原项目对比

| 特性 | 原项目 (Kotlin) | Flutter 项目 (Dart) | 状态 |
|------|----------------|-------------------|------|
| **TTS 引擎** | Android TextToSpeech | flutter_tts | ✅ 跨平台 |
| **章节加载** | ReadBook.moveToNextChapter | 回调机制 | ✅ 等效 |
| **跨平台** | ❌ 仅 Android | ✅ iOS/Android/Windows | ✅ 更优 |
| **架构设计** | Service + ReadBook | Service + 回调 | ✅ 解耦 |
| **代码行数** | ~775 行 | ~620 行 | ✅ 更简洁 |

---

## ⚠️ 注意事项

### **1. 必须设置回调**

如果不设置 `onLoadNextChapter` 和 `onLoadPrevChapter`，跨章节朗读将无法工作：

```dart
// ❌ 错误：未设置回调
await ttsService.play(contentList: contentList);
// 当朗读完当前章节后，会停止并打印："未设置 onLoadNextChapter 回调，停止朗读"

// ✅ 正确：设置回调
ttsService.onLoadNextChapter = () async {
  // ... 加载下一章的逻辑
};
await ttsService.play(contentList: contentList);
```

---

### **2. 回调返回值**

回调函数必须返回 `Future<List<String>?>`：

```dart
// ✅ 正确：返回内容列表或 null
ttsService.onLoadNextChapter = () async {
  final success = await readBook.moveToNextChapter(false);
  return success ? readBook.contentList : null;
};

// ❌ 错误：忘记返回
ttsService.onLoadNextChapter = () async {
  await readBook.moveToNextChapter(false);
  // 缺少 return 语句
};
```

---

### **3. 资源释放**

使用完毕后记得释放资源：

```dart
@override
void dispose() {
  ttsService.dispose();
  super.dispose();
}
```

---

## 💡 最佳实践

### **1. 在页面初始化时设置回调**

```dart
class ReadingPage extends ConsumerStatefulWidget {
  @override
  ConsumerState<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends ConsumerState<ReadingPage> {
  late final TtsReadAloudService _ttsService;

  @override
  void initState() {
    super.initState();
    _ttsService = TtsReadAloudService();
    _setupCallbacks();
  }

  void _setupCallbacks() {
    final readBook = ref.read(readBookProvider.notifier);
    
    _ttsService.onLoadNextChapter = () async {
      final success = await readBook.moveToNextChapter(false);
      return success ? readBook.contentList : null;
    };
    
    _ttsService.onLoadPrevChapter = () async {
      final success = await readBook.moveToPrevChapter(false);
      return success ? readBook.contentList : null;
    };
  }

  @override
  void dispose() {
    _ttsService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ... UI 代码
  }
}
```

---

### **2. 处理加载失败**

```dart
ttsService.onLoadNextChapter = () async {
  try {
    final success = await readBook.moveToNextChapter(false);
    if (!success) {
      // 显示提示
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已经是最后一章')),
      );
      return null;
    }
    return readBook.contentList;
  } catch (e) {
    // 记录错误
    print('加载下一章失败: $e');
    return null;
  }
};
```

---

### **3. 监听章节切换事件**

```dart
// 可以在 ReadBook 中添加事件通知
readBook.chapterChangedStream.listen((event) {
  print('章节切换: ${event.newChapter.title}');
  
  // 更新 UI
  setState(() {
    currentChapterIndex = event.newIndex;
  });
});
```

---

## 🔗 相关资源

- **TTS 服务**：[tts_read_aloud_service.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/tts_read_aloud_service.dart)
- **ReadBook 模块**：[read_book.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/models/read_book.dart)
- **原项目实现**：[BaseReadAloudService.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/service/BaseReadAloudService.kt)

---

## 📝 总结

### **已完成**

- ✅ 实现跨章节连续朗读功能
- ✅ 提供灵活的回调机制
- ✅ 支持 iOS、Android、Windows 全平台
- ✅ 完整的错误处理和日志输出
- ✅ 详细的文档和使用示例

### **核心优势**

1. **解耦设计**：TTS Service 不直接依赖 ReadBook，通过回调实现松耦合
2. **跨平台兼容**：不依赖 Android 特定的 API
3. **易于测试**：可以单独测试 TTS 逻辑，无需集成 ReadBook
4. **灵活扩展**：可以轻松替换章节加载策略

### **TODO 完成度**

| TODO 项 | 状态 | 说明 |
|--------|------|------|
| 加载下一章 | ✅ 完成 | 通过 `onLoadNextChapter` 回调实现 |
| 加载上一章 | ✅ 完成 | 通过 `onLoadPrevChapter` 回调实现 |

**TTS 朗读服务已达到 100% 完成度！** 🎊
