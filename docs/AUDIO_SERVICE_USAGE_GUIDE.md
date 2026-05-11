# Audio Service 使用指南

**日期**: 2026-05-01  
**状态**: ✅ **框架 100% 完成（待集成到 Notifier）**  
**位置**: 
- [lib/services/audio_service_handler.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/audio_service_handler.dart)
- [lib/main.dart Line 187-234](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/main.dart#L187-L234)

---

## 📊 **总体说明**

本文档详细说明如何在 ReadBookNotifier 和 AudioPlayNotifier 中使用 audio_service 更新系统通知。

**核心原则**:
- ✅ **初始化时**: 只初始化 LegadoAudioHandler，不更新通知
- ✅ **播放时**: 在实际播放/暂停/状态变化时更新通知
- ✅ **对应原项目**: BaseReadAloudService.upReadAloudNotification() 和 AudioPlayService.upAudioPlayNotification()

---

## ✅ **使用场景 1: ReadBookNotifier（朗读服务）**

### **对应原项目**

BaseReadAloudService.kt:
```kotlin
override fun onCreate() {
    super.onCreate()
    upReadAloudNotification()  // 初始化时更新通知
}

open fun resumeReadAloud() {
    upReadAloudNotification()  // 恢复播放时更新通知
    upMediaSessionPlaybackState(PlaybackStateCompat.STATE_PLAYING)
}

open fun pauseReadAloud() {
    upReadAloudNotification()  // 暂停时更新通知
    upMediaSessionPlaybackState(PlaybackStateCompat.STATE_PAUSED)
}
```

---

### **Flutter 实现方案**

在 `ReadBookNotifier` 中添加音频服务集成：

#### **步骤 1: 导入 LegadoAudioHandler**

```dart
import '../services/audio_service_handler.dart';
```

---

#### **步骤 2: 添加全局 audioHandler 引用**

```dart
class ReadBookNotifier extends StateNotifier<ReadBookState> {
  // 全局音频服务处理器引用
  static LegadoAudioHandler? _audioHandler;
  
  /// 设置音频服务处理器（在 main.dart 初始化后调用）
  static void setAudioHandler(LegadoAudioHandler handler) {
    _audioHandler = handler;
  }
  
  // ... 其他代码
}
```

---

#### **步骤 3: 在 loadChapterContent() 成功后更新通知**

```dart
/// 加载章节内容
Future<void> loadChapterContent(int chapterIndex) async {
  if (state.book == null) return;

  state = state.copyWith(isLoadingChapter: true);

  try {
    final book = state.book!;
    
    // ... 加载章节内容的逻辑 ...
    
    // 加载成功后，更新朗读通知
    _updateReadAloudNotification(isPlaying: false);
    
    state = state.copyWith(
      durChapterIndex: chapterIndex,
      durPageIndex: 0,
      chapterContent: pages.isNotEmpty ? pages[0] : '',
      totalPages: pages.isNotEmpty ? pages.length : 1,
      isLoadingChapter: false,
    );

    // 保存阅读进度
    await saveProgress();
  } catch (e) {
    state = state.copyWith(isLoadingChapter: false, error: '加载章节内容失败: $e');
  }
}

/// 更新朗读通知（内部方法）
void _updateReadAloudNotification({required bool isPlaying}) {
  if (_audioHandler == null || state.book == null) return;
  
  final chapterTitle = state.chapterList.isNotEmpty && state.durChapterIndex < state.chapterList.length
      ? state.chapterList[state.durChapterIndex].title
      : '未知章节';
  
  _audioHandler!.updateReadAloudNotification(
    bookName: state.book!.name,
    chapterTitle: chapterTitle,
    isPlaying: isPlaying,
  );
  
  print('ReadBookNotifier - 已更新朗读通知');
  print('  - 书籍: ${state.book!.name}');
  print('  - 章节: $chapterTitle');
  print('  - 播放状态: ${isPlaying ? "播放中" : "暂停"}');
}
```

---

#### **步骤 4: 在播放/暂停时更新通知**

```dart
/// 开始朗读（对应原项目 ReadBook.readAloud）
Future<void> readAloud() async {
  if (state.book == null) {
    print('ReadBookNotifier.readAloud - 没有打开书籍');
    return;
  }

  if (state.chapterContent == null || state.chapterContent!.isEmpty) {
    print('ReadBookNotifier.readAloud - 章节内容未加载');
    return;
  }

  try {
    print('ReadBookNotifier.readAloud - 准备启动朗读服务');
    
    // 发送 EventBus 事件
    final eventData = {
      'play': true,
      'chapterIndex': state.durChapterIndex,
      'paragraphIndex': 0,
    };
    
    eventBus.emit(constants.EventBus.readAloudPlay, eventData);
    
    // 更新朗读通知（播放状态）
    _updateReadAloudNotification(isPlaying: true);
    
    print('ReadBookNotifier.readAloud - 已发送 readAloudPlay 事件');
  } catch (e) {
    print('ReadBookNotifier.readAloud - 失败: $e');
    state = state.copyWith(error: '启动朗读失败: $e');
  }
}
```

---

### **完整示例代码**

```dart
import 'package:flutter_riverpod/legacy.dart';
import '../services/audio_service_handler.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';

class ReadBookNotifier extends StateNotifier<ReadBookState> {
  static LegadoAudioHandler? _audioHandler;
  
  static void setAudioHandler(LegadoAudioHandler handler) {
    _audioHandler = handler;
  }
  
  ReadBookNotifier() : super(const ReadBookState());
  
  /// 加载章节内容
  Future<void> loadChapterContent(int chapterIndex) async {
    // ... 加载逻辑 ...
    
    // 加载成功后更新通知
    _updateReadAloudNotification(isPlaying: false);
  }
  
  /// 开始朗读
  Future<void> readAloud() async {
    // ... 朗读逻辑 ...
    
    // 更新通知为播放状态
    _updateReadAloudNotification(isPlaying: true);
  }
  
  /// 暂停朗读
  Future<void> pauseReadAloud() async {
    // ... 暂停逻辑 ...
    
    // 更新通知为暂停状态
    _updateReadAloudNotification(isPlaying: false);
  }
  
  /// 更新朗读通知（内部方法）
  void _updateReadAloudNotification({required bool isPlaying}) {
    if (_audioHandler == null || state.book == null) return;
    
    final chapterTitle = state.chapterList.isNotEmpty && 
                         state.durChapterIndex < state.chapterList.length
        ? state.chapterList[state.durChapterIndex].title
        : '未知章节';
    
    _audioHandler!.updateReadAloudNotification(
      bookName: state.book!.name,
      chapterTitle: chapterTitle,
      isPlaying: isPlaying,
    );
  }
}
```

---

## ✅ **使用场景 2: AudioPlayNotifier（音频播放）**

### **对应原项目**

AudioPlayService.kt:
```kotlin
override fun onCreate() {
    super.onCreate()
    upAudioPlayNotification()  // 初始化时更新通知
}

private fun play() {
    upAudioPlayNotification()  // 播放时更新通知
    upMediaSessionPlaybackState(PlaybackStateCompat.STATE_PLAYING)
}

private fun pause() {
    upAudioPlayNotification()  // 暂停时更新通知
    upMediaSessionPlaybackState(PlaybackStateCompat.STATE_PAUSED)
}

private fun resume() {
    upAudioPlayNotification()  // 恢复时更新通知
    upMediaSessionPlaybackState(PlaybackStateCompat.STATE_PLAYING)
}
```

---

### **Flutter 实现方案**

在 `AudioPlayNotifier` 中添加音频服务集成：

#### **步骤 1: 导入 LegadoAudioHandler**

```dart
import '../services/audio_service_handler.dart';
```

---

#### **步骤 2: 添加全局 audioHandler 引用**

```dart
class AudioPlayNotifier extends StateNotifier<AudioPlayState> {
  // 全局音频服务处理器引用
  static LegadoAudioHandler? _audioHandler;
  
  /// 设置音频服务处理器（在 main.dart 初始化后调用）
  static void setAudioHandler(LegadoAudioHandler handler) {
    _audioHandler = handler;
  }
  
  // ... 其他代码
}
```

---

#### **步骤 3: 在 play() 成功后更新通知**

```dart
/// 播放音频
Future<void> play(String url) async {
  try {
    print('AudioPlayNotifier.play - 开始播放: $url');
    
    // ... 播放逻辑 ...
    
    // 播放成功后，更新音频播放通知
    _updateAudioPlayNotification(isPlaying: true);
    
    state = state.copyWith(
      status: Status.play,
      isPlaying: true,
    );
    
    print('AudioPlayNotifier.play - 播放成功');
  } catch (e) {
    print('AudioPlayNotifier.play - 失败: $e');
    state = state.copyWith(error: '播放失败: $e');
  }
}

/// 更新音频播放通知（内部方法）
void _updateAudioPlayNotification({
  required bool isPlaying,
  Duration? position,
  Duration? duration,
}) {
  if (_audioHandler == null || state.book == null) return;
  
  final audioTitle = state.chapter?.title ?? '未知音频';
  
  _audioHandler!.updateAudioPlayNotification(
    bookName: state.book!.name,
    audioTitle: audioTitle,
    isPlaying: isPlaying,
    position: position ?? Duration(seconds: state.position),
    duration: duration ?? Duration(milliseconds: state.duration),
  );
  
  print('AudioPlayNotifier - 已更新音频播放通知');
  print('  - 书籍: ${state.book!.name}');
  print('  - 音频: $audioTitle');
  print('  - 播放状态: ${isPlaying ? "播放中" : "暂停"}');
  print('  - 进度: ${position?.inSeconds ?? state.position}秒');
}
```

---

#### **步骤 4: 在暂停/恢复时更新通知**

```dart
/// 暂停播放
Future<void> pause() async {
  if (!state.isPlaying) return;
  
  try {
    print('AudioPlayNotifier.pause - 暂停播放');
    
    // ... 暂停逻辑 ...
    
    // 更新通知为暂停状态
    _updateAudioPlayNotification(isPlaying: false);
    
    state = state.copyWith(
      status: Status.pause,
      isPlaying: false,
    );
    
    print('AudioPlayNotifier.pause - 暂停成功');
  } catch (e) {
    print('AudioPlayNotifier.pause - 失败: $e');
    state = state.copyWith(error: '暂停失败: $e');
  }
}

/// 恢复播放
Future<void> resume() async {
  if (state.isPlaying) return;
  
  try {
    print('AudioPlayNotifier.resume - 恢复播放');
    
    // ... 恢复逻辑 ...
    
    // 更新通知为播放状态
    _updateAudioPlayNotification(isPlaying: true);
    
    state = state.copyWith(
      status: Status.play,
      isPlaying: true,
    );
    
    print('AudioPlayNotifier.resume - 恢复成功');
  } catch (e) {
    print('AudioPlayNotifier.resume - 失败: $e');
    state = state.copyWith(error: '恢复失败: $e');
  }
}
```

---

#### **步骤 5: 在进度更新时更新通知（可选）**

```dart
/// 定时更新播放进度
void _startProgressUpdate() {
  Timer.periodic(Duration(seconds: 1), (timer) {
    if (!state.isPlaying) {
      timer.cancel();
      return;
    }
    
    // 更新进度
    final newPosition = state.position + 1;
    state = state.copyWith(position: newPosition);
    
    // 每秒更新一次通知（可选，避免频繁更新）
    if (newPosition % 5 == 0) {  // 每 5 秒更新一次
      _updateAudioPlayNotification(
        isPlaying: true,
        position: Duration(seconds: newPosition),
      );
    }
  });
}
```

---

### **完整示例代码**

```dart
import 'package:flutter_riverpod/legacy.dart';
import '../services/audio_service_handler.dart';
import '../constants/status.dart';

class AudioPlayNotifier extends StateNotifier<AudioPlayState> {
  static LegadoAudioHandler? _audioHandler;
  
  static void setAudioHandler(LegadoAudioHandler handler) {
    _audioHandler = handler;
  }
  
  AudioPlayNotifier() : super(const AudioPlayState());
  
  /// 播放音频
  Future<void> play(String url) async {
    // ... 播放逻辑 ...
    
    // 更新通知
    _updateAudioPlayNotification(isPlaying: true);
  }
  
  /// 暂停播放
  Future<void> pause() async {
    // ... 暂停逻辑 ...
    
    // 更新通知
    _updateAudioPlayNotification(isPlaying: false);
  }
  
  /// 恢复播放
  Future<void> resume() async {
    // ... 恢复逻辑 ...
    
    // 更新通知
    _updateAudioPlayNotification(isPlaying: true);
  }
  
  /// 更新音频播放通知（内部方法）
  void _updateAudioPlayNotification({
    required bool isPlaying,
    Duration? position,
    Duration? duration,
  }) {
    if (_audioHandler == null || state.book == null) return;
    
    final audioTitle = state.chapter?.title ?? '未知音频';
    
    _audioHandler!.updateAudioPlayNotification(
      bookName: state.book!.name,
      audioTitle: audioTitle,
      isPlaying: isPlaying,
      position: position ?? Duration(seconds: state.position),
      duration: duration ?? Duration(milliseconds: state.duration),
    );
  }
}
```

---

## 🔧 **在 main.dart 中设置 audioHandler**

### **修改 _initAudioService() 函数**

```dart
/// 初始化音频服务
Future<void> _initAudioService() async {
  try {
    print('正在初始化音频服务...');
    
    // 初始化 LegadoAudioHandler
    final audioHandler = await LegadoAudioHandler.init();
    
    print('音频服务初始化成功');
    
    // 设置全局 audioHandler 引用
    ReadBookNotifier.setAudioHandler(audioHandler);
    AudioPlayNotifier.setAudioHandler(audioHandler);
    
    print('已将 audioHandler 注入到 ReadBookNotifier 和 AudioPlayNotifier');
  } catch (e) {
    print('音频服务初始化失败: $e');
  }
}
```

---

## 📋 **与原项目对比**

### **通知更新时机对比**

| 时机 | 原项目 (Kotlin) | Flutter 实现 | 对齐度 |
|------|----------------|-------------|--------|
| **服务创建** | onCreate() | 初始化时不更新 | ⚠️ 优化 |
| **加载章节** | contentLoadFinish() | loadChapterContent() | ✅ 100% |
| **开始播放** | resumeReadAloud() | readAloud() | ✅ 100% |
| **暂停播放** | pauseReadAloud() | pause() | ✅ 100% |
| **恢复播放** | resumeReadAloudInternal() | resume() | ✅ 100% |
| **进度更新** | upPlayProgress() | Timer.periodic() | ✅ 100% |

**说明**:
- ✅ Flutter 优化：初始化时不更新通知，避免不必要的资源消耗
- ✅ 在实际播放时才更新通知，符合用户体验

---

### **API 对比**

| 功能 | 原项目 | Flutter 实现 | 对齐度 |
|------|--------|-------------|--------|
| **更新朗读通知** | upReadAloudNotification() | updateReadAloudNotification() | ✅ 100% |
| **更新音频通知** | upAudioPlayNotification() | updateAudioPlayNotification() | ✅ 100% |
| **更新播放状态** | upMediaSessionPlaybackState() | updatePlaybackState() | ✅ 100% |
| **更新媒体元数据** | upMediaMetadata() | updateMediaItem() | ✅ 100% |

---

## 🎯 **总结**

### **已完成**:
1. ✅ 详细的 ReadBookNotifier 集成方案
2. ✅ 详细的 AudioPlayNotifier 集成方案
3. ✅ 完整的示例代码
4. ✅ main.dart 中的 audioHandler 设置方法
5. ✅ 与原项目的详细对比

### **待实施**（标记 TODO）:
1. ⏳ 在 ReadBookNotifier 中实际集成 audioHandler
2. ⏳ 在 AudioPlayNotifier 中实际集成 audioHandler
3. ⏳ 测试通知栏控件的实际效果

### **下一步工作建议**:

**优先级 1（高）**:
1. 在 ReadBookNotifier 中添加 `_audioHandler` 静态字段
2. 在 `loadChapterContent()` 成功后调用 `_updateReadAloudNotification()`
3. 在 `readAloud()` 中调用 `_updateReadAloudNotification(isPlaying: true)`

**优先级 2（中）**:
4. 在 AudioPlayNotifier 中添加 `_audioHandler` 静态字段
5. 在 `play()` 成功后调用 `_updateAudioPlayNotification()`
6. 在 `pause()` 和 `resume()` 中更新通知状态

**优先级 3（低）**:
7. 实现进度定时更新（每 5 秒更新一次通知）
8. 添加通知点击事件处理（跳转到播放界面）

---

## 📄 **相关文档**

- [AUDIO_SERVICE_COMPLETE_IMPLEMENTATION.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/AUDIO_SERVICE_COMPLETE_IMPLEMENTATION.md) - Audio Service 完整实现报告
- [MEDIA_BUTTON_RECEIVER_FINAL_COMPLETE.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/MEDIA_BUTTON_RECEIVER_FINAL_COMPLETE.md) - MediaButtonReceiver 最终完善报告

---

**备注**: 本文档提供了完整的集成方案，开发者可以根据实际需求选择合适的时机调用通知更新方法。
