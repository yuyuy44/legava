/// 下载服务 - 对应原 Android 项目的 service/DownloadService.kt
///
/// 负责通用文件下载管理
library;

import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// 下载进度事件（用于Stream）
class DownloadProgressEvent {
  final int id;
  final String fileName;
  final int downloadedBytes;
  final int totalBytes;
  final DownloadStatus status;
  final String? error;

  const DownloadProgressEvent({
    required this.id,
    required this.fileName,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.status,
    this.error,
  });

  double get progress =>
      totalBytes > 0 ? (downloadedBytes / totalBytes * 100).clamp(0, 100) : 0;
}

/// 下载状态
enum DownloadStatus {
  waiting, // 等待中（对应原项目 STATUS_PENDING）
  downloading, // 下载中（对应原项目 STATUS_RUNNING）
  completed, // 已完成（对应原项目 STATUS_SUCCESSFUL）
  failed, // 失败（对应原项目 STATUS_FAILED）
  paused, // 已暂停（对应原项目 STATUS_PAUSED）
  cancelled, // 已取消
}

/// 下载任务
class DownloadTask {
  /// 下载ID（对应原项目 downloadId）
  final int id;

  /// 任务ID（字符串格式，用于Map键）
  final String taskId;

  /// 下载URL
  final String url;

  /// 保存路径
  final String savePath;

  /// 文件名
  final String fileName;

  /// 文件大小（字节）
  int totalBytes;

  /// 已下载字节
  int downloadedBytes;

  /// 状态
  DownloadStatus status;

  /// 错误信息
  String? error;

  /// 开始时间
  DateTime? startTime;

  /// 结束时间
  DateTime? endTime;

  /// Dio CancelToken（用于取消下载）
  CancelToken? cancelToken;

  DownloadTask({
    required this.id,
    required this.url,
    required this.savePath,
    String? fileName,
    this.totalBytes = 0,
    this.downloadedBytes = 0,
    this.status = DownloadStatus.waiting,
    this.error,
    this.startTime,
    this.endTime,
    this.cancelToken,
  }) : taskId = id.toString(),
       fileName = (fileName == null || fileName.isEmpty)
           ? path.basename(url)
           : fileName;

  /// 获取进度百分比
  double get progressPercent {
    if (totalBytes == 0) return 0.0;
    return downloadedBytes / totalBytes * 100;
  }

  /// 获取下载速度（字节/秒）
  double get downloadSpeed {
    if (startTime == null || downloadedBytes == 0) return 0.0;

    final elapsed = DateTime.now().difference(startTime!).inSeconds;
    if (elapsed == 0) return 0.0;

    return downloadedBytes / elapsed;
  }

  /// 预计剩余时间（秒）
  int get estimatedRemainingSeconds {
    if (downloadSpeed == 0) return 0;

    final remaining = totalBytes - downloadedBytes;
    return (remaining / downloadSpeed).round();
  }

  /// 格式化文件大小
  String get formattedTotalSize => _formatBytes(totalBytes);

  /// 格式化已下载大小
  String get formattedDownloadedSize => _formatBytes(downloadedBytes);

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

/// 下载服务
class DownloadService {
  static final DownloadService _instance = DownloadService._internal();
  factory DownloadService() => _instance;
  DownloadService._internal();

  /// 下载任务映射（taskId -> DownloadTask）
  final Map<String, DownloadTask> _tasks = {};

  /// 已完成的下载ID集合（对应原项目 completeDownloads）
  final Set<int> _completeDownloads = {};

  /// Dio实例
  final Dio _dio = Dio();

  /// 进度流控制器（对应原项目通知更新）
  final StreamController<DownloadProgressEvent> _progressController =
      StreamController<DownloadProgressEvent>.broadcast();

  /// 进度流（供外部监听）
  Stream<DownloadProgressEvent> get progressStream =>
      _progressController.stream;

  /// 状态检查定时器（对应原项目 upStateJob）
  Timer? _checkTimer;

  /// 是否正在运行
  bool _isRunning = false;

  /// 下一个下载ID（对应原项目 downloads.size）
  int _nextId = 1;

  /// 所有任务
  Map<String, DownloadTask> get tasks => Map.unmodifiable(_tasks);

  /// 是否正在运行
  bool get isRunning => _isRunning;

  /// 活跃下载数
  int get activeDownloadCount =>
      _tasks.values.where((t) => t.status == DownloadStatus.downloading).length;

  /// 启动服务（对应原项目 onCreate + checkDownloadState）
  void start() {
    if (_isRunning) return;

    _isRunning = true;

    // 定期检查任务状态（对应原项目 delay(1000) L157）
    _checkTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _queryState();
    });
  }

  /// 停止服务（对应原项目 onDestroy）
  void stop() {
    _isRunning = false;
    _checkTimer?.cancel();
    _checkTimer = null;
    _dio.close();

    // 关闭进度流
    _progressController.close();
  }

  /// 开始下载（对应原项目 startDownload）
  ///
  /// [url] 下载地址
  /// [fileName] 文件名（可选，默认从URL提取）
  /// 返回下载ID
  Future<int> startDownload(String? url, {String? fileName}) async {
    // 对应原项目 L91-96: 如果url或fileName为空，且没有任务，则停止服务
    if (url == null || url.isEmpty || fileName == null || fileName.isEmpty) {
      if (_tasks.isEmpty) {
        stop();
      }
      throw Exception('URL或文件名不能为空');
    }

    // 检查是否已在下载列表（对应原项目 L97-100）
    if (_tasks.values.any((task) => task.url == url)) {
      print('⚠️ 已在下载列表: $url');
      throw Exception('已在下载列表');
    }

    try {
      // 生成下载ID（对应原项目 downloadManager.enqueue 返回的ID）
      final downloadId = _nextId++;

      // 确定文件名
      final taskFileName = fileName.isNotEmpty ? fileName : path.basename(url);

      // 获取下载目录（对应原项目 Environment.DIRECTORY_DOWNLOADS）
      final downloadsDir = await getDownloadsDirectory();
      if (downloadsDir == null) {
        throw Exception('无法获取下载目录');
      }

      final savePath = path.join(downloadsDir.path, taskFileName);

      // 创建下载任务
      final task = DownloadTask(
        id: downloadId,
        url: url,
        savePath: savePath,
        fileName: taskFileName,
        startTime: DateTime.now(),
        cancelToken: CancelToken(),
      );

      _tasks[task.taskId] = task;

      // 查询状态（对应原项目 L112）
      _queryState();

      // 启动状态检查（对应原项目 L113-115）
      if (_checkTimer == null) {
        start();
      }

      // 开始实际下载
      _executeDownload(task);

      return downloadId;
    } catch (e) {
      final msg = e is FileSystemException
          ? '下载出错: 没有存储权限' // 对应原项目 SecurityException
          : '下载出错: ${e.toString()}';
      print('❌ $msg');
      rethrow;
    }
  }

  /// 执行下载（核心逻辑）
  Future<void> _executeDownload(DownloadTask task) async {
    try {
      task.status = DownloadStatus.downloading;

      // 使用Dio下载文件（对应原项目 DownloadManager.Request）
      await _dio.download(
        task.url,
        task.savePath,
        cancelToken: task.cancelToken,
        onReceiveProgress: (received, total) {
          // 更新进度（对应原项目 queryState 中的进度更新）
          task.downloadedBytes = received;
          task.totalBytes = total > 0 ? total : 0;

          // 发送进度事件（对应原项目 upDownloadNotification）
          _emitProgressEvent(task);
        },
      );

      // 下载成功（对应原项目 successDownload）
      _successDownload(task.id);
    } catch (e) {
      if (e is DioException && e.type == DioExceptionType.cancel) {
        // 取消下载
        task.status = DownloadStatus.cancelled;
        task.endTime = DateTime.now();
        print('ℹ️ 下载已取消: ${task.fileName}');
      } else {
        // 下载失败
        task.status = DownloadStatus.failed;
        task.error = e.toString();
        task.endTime = DateTime.now();

        final msg = '下载失败: ${task.fileName}, 错误: ${e.toString()}';
        print('❌ $msg');
      }
    }
  }

  /// 查询下载状态（对应原项目 queryState）
  void _queryState() {
    if (_tasks.isEmpty) {
      stop();
      return;
    }

    // 这里可以添加额外的状态检查逻辑
    // 由于Dio已经通过onReceiveProgress实时更新进度，这里主要是清理已完成的任务
  }

  /// 发送进度事件（对应原项目 upDownloadNotification）
  void _emitProgressEvent(DownloadTask task) {
    final event = DownloadProgressEvent(
      id: task.id,
      fileName: task.fileName,
      downloadedBytes: task.downloadedBytes,
      totalBytes: task.totalBytes,
      status: task.status,
      error: task.error,
    );

    // 广播进度事件
    if (!_progressController.isClosed) {
      _progressController.add(event);
    }
  }

  /// 获取所有下载任务状态（供DownloadNotifier调用）
  Map<int, DownloadTask> getAllTasks() {
    return _tasks.map((key, task) => MapEntry(task.id, task));
  }

  /// 获取指定ID的任务
  DownloadTask? getTaskById(int id) {
    try {
      return _tasks.values.firstWhere((task) => task.id == id);
    } catch (e) {
      return null;
    }
  }

  /// 获取已完成的下载ID集合
  Set<int> getCompletedDownloads() {
    return Set.from(_completeDownloads);
  }

  /// 下载成功（对应原项目 successDownload）
  void _successDownload(int downloadId) {
    if (!_completeDownloads.contains(downloadId)) {
      _completeDownloads.add(downloadId);

      final task = _tasks.values.firstWhere((t) => t.id == downloadId);
      task.status = DownloadStatus.completed;
      task.endTime = DateTime.now();

      // 打开下载的文件（对应原项目 openDownload）
      _openDownload(downloadId, task.fileName);
    }
  }

  /// 打开下载文件（对应原项目 openDownload）
  Future<void> _openDownload(int downloadId, String? fileName) async {
    try {
      final task = _tasks.values.firstWhere((t) => t.id == downloadId);
      final file = File(task.savePath);

      if (!file.existsSync()) {
        print('❌ 文件不存在: ${task.savePath}');
        return;
      }

      // 跨平台文件打开（对应原项目 openFileUri）
      if (Platform.isWindows) {
        // Windows: 使用explorer打开
        await Process.run('explorer', [task.savePath]);
        print('✅ 已打开文件: $fileName');
      } else if (Platform.isMacOS) {
        // macOS: 使用open命令
        await Process.run('open', [task.savePath]);
        print('✅ 已打开文件: $fileName');
      } else if (Platform.isLinux) {
        // Linux: 使用xdg-open
        await Process.run('xdg-open', [task.savePath]);
        print('✅ 已打开文件: $fileName');
      } else if (Platform.isAndroid || Platform.isIOS) {
        // 移动端：需要url_launcher或其他插件
        print('⚠️ 移动端需要添加url_launcher依赖来打开文件');
        print('ℹ️ 文件位置: ${task.savePath}');
      } else {
        print('⚠️ 不支持的平台，请手动打开文件');
        print('ℹ️ 文件位置: ${task.savePath}');
      }
    } catch (e) {
      print('❌ 打开文件失败: $e');
    }
  }

  /// 取消下载（对应原项目 removeDownload）
  void cancelDownload(int downloadId) {
    final task = _tasks.values.firstWhere(
      (t) => t.id == downloadId,
      orElse: () => throw Exception('任务不存在'),
    );

    // 取消Dio下载
    task.cancelToken?.cancel('用户取消');

    // 移除任务
    _tasks.remove(task.taskId);
    _completeDownloads.remove(downloadId);

    // 删除未完成的文件（对应原项目 L201-204）
    final file = File(task.savePath);
    if (file.existsSync()) {
      file.deleteSync();
    }
  }

  /// 打开下载文件（对应原项目 IntentAction.play）
  ///
  /// [downloadId] 下载ID
  /// 如果未完成则抛出异常
  void openDownload(int downloadId) {
    if (!_completeDownloads.contains(downloadId)) {
      print('⚠️ 未完成，下载的文件夹Download');
      throw Exception('下载未完成，文件位于下载文件夹');
    }

    final task = _tasks.values.firstWhere(
      (t) => t.id == downloadId,
      orElse: () => throw Exception('任务不存在'),
    );
    _openDownload(downloadId, task.fileName);
  }

  /// 移除任务（对应原项目 removeDownload / IntentAction.stop）
  void removeTask(int downloadId) {
    final task = _tasks.values.firstWhere(
      (t) => t.id == downloadId,
      orElse: () => throw Exception('任务不存在'),
    );

    if (!_completeDownloads.contains(downloadId)) {
      // 如果未完成，取消下载（对应原项目 L132-134）
      task.cancelToken?.cancel('用户移除');
    }

    _tasks.remove(task.taskId);
    _completeDownloads.remove(downloadId);

    // 删除文件（对应原项目 L201-204）
    final file = File(task.savePath);
    if (file.existsSync()) {
      file.deleteSync();
    }
  }

  /// 清除已完成任务
  void clearCompleted() {
    _tasks.removeWhere(
      (key, task) =>
          task.status == DownloadStatus.completed ||
          task.status == DownloadStatus.failed ||
          task.status == DownloadStatus.cancelled,
    );
    _completeDownloads.clear();
  }

  /// 获取任务统计
  Map<String, int> getStatistics() {
    int total = _tasks.length;
    int downloading = 0;
    int completed = 0;
    int failed = 0;
    int paused = 0;
    int waiting = 0;

    for (final task in _tasks.values) {
      switch (task.status) {
        case DownloadStatus.downloading:
          downloading++;
          break;
        case DownloadStatus.completed:
          completed++;
          break;
        case DownloadStatus.failed:
          failed++;
          break;
        case DownloadStatus.paused:
          paused++;
          break;
        case DownloadStatus.waiting:
          waiting++;
          break;
        case DownloadStatus.cancelled:
          break;
      }
    }

    return {
      'total': total,
      'downloading': downloading,
      'completed': completed,
      'failed': failed,
      'paused': paused,
      'waiting': waiting,
    };
  }

  /// 释放资源
  void dispose() {
    stop();
    _tasks.clear();
    _completeDownloads.clear();
  }
}

/// 全局下载服务实例
final downloadService = DownloadService();
