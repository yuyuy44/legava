# DownloadService Riverpod状态管理使用指南

**时间**: 2026-04-25  
**主题**: 如何使用Riverpod管理下载状态  
**方案**: **StateNotifier模式（推荐）** ✅

---

## 🎯 为什么选择Riverpod？

### 对比分析

| 维度 | 回调接口 | Riverpod StateNotifier |
|------|---------|------------------------|
| **项目一致性** | ❌ 不一致 | ✅ 与现有20+个Notifier一致 |
| **生命周期管理** | ❌ 手动管理 | ✅ 自动管理 |
| **多组件共享** | ❌ 需要重复注册 | ✅ 天然支持 |
| **类型安全** | ⚠️ 运行时检查 | ✅ 编译时检查 |
| **调试支持** | ❌ 无 | ✅ DevTools支持 |
| **测试友好** | ⚠️ 需要mock | ✅ Provider覆盖 |
| **代码复杂度** | 低 | 中 |
| **学习曲线** | 低 | 中（但项目已在使用） |

**结论**: ✅ **Riverpod是更好的选择**

---

## 📋 架构设计

```
┌─────────────────────────────────────┐
│         UI Layer (Widgets)          │
│  - DownloadPage                     │
│  - DownloadItem                     │
│  - DownloadProgress                 │
└──────────────┬──────────────────────┘
               │ ref.watch/downloadProvider)
               ▼
┌─────────────────────────────────────┐
│    DownloadNotifier (StateNotifier) │
│  - startDownload()                  │
│  - cancelDownload()                 │
│  - removeTask()                     │
│  - openDownload()                   │
└──────────────┬──────────────────────┘
               │ _service
               ▼
┌─────────────────────────────────────┐
│     DownloadService (Business)      │
│  - Dio下载逻辑                       │
│  - 文件管理                          │
│  - 进度跟踪                          │
└─────────────────────────────────────┘
```

---

## 💻 使用示例

### 1. 下载列表页面

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/download_notifier.dart';

class DownloadPage extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 监听下载状态
    final downloadState = ref.watch(downloadProvider);
    
    return Scaffold(
      appBar: AppBar(
        title: Text('下载管理'),
        actions: [
          IconButton(
            icon: Icon(Icons.delete_sweep),
            onPressed: () {
              // 清除已完成
              ref.read(downloadProvider.notifier).clearCompleted();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 统计信息
          Padding(
            padding: EdgeInsets.all(16),
            child: _buildStatistics(ref),
          ),
          
          // 下载列表
          Expanded(
            child: ListView.builder(
              itemCount: downloadState.tasks.length,
              itemBuilder: (context, index) {
                final task = downloadState.tasks.values.elementAt(index);
                return DownloadItem(task: task);
              },
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatistics(WidgetRef ref) {
    final stats = ref.watch(downloadStatisticsProvider);
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _statItem('总数', stats.total.toString()),
        _statItem('下载中', '${stats.downloading}'),
        _statItem('已完成', '${stats.completed}'),
        _statItem('失败', '${stats.failed}'),
      ],
    );
  }
  
  Widget _statItem(String label, String value) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 12)),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
```

---

### 2. 下载项组件

```dart
class DownloadItem extends ConsumerWidget {
  final DownloadTaskInfo task;

  const DownloadItem({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 文件名
            Text(
              task.fileName,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            
            // 进度条
            if (task.status == DownloadStatus.downloading)
              LinearProgressIndicator(
                value: task.progress / 100,
              ),
            
            // 进度文本
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${task.formattedDownloadedSize} / ${task.formattedTotalSize}'),
                Text(task.progressText),
              ],
            ),
            
            // 速度和时间
            if (task.status == DownloadStatus.downloading)
              Row(
                children: [
                  Text('${_formatSpeed(task.speed)}'),
                  Spacer(),
                  Text('剩余: ${_formatTime(task.remainingSeconds)}'),
                ],
              ),
            
            // 操作按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (task.status == DownloadStatus.downloading)
                  IconButton(
                    icon: Icon(Icons.cancel),
                    onPressed: () {
                      ref.read(downloadProvider.notifier).cancelDownload(task.id);
                    },
                  ),
                
                if (task.status == DownloadStatus.completed)
                  IconButton(
                    icon: Icon(Icons.open_in_new),
                    onPressed: () {
                      ref.read(downloadProvider.notifier).openDownload(task.id);
                    },
                  ),
                
                IconButton(
                  icon: Icon(Icons.delete),
                  onPressed: () {
                    ref.read(downloadProvider.notifier).removeTask(task.id);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  String _formatSpeed(int bytesPerSecond) {
    if (bytesPerSecond < 1024) return '$bytesPerSecond B/s';
    if (bytesPerSecond < 1024 * 1024) {
      return '${(bytesPerSecond / 1024).toStringAsFixed(1)} KB/s';
    }
    return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  }
  
  String _formatTime(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes}m ${secs}s';
  }
}
```

---

### 3. 开始下载

```dart
class DownloadButton extends ConsumerWidget {
  final String url;
  final String fileName;

  const DownloadButton({
    required this.url,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ElevatedButton.icon(
      icon: Icon(Icons.download),
      label: Text('下载'),
      onPressed: () async {
        try {
          // 开始下载
          final downloadId = await ref.read(downloadProvider.notifier).startDownload(
            url,
            fileName: fileName,
          );
          
          // 显示成功提示
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('开始下载: $fileName')),
          );
        } catch (e) {
          // 显示错误
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('下载失败: $e')),
          );
        }
      },
    );
  }
}
```

---

### 4. 监听单个任务

```dart
class DownloadProgressWatcher extends ConsumerWidget {
  final int downloadId;

  const DownloadProgressWatcher({required this.downloadId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 只监听特定任务，性能更优
    final task = ref.watch(downloadTaskProvider(downloadId));
    
    if (task == null) {
      return Text('任务不存在');
    }
    
    return Column(
      children: [
        Text(task.fileName),
        LinearProgressIndicator(value: task.progress / 100),
        Text('${task.progressText} - ${task.formattedDownloadedSize}'),
      ],
    );
  }
}
```

---

## 🔧 高级用法

### 1. 在Service中暴露Stream（可选优化）

如果需要实时更新进度，可以在DownloadService中添加Stream：

```dart
class DownloadService {
  // 添加进度流控制器
  final _progressController = StreamController<DownloadProgress>();
  Stream<DownloadProgress> get progressStream => _progressController.stream;
  
  void _updateProgress(DownloadTask task) {
    _progressController.add(DownloadProgress(
      id: task.id,
      fileName: task.fileName,
      downloadedBytes: task.downloadedBytes,
      totalBytes: task.totalBytes,
      status: task.status,
    ));
  }
}
```

然后在DownloadNotifier中监听：

```dart
class DownloadNotifier extends StateNotifier<DownloadState> {
  DownloadNotifier(this._service) : super(const DownloadState()) {
    // 监听进度流
    _service.progressStream.listen((progress) {
      _updateTaskProgress(progress);
    });
  }
  
  void _updateTaskProgress(DownloadProgress progress) {
    final newTasks = Map<int, DownloadTaskInfo>.from(state.tasks);
    final existingTask = newTasks[progress.id];
    
    if (existingTask != null) {
      newTasks[progress.id] = existingTask.copyWith(
        downloadedBytes: progress.downloadedBytes,
        totalBytes: progress.totalBytes,
        status: progress.status,
      );
      
      state = state.copyWith(tasks: newTasks);
    }
  }
}
```

---

### 2. 持久化下载列表

```dart
class DownloadNotifier extends StateNotifier<DownloadState> {
  DownloadNotifier(this._service) : super(const DownloadState()) {
    _loadSavedDownloads();
  }
  
  Future<void> _loadSavedDownloads() async {
    // 从本地存储加载之前的下载任务
    // TODO: 实现持久化逻辑
  }
  
  Future<void> _saveDownloads() async {
    // 保存下载任务到本地存储
    // TODO: 实现持久化逻辑
  }
}
```

---

### 3. 批量操作

```dart
class DownloadNotifier extends StateNotifier<DownloadState> {
  /// 取消所有下载
  void cancelAll() {
    for (final id in state.downloadingIds) {
      _service.cancelDownload(id);
    }
    
    state = state.copyWith(
      downloadingIds: [],
      failedIds: [...state.failedIds, ...state.downloadingIds],
    );
  }
  
  /// 重试失败的下载
  Future<void> retryFailed() async {
    for (final id in state.failedIds) {
      final task = state.tasks[id];
      if (task != null) {
        try {
          await _service.startDownload(task.url, fileName: task.fileName);
        } catch (e) {
          print('重试失败: $e');
        }
      }
    }
  }
}
```

---

## 📊 性能优化

### 1. 选择性监听

```dart
// ❌ 不好：监听整个状态，任何变化都会重建
final state = ref.watch(downloadProvider);

// ✅ 好：只监听需要的部分
final tasks = ref.watch(downloadProvider.select((state) => state.tasks));
final downloadingIds = ref.watch(downloadProvider.select((state) => state.downloadingIds));
```

### 2. 使用family provider

```dart
// 为每个任务创建独立的provider
final downloadTaskProvider = Provider.family<DownloadTaskInfo?, int>((ref, id) {
  final state = ref.watch(downloadProvider);
  return state.getTask(id);
});

// 使用时
final task = ref.watch(downloadTaskProvider(downloadId));
```

---

## 🧪 测试示例

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  test('下载状态更新', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    
    final notifier = container.read(downloadProvider.notifier);
    
    // 模拟开始下载
    // TODO: mock DownloadService
    
    // 验证状态更新
    final state = container.read(downloadProvider);
    expect(state.downloadingIds.length, equals(1));
  });
}
```

---

## ✅ 总结

### 优势

1. ✅ **与项目架构一致** - 使用相同的Riverpod模式
2. ✅ **自动生命周期管理** - 无需手动订阅/取消订阅
3. ✅ **类型安全** - 编译时检查，减少运行时错误
4. ✅ **易于测试** - Provider覆盖机制
5. ✅ **强大的DevTools** - 可视化状态变化
6. ✅ **性能优化** - 选择性监听，避免不必要的重建

### 最佳实践

1. ✅ 使用`select()`进行细粒度监听
2. ✅ 使用`family` provider管理单个任务
3. ✅ 保持State不可变（使用copyWith）
4. ✅ 在Notifier中处理业务逻辑
5. ✅ UI层只负责显示和用户交互

---

## 📚 参考资源

- Riverpod官方文档: https://riverpod.dev/
- 项目中的其他Notifier示例: `lib/models/audio_play.dart`
- DownloadService实现: `lib/services/download_service.dart`
- DownloadNotifier实现: `lib/models/download_notifier.dart`
