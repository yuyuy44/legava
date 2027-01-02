/// 应用崩溃处理器 - 对应原项目 help/CrashHandler.kt
///
/// 功能：
/// 1. 全局异常捕获（Flutter/Dart 异常）
/// 2. 保存崩溃日志到文件
/// 3. 收集设备信息
/// 4. 自动清理旧日志（7天）
/// 5. 堆转储（Android 平台特定，通过 MethodChannel）
///
/// **平台差异说明**：
/// - **Android**: 完整功能（含堆转储、SAF备份）
/// - **iOS/Windows**: 核心功能（异常捕获 + 日志保存）
///
/// **Talker 集成**：
/// - 跨平台日志记录使用 Talker（彩色日志、UI展示）
/// - Android 特定功能（堆转储、SAF备份）通过 MethodChannel 实现
library;

import '../utils/app_paths.dart';

import 'package:legava/utils/app_toast.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart'
    show BuildContext, Navigator, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:talker_flutter/talker_flutter.dart'; // Talker 日志系统
import 'package:device_info_plus/device_info_plus.dart'; // 设备信息

import 'webview/webview_utils.dart'; // webViewDefaultUserAgent
import '../constants/app_const.dart';
import '../constants/app_log.dart';
import '../view_models/read_aloud.dart'; // ReadAloudNotifier（崩溃时停止朗读）

import 'config/app_config.dart';
import 'config/local_config.dart';

/// 应用崩溃处理器（单例）
///
/// 对应原项目: io.legado.app.help.CrashHandler
class CrashHandler {
  /// 单例实例
  static final CrashHandler _instance = CrashHandler._internal();

  factory CrashHandler() => _instance;

  CrashHandler._internal();

  /// 标签（对齐原项目 TAG）
  static const String tag = 'CrashHandler';

  /// 日志保留天数
  static const int logRetentionDays = 7;

  /// 是否已初始化
  bool _isInitialized = false;

  /// Talker 实例（用于跨平台日志记录）
  late final Talker talker;

  /// 原始 Flutter 错误处理器
  dynamic _originalFlutterErrorHandler;

  /// 原始平台调度器错误处理器
  dynamic _originalPlatformErrorHandler;

  /// 初始化崩溃处理器
  ///
  /// 对应原项目: CrashHandler constructor L42-45
  void init() {
    if (_isInitialized) {
      return;
    }

    _isInitialized = true;

    // 初始化 Talker（跨平台日志系统）
    talker = TalkerFlutter.init(
      settings: TalkerSettings(
        useHistory: true,
        maxHistoryItems: 100, // 与原项目 AppLog.maxLogs 保持一致
      ),
      // 只输出 warning 和 error 级别日志到控制台
      logger: TalkerLogger(
        settings: TalkerLoggerSettings(level: LogLevel.warning),
      ),
    );

    // 保存原始错误处理器
    _originalFlutterErrorHandler = FlutterError.onError;
    _originalPlatformErrorHandler = PlatformDispatcher.instance.onError;

    // 设置 Flutter 错误捕获
    FlutterError.onError = (FlutterErrorDetails details) {
      _handleFlutterError(details);
    };

    // 设置平台调度器错误捕获
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      _handlePlatformError(error, stack);
      return true; // 阻止默认处理
    };

    // 对齐原项目：无额外日志
  }

  /// 处理 Flutter 错误
  ///
  /// 对应原项目: uncaughtException() L50-59
  void _handleFlutterError(FlutterErrorDetails details) {
    final exception = details.exception;
    final stackTrace = details.stack;

    // 检查是否应该吸收异常
    if (shouldAbsorb(exception)) {
      // 对齐原项目 Line 52：AppLog.put("发生未捕获的异常\n${ex.localizedMessage}", ex)
      AppLog().put("发生未捕获的异常\n$exception", error: exception);
      // 继续事件循环（不崩溃）
      return;
    }

    // 处理异常
    unawaited(_handleException(exception, stackTrace));

    // 调用原始错误处理器
    if (_originalFlutterErrorHandler != null) {
      _originalFlutterErrorHandler!(details);
    }
  }

  /// 处理平台调度器错误
  void _handlePlatformError(Object error, StackTrace stackTrace) {
    // 检查是否应该吸收异常
    if (shouldAbsorb(error)) {
      // 对齐原项目 Line 52：AppLog.put("发生未捕获的异常\n${ex.localizedMessage}", ex)
      AppLog().put("发生未捕获的异常\n$error", error: error);
      return;
    }

    // 处理异常
    unawaited(_handleException(error, stackTrace));

    // 调用原始错误处理器
    if (_originalPlatformErrorHandler != null) {
      _originalPlatformErrorHandler!(error, stackTrace);
    }
  }

  /// 网络类异常的类型名集合 —— 见 [shouldAbsorb] 里对应的分支说明
  static const _networkExceptionTypes = <String>{
    'SocketException', // dart:io：DNS 失败、连接被拒、网络不可达
    'ClientException', // package:http：包装了底层的 SocketException
    'HandshakeException', // TLS 握手失败
    'TlsException',
    'HttpException',
    'TimeoutException',
    'WebSocketException',
  };

  /// 判断是否应该吸收异常（不崩溃）
  ///
  /// 对应原项目: shouldAbsorb() L61-71
  ///
  /// 网络类异常单独吸收：quickjs_engine 的 `enableXhr()` 在 async 回调里
  /// 发请求，异常会冒泡到根 zone。若不区分，书源 JS 里 `fetch()` 一个
  /// 不可达主机会被误判为崩溃，下次启动错误地进入崩溃恢复流程。
  /// 该 pub 依赖无法在此修改，故按异常类型在本层吸收。
  ///
  /// 网络类判据用**异常类型**而不是堆栈文本：release 构建会混淆符号，堆栈里
  /// 匹配不到包名；而"网络失败"本身就是非致命的，无论来自哪条代码路径都不该
  /// 算崩溃。WebView 的 Pigeon 清理异常则额外按精确的 channel 名收窄范围，
  /// 避免把其它 `channel-error` 也当成可忽略异常。
  ///
  /// 对外可见仅为测试：这是纯函数，直接断言它比"起一个服务再制造网络故障"
  /// 稳定得多。
  @visibleForTesting
  bool shouldAbsorb(Object exception) {
    // 对齐原项目：CannotDeliverBroadcastException
    // Android 特有异常，Dart 中通过运行时类型名匹配
    final typeName = exception.runtimeType.toString();
    if (typeName == 'CannotDeliverBroadcastException') {
      return true;
    }

    // 对齐原项目：SecurityException 包含 OBSERVE_GRANT_REVOKE_PERMISSIONS
    // Dart 中没有 SecurityException 类型，通过运行时类型名和消息内容匹配
    if (typeName == 'SecurityException') {
      final message = exception.toString();
      if (message.contains('OBSERVE_GRANT_REVOKE_PERMISSIONS')) {
        return true;
      }
    }

    // 网络类异常：进程照常运行，只是这一次请求失败，不算崩溃
    // （详见 _networkExceptionTypes 与 shouldAbsorb 的注释）
    if (_networkExceptionTypes.contains(exception.runtimeType.toString())) {
      return true;
    }

    // webview_all 的 Pigeon finalizer 在页面/引擎销毁后仍可能调用
    // PigeonInternalInstanceManager.removeStrongReference。此时原生 channel
    // 已经不可用，会抛 channel-error；这是清理阶段的非致命异常，既不代表
    // WebView 功能异常，也不应触发崩溃恢复流程或弹出错误提示。
    if (exception is PlatformException &&
        exception.code == 'channel-error' &&
        (exception.message?.contains(
              'PigeonInternalInstanceManager.removeStrongReference',
            ) ??
            false)) {
      return true;
    }

    return false;
  }

  /// 检查异常的 cause 链中是否存在 OutOfMemoryError
  ///
  /// 对齐原项目: ex.cause is OutOfMemoryError
  bool _isCauseOutOfMemory(Object exception) {
    // Dart 异常没有标准的 cause 属性，需要通过字符串匹配
    // 检查异常消息中是否包含 cause 信息
    final str = exception.toString();
    if (str.contains('Caused by:') && str.contains('OutOfMemoryError')) {
      return true;
    }
    return false;
  }

  /// 处理异常
  ///
  /// 对应原项目: handleException() L76-86
  ///
  /// 原项目在 uncaughtException 中调用 ReadAloud.stop(context) 后再 handleException(ex)
  /// Flutter 中在 _handleException 开头停止朗读
  Future<void> _handleException(
    Object exception,
    StackTrace? stackTrace,
  ) async {
    try {
      // 对齐原项目 uncaughtException Line 55: ReadAloud.stop(context)
      // 崩溃时停止朗读，避免崩溃后朗读服务继续运行
      try {
        await ReadAloudNotifier.instanceOrNull?.stop();
      } catch (_) {
        // 停止朗读失败不影响崩溃处理
      }

      // 先同步写最小日志，落盘成功后才标记「下次启动提示查看崩溃日志」
      if (await CrashHandler.writeMinimalCrashLogSync(exception, stackTrace)) {
        LocalConfig.appCrash = true;
      }

      // 记录到 Talker（跨平台）
      talker.error('崩溃异常', exception, stackTrace);

      // 保存崩溃日志
      await saveCrashInfoToFile(exception, stackTrace);

      // 如果是 OOM 且启用了堆转储记录
      // 对齐原项目 Line 81: (ex is OutOfMemoryError || ex.cause is OutOfMemoryError) && AppConfig.recordHeapDump
      final isOutOfMemory =
          exception is OutOfMemoryError ||
          exception.toString().contains('OutOfMemoryError') ||
          _isCauseOutOfMemory(exception);
      if (isOutOfMemory && AppConfig.instance.recordHeapDump) {
        // 对齐原项目 Line 173-186：doHeapDump 没有 AppLog
        await doHeapDump();
      }

      // 显示错误提示（对应原项目 Line 84: context.longToastOnUiLegacy(ex.stackTraceStr)）
      // 原项目使用 longToastOnUiLegacy 显示长时 Toast，Flutter 使用 SnackBar 等效实现
      // 对齐原项目：longToastOnUiLegacy 没有 AppLog，仅 Toast 显示
      AppToast.showError('$exception\n${stackTrace ?? ''}');

      // 等待 3 秒（原项目 Thread.sleep(3000)）
      await Future.delayed(const Duration(seconds: 3));
    } catch (e) {
      // 对齐原项目：handleException 没有 try-catch，所以这里也不应该有 AppLog
    }
  }

  /// 保存崩溃信息到文件
  ///
  /// 对应原项目: saveCrashInfo2File() L126-168
  /// 崩溃日志目录（AppPaths.root/crash，避免系统临时目录被清理）
  static Future<Directory> crashLogDir() async =>
      Directory(await AppPaths.ensureSub('crash'));

  /// 是否存在非空崩溃日志文件（用于重启弹窗判断）
  static Future<bool> hasCrashLogs() async {
    try {
      final dir = await crashLogDir();
      if (!await dir.exists()) return false;
      await for (final entity in dir.list()) {
        if (entity is File &&
            entity.path.endsWith('.log') &&
            await entity.length() > 0) {
          return true;
        }
      }
    } catch (_) {
      // 忽略读取失败
    }
    return false;
  }

  /// 立即同步落盘最小崩溃信息，避免异步收集设备信息或进程退出导致日志为空
  static Future<bool> writeMinimalCrashLogSync(
    Object exception,
    StackTrace? stackTrace,
  ) async {
    try {
      final dir = await crashLogDir();
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final file = File(path.join(dir.path, 'crash-minimal-$timestamp.log'));
      file.writeAsStringSync('$exception\n${stackTrace ?? ''}');
      return file.lengthSync() > 0;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveCrashInfoToFile(
    Object exception,
    StackTrace? stackTrace,
  ) async {
    try {
      // 先同步落盘一份最小日志，保证「标记已崩溃」时文件一定存在
      await writeMinimalCrashLogSync(exception, stackTrace);
      final sb = StringBuffer();

      // 添加设备信息
      final deviceInfo = await _collectDeviceInfo();
      for (final entry in deviceInfo.entries) {
        sb.writeln('${entry.key}=${entry.value}');
      }

      // 添加异常信息
      sb.writeln(exception);
      if (stackTrace != null) {
        sb.writeln(stackTrace);
      }

      final crashLog = sb.toString();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final time = _formatDateTime(DateTime.now());
      final fileName = 'crash-$time-$timestamp.log';

      // 尝试保存到备份路径（如果配置）
      await _saveToBackupPath(crashLog, fileName);

      // 保存到缓存目录
      await _saveToCacheDirectory(crashLog, fileName);

      // 清理旧日志
      await _cleanupOldLogs();
    } catch (e) {
      // 对齐原项目 Line 154-155, 156-167：静默失败，无 AppLog
    }
  }

  /// 收集设备信息
  ///
  /// 对应原项目: paramsMap L92-115
  Future<Map<String, String>> _collectDeviceInfo() async {
    final map = <String, String>{};
    final deviceInfo = DeviceInfoPlugin();

    try {
      // 获取系统信息
      map['platform'] = Platform.operatingSystem;
      map['localHostname'] = Platform.localHostname;
      map['numberOfProcessors'] = Platform.numberOfProcessors.toString();

      // 获取应用信息
      final packageInfo = await AppConst.packageInfo;
      map['packageName'] = packageInfo.packageName;
      map['versionName'] = packageInfo.version;
      map['versionCode'] = packageInfo.buildNumber;

      // 内存信息
      map['heapSize'] = ProcessInfo.currentRss.toString();

      // 根据平台获取详细设备信息（对齐原项目，仅3个平台）
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        // 原项目字段
        map['MANUFACTURER'] = androidInfo.manufacturer; // 厂商
        map['BRAND'] = androidInfo.brand; // 品牌
        map['MODEL'] = androidInfo.model; // 型号
        map['SDK_INT'] = androidInfo.version.sdkInt.toString(); // SDK 版本
        map['RELEASE'] = androidInfo.version.release; // Android 版本
        // WebView User Agent（使用 webview_all）
        try {
          map['WebViewUserAgent'] = await webViewDefaultUserAgent() ?? 'N/A';
        } catch (e) {
          map['WebViewUserAgent'] = '获取失败: $e';
        }
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        // iOS 平台对应字段
        map['MANUFACTURER'] = 'Apple'; // 厂商
        map['BRAND'] = 'Apple'; // 品牌
        map['MODEL'] = iosInfo.model; // 型号
        map['SDK_INT'] = iosInfo.systemVersion; // 系统版本
        map['RELEASE'] = iosInfo.systemName; // 系统名称
        // WebView User Agent（使用 webview_all）
        try {
          map['WebViewUserAgent'] = await webViewDefaultUserAgent() ?? 'N/A';
        } catch (e) {
          map['WebViewUserAgent'] = '获取失败: $e';
        }
      } else if (Platform.isWindows) {
        final windowsInfo = await deviceInfo.windowsInfo;
        // Windows 平台对应字段
        map['MANUFACTURER'] = 'Microsoft'; // 厂商
        map['BRAND'] = 'Microsoft'; // 品牌
        map['MODEL'] = windowsInfo.computerName; // 计算机名
        map['SDK_INT'] =
            '${windowsInfo.majorVersion}.${windowsInfo.minorVersion}'; // 版本号
        map['RELEASE'] = 'Windows ${windowsInfo.majorVersion}'; // 系统名称
        // Windows 无 WebView User Agent
        map['WebViewUserAgent'] = 'N/A';
      }
    } catch (e) {
      map['error'] = '收集设备信息失败: $e';
      talker.error('$tag: 收集设备信息失败', e);
    }

    return map;
  }

  /// 格式化日期时间
  String _formatDateTime(DateTime dateTime) {
    final year = dateTime.year;
    final month = dateTime.month.toString().padLeft(2, '0');
    final day = dateTime.day.toString().padLeft(2, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final second = dateTime.second.toString().padLeft(2, '0');
    return '$year-$month-$day-$hour-$minute-$second';
  }

  /// 保存到备份路径
  ///
  /// 对应原项目: L148-155
  Future<void> _saveToBackupPath(String crashLog, String fileName) async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) {
        return;
      }

      // 检查是否为 SAF URI（content:// 或 file:// 开头）
      if (backupPath.startsWith('content://') ||
          backupPath.startsWith('file://')) {
        // Android SAF 支持 - 使用 MethodChannel 调用原生代码
        if (Platform.isAndroid) {
          const channel = MethodChannel('com.legava.app/saf');
          await channel.invokeMethod<void>('writeFile', {
            'uri': backupPath,
            'subdir': 'crash',
            'fileName': fileName,
            'content': crashLog,
          });
        }
        // 非 Android 平台不支持 SAF URI，静默跳过
        return;
      }

      // 普通文件路径：直接写入
      final crashDir = Directory(path.join(backupPath, 'crash'));
      if (!await crashDir.exists()) {
        await crashDir.create(recursive: true);
      }
      final file = File(path.join(crashDir.path, fileName));
      await file.writeAsString(crashLog);
    } catch (e) {
      // 对齐原项目 Line 154-155：静默失败
    }
  }

  /// 保存到缓存目录
  ///
  /// 对应原项目: L156-167
  Future<void> _saveToCacheDirectory(String crashLog, String fileName) async {
    try {
      // Windows/macOS 不支持 getExternalCacheDirectories，直接使用临时目录
      if (!Platform.isAndroid && !Platform.isIOS) {
        final tempDir = await getTemporaryDirectory();
        await _writeCrashLog(tempDir.path, crashLog, fileName);
        return;
      }

      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) {
        // 降级到普通缓存目录
        final tempDir = await getTemporaryDirectory();
        await _writeCrashLog(tempDir.path, crashLog, fileName);
        return;
      }

      // 使用第一个外部缓存目录
      final rootPath = cacheDirs.first.path;
      await _writeCrashLog(rootPath, crashLog, fileName);
    } catch (e) {
      // 对齐原项目 Line 156-167：runCatching，静默失败
    }
  }

  /// 写入崩溃日志文件
  Future<void> _writeCrashLog(
    String rootPath,
    String crashLog,
    String fileName,
  ) async {
    final crashDir = Directory(path.join(rootPath, 'crash'));
    if (!await crashDir.exists()) {
      await crashDir.create(recursive: true);
    }

    final file = File(path.join(crashDir.path, fileName));
    await file.writeAsString(crashLog);

    // 对齐原项目：saveCrashInfo2File 没有 AppLog
  }

  /// 清理旧日志
  ///
  /// 对应原项目: L158-163
  Future<void> _cleanupOldLogs() async {
    try {
      // Windows/macOS 不支持 getExternalCacheDirectories，跳过清理
      if (!Platform.isAndroid && !Platform.isIOS) {
        return;
      }

      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return;

      final rootPath = cacheDirs.first.path;
      final crashDir = Directory(path.join(rootPath, 'crash'));
      if (!await crashDir.exists()) return;

      final exceedTime = DateTime.now().subtract(
        const Duration(days: logRetentionDays),
      );
      final exceedTimeMillis = exceedTime.millisecondsSinceEpoch;

      await for (final entity in crashDir.list()) {
        if (entity is File) {
          final stat = await entity.stat();
          if (stat.modified.millisecondsSinceEpoch < exceedTimeMillis) {
            await entity.delete();
            // 对齐原项目 Line 158-163：清理旧日志没有 AppLog
          }
        }
      }
    } catch (e) {
      // 对齐原项目 Line 156-167：runCatching，静默失败
    }
  }

  /// 进行堆转储（Android 平台特定）
  ///
  /// 对应原项目: doHeapDump() L173-186
  static Future<void> doHeapDump({bool manually = false}) async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      // 对齐原项目: heapDir = appCtx.externalCache.getFile("heapDump")
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) {
        return;
      }

      final heapDir = Directory(path.join(cacheDirs.first.path, 'heapDump'));
      if (!await heapDir.exists()) {
        await heapDir.create(recursive: true);
      }

      // 对齐原项目: fileName 命名规则
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = manually
          ? 'heap-dump-manually-$timestamp.hprof'
          : 'heap-dump-$timestamp.hprof';
      final heapFile = File(path.join(heapDir.path, fileName));
      final heapDumpName = heapFile.path;

      // 通过 MethodChannel 调用 Android 原生 Debug.dumpHprofData()
      const channel = MethodChannel('com.legava.app/crash_handler');
      await channel.invokeMethod<void>('heapDump', {'path': heapDumpName});

      // 对齐原项目 Line 173-186：doHeapDump 没有 AppLog
    } on PlatformException {
      // MethodChannel 未注册或原生代码未实现
    } catch (_) {
      // 静默失败
    }
  }

  /// 显示 TalkerScreen（日志查看界面）
  ///
  /// 可在设置页面调用
  Future<void> showTalkerScreen(BuildContext context) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TalkerScreen(talker: talker)));
  }
}
