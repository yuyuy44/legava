/// 应用路由配置 - 对应原项目的导航逻辑
///
/// 使用 go_router 实现声明式路由，支持 deep links
///
/// 原项目位置：io.legado.app.ui.* (各个 Activity/Fragment)
///
/// ## 路由结构
///
/// ```
/// /                    → 主界面（书架）
/// /search              → 搜索页面
/// /book/:id            → 书籍详情
/// /reader/:id          → 阅读器
/// /toc/:id             → 目录页
/// /import              → 导入书籍
/// /settings            → 设置
/// /about               → 关于
/// ...
/// ```
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/app_navigator_key.dart'; // appNavigatorKey

// Screens - 已迁移到 ui/book 模块
import 'main/main_activity.dart'; // 主界面（4个标签页）
import 'book/search/book_search_activity.dart'; // 导出 SearchScreen
import 'book/info/book_info_activity.dart';
import 'book/import/local/import_local_activity.dart'; // 导出 ImportBookScreen
import 'reader_wrapper.dart'; // 阅读器包装器（Riverpod 集成）
import 'toc_wrapper.dart'; // 目录页包装器（Riverpod 集成）
import '../ui/association/open_url_confirm_dialog.dart';
import '../ui/association/verification_code_dialog.dart';
import '../ui/browser/web_view_activity.dart'; // WebView 验证页面
import 'book/read/chapter_web_view_page.dart'; // 章节 WebView 页面
import 'config/config_activity.dart'; // 配置/设置页面
import 'about/about_activity.dart'; // 关于页面
import 'replace/replace_rule_activity.dart'; // 替换规则页面
import 'file/file_manage_activity.dart'; // 文件管理页面
import 'download/download_activity.dart'; // 下载管理页面
import 'login/source_login_activity.dart'; // 登录页面
import 'qrcode/qrcode_activity.dart'; // 二维码页面
import 'welcome/welcome_activity.dart'; // 欢迎页面

/// 全局 Router 实例（用于 Helper/Service 层导航）
///
/// 对应原项目: appCtx.startActivity()
///
/// 复用 utils/app_navigator_key.dart 的实例：模型层也需要在 WebView 等场景
/// 取 BuildContext，指向同一个 key 才能避免 models 反向依赖 ui。
final GlobalKey<NavigatorState> navigatorKey = appNavigatorKey;

// ==================== Helper 层导航函数 ====================

/// 显示验证码对话框（对应原项目 VerificationCodeActivity）
///
/// [imageUrl] 图片 URL
/// [sourceOrigin] 书源标识
/// [sourceName] 书源名称
/// [sourceType] 书源类型
Future<void> showVerificationCode({
  required String imageUrl,
  required String sourceOrigin,
  required String sourceName,
  required int sourceType,
}) async {
  final context = navigatorKey.currentContext;
  if (context == null) {
    throw StateError('Navigator context not available');
  }

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => VerificationCodeDialog(
      imageUrl: imageUrl,
      sourceOrigin: sourceOrigin,
      sourceName: sourceName,
      sourceType: sourceType,
    ),
  );
}

/// 显示 URL 确认对话框（对应原项目 OpenUrlConfirmActivity）
///
/// [uri] URL
/// [mimeType] MIME 类型
/// [sourceOrigin] 书源标识
/// [sourceName] 书源名称
/// [sourceType] 书源类型
Future<void> showOpenUrlConfirm({
  required String uri,
  String? mimeType,
  required String sourceOrigin,
  required String sourceName,
  required int sourceType,
}) async {
  final context = navigatorKey.currentContext;
  if (context == null) {
    throw StateError('Navigator context not available');
  }

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => OpenUrlConfirmDialog(
      uri: uri,
      mimeType: mimeType,
      sourceOrigin: sourceOrigin,
      sourceName: sourceName,
      sourceType: sourceType,
    ),
  );
}

/// 路由配置
final GoRouter appRouter = GoRouter(
  navigatorKey: navigatorKey,
  initialLocation: '/',
  routes: <RouteBase>[
    // 主界面 - 包含4个标签页（书架、发现、RSS、我的）
    GoRoute(
      path: '/',
      name: 'main',
      builder: (context, state) => const MainActivity(),
    ),

    // 搜索页面
    GoRoute(
      path: '/search',
      name: 'search',
      builder: (context, state) => const SearchScreen(),
    ),

    // 书籍详情
    GoRoute(
      path: '/book/:url',
      name: 'bookDetail',
      builder: (context, state) {
        final bookUrl = state.pathParameters['url']!;
        return BookInfoActivity(bookUrl: bookUrl);
      },
    ),

    // 阅读器 - 使用 Riverpod 加载 Book 对象
    GoRoute(
      path: '/reader/:url',
      name: 'reader',
      builder: (context, state) {
        final bookUrl = state.pathParameters['url']!;
        return ReaderWrapper(bookUrl: bookUrl);
      },
    ),

    // 目录页 - 使用 Riverpod 加载 Book 对象
    GoRoute(
      path: '/toc/:url',
      name: 'toc',
      builder: (context, state) {
        final bookUrl = state.pathParameters['url']!;
        return TocWrapper(bookUrl: bookUrl);
      },
    ),

    // 导入书籍
    GoRoute(
      path: '/import',
      name: 'import',
      builder: (context, state) => const ImportBookScreen(),
    ),

    // WebView 验证页面（对应原项目 WebViewActivity）
    GoRoute(
      path: '/browser/webview',
      name: 'webviewVerification',
      builder: (context, state) {
        final url = state.uri.queryParameters['url'] ?? '';
        final title = state.uri.queryParameters['title'] ?? 'verification'.getString(context);
        final sourceKey = state.uri.queryParameters['sourceKey'] ?? '';
        final sourceName = state.uri.queryParameters['sourceName'] ?? '';
        final saveResult = state.uri.queryParameters['saveResult'] == 'true'
            ? true
            : false;
        final refetchAfterSuccess =
            state.uri.queryParameters['refetchAfterSuccess'] == 'false'
            ? false
            : true;

        return WebViewVerificationPage(
          url: url,
          title: title,
          sourceKey: sourceKey,
          sourceName: sourceName,
          saveResult: saveResult,
          refetchAfterSuccess: refetchAfterSuccess,
        );
      },
    ),

    // 章节 WebView 页面（对应原项目 WebViewActivity）
    GoRoute(
      path: '/book/chapter-webview',
      name: 'chapterWebView',
      builder: (context, state) {
        final url = state.uri.queryParameters['url'] ?? '';
        final title = state.uri.queryParameters['title'];

        return ChapterWebViewPage(url: url, title: title);
      },
    ),

    // 配置/设置页面
    GoRoute(
      path: '/config',
      name: 'config',
      builder: (context, state) {
        final configTag = state.uri.queryParameters['tag'] ?? 'otherConfig';
        return ConfigActivity(configTag: configTag);
      },
    ),

    // 关于页面
    GoRoute(
      path: '/about',
      name: 'about',
      builder: (context, state) => const AboutActivity(),
    ),

    // 替换规则页面
    GoRoute(
      path: '/replace',
      name: 'replace',
      builder: (context, state) => const ReplaceRuleActivity(),
    ),

    // 文件管理页面
    GoRoute(
      path: '/file',
      name: 'file',
      builder: (context, state) => const FileManageActivity(),
    ),

    // 下载管理页面（对应原项目 DownloadActivity）
    GoRoute(
      path: '/download',
      name: 'download',
      builder: (context, state) => const DownloadActivity(),
    ),

    // 登录页面
    GoRoute(
      path: '/login',
      name: 'login',
      builder: (context, state) {
        final sourceKey = state.uri.queryParameters['sourceKey'] ?? '';
        final sourceType = state.uri.queryParameters['sourceType'] ?? '0';
        return SourceLoginActivity(
          sourceKey: sourceKey,
          sourceType: sourceType,
        );
      },
    ),

    // 二维码页面
    GoRoute(
      path: '/qrcode',
      name: 'qrcode',
      builder: (context, state) => const QrCodeActivity(),
    ),

    // 欢迎页面
    GoRoute(
      path: '/welcome',
      name: 'welcome',
      builder: (context, state) => const WelcomeActivity(),
    ),
  ],

  // 错误页面
  errorBuilder: (context, state) => Scaffold(
    appBar: AppBar(title: Text('error'.getString(context))),
    body: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(AppI18n.tFormat('page_not_found', [state.uri.path])),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => context.go('/'),
            child: Text('return_home'.getString(context)),
          ),
        ],
      ),
    ),
  ),
);

/// 路由扩展方法
extension RouterExtension on BuildContext {
  /// 导航到书架
  void goToBookshelf() => go('/');

  /// 导航到搜索
  void goToSearch({String? keyword}) {
    if (keyword != null && keyword.isNotEmpty) {
      go('/search?keyword=${Uri.encodeComponent(keyword)}');
    } else {
      go('/search');
    }
  }

  /// 导航到书籍详情
  void goToBookDetail(String bookId) => go('/book/$bookId');

  /// 导航到阅读器
  void goToReader(String bookId) => go('/reader/$bookId');

  /// 导航到目录
  void goToToc(String bookId) => go('/toc/$bookId');

  /// 导航到导入
  void goToImport() => go('/import');

  /// 导航到 WebView 验证页面（对应原项目 WebViewActivity）
  ///
  /// [url] URL
  /// [title] 标题
  /// [sourceKey] 源的键
  /// [sourceName] 源名称
  /// [saveResult] 是否保存结果
  /// [refetchAfterSuccess] 成功后是否重新获取
  void goToWebViewVerification({
    required String url,
    required String title,
    required String sourceKey,
    required String sourceName,
    bool? saveResult = false,
    bool? refetchAfterSuccess = true,
  }) {
    final queryParameters = <String, String>{
      'url': url,
      'title': title,
      'sourceKey': sourceKey,
      'sourceName': sourceName,
      'saveResult': saveResult.toString(),
      'refetchAfterSuccess': refetchAfterSuccess.toString(),
    };

    final uri = Uri(path: '/browser/webview', queryParameters: queryParameters);

    go(uri.toString());
  }

  /// 导航到配置/设置页面
  ///
  /// [configTag] 配置标签（otherConfig, themeConfig, backupConfig, coverConfig, welcomeConfig）
  void goToConfig({String configTag = 'otherConfig'}) {
    final uri = Uri(path: '/config', queryParameters: {'tag': configTag});
    go(uri.toString());
  }

  /// 导航到关于页面
  void goToAbout() => go('/about');

  /// 导航到替换规则页面
  void goToReplace() => go('/replace');

  /// 导航到文件管理页面
  void goToFile() => go('/file');

  /// 导航到下载管理页面
  void goToDownload() => go('/download');

  /// 导航到登录页面
  ///
  /// [sourceKey] 书源标识
  /// [sourceType] 书源类型
  void goToLogin({required String sourceKey, String sourceType = '0'}) {
    final uri = Uri(
      path: '/login',
      queryParameters: {'sourceKey': sourceKey, 'sourceType': sourceType},
    );
    go(uri.toString());
  }

  /// 导航到二维码页面
  void goToQrCode() => go('/qrcode');

  /// 导航到欢迎页面
  void goToWelcome() => go('/welcome');
}
