/// 源验证帮助类
///
/// 对应原项目: io.legado.app.help.source.SourceVerificationHelp.kt
///
/// 功能包括：
/// - 验证码处理（图片验证码、滑动验证码等）
/// - 内置浏览器启动
/// - 验证结果管理
///
/// **Flutter 适配说明**：
/// - 原项目使用 Android Activity + LockSupport 线程阻塞
/// - Flutter 使用 Completer 异步等待 + showDialog/Navigator
/// - WebView 使用 flutter_inappwebview 实现
library;

import 'dart:async';
import '../../data/app_database.dart'; // 导入 appDb 全局变量
import '../../ui/app_router.dart';
import '../cache_manager.dart';

/// 源验证帮助类
class SourceVerificationHelp {
  /// 等待时间（毫秒）- 原项目使用 1 分钟
  static const int _waitTimeMillis = 60 * 1000; // 1 minute in milliseconds

  /// 等待的 Completer 映射表（sourceKey -> Completer）
  static final Map<String, Completer<String>> _waitingCompleters = {};

  /// 获取验证结果缓存键
  static String _getVerificationResultKey(String sourceKey) {
    return '${sourceKey}_verificationResult';
  }

  /// 获取源类型（对应原项目 BaseSourceExtensions.kt Line 15-21）
  ///
  /// **原项目逻辑**：
  /// - BookSource → SourceType.book (0)
  /// - RssSource → SourceType.rss (1)
  ///
  /// **Flutter 实现**：
  /// 通过 sourceKey 查询数据库，判断是 BookSource 还是 RssSource
  ///
  /// [sourceKey] 源的键（bookSourceUrl 或 sourceUrl）
  /// 返回：源类型（0=书籍, 1=RSS）
  static Future<int> _getSourceType(String sourceKey) async {
    // 先尝试作为 BookSource 查询
    final bookSource = await appDb.bookSourceDao.getBookSource(sourceKey);
    if (bookSource != null) {
      return 0; // SourceType.book
    }

    // 再尝试作为 RssSource 查询
    final rssSource = await appDb.rssSourceDao.getByKey(sourceKey);
    if (rssSource != null) {
      return 1; // SourceType.rss
    }

    // 未知类型，默认为书籍
    print('SourceVerificationHelp - 未找到源: $sourceKey，默认为书籍类型');
    return 0;
  }

  /// 获取源名称（对应原项目 source.getTag()）
  ///
  /// **原项目逻辑**：
  /// - BookSource.getTag() → bookSource.bookSourceName
  /// - RssSource.getTag() → rssSource.sourceName
  ///
  /// **Flutter 实现**：
  /// 通过 sourceKey 查询数据库，获取对应的源名称
  ///
  /// [sourceKey] 源的键（bookSourceUrl 或 sourceUrl）
  /// 返回：源名称，如果未找到则返回 sourceKey
  static Future<String> _getSourceName(String sourceKey) async {
    // 先尝试作为 BookSource 查询
    final bookSource = await appDb.bookSourceDao.getBookSource(sourceKey);
    if (bookSource != null) {
      return bookSource.bookSourceName;
    }

    // 再尝试作为 RssSource 查询
    final rssSource = await appDb.rssSourceDao.getByKey(sourceKey);
    if (rssSource != null) {
      return rssSource.sourceName;
    }

    // 未找到，返回 sourceKey 作为默认值
    print('SourceVerificationHelp - 未找到源: $sourceKey，使用 sourceKey 作为名称');
    return sourceKey;
  }

  /// 获取书源验证结果
  ///
  /// 对应原项目: fun getVerificationResult() L32-78
  ///
  /// **原项目逻辑**：
  /// 1. 清除旧结果
  /// 2. 启动验证码 Activity 或浏览器
  /// 3. 阻塞等待用户输入（LockSupport.parkNanos）
  /// 4. 返回验证结果
  ///
  /// **Flutter 实现**：
  /// - Android 使用 `appCtx.startActivity<VerificationCodeActivity>`
  /// - Flutter 需要 BuildContext 才能导航，Helper 层无法直接调用
  /// - **TODO**: 需要在 UI 层实现 `showVerificationCode()` 函数并导出到此文件
  ///   （例如在 ui/book/source/verification_code_dialog.dart 中实现）
  ///
  /// [sourceKey] 源的键
  /// [url] 验证 URL（图片或网页）
  /// [title] 标题
  /// [useBrowser] 是否使用浏览器
  /// [refetchAfterSuccess] 成功后是否重新获取
  /// 返回：验证结果字符串
  static Future<String> getVerificationResult({
    required String sourceKey,
    required String url,
    required String title,
    required bool useBrowser,
    bool refetchAfterSuccess = true,
  }) async {
    // 参数验证（对应原项目的 require/check）
    if (url.length >= 64 * 1024) {
      throw ArgumentError('getVerificationResult parameter url too long');
    }

    // 清除旧结果
    clearResult(sourceKey);

    // 创建 Completer 用于异步等待
    final completer = Completer<String>();
    _waitingCompleters[sourceKey] = completer;

    try {
      // 获取源类型（对应原项目 Line 52: source.getSourceType()）
      final sourceType = await _getSourceType(sourceKey);

      // 显示 UI（对应原项目 Line 48-54: startActivity<VerificationCodeActivity>）
      if (!useBrowser) {
        await showVerificationCode(
          imageUrl: url,
          sourceOrigin: sourceKey,
          sourceName: title,
          sourceType: sourceType, // 从数据库获取实际类型
        );
      } else {
        // 使用浏览器（对应原项目 Line 56: startBrowser(...)
        // 获取源名称（对应原项目 Line 94: source.getTag()）
        final sourceName = await _getSourceName(sourceKey);
        await startBrowser(
          sourceKey: sourceKey,
          sourceName: sourceName,
          url: url,
          title: title,
        );
      }

      // 异步等待用户输入（对应原项目的 LockSupport.parkNanos 循环）
      print('SourceVerificationHelp - 等待用户输入验证结果...');

      // 设置超时（1分钟）
      final result = await completer.future.timeout(
        Duration(milliseconds: _waitTimeMillis),
        onTimeout: () {
          throw TimeoutException('验证超时（${_waitTimeMillis ~/ 1000}秒）');
        },
      );

      // 清除结果
      clearResult(sourceKey);

      // 验证结果不为空
      if (result.isEmpty) {
        throw StateError('验证结果为空');
      }

      return result;
    } finally {
      // 清理 Completer
      _waitingCompleters.remove(sourceKey);
    }
  }

  /// 启动内置浏览器
  ///
  /// 对应原项目: fun startBrowser()
  ///
  /// **原项目逻辑**：
  /// 1. 启动 WebViewActivity
  /// 2. 传递源信息和 URL
  /// 3. 保存网页源代码（如果需要）
  /// 4. 处理验证结果
  ///
  /// **Flutter 实现**：
  /// 通过 app_router 导航到 WebViewVerificationPage
  ///
  /// [sourceKey] 源的键
  /// [sourceName] 源名称（对应原项目 source.getTag()）
  /// [url] URL
  /// [title] 标题
  /// [saveResult] 是否保存结果到数据库
  /// [refetchAfterSuccess] 成功后是否重新获取
  static Future<void> startBrowser({
    required String sourceKey,
    required String sourceName,
    required String url,
    required String title,
    bool? saveResult = false,
    bool? refetchAfterSuccess = true,
  }) async {
    // 参数验证（对应原项目的 require）
    if (url.length >= 64 * 1024) {
      throw ArgumentError('startBrowser parameter url too long');
    }

    // 获取 BuildContext（通过 navigatorKey）
    final context = navigatorKey.currentContext;
    if (context == null) {
      throw StateError('Navigator context not available');
    }

    // 导航到 WebView 验证页面（对应原项目 Line 90-99: startActivity<WebViewActivity>）
    context.goToWebViewVerification(
      url: url,
      title: title,
      sourceKey: sourceKey,
      sourceName: sourceName,
      saveResult: saveResult,
      refetchAfterSuccess: refetchAfterSuccess,
    );
  }

  /// 检查验证结果
  ///
  /// 对应原项目: fun checkResult()
  ///
  /// **原项目逻辑**：
  /// 1. 如果结果为 null，设置为空字符串
  /// 2. 获取等待的线程
  /// 3. 唤醒线程（LockSupport.unpark）
  ///
  /// **Flutter 实现**：
  /// 1. 如果结果为 null，设置为空字符串
  /// 2. 获取对应的 Completer
  /// 3. 完成 Completer（相当于唤醒等待）
  ///
  /// [sourceKey] 源的键
  static void checkResult(String sourceKey) {
    // 如果结果为 null，设置为空字符串
    if (getResult(sourceKey) == null) {
      setResult(sourceKey, '');
    }

    // 获取 Completer 并完成它（对应原项目的 LockSupport.unpark）
    final completer = _waitingCompleters[sourceKey];
    if (completer != null && !completer.isCompleted) {
      final result = getResult(sourceKey) ?? '';
      completer.complete(result);
      print('SourceVerificationHelp.checkResult - 已唤醒等待的 Completer');
    } else {
      print('SourceVerificationHelp.checkResult - 没有等待的 Completer');
    }
  }

  /// 设置验证结果
  ///
  /// 对应原项目: fun setResult()
  ///
  /// [sourceKey] 源的键
  /// [result] 验证结果
  static void setResult(String sourceKey, String? result) {
    final key = _getVerificationResultKey(sourceKey);
    cachePutMemory(key, result ?? '');
  }

  /// 获取验证结果
  ///
  /// 对应原项目: fun getResult()
  ///
  /// [sourceKey] 源的键
  /// 返回：验证结果，如果不存在则返回 null
  static String? getResult(String sourceKey) {
    final key = _getVerificationResultKey(sourceKey);
    return cacheGetFromMemory(key) as String?;
  }

  /// 清除验证结果
  ///
  /// 对应原项目: fun clearResult()
  ///
  /// [sourceKey] 源的键
  static void clearResult(String sourceKey) {
    final key = _getVerificationResultKey(sourceKey);
    cacheDeleteMemory(key);
  }
}
