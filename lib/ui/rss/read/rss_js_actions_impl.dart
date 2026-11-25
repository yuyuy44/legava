import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/models/analyze_rule/rss_js_actions.dart';
import 'package:legava/utils/app_navigator.dart'; // AppNavigator（showPhoto）
import 'package:legava/utils/app_toast.dart'; // AppToast

import '../../app_router.dart'; // navigatorKey
import '../../association/add_to_bookshelf_dialog.dart'; // AddToBookshelfDialog
import '../../book/explore/explore_activity.dart'; // ExploreActivity
import '../../book/search/book_search_activity.dart'; // SearchScreen
import '../../login/source_login_activity.dart'; // SourceLoginActivity
import '../../rss/article/rss_sort_activity.dart'; // RssSortActivity
import '../../rss/read/read_rss_activity.dart'; // ReadRssActivity
import '../../widget/dialog/bottom_web_view_sheet.dart'; // 半屏 WebView

/// [RssJsActions] 的 UI 实现
///
/// 依赖注入方向为 UI → 模型：这里持有导航与弹窗的具体实现，
/// 模型层（AnalyzeRule）只面向 [RssJsActions] 接口调用。
class RssJsActionsImpl implements RssJsActions {
  @override
  void searchBook(
    String key, {
    String? origin,
    String? currentSourceKey,
    String? currentSourceType,
  }) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    unawaited(
      _openSearch(context, key, origin: origin),
    );
  }

  Future<void> _openSearch(
    BuildContext context,
    String key, {
    String? origin,
  }) async {
    String? searchScope;
    final requestedOrigin = origin?.trim();
    final target = (requestedOrigin == null || requestedOrigin.isEmpty)
        ? null
        : requestedOrigin;

    // 对齐上游：java.open('search', key, title, origin) 带 origin 且它是书源时，
    // SearchActivity.start(activity, source, key)，只在该源里搜索。
    if (target != null && isDriftDatabaseInitialized) {
      final part = await appDb.bookSourceDao.getBookSourcePart(target);
      if (part != null) {
        final name = part.bookSourceName.replaceAll(':', '');
        searchScope = '$name::${part.bookSourceUrl}';
      }
    }

    if (!context.mounted) return;
    await Navigator.of(context).push<dynamic>(
      MaterialPageRoute<dynamic>(
        builder: (_) => SearchScreen(query: key, searchScope: searchScope),
      ),
    );
  }

  @override
  void addBook(String bookUrl) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    unawaited(
      showDialog<dynamic>(
        context: context,
        builder: (_) => AddToBookshelfDialog(bookUrl: bookUrl),
      ),
    );
  }

  @override
  void showPhoto(String src, {String? sourceOrigin}) {
    if (src.isEmpty) return;
    unawaited(
      AppNavigator.instance?.showPhoto(src, sourceOrigin) ??
          Future<void>.value(),
    );
  }

  @override
  void openJava(
    String name, {
    String? url,
    String? title,
    String? origin,
    String? currentSourceKey,
    String? currentSourceType,
  }) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    unawaited(
      _dispatch(
        context,
        name,
        url: url,
        title: title,
        origin: origin,
        currentSourceKey: currentSourceKey,
        currentSourceType: currentSourceType,
      ),
    );
  }

  Future<void> _dispatch(
    BuildContext context,
    String name, {
    String? url,
    String? title,
    String? origin,
    String? currentSourceKey,
    String? currentSourceType,
  }) async {
    // 目标源：origin 优先，否则当前源（对应上游 resolveLoginSource / getByKey）
    Future<(String, String)?> resolveTarget({bool bookFirst = false}) async {
      final key = (origin == null || origin.isEmpty)
          ? (currentSourceKey ?? '')
          : origin;
      if (key.isEmpty) return null;
      // 简介页跳转返回时可能赶在数据库初始化前触发 JSAction；此时按
      // 调用方传入的源类型放行，避免 appDb getter 抛 Drift 未初始化。
      if (!isDriftDatabaseInitialized) {
        return (key, currentSourceType ?? 'rssSource');
      }
      if (!bookFirst) {
        if (await appDb.rssSourceDao.getByKey(key) != null) {
          return (key, 'rssSource');
        }
      }
      if (await appDb.bookSourceDao.getBookSource(key) != null) {
        return (key, 'bookSource');
      }
      if (bookFirst) {
        if (await appDb.rssSourceDao.getByKey(key) != null) {
          return (key, 'rssSource');
        }
      }
      // 源不在库里（如临时源）时仍按当前源类型放行
      if (origin == null || origin.isEmpty) {
        return (key, currentSourceType ?? 'rssSource');
      }
      return null;
    }

    switch (name) {
      case 'login':
        final target = await resolveTarget();
        if (!context.mounted) return;
        if (target == null) {
          AppToast.show(context, '未找到指定源');
          return;
        }
        final (key, type) = target;
        if (!isDriftDatabaseInitialized) {
          AppToast.show(context, '源未配置登录');
          return;
        }
        final loginUrl = type == 'rssSource'
            ? (await appDb.rssSourceDao.getByKey(key))?.loginUrl
            : (await appDb.bookSourceDao.getBookSource(key))?.loginUrl;
        if (!context.mounted) return;
        if (loginUrl == null || loginUrl.isEmpty) {
          AppToast.show(context, '源未配置登录');
          return;
        }
        Navigator.of(context).push<dynamic>(
          MaterialPageRoute<dynamic>(
            builder: (_) =>
                SourceLoginActivity(sourceKey: key, sourceType: type),
          ),
        );

      case 'sort':
        // 上游 RssSortActivity.start(activity, sortUrl, sourceUrl)：
        // sortUrl 决定选中哪个分类。本端 RssSortActivity 只接收源地址，
        // 故用目标源地址打开（默认第一个分类）。
        final target = await resolveTarget();
        if (target == null || !context.mounted) return;
        Navigator.of(context).push<dynamic>(
          MaterialPageRoute<dynamic>(
            builder: (_) => RssSortActivity(url: target.$1),
          ),
        );

      case 'rss':
        final target = await resolveTarget();
        if (target == null || !context.mounted) return;
        Navigator.of(context).push<dynamic>(
          MaterialPageRoute<dynamic>(
            builder: (_) =>
                ReadRssActivity(origin: target.$1, link: url, title: title),
          ),
        );

      case 'search':
        // 上游 RssJsExtensions.open('search', url, title, origin) 忽略 url，
        // 搜索词是 title；title 为空时 no-op。
        if (title == null || title.trim().isEmpty) return;
        searchBook(
          title.trim(),
          origin: origin,
          currentSourceKey: currentSourceKey,
          currentSourceType: currentSourceType,
        );

      case 'explore':
        if (url == null || url.isEmpty) return;
        // 上游 explore 只对书源有效；RSS 作用域无有效 origin 时必须 no-op，
        // 否则会把 RSS 源 URL 塞给只查 BookSourceDao 的发现页。
        final target = await resolveTarget(bookFirst: true);
        if (target == null || target.$2 != 'bookSource' || !context.mounted) {
          return;
        }
        Navigator.of(context).push<dynamic>(
          MaterialPageRoute<dynamic>(
            builder: (_) => ExploreActivity(
              sourceUrl: target.$1,
              exploreUrl: url,
              exploreName: title ?? '',
            ),
          ),
        );

      default:
        // 上游 `java.open` 的浏览器形态走 BottomWebViewDialog：
        // 书源 JS 里传了 url 却没用已知 name 时，在半屏 WebView 里打开。
        // 之前本端直接 return，书源的验证码/授权页永远弹不出来。
        if (url == null || url.isEmpty) return;
        if (!context.mounted) return;
        await showBottomWebViewSheet(context, url: url, title: title);
    }
  }
}
