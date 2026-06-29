/// 下载状态管理 - 对应原 Android 项目的 DownloadService.kt
///
/// 负责：
/// - 下载任务管理
/// - 下载进度跟踪
/// - 通知状态更新
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../services/download_service.dart';

/// 下载任务信息（用于UI显示）
class DownloadTaskInfo {
  /// 下载ID
  final int id;

  /// 文件名
  final String fileName;

  /// URL
  final String url;

  /// 保存路径
  final String savePath;

  /// 下载状态
  final DownloadStatus status;

  /// 已下载字节数
  final int downloadedBytes;

  /// 总字节数
  final int totalBytes;

  /// 错误信息
  final String? error;

  /// 开始时间
  final DateTime? startTime;

  /// 结束时间
  final DateTime? endTime;

  const DownloadTaskInfo({
    required this.id,
    required this.fileName,
    required this.url,
    required this.savePath,
    required this.status,
    required this.downloadedBytes,
    required this.totalBytes,
    this.error,
    this.startTime,
    this.endTime,
  });

  /// 下载进度（0-100）
  double get progress {
    if (totalBytes == 0) return 0;
    return (downloadedBytes / totalBytes * 100).clamp(0, 100);
  }

  /// 下载速度（字节/秒）
  int get speed {
    if (startTime == null || downloadedBytes == 0) return 0;
    final elapsed = DateTime.now().difference(startTime!).inSeconds;
    if (elapsed == 0) return 0;
    return downloadedBytes ~/ elapsed;
  }

  /// 剩余时间（秒）
  int get remainingSeconds {
    if (speed == 0 || totalBytes == 0) return 0;
    final remaining = totalBytes - downloadedBytes;
    return remaining ~/ speed;
  }

  /// 格式化进度文本
  String get progressText {
    return '${progress.toStringAsFixed(1)}%';
  }

  /// 格式化文件大小
  String get formattedTotalSize {
    return _formatBytes(totalBytes);
  }

  /// 格式化已下载大小
  String get formattedDownloadedSize {
    return _formatBytes(downloadedBytes);
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  DownloadTaskInfo copyWith({
    int? id,
    String? fileName,
    String? url,
    String? savePath,
    DownloadStatus? status,
    int? downloadedBytes,
    int? totalBytes,
    String? error,
    DateTime? startTime,
    DateTime? endTime,
  }) {
    return DownloadTaskInfo(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      url: url ?? this.url,
      savePath: savePath ?? this.savePath,
      status: status ?? this.status,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      error: error ?? this.error,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
    );
  }
}

/// 下载状态
class DownloadState {
  /// 所有下载任务
  final Map<int, DownloadTaskInfo> tasks;

  /// 正在下载的任务ID列表
  final List<int> downloadingIds;

  /// 已完成的任务ID列表
  final List<int> completedIds;

  /// 失败的任务ID列表
  final List<int> failedIds;

  const DownloadState({
    this.tasks = const {},
    this.downloadingIds = const [],
    this.completedIds = const [],
    this.failedIds = const [],
  });

  DownloadState copyWith({
    Map<int, DownloadTaskInfo>? tasks,
    List<int>? downloadingIds,
    List<int>? completedIds,
    List<int>? failedIds,
  }) {
    return DownloadState(
      tasks: tasks ?? this.tasks,
      downloadingIds: downloadingIds ?? this.downloadingIds,
      completedIds: completedIds ?? this.completedIds,
      failedIds: failedIds ?? this.failedIds,
    );
  }

  /// 获取指定任务
  DownloadTaskInfo? getTask(int id) => tasks[id];

  /// 是否有正在下载的任务
  bool get hasDownloadingTasks => downloadingIds.isNotEmpty;

  /// 获取下载统计信息
  DownloadStatistics get statistics {
    final total = tasks.length;
    final downloading = downloadingIds.length;
    final completed = completedIds.length;
    final failed = failedIds.length;

    return DownloadStatistics(
      total: total,
      downloading: downloading,
      completed: completed,
      failed: failed,
    );
  }
}

/// 下载统计信息
class DownloadStatistics {
  final int total;
  final int downloading;
  final int completed;
  final int failed;

  const DownloadStatistics({
    required this.total,
    required this.downloading,
    required this.completed,
    required this.failed,
  });
}

/// 下载状态管理器（对应原项目 DownloadService）
class DownloadViewModel extends StateNotifier<DownloadState> {
  /// 下载服务实例
  final DownloadService _service;
  // 保存流订阅引用，便于 dispose 时取消（避免 StateNotifier 销毁后仍接收事件）
  StreamSubscription<DownloadProgressEvent>? _progressSubscription;

  DownloadViewModel(this._service) : super(const DownloadState()) {
    // 监听下载服务的进度更新
    _setupListeners();
  }

  void _setupListeners() {
    // 监听DownloadService的进度流
    _progressSubscription = _service.progressStream.listen((event) {
      _updateTaskFromEvent(event);
    });
  }

  @override
  void dispose() {
    _progressSubscription?.cancel();
    _progressSubscription = null;
    super.dispose();
  }

  /// 从进度事件更新任务状态
  void _updateTaskFromEvent(DownloadProgressEvent event) {
    final existingTask = state.tasks[event.id];

    if (existingTask != null) {
      // 更新现有任务
      final updatedTask = existingTask.copyWith(
        downloadedBytes: event.downloadedBytes,
        totalBytes: event.totalBytes,
        status: event.status,
        error: event.error,
      );

      final newTasks = Map<int, DownloadTaskInfo>.from(state.tasks);
      newTasks[event.id] = updatedTask;

      // 更新状态列表
      final newDownloadingIds = List<int>.from(state.downloadingIds);
      final newCompletedIds = List<int>.from(state.completedIds);
      final newFailedIds = List<int>.from(state.failedIds);

      if (event.status == DownloadStatus.downloading) {
        if (!newDownloadingIds.contains(event.id)) {
          newDownloadingIds.add(event.id);
        }
        newCompletedIds.remove(event.id);
        newFailedIds.remove(event.id);
      } else if (event.status == DownloadStatus.completed) {
        newDownloadingIds.remove(event.id);
        if (!newCompletedIds.contains(event.id)) {
          newCompletedIds.add(event.id);
        }
        newFailedIds.remove(event.id);
      } else if (event.status == DownloadStatus.failed) {
        newDownloadingIds.remove(event.id);
        newCompletedIds.remove(event.id);
        if (!newFailedIds.contains(event.id)) {
          newFailedIds.add(event.id);
        }
      }

      state = state.copyWith(
        tasks: newTasks,
        downloadingIds: newDownloadingIds,
        completedIds: newCompletedIds,
        failedIds: newFailedIds,
      );
    } else {
      // 添加新任务（首次收到事件）
      final taskInfo = DownloadTaskInfo(
        id: event.id,
        fileName: event.fileName,
        url: '', // URL需要从其他地方获取
        savePath: '',
        status: event.status,
        downloadedBytes: event.downloadedBytes,
        totalBytes: event.totalBytes,
        error: event.error,
      );

      final newTasks = Map<int, DownloadTaskInfo>.from(state.tasks);
      newTasks[event.id] = taskInfo;

      state = state.copyWith(
        tasks: newTasks,
        downloadingIds: event.status == DownloadStatus.downloading
            ? [...state.downloadingIds, event.id]
            : state.downloadingIds,
      );
    }
  }

  /// 刷新下载状态（从 DownloadService同步状态）
  Future<void> refreshState() async {
    // 从DownloadService获取所有任务
    final allTasks = _service.getAllTasks();
    final completedIds = _service.getCompletedDownloads();

    // 转换为DownloadTaskInfo
    final newTasks = <int, DownloadTaskInfo>{};
    final newDownloadingIds = <int>[];
    final newCompletedIds = <int>[];
    final newFailedIds = <int>[];

    for (final entry in allTasks.entries) {
      final taskId = entry.key;
      final task = entry.value;

      final taskInfo = DownloadTaskInfo(
        id: task.id,
        fileName: task.fileName,
        url: task.url,
        savePath: task.savePath,
        status: task.status,
        downloadedBytes: task.downloadedBytes,
        totalBytes: task.totalBytes,
        error: task.error,
        startTime: task.startTime,
        endTime: task.endTime,
      );

      newTasks[taskId] = taskInfo;

      // 分类任务ID
      if (task.status == DownloadStatus.downloading) {
        newDownloadingIds.add(taskId);
      } else if (completedIds.contains(taskId)) {
        newCompletedIds.add(taskId);
      } else if (task.status == DownloadStatus.failed ||
          task.status == DownloadStatus.cancelled) {
        newFailedIds.add(taskId);
      }
    }

    // 更新状态
    state = state.copyWith(
      tasks: newTasks,
      downloadingIds: newDownloadingIds,
      completedIds: newCompletedIds,
      failedIds: newFailedIds,
    );
  }

  /// 开始下载
  Future<int> startDownload(String url, {String? fileName}) async {
    try {
      final downloadId = await _service.startDownload(url, fileName: fileName);

      // 获取任务信息
      final task = _service.getTaskById(downloadId);
      if (task != null) {
        final taskInfo = DownloadTaskInfo(
          id: task.id,
          fileName: task.fileName,
          url: task.url,
          savePath: task.savePath,
          status: task.status,
          downloadedBytes: task.downloadedBytes,
          totalBytes: task.totalBytes,
          error: task.error,
          startTime: task.startTime,
          endTime: task.endTime,
        );

        // 更新状态
        final newTasks = Map<int, DownloadTaskInfo>.from(state.tasks);
        newTasks[downloadId] = taskInfo;

        state = state.copyWith(
          tasks: newTasks,
          downloadingIds: [...state.downloadingIds, downloadId],
        );
      }

      return downloadId;
    } catch (e) {
      rethrow;
    }
  }

  /// 取消下载
  void cancelDownload(int downloadId) {
    _service.cancelDownload(downloadId);

    // 更新状态
    state = state.copyWith(
      downloadingIds: state.downloadingIds
          .where((id) => id != downloadId)
          .toList(),
      failedIds: [...state.failedIds, downloadId],
    );
  }

  /// 移除任务
  void removeTask(int downloadId) {
    _service.removeTask(downloadId);

    // 更新状态
    final newTasks = Map<int, DownloadTaskInfo>.from(state.tasks);
    newTasks.remove(downloadId);

    state = state.copyWith(
      tasks: newTasks,
      downloadingIds: state.downloadingIds
          .where((id) => id != downloadId)
          .toList(),
      completedIds: state.completedIds.where((id) => id != downloadId).toList(),
      failedIds: state.failedIds.where((id) => id != downloadId).toList(),
    );
  }

  /// 打开下载文件
  void openDownload(int downloadId) {
    _service.openDownload(downloadId);
  }

  /// 清除已完成的任务
  void clearCompleted() {
    _service.clearCompleted();

    // 更新状态
    final newTasks = Map<int, DownloadTaskInfo>.from(state.tasks);
    for (final id in state.completedIds) {
      newTasks.remove(id);
    }

    state = state.copyWith(tasks: newTasks, completedIds: []);
  }

  /// 获取下载统计信息
  DownloadStatistics getStatistics() {
    return state.statistics;
  }
}

/// DownloadService Provider
final downloadServiceProvider = Provider<DownloadService>((ref) {
  return DownloadService();
});

/// DownloadViewModel Provider
final downloadViewModelProvider =
    StateNotifierProvider<DownloadViewModel, DownloadState>((ref) {
      final service = ref.watch(downloadServiceProvider);
      return DownloadViewModel(service);
    });

/// 便捷访问：获取指定下载任务
final downloadTaskProvider = Provider.family<DownloadTaskInfo?, int>((ref, id) {
  final state = ref.watch(downloadViewModelProvider);
  return state.getTask(id);
});

/// 便捷访问：获取下载统计信息
final downloadStatisticsProvider = Provider<DownloadStatistics>((ref) {
  final state = ref.watch(downloadViewModelProvider);
  return state.statistics;
});
