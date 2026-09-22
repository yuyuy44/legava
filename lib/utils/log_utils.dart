import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../constants/app_const.dart';
import '../helpers/config/app_config.dart';

/// 日志工具类 - 对应原 Android 项目的 LogUtils.kt
///
/// 功能：
/// 1. 控制台日志输出（developer.log）
/// 2. 文件日志写入（异步，不阻塞主线程）
/// 3. 按天创建日志文件（yyyy-MM-dd.txt）
/// 4. 自动清理 7 天前日志
/// 5. 记录设备信息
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

  /// 日志目录名
  static const String _logFolderName = 'log';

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
      final appDir = await getApplicationDocumentsDirectory();
      _logDirPath = '${appDir.path}${Platform.pathSeparator}$_logFolderName';
      final logDir = Directory(_logDirPath!);
      if (!await logDir.exists()) {
        await logDir.create(recursive: true);
      }

      // 创建当日日志文件
      await _createFileHandler();

      // 异步清理旧日志（对应原项目 globalExecutor.execute { ... }）
      unawaited(Future.microtask(_cleanOldLogs));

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
  /// 创建当日日志文件，文件名格式：yyyy-MM-dd.txt
  static Future<void> _createFileHandler() async {
    if (_logDirPath == null) return;

    try {
      final dateStr = _formatDate(DateTime.now(), 'yyyy-MM-dd');
      final logPath = '$_logDirPath${Platform.pathSeparator}$dateStr.txt';
      _currentLogFile = File(logPath);

      // 文件不存在则创建
      if (!await _currentLogFile!.exists()) {
        await _currentLogFile!.create();
      }

      // 更新文件日志级别（对应原项目 level = if (AppConfig.recordLog) Level.INFO else Level.OFF）
      _fileLogEnabled = AppConfig.instance.recordLog;
    } catch (e) {
      _currentLogFile = null;
    }
  }

  /// 更新日志级别
  ///
  /// 对应原项目: upLevel() L91-98
  ///
  /// 切换日志文件并更新记录级别（按天创建新文件）
  static Future<void> upLevel() async {
    _fileLogEnabled = AppConfig.instance.recordLog;

    // 检查是否需要切换到新日志文件（按天）
    if (_currentLogFile != null && await _currentLogFile!.exists()) {
      final dateStr = _formatDate(DateTime.now(), 'yyyy-MM-dd');
      final expectedName = '$dateStr.txt';
      final currentName = _currentLogFile!.uri.pathSegments.last;
      if (currentName != expectedName) {
        // 日期已变更，创建新日志文件
        await _createFileHandler();
      }
    } else {
      await _createFileHandler();
    }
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
          final userAgent = await InAppWebViewController.getDefaultUserAgent();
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
          final userAgent = await InAppWebViewController.getDefaultUserAgent();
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
  static Future<void> _cleanOldLogs() async {
    try {
      if (_logDirPath == null) return;
      final logDir = Directory(_logDirPath!);
      if (!await logDir.exists()) return;

      final expiredTime = DateTime.now().subtract(
        const Duration(days: logRetentionDays),
      );
      final expiredTimeMillis = expiredTime.millisecondsSinceEpoch;

      await for (final entity in logDir.list()) {
        if (entity is File) {
          final stat = await entity.stat();
          if (stat.modified.millisecondsSinceEpoch < expiredTimeMillis ||
              entity.path.endsWith('.lck')) {
            await entity.delete();
          }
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
    if (!_fileLogEnabled || _currentLogFile == null) return;

    // 使用 Future.microtask 异步写入，不阻塞主线程
    unawaited(Future.microtask(() async {
      try {
        final timestamp = _formatDate(DateTime.now(), timePattern);
        final logLine = '$timestamp: $tag $message\n';
        await _currentLogFile!.writeAsString(
          logLine,
          mode: FileMode.append,
          flush: true,
        );
      } catch (e) {
        // 写入失败静默处理
      }
    }));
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
    if (!_enabled) return;
    developer.log(message, name: tag, level: 500);
    _writeToFile(message, tag: tag);
  }

  ///  debug 级别日志
  static void d(String message, {String tag = _defaultTag}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 700);
    _writeToFile(message, tag: tag);
  }

  ///  info 级别日志
  static void i(String message, {String tag = _defaultTag}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 800);
    _writeToFile(message, tag: tag);
  }

  ///  warning 级别日志
  static void w(String message, {String tag = _defaultTag, Object? error}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 900, error: error);
    _writeToFile(message, tag: tag);
  }

  ///  error 级别日志
  static void e(
    String message, {
    String tag = _defaultTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!_enabled) return;
    developer.log(
      message,
      name: tag,
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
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
