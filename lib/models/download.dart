/// 下载管理 - 对应原 Android 项目的 Download.kt 和 DownloadService.kt
///
/// 负责：
/// - 文件下载（使用 Dio）
/// - 下载进度跟踪
/// - 断点续传
/// - 下载管理
library;

import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:legava_flutter/helpers/http/http_helper.dart';
import 'package:legava_flutter/utils/app_i18n.dart'; // AppI18n

/// 下载任务状态
enum DownloadStatus {
  /// 等待中
  waiting,

  /// 下载中
  downloading,

  /// 已完成
  completed,

  /// 失败
  failed,

  /// 已取消
  cancelled,
}

/// 下载任务
class DownloadTask {
  /// 下载 URL
  final String url;

  /// 文件名
  final String fileName;

  /// 保存路径
  String? savePath;

  /// 下载状态
  DownloadStatus status;

  /// 进度（0-100）
  double progress;

  /// 已下载字节数（用于断点续传）
  int downloadedBytes;

  /// 文件总大小
  int totalBytes;

  /// 错误信息
  String? error;

  /// 进度回调
  Function(double progress)? onProgress;

  /// 完成回调
  Function(String path)? onComplete;

  /// 错误回调
  Function(String error)? onError;

  /// Dio CancelToken（用于取消下载）
  CancelToken? cancelToken;

  DownloadTask({
    required this.url,
    required this.fileName,
    this.savePath,
    this.status = DownloadStatus.waiting,
    this.progress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.error,
    this.onProgress,
    this.onComplete,
    this.onError,
  });
}

/// 下载管理器（单例）
class Download {
  static final Download _instance = Download._internal();
  factory Download() => _instance;
  Download._internal();

  /// 当前下载任务列表
  final List<DownloadTask> _tasks = [];

  /// 获取所有任务
  List<DownloadTask> get tasks => List.unmodifiable(_tasks);

  /// 开始下载
  ///
  /// [url] 下载 URL
  /// [fileName] 文件名
  /// [saveDir] 保存目录（可选，默认为应用文档目录）
  /// [onProgress] 进度回调
  /// [onComplete] 完成回调
  /// [onError] 错误回调
  Future<void> start({
    required String url,
    required String fileName,
    String? saveDir,
    Function(double progress)? onProgress,
    Function(String path)? onComplete,
    Function(String error)? onError,
  }) async {
    // 创建下载任务
    final task = DownloadTask(
      url: url,
      fileName: fileName,
      onProgress: onProgress,
      onComplete: onComplete,
      onError: onError,
    );

    _tasks.add(task);

    try {
      // 更新状态为下载中
      task.status = DownloadStatus.downloading;

      // 确定保存路径
      if (task.savePath == null) {
        final dir = saveDir != null
            ? Directory(saveDir)
            : await getApplicationDocumentsDirectory();

        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }

        task.savePath = '${dir.path}/$fileName';
      }

      // 执行下载（使用 Dio）
      final dio = HttpHelper().dio;

      // 创建 CancelToken
      task.cancelToken = CancelToken();

      await dio.download(
        url,
        task.savePath!,
        cancelToken: task.cancelToken,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            task.progress = received / total * 100;
            task.downloadedBytes = received;
            task.totalBytes = total;
            task.onProgress?.call(task.progress);
          }
        },
      );

      // 更新状态为完成
      task.status = DownloadStatus.completed;
      task.progress = 100.0;
      task.onComplete?.call(task.savePath!);
    } catch (e) {
      // 更新状态为失败
      task.status = DownloadStatus.failed;
      task.error = e.toString();
      task.onError?.call(e.toString());
    }
  }

  /// 取消下载
  Future<void> cancel(String url) async {
    final task = _tasks.firstWhere(
      (t) => t.url == url,
      orElse: () => throw Exception('未找到下载任务'),
    );

    // 取消下载
    task.cancelToken?.cancel(AppI18n.t('user_cancelled'));
    task.status = DownloadStatus.cancelled;

    // 删除未完成文件
    if (task.savePath != null) {
      final file = File(task.savePath!);
      if (file.existsSync()) {
        await file.delete();
      }
    }
  }

  /// 暂停下载（对应原项目 DownloadService 的暂停功能）
  Future<void> pause(String url) async {
    final task = _tasks.firstWhere(
      (t) => t.url == url,
      orElse: () => throw Exception('未找到下载任务'),
    );

    if (task.status != DownloadStatus.downloading) {
      throw Exception('任务不在下载中');
    }

    // 取消当前下载（Dio 会保留已下载的部分）
    task.cancelToken?.cancel(AppI18n.t('user_paused'));
    task.status = DownloadStatus.waiting;

    // 暂停下载: ${task.fileName}, 已下载: ${task.downloadedBytes} bytes
  }

  /// 恢复下载（对应原项目 DownloadService 的恢复功能，支持断点续传）
  Future<void> resume(String url) async {
    final task = _tasks.firstWhere(
      (t) => t.url == url,
      orElse: () => throw Exception(AppI18n.t('download_task_not_found')),
    );

    if (task.status == DownloadStatus.waiting ||
        task.status == DownloadStatus.failed) {
      // 使用断点续传重新开始下载
      await _resumeDownload(task);
    } else {
      throw Exception(AppI18n.t('task_status_not_resumable'));
    }
  }

  /// 断点续传下载（内部方法）
  Future<void> _resumeDownload(DownloadTask task) async {
    try {
      // 更新状态为下载中
      task.status = DownloadStatus.downloading;

      // 创建新的 CancelToken
      task.cancelToken = CancelToken();

      // 确定保存路径
      if (task.savePath == null) {
        final dir = await getApplicationDocumentsDirectory();

        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }

        task.savePath = '${dir.path}/${task.fileName}';
      }

      // 检查文件是否已存在，获取已下载的字节数
      final file = File(task.savePath!);
      int startBytes = 0;

      if (file.existsSync()) {
        startBytes = await file.length();
        task.downloadedBytes = startBytes;
      }

      // 执行下载（使用 Dio，支持断点续传）
      final dio = HttpHelper().dio;

      await dio.download(
        task.url,
        task.savePath!,
        options: Options(
          headers: {if (startBytes > 0) 'Range': 'bytes=$startBytes-'},
        ),
        cancelToken: task.cancelToken,
        onReceiveProgress: (received, total) {
          // 计算总进度（已下载 + 新下载）
          final currentTotal = startBytes + received;
          final currentMax = total != -1 ? startBytes + total : 0;

          if (currentMax > 0) {
            task.progress = currentTotal / currentMax * 100;
            task.downloadedBytes = currentTotal;
            task.totalBytes = currentMax;
            task.onProgress?.call(task.progress);
          }
        },
      );

      // 更新状态为完成
      task.status = DownloadStatus.completed;
      task.progress = 100.0;
      task.onComplete?.call(task.savePath!);
    } catch (e) {
      // 如果是取消异常，不标记为失败
      if (e is DioException && e.type == DioExceptionType.cancel) {
        task.status = DownloadStatus.waiting;
      } else {
        // 更新状态为失败
        task.status = DownloadStatus.failed;
        task.error = e.toString();
        task.onError?.call(e.toString());
      }
    }
  }

  /// 移除任务
  void remove(String url) {
    _tasks.removeWhere((t) => t.url == url);
  }

  /// 清除所有已完成的任务
  void clearCompleted() {
    _tasks.removeWhere((t) => t.status == DownloadStatus.completed);
  }

  /// 清除所有任务
  void clearAll() {
    _tasks.clear();
  }

  /// 获取任务状态
  DownloadTask? getTask(String url) {
    try {
      return _tasks.firstWhere((t) => t.url == url);
    } catch (e) {
      return null;
    }
  }
}

/// 全局下载管理器实例
final downloadManager = Download();
