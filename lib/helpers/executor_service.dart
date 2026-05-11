/// 执行器服务 - 对应原项目 help/ExecutorService.kt
///
/// 功能：
/// 1. 提供全局单线程执行器（任务队列）
/// 2. 保证任务按顺序串行执行
/// 3. 支持异步任务执行
///
/// **平台差异说明**：
/// - **Android/iOS/Windows**: 完整功能（Dart 单线程事件循环）
///
/// **与原项目的区别**：
/// - 原项目: Java ExecutorService（多线程池）
/// - Flutter: Future 队列（单线程串行执行）
library;

import 'dart:async';
import '../constants/app_log.dart';

/// 全局执行器实例
///
/// 对应原项目: val globalExecutor: ExecutorService
final GlobalExecutor globalExecutor = GlobalExecutor();

/// 全局执行器（单例）
///
/// 对应原项目: Executors.newSingleThreadExecutor()
class GlobalExecutor {
  /// 任务队列
  final List<_Task> _taskQueue = [];

  /// 是否正在执行任务
  bool _isExecuting = false;

  /// 执行异步任务（无返回值）
  ///
  /// 对应原项目: globalExecutor.execute { ... }
  ///
  /// **示例**:
  /// ```dart
  /// await globalExecutor.execute(() async {
  ///   // 执行耗时操作
  ///   await Future.delayed(Duration(seconds: 1));
  /// });
  /// ```
  Future<void> execute(Future<void> Function() task) async {
    final completer = Completer<void>();

    _taskQueue.add(
      _Task(
        task: () async {
          try {
            await task();
            completer.complete();
          } catch (e, stackTrace) {
            completer.completeError(e, stackTrace);
          }
        },
        completer: completer,
      ),
    );

    _processQueue();
    return completer.future;
  }

  /// 执行异步任务（有返回值）
  ///
  /// 对应原项目: globalExecutor.submit { ... }
  ///
  /// **示例**:
  /// ```dart
  /// final result = await globalExecutor.submit(() async {
  ///   // 执行计算
  ///   return 42;
  /// });
  /// ```
  Future<T> submit<T>(Future<T> Function() task) async {
    final completer = Completer<T>();

    _taskQueue.add(
      _Task(
        task: () async {
          try {
            final result = await task();
            completer.complete(result);
          } catch (e, stackTrace) {
            completer.completeError(e, stackTrace);
          }
        },
        completer: completer,
      ),
    );

    _processQueue();
    return completer.future;
  }

  /// 处理任务队列
  Future<void> _processQueue() async {
    if (_isExecuting || _taskQueue.isEmpty) {
      return;
    }

    _isExecuting = true;

    while (_taskQueue.isNotEmpty) {
      final task = _taskQueue.removeAt(0);

      try {
        await task.task();
      } catch (e, stackTrace) {
        AppLog().put('GlobalExecutor: 任务执行失败: $e');
        AppLog().put('GlobalExecutor: 堆栈跟踪: $stackTrace');
      }
    }

    _isExecuting = false;
  }

  /// 获取队列长度
  int get queueLength => _taskQueue.length;

  /// 是否正在执行
  bool get isExecuting => _isExecuting;

  /// 清空队列
  void clearQueue() {
    _taskQueue.clear();
    _isExecuting = false;
    AppLog().put('GlobalExecutor: 队列已清空');
  }
}

/// 任务封装
class _Task<T> {
  final Future<void> Function() task;
  final Completer<T> completer;

  _Task({required this.task, required this.completer});
}
