# VideoPlayerHelper 快速参考

## 导入

```dart
import 'package:legado_flutter/helpers/helpers.dart';
// 或
import 'package:legado_flutter/helpers/videoplayer/video_player_helper.dart';
import 'package:legado_flutter/helpers/videoplayer/video_cache_manager.dart';
```

---

## 创建播放器

### 网络视频

```dart
final controller = await VideoPlayerHelper.createController(
  'https://example.com/video.mp4',
  headers: {'User-Agent': 'Legado/1.0'},
);
```

### 本地文件

```dart
// file://协议
final controller = await VideoPlayerHelper.createController(
  'file:///path/to/video.mp4',
);

// 直接路径
final controller = await VideoPlayerHelper.createController(
  '/path/to/video.mp4',
);
```

### 音频模式

```dart
final controller = await VideoPlayerHelper.createAudioController(
  'https://example.com/audio.mp3',
);
```

---

## 播放控制

```dart
// 播放/暂停
await controller.play();
await controller.pause();

// 跳转（秒）
await VideoPlayerHelper.seekTo(controller, 60.0);

// 速度（0.5-2.0）
await VideoPlayerHelper.setPlaybackSpeed(controller, 1.5);

// 音量（0.0-1.0）
await VideoPlayerHelper.setVolume(controller, 0.8);

// 获取位置
final position = controller.value.position; // Duration
final duration = controller.value.duration; // Duration
```

---

## 缓存管理

```dart
// 检查缓存
if (await VideoCacheManager.isCached(url)) {
  final path = await VideoCacheManager.getCachedFilePath(url);
}

// 保存缓存
final cachePath = await VideoCacheManager.saveToCache(url);

// 清理缓存
await VideoCacheManager.cleanCache();

// 获取大小
final size = await VideoCacheManager.getCacheSize(); // bytes
```

---

## 资源释放

```dart
@override
void dispose() {
  if (_controller != null) {
    VideoPlayerHelper.disposeController(_controller!);
  }
  super.dispose();
}
```

---

## 监听状态

```dart
controller.addListener(() {
  setState(() {});
  
  if (controller.value.isPlaying) {
    print('正在播放');
  }
  
  if (controller.value.position >= controller.value.duration) {
    print('播放完成');
  }
});
```

---

## UI组件

```dart
// 视频画面
AspectRatio(
  aspectRatio: controller.value.aspectRatio,
  child: VideoPlayer(controller),
)

// 进度条
VideoProgressIndicator(controller, allowScrubbing: true)

// 控制按钮
IconButton(
  icon: Icon(controller.value.isPlaying 
    ? Icons.pause 
    : Icons.play_arrow),
  onPressed: () {
    setState(() {
      controller.value.isPlaying 
        ? controller.pause() 
        : controller.play();
    });
  },
)
```

---

## 完整示例

```dart
class VideoPlayerExample extends StatefulWidget {
  final String url;
  
  const VideoPlayerExample({Key? key, required this.url}) : super(key: key);

  @override
  _VideoPlayerExampleState createState() => _VideoPlayerExampleState();
}

class _VideoPlayerExampleState extends State<VideoPlayerExample> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _controller = await VideoPlayerHelper.createController(widget.url);
    _controller!.play();
    setState(() {});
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

## 注意事项

⚠️ **初始化顺序**: 必须在 `main()` 中调用 `VideoPlayerMediaKit.ensureInitialized()`

⚠️ **资源释放**: 务必在 `dispose()` 中释放控制器

⚠️ **异步操作**: 所有方法都是异步的，需要使用 `await`

⚠️ **速度范围**: 0.5 - 2.0，超出会自动裁剪

⚠️ **缓存限制**: 最大 100MB，LRU 自动清理

---

## 详细文档

📖 [VIDEO_PLAYER_HELPER_USAGE.md](./VIDEO_PLAYER_HELPER_USAGE.md) - 完整使用指南  
📖 [EXOPLAYER_FLUTTER_ALTERNATIVE.md](./EXOPLAYER_FLUTTER_ALTERNATIVE.md) - 方案分析  
📖 [VIDEO_PLAYER_INTEGRATION_SUMMARY.md](./VIDEO_PLAYER_INTEGRATION_SUMMARY.md) - 集成总结
