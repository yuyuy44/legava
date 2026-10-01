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
import 'package:legava/constants/app_log.dart'; // AppLog
import '../../data/app_database.dart'; // 导入 appDb 全局变量
import 'package:legava/utils/app_navigator.dart'; // AppNavigator
import 'package:legava/utils/app_navigator_key.dart'; // appNavigatorKey
import '../cache_manager.dart';

/// 源验证帮助类
class SourceVerificationHelp {
  /// 等待的 Completer 映射表（sourceKey -> Completer）
  /// 对应原项目 IntentData 中存储的 Thread（用于 LockSupport.unpark 唤醒）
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
    AppLog().putDebug('SourceVerificationHelp - 未找到源: $sourceKey，默认为书籍类型');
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
    AppLog().putDebug('SourceVerificationHelp - 未找到源: $sourceKey，使用 sourceKey 作为名称');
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
  /// 通过 [showVerificationCode]（定义于 app_router.dart）弹出验证码对话框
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

    // 清除旧结果（对应原项目 Line 45: clearResult(source.getKey())）
    await clearResult(sourceKey);

    // 创建 Completer 用于异步等待
    final completer = Completer<String>();
    _waitingCompleters[sourceKey] = completer;

    try {
      // 获取源类型（对应原项目 Line 52: source.getSourceType()）
      final sourceType = await _getSourceType(sourceKey);
      // 获取源名称（对应原项目 Line 51/94: source.getTag()）
      final sourceName = await _getSourceName(sourceKey);

      // 显示 UI（对应原项目 Line 47-57）
      if (!useBrowser) {
        // 对应原项目 Line 48-54: startActivity<VerificationCodeActivity>
        // putExtra("sourceName", source.getTag())
        await AppNavigator.instance?.showVerificationCode(
          imageUrl: url,
          sourceOrigin: sourceKey,
          sourceName: sourceName,
          sourceType: sourceType,
        );
      } else {
        // 使用浏览器（对应原项目 Line 56: startBrowser(source, url, title, true, refetchAfterSuccess)）
        await startBrowser(
          sourceKey: sourceKey,
          sourceName: sourceName,
          url: url,
          title: title,
          saveResult: true,
          refetchAfterSuccess: refetchAfterSuccess,
        );
      }

      // 异步等待用户输入（对应原项目 Line 59-66: while 循环 + LockSupport.parkNanos）
      // 原项目使用无限循环等待，parkNanos 只是单次等待时间，不是超时
      AppLog().putDebug('等待返回验证结果...');

      // 无超时等待，对应原项目的 while (getResult(source.getKey()) == null) 循环
      final result = await completer.future;

      // 清除结果（对应原项目 Line 69: clearResult(source.getKey())）
      await clearResult(sourceKey);

      // 对应原项目 Line 70-72: result.ifBlank { throw NoStackTraceException("验证结果为空") }
      // ifBlank 检查空白字符串（包括纯空格），不仅仅是空字符串
      if (result.trim().isEmpty) {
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

    // 获取 BuildContext（通过 appNavigatorKey）
    final context = appNavigatorKey.currentContext;
    if (context == null) {
      throw StateError('Navigator context not available');
    }

    // 导航到 WebView 验证页面（对应原项目 Line 90-99: startActivity<WebViewActivity>）
    await AppNavigator.instance?.goToWebViewVerification(
      context: context,
      url: url,
      title: title,
      sourceKey: sourceKey,
      sourceName: sourceName,
      saveResult: saveResult ?? false,
      refetchAfterSuccess: refetchAfterSuccess ?? true,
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
  /// 对应原项目:
  /// ```kotlin
  /// fun clearResult(sourceKey: String) {
  ///     CacheManager.delete(getVerificationResultKey(sourceKey))
  /// }
  /// ```
  ///
  /// 注意: 原项目使用 `CacheManager.delete()`（删除内存+数据库+文件缓存），
  /// 而非 `CacheManager.deleteMemory()`（仅删除内存缓存）。
  ///
  /// [sourceKey] 源的键
  static Future<void> clearResult(String sourceKey) async {
    final key = _getVerificationResultKey(sourceKey);
    // 对应原项目: CacheManager.delete() - 删除内存+数据库+文件缓存
    await cacheDelete(key);
  }
}
