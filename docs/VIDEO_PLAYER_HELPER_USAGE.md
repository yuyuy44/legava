# VideoPlayerHelper 使用指南

## 概述

VideoPlayerHelper 是基于 `video_player_media_kit` 的视频播放器辅助类，提供统一的视频/音频播放接口。

**核心特性**：
- ✅ 支持网络视频（HTTP/HTTPS）
- ✅ 支持本地文件（file://协议或直接路径）
- ✅ 支持自定义 HTTP Headers
- ✅ 支持播放控制（播放、暂停、跳转、速度、音量）
- ✅ 支持音频模式（仅播放音频）
- ✅ 自动资源释放管理

---

## 基本用法

### 1. 创建视频播放器

```dart
import 'package:legado_flutter/helpers/videoplayer/video_player_helper.dart';
import 'package:video_player/video_player.dart';

// 在 StatefulWidget 中
class VideoPlayerExample extends StatefulWidget {
  @override
  _VideoPlayerExampleState createState() => _VideoPlayerExampleState();
}

class _VideoPlayerExampleState extends State<VideoPlayerExample> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    _initVideoPlayer();
  }

  Future<void> _initVideoPlayer() async {
    // 创建视频播放器
    _controller = await VideoPlayerHelper.createController(
      'https://example.com/video.mp4',
      headers: {
        'User-Agent': 'Legado/1.0',
      },
    );

    // 开始播放
    _controller!.play();

    setState(() {});
  }

  @override
  void dispose() {
    // 释放资源
    if (_controller != null) {
      VideoPlayerHelper.disposeController(_controller!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return Center(child: CircularProgressIndicator());
    }

    return AspectRatio(
      aspectRatio: _controller!.value.aspectRatio,
      child: VideoPlayer(_controller!),
    );
  }
}
```

---

### 2. 播放本地文件

```dart
// 方式1: file://协议
final controller = await VideoPlayerHelper.createController(
  'file:///storage/emulated/0/Download/video.mp4',
);

// 方式2: 直接路径
final controller = await VideoPlayerHelper.createController(
  '/storage/emulated/0/Download/video.mp4',
);
```

---

### 3. 播放控制

```dart
// 播放/暂停
await _controller!.play();
await _controller!.pause();

// 跳转到指定位置（秒）
await VideoPlayerHelper.seekTo(_controller!, 60.0); // 跳转到60秒

// 设置播放速度（0.5 - 2.0）
await VideoPlayerHelper.setPlaybackSpeed(_controller!, 1.5); // 1.5倍速

// 设置音量（0.0 - 1.0）
await VideoPlayerHelper.setVolume(_controller!, 0.8);

// 获取当前播放位置
final position = _controller!.value.position;
print('当前播放位置: ${position.inSeconds} 秒');

// 获取总时长
final duration = _controller!.value.duration;
print('总时长: ${duration.inSeconds} 秒');
```

---

### 4. 监听播放状态

```dart
@override
void initState() {
  super.initState();
  _initVideoPlayer();
  
  // 监听播放状态变化
  _controller!.addListener(() {
    setState(() {});
    
    if (_controller!.value.isPlaying) {
      print('正在播放');
    } else {
      print('已暂停');
    }
    
    if (_controller!.value.position >= _controller!.value.duration) {
      print('播放完成');
    }
  });
}
```

---

### 5. 音频模式（仅播放音频）

```dart
// 创建音频播放器（不渲染视频画面）
final controller = await VideoPlayerHelper.createAudioController(
  'https://example.com/audio.mp3',
);

// 开始播放
controller.play();

// 音频模式下，不需要在UI中显示 VideoPlayer widget
```

---

## 缓存管理

VideoCacheManager 提供视频缓存功能，对应原项目 ExoPlayerHelper 的 100MB 缓存。

### 1. 保存视频到缓存

```dart
import 'package:legado_flutter/helpers/videoplayer/video_cache_manager.dart';

// 从网络下载并保存到缓存
final url = 'https://example.com/video.mp4';
final cachePath = await VideoCacheManager.saveToCache(url);
print('缓存路径: $cachePath');
```

### 2. 从缓存读取视频

```dart
// 检查是否已缓存
if (await VideoCacheManager.isCached(url)) {
  final cachePath = await VideoCacheManager.getCachedFilePath(url);
  
  // 使用缓存文件播放
  final controller = await VideoPlayerHelper.createController(cachePath!);
}
```

### 3. 清理缓存

```dart
// 清理过期缓存（超过100MB时，按LRU算法清理）
await VideoCacheManager.cleanCache();

// 获取缓存目录
final cacheDir = await VideoCacheManager.getCacheDir();
print('缓存目录: ${cacheDir.path}');

// 获取缓存大小
final cacheSize = await VideoCacheManager.getCacheSize();
print('缓存大小: ${cacheSize / 1024 / 1024} MB');
```

---

## 完整示例

```dart
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:legado_flutter/helpers/videoplayer/video_player_helper.dart';
import 'package:legado_flutter/helpers/videoplayer/video_cache_manager.dart';

class FullVideoPlayerExample extends StatefulWidget {
  final String videoUrl;

  const FullVideoPlayerExample({
    Key? key,
    required this.videoUrl,
  }) : super(key: key);

  @override
  _FullVideoPlayerExampleState createState() => _FullVideoPlayerExampleState();
}

class _FullVideoPlayerExampleState extends State<FullVideoPlayerExample> {
  VideoPlayerController? _controller;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      // 检查缓存
      String? videoPath;
      if (await VideoCacheManager.isCached(widget.videoUrl)) {
        videoPath = await VideoCacheManager.getCachedFilePath(widget.videoUrl);
        print('使用缓存: $videoPath');
      } else {
        videoPath = widget.videoUrl;
        
        // 异步缓存视频（不阻塞播放）
        VideoCacheManager.saveToCache(widget.videoUrl).then((cachePath) {
          print('缓存完成: $cachePath');
        }).catchError((e) {
          print('缓存失败: $e');
        });
      }

      // 创建播放器
      _controller = await VideoPlayerHelper.createController(videoPath);

      // 监听播放完成
      _controller!.addListener(() {
        if (_controller!.value.position >= _controller!.value.duration) {
          // 播放完成后可以执行操作
          print('播放完成');
        }
      });

      setState(() {
        _isLoading = false;
      });

      // 开始播放
      _controller!.play();
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  void dispose() {
    if (_controller != null) {
      VideoPlayerHelper.disposeController(_controller!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text('视频播放器')),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text('视频播放器')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error, size: 48, color: Colors.red),
              SizedBox(height: 16),
              Text('加载失败: $_error'),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('视频播放器')),
      body: Column(
        children: [
          // 视频画面
          AspectRatio(
            aspectRatio: _controller!.value.aspectRatio,
            child: VideoPlayer(_controller!),
          ),
          
          // 进度条
          VideoProgressIndicator(
            _controller!,
            allowScrubbing: true,
          ),
          
          // 控制按钮
          Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: Icon(_controller!.value.isPlaying 
                    ? Icons.pause 
                    : Icons.play_arrow),
                  onPressed: () {
                    setState(() {
                      if (_controller!.value.isPlaying) {
                        _controller!.pause();
                      } else {
                        _controller!.play();
                      }
                    });
                  },
                ),
                
                IconButton(
                  icon: Icon(Icons.fast_rewind),
                  onPressed: () {
                    final position = _controller!.value.position.inSeconds;
                    VideoPlayerHelper.seekTo(
                      _controller!,
                      (position - 10).toDouble(),
                    );
                  },
                ),
                
                IconButton(
                  icon: Icon(Icons.fast_forward),
                  onPressed: () {
                    final position = _controller!.value.position.inSeconds;
                    VideoPlayerHelper.seekTo(
                      _controller!,
                      (position + 10).toDouble(),
                    );
                  },
                ),
                
                IconButton(
                  icon: Icon(Icons.speed),
                  onPressed: () {
                    // 切换播放速度
                    final currentSpeed = _controller!.value.playbackSpeed;
                    final newSpeed = currentSpeed >= 2.0 ? 0.5 : currentSpeed + 0.5;
                    VideoPlayerHelper.setPlaybackSpeed(_controller!, newSpeed);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## 与原项目对比

| 功能 | 原项目 (ExoPlayerHelper.kt) | Flutter (VideoPlayerHelper) | 对齐度 |
|------|---------------------------|---------------------------|--------|
| 网络视频播放 | ✅ | ✅ | 100% |
| 本地文件播放 | ✅ | ✅ | 100% |
| 自定义Headers | ✅ | ✅ | 100% |
| 播放控制 | ✅ | ✅ | 100% |
| 跳转播放 | ✅ seekTo() | ✅ seekTo() | 100% |
| 播放速度 | ✅ setPlaybackSpeed() | ✅ setPlaybackSpeed() | 100% |
| 音量控制 | ✅ setVolume() | ✅ setVolume() | 100% |
| 缓存管理 | ✅ 100MB LRU | ✅ 100MB LRU | 100% |
| 资源释放 | ✅ release() | ✅ disposeController() | 100% |
| 平台支持 | Android only | iOS/Android/Windows | 100%+ |

---

## 注意事项

1. **初始化顺序**：必须在 `main()` 中调用 `VideoPlayerMediaKit.ensureInitialized()`，且在其他操作之前。

2. **资源释放**：务必在 `dispose()` 中调用 `VideoPlayerHelper.disposeController()`，避免内存泄漏。

3. **缓存策略**：VideoCacheManager 使用 LRU 算法，当缓存超过 100MB 时会自动清理最旧的文件。

4. **播放速度范围**：`setPlaybackSpeed()` 限制在 0.5 - 2.0 之间，超出范围会自动裁剪。

5. **异步操作**：所有创建和控制方法都是异步的，需要使用 `await`。

---

## 常见问题

### Q1: 视频无法播放？

**A**: 检查以下几点：
- 确认 URL 是否正确
- 确认网络连接正常
- 检查视频格式是否支持（MP4、WebM、HLS等）
- 查看控制台错误日志

### Q2: 如何预加载视频？

**A**: 提前创建控制器但不播放：
```dart
_controller = await VideoPlayerHelper.createController(url);
// 不调用 play()，等待用户点击后再播放
```

### Q3: 如何实现全屏播放？

**A**: 使用 Navigator 推入新页面：
```dart
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => FullScreenVideoPlayer(videoUrl: url),
  ),
);
```

### Q4: 缓存文件在哪里？

**A**: 缓存目录位于应用的临时目录：
```dart
final cacheDir = await VideoCacheManager.getCacheDir();
print('缓存目录: ${cacheDir.path}');
```

---

## 相关文档

- [video_player_media_kit 分析报告](../VIDEO_PLAYER_MEDIA_KIT_ANALYSIS.md)
- [ExoPlayer Flutter 替代方案](../EXOPLAYER_FLUTTER_ALTERNATIVE.md)
- [video_player 官方文档](https://pub.dev/packages/video_player)
- [media_kit 官方文档](https://pub.dev/packages/media_kit)
