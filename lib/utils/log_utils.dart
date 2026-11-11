import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';
import '../constants/app_const.dart';
import 'app_paths.dart'; // AppPaths
import '../helpers/config/app_config.dart';
import '../helpers/webview/webview_utils.dart'; // webViewDefaultUserAgent

/// 日志工具类 - 对应原 Android 项目的 LogUtils.kt
///
/// 功能：
/// 1. 控制台日志输出（developer.log）
/// 2. 文件日志写入（异步，不阻塞主线程）
/// 3. 按会话创建日志文件（appLog-yy-MM-dd_HH-mm-ss.txt，对齐上游）
/// 4. 自动清理 7 天前日志
/// 5. 记录设备信息
///
/// **有意偏离上游**：上游 `LogUtils.createFileHandler` 用
/// java.util.logging.FileHandler，`level = OFF` 时构造过程**仍会创建空文件**，
/// 只是写不进内容。上游把日志放在 `externalCacheDir/logs`（系统缓存，
/// 用户不可见），本端放在应用文件根目录的 `log/` 下——正是「我的 - 文件管理」
/// 能看到的目录。照搬上游行为会让「记录日志」关着时每次启动都多一个空的
/// appLog-*.txt，所以这里改为：开关关闭时完全不碰磁盘，打开时才建文件。
class LogUtils {
  /// 默认日志标签 —— 使用本应用名称 `legava`
  ///
  /// developer.log 的 name 会作为日志前缀输出（形如 `[legava] xxx`）。
  /// 此前沿用原项目的 'Legado'，与本应用不符，故更正。
  static const String _defaultTag = 'legava';

  /// 时间格式（对应原项目 TIME_PATTERN）
  static const String timePattern = 'yy-MM-dd HH:mm:ss.SSS';

  /// 日志时间格式化（对应原项目 LogUtils.logTimeFormat.format(Date)）
  ///
  /// 使用 timePattern 格式化日期时间，供 AppLogDialog 等场景使用
  static String formatLogTime(DateTime dateTime) {
    return _formatDate(dateTime, timePattern);
  }

  /// 日志保留天数（对应原项目 7.days）
  static const int logRetentionDays = 7;

  /// 是否已初始化
  static bool _initialized = false;

  /// 是否启用文件日志（对应原项目 AppConfig.recordLog）
  static bool _fileLogEnabled = false;

  /// 当前日志文件
  static File? _currentLogFile;

  /// 日志目录路径
  static String? _logDirPath;

  /// 启用/禁用日志（控制台）
  static bool _enabled = kDebugMode;

  /// 已派发但尚未完成的异步任务（清理旧日志、写文件）
  ///
  /// 这些任务以前是 fire-and-forget，任务体内还会读静态
  /// [_logDirPath]/[_currentLogFile]；一旦状态被 [resetForTest] 或运行中
  /// 切换开关清空，就会读到新状态，出现「日志写到别处 / 旧任务删掉新文件」。
  /// 现在任务在派发时捕获快照，并登记在这里，测试可显式等待排空。
  static final List<Future<void>> _pendingTasks = <Future<void>>[];

  static void _track(Future<void> task) {
    _pendingTasks.add(task);
    unawaited(task.whenComplete(() => _pendingTasks.remove(task)));
  }

  /// 仅测试使用：等待所有已派发的异步日志任务落地
  @visibleForTesting
  static Future<void> flushForTest() async {
    while (_pendingTasks.isNotEmpty) {
      await Future.wait(List<Future<void>>.from(_pendingTasks));
    }
  }

  /// 启用/禁用日志
  static void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  /// 初始化文件日志
  ///
  /// 对应原项目: LogUtils.init(context) L29-33
  ///
  /// Flutter 不需要 Android Context，使用 path_provider 获取目录
  static Future<void> init() async {
    if (_initialized) return;

    try {
      // 只算路径、**不建目录**：早期实现直接写在「文档」目录根部
      // （<文档>/log），会污染用户的文档库；现在统一落在
      // [AppPaths.sub] 给出的 log 子目录。目录与文件都延迟到
      // 真正启用记录日志时才创建（见 [_createFileHandler]）。
      _logDirPath = await AppPaths.sub('log');

      _fileLogEnabled = AppConfig.instance.recordLog;
      if (_fileLogEnabled) {
        await _createFileHandler();
      }

      // 异步清理旧日志与历史遗留的空壳（对应原项目 globalExecutor.execute）
      // 捕获路径快照，避免清理任务晚于状态重置时读到新的日志目录。
      final cleanDirPath = _logDirPath;
      final cleanCurrentPath = _currentLogFile?.path;
      if (cleanDirPath != null) {
        _track(
          Future.microtask(
            () => _cleanOldLogs(cleanDirPath, cleanCurrentPath),
          ),
        );
      }

      _initialized = true;
    } catch (e) {
      // 初始化失败不影响应用运行
      debugPrint('LogUtils.init 失败: $e');
    }
  }

  /// 创建日志文件处理器
  ///
  /// 对应原项目: createFileHandler(context) L57-89
  ///
  /// 创建本次会话的日志文件
  ///
  /// 对齐上游 `createFileHandler`：文件名 `appLog-<yy-MM-dd_HH-mm-ss>.txt`，
  /// 即**每次启动一个文件**（不是按天追加）。
  static Future<void> _createFileHandler() async {
    if (_logDirPath == null) return;

    // 对应上游 `level = if (AppConfig.recordLog) INFO else OFF`。
    // 上游的 OFF 只是不写内容，FileHandler 依旧会建出空文件；这里改成
    // 开关关闭就完全不碰磁盘（见文件头注释）。
    _fileLogEnabled = AppConfig.instance.recordLog;
    if (!_fileLogEnabled) {
      _currentLogFile = null;
      return;
    }

    try {
      final logDir = Directory(_logDirPath!);
      if (!await logDir.exists()) {
        await logDir.create(recursive: true);
      }

      final stamp = _formatDate(DateTime.now(), 'yy-MM-dd_HH-mm-ss');
      final logPath =
          '$_logDirPath${Platform.pathSeparator}appLog-$stamp.txt';
      _currentLogFile = File(logPath);

      // 文件不存在则创建
      if (!await _currentLogFile!.exists()) {
        await _currentLogFile!.create();
      }
    } catch (e) {
      _currentLogFile = null;
    }
  }

  /// 更新日志级别
  ///
  /// 对应原项目: upLevel() L91-98（只改 level，不换文件）
  ///
  /// 上游按「每次启动一个文件」，运行期间跨天也不换文件，这里保持一致；
  /// 只在还没有文件时创建。
  static Future<void> upLevel() async {
    final enabled = AppConfig.instance.recordLog;
    _fileLogEnabled = enabled;
    if (!enabled) {
      // 关闭时清掉本次会话刚建、还没写过内容的空壳；已有内容的文件保留，
      // 用户仍可在文件管理里查看。下次重新打开会新建一段会话日志。
      await _discardCurrentFileIfEmpty();
      return;
    }
    // init() 若曾失败，_logDirPath 可能还没算出来；用户此时打开开关
    // 仍应能正常建文件，所以这里补一次路径兜底。
    _logDirPath ??= await AppPaths.sub('log');
    if (_currentLogFile == null || !await _currentLogFile!.exists()) {
      await _createFileHandler();
    }
  }

  /// 丢弃当前空日志文件（仅在关闭记录日志时调用）
  static Future<void> _discardCurrentFileIfEmpty() async {
    final file = _currentLogFile;
    _currentLogFile = null;
    if (file == null) return;
    try {
      if (await file.exists() && await file.length() == 0) {
        await file.delete();
      }
    } catch (_) {
      // 删除失败不影响开关切换
    }
  }

  /// 仅测试使用：重置静态状态，让每个用例可以重新走 [init]
  @visibleForTesting
  static void resetForTest() {
    _initialized = false;
    _fileLogEnabled = false;
    _currentLogFile = null;
    _logDirPath = null;
    _enabled = kDebugMode;
    _pendingTasks.clear();
  }

  /// 记录设备信息
  ///
  /// 对应原项目: logDeviceInfo() L110-136
  static Future<void> logDeviceInfo() async {
    try {
      final buffer = StringBuffer();
      final deviceInfo = DeviceInfoPlugin();

      buffer.writeln('DeviceInfo:');

      // 获取系统信息（对应原项目 Build.MANUFACTURER 等）
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        buffer.writeln('MANUFACTURER=${androidInfo.manufacturer}');
        buffer.writeln('BRAND=${androidInfo.brand}');
        buffer.writeln('MODEL=${androidInfo.model}');
        buffer.writeln('SDK_INT=${androidInfo.version.sdkInt}');
        buffer.writeln('RELEASE=${androidInfo.version.release}');
        try {
          final userAgent = await webViewDefaultUserAgent();
          buffer.writeln('WebViewUserAgent=$userAgent');
        } catch (e) {
          buffer.writeln('WebViewUserAgent=$e');
        }
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        buffer.writeln('MANUFACTURER=Apple');
        buffer.writeln('BRAND=Apple');
        buffer.writeln('MODEL=${iosInfo.model}');
        buffer.writeln('SDK_INT=${iosInfo.systemVersion}');
        buffer.writeln('RELEASE=${iosInfo.systemName}');
        try {
          final userAgent = await webViewDefaultUserAgent();
          buffer.writeln('WebViewUserAgent=$userAgent');
        } catch (e) {
          buffer.writeln('WebViewUserAgent=$e');
        }
      } else if (Platform.isWindows) {
        final windowsInfo = await deviceInfo.windowsInfo;
        buffer.writeln('MANUFACTURER=Microsoft');
        buffer.writeln('BRAND=Microsoft');
        buffer.writeln('MODEL=${windowsInfo.computerName}');
        buffer.writeln(
          'SDK_INT=${windowsInfo.majorVersion}.${windowsInfo.minorVersion}',
        );
        buffer.writeln('RELEASE=Windows ${windowsInfo.majorVersion}');
        buffer.writeln('WebViewUserAgent=N/A');
      }

      // 获取包名（对应原项目 appCtx.packageName）
      final packageName = await AppConst.packageName;
      buffer.writeln('packageName=$packageName');

      // 内存信息（对应原项目 Runtime.getRuntime().maxMemory()）
      buffer.writeln('heapSize=${ProcessInfo.currentRss}');

      // 获取 app 版本信息（对应原项目 AppConst.appInfo）
      final versionName = await AppConst.versionName;
      final versionCode = await AppConst.versionCode;
      buffer.writeln('versionName=$versionName');
      buffer.writeln('versionCode=$versionCode');

      d(buffer.toString(), tag: 'DeviceInfo');
    } catch (e) {
      // 静默失败
    }
  }

  /// 清理旧日志文件
  ///
  /// 对应原项目: createFileHandler 中的清理逻辑 L61-68
  ///
  /// 清理 7 天前的日志文件和 .lck 文件
  static Future<void> _cleanOldLogs(
    String logDirPath,
    String? currentPath,
  ) async {
    try {
      final logDir = Directory(logDirPath);
      if (!await logDir.exists()) return;

      final expiredTime = DateTime.now().subtract(
        const Duration(days: logRetentionDays),
      );
      final expiredTimeMillis = expiredTime.millisecondsSinceEpoch;

      await for (final entity in logDir.list()) {
        if (entity is! File) continue;
        // 当前会话文件即便还是空的也不能删（马上就会有日志写进来）
        if (entity.path == currentPath) continue;
        final name = entity.path.split(Platform.pathSeparator).last;
        final stat = await entity.stat();
        // 旧版本在开关关闭时也会建出 appLog-*.txt 空壳，一并清掉，
        // 否则用户升级后仍会看到一堆 0 字节文件。
        final isEmptySessionLog =
            name.startsWith('appLog-') && name.endsWith('.txt') && stat.size == 0;
        if (stat.modified.millisecondsSinceEpoch < expiredTimeMillis ||
            name.endsWith('.lck') ||
            isEmptySessionLog) {
          await entity.delete();
        }
      }
    } catch (e) {
      // 静默失败
    }
  }

  /// 写入日志到文件
  ///
  /// 异步写入，不阻塞主线程（对应原项目 AsyncFileHandler）
  static void _writeToFile(String message, {String tag = _defaultTag}) {
    final file = _currentLogFile;
    if (!_fileLogEnabled || file == null) return;

    // 使用 Future.microtask 异步写入，不阻塞主线程。
    // 文件句柄在派发时就捕获：全量测试里若等 microtask 执行时再读静态
    // _currentLogFile，开关切换/下个用例 reset 会让这条日志写丢或写到别处。
    _track(
      Future.microtask(() async {
        try {
          final timestamp = _formatDate(DateTime.now(), timePattern);
          final logLine = '$timestamp: $tag $message\n';
          await file.writeAsString(
            logLine,
            mode: FileMode.append,
            flush: true,
          );
        } catch (e) {
          // 写入失败静默处理
        }
      }),
    );
  }

  /// 格式化日期时间
  ///
  /// 对应原项目: getCurrentDateStr(pattern) L104-108
  static String _formatDate(DateTime dateTime, String pattern) {
    String result = pattern;
    final year = dateTime.year.toString();
    final month = dateTime.month.toString().padLeft(2, '0');
    final day = dateTime.day.toString().padLeft(2, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final second = dateTime.second.toString().padLeft(2, '0');
    final millisecond = dateTime.millisecond.toString().padLeft(3, '0');

    result = result.replaceAll('yyyy', year);
    result = result.replaceAll('yy', year.substring(year.length - 2));
    result = result.replaceAll('MM', month);
    result = result.replaceAll('dd', day);
    result = result.replaceAll('HH', hour);
    result = result.replaceAll('mm', minute);
    result = result.replaceAll('ss', second);
    result = result.replaceAll('SSS', millisecond);

    return result;
  }

  ///  verbose 级别日志
  static void v(String message, {String tag = _defaultTag}) {
    if (_enabled) developer.log(message, name: tag, level: 500);
    _writeToFile(message, tag: tag);
  }

  ///  debug 级别日志
  static void d(String message, {String tag = _defaultTag}) {
    if (_enabled) developer.log(message, name: tag, level: 700);
    _writeToFile(message, tag: tag);
  }

  ///  info 级别日志
  static void i(String message, {String tag = _defaultTag}) {
    if (_enabled) developer.log(message, name: tag, level: 800);
    _writeToFile(message, tag: tag);
  }

  ///  warning 级别日志
  static void w(String message, {String tag = _defaultTag, Object? error}) {
    if (_enabled) {
      developer.log(message, name: tag, level: 900, error: error);
    }
    _writeToFile(message, tag: tag);
  }

  ///  error 级别日志
  static void e(
    String message, {
    String tag = _defaultTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (_enabled) {
      developer.log(
        message,
        name: tag,
        level: 1000,
        error: error,
        stackTrace: stackTrace,
      );
    }
    final fullMessage = error != null
        ? '$message\n$error${stackTrace != null ? '\n$stackTrace' : ''}'
        : message;
    _writeToFile(fullMessage, tag: tag);
  }

  /// 打印 JSON 数据（格式化）
  static void printJson(String json, {String tag = _defaultTag}) {
    if (!_enabled) return;

    try {
      // 简单的 JSON 格式化
      var formatted = json.replaceAllMapped(
        RegExp(r'([,:{}])\s*'),
        (match) => '${match.group(1)}\n',
      );
      d(formatted, tag: tag);
    } catch (e) {
      d(json, tag: tag);
    }
  }

  /// 打印列表
  static void printList<T>(
    List<T> list, {
    String tag = _defaultTag,
    String title = 'List',
  }) {
    if (!_enabled) return;

    d('$title (${list.length} items):');
    for (int i = 0; i < list.length; i++) {
      d('  [$i] ${list[i]}', tag: tag);
    }
  }

  /// 打印 Map
  static void printMap<K, V>(
    Map<K, V> map, {
    String tag = _defaultTag,
    String title = 'Map',
  }) {
    if (!_enabled) return;

    d('$title (${map.length} entries):');
    map.forEach((key, value) {
      d('  $key: $value', tag: tag);
    });
  }

  /// 性能计时
  static Future<T> timed<T>(String label, Future<T> Function() operation) async {
    final startTime = DateTime.now();
    d('⏱️ Start: $label');

    try {
      final result = await operation();
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      d('✅ Complete: $label (${duration.inMilliseconds}ms)');
      return result;
    } catch (error, stackTrace) {
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      e('❌ Failed: $label (${duration.inMilliseconds}ms)',
          error: error, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 条件日志
  static void logIf(bool condition, String message, {String tag = _defaultTag}) {
    if (condition && _enabled) {
      d(message, tag: tag);
    }
  }
}
