/// 书籍搜索 WebSocket - 对应原项目 app/web/socket/BookSearchWebSocket.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../bootstrap/app_container.dart'; // appContainer（全局唯一容器）
import '../../data/entities/search_book.dart'; // SearchBook
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../view_models/search_model.dart'; // SearchModel, SearchModelNotifier
import '../../ui/book/search/search_scope.dart'; // SearchScope
import '../../utils/app_i18n.dart';

class BookSearchWebSocket {
  final WebSocket webSocket;
  Timer? _heartbeatTimer;

  /// SearchModel 实例（对应原项目 Line 28）
  late final SearchModelNotifier _searchModel;

  /// 搜索完成标识（对应原项目 Line 30）
  static const String _searchFinish = 'Search finish';

  BookSearchWebSocket(this.webSocket) {
    // 初始化 SearchModel（对应原项目 Line 28）
    // 走全局容器取 notifier：手工 new 的实例没有绑定 element，读写 state 会抛
    // StateError，搜索功能会直接失效
    _searchModel = appContainer.read(searchModelProvider.notifier);

    // 设置搜索成功回调（对应原项目 Line 89-91）
    _searchModel.onSearchSuccess = _onSearchSuccess;
    // 完成 / 取消时关闭连接（对应上游 onSearchFinish / onSearchCancel）。
    // 之前只设了 onSearchSuccess，注释里说「搜索完成会自动关闭」但实际
    // 从未赋值这两个回调，连接只能靠心跳超时或客户端断开。
    _searchModel.onSearchFinish = _onSearchFinish;
    _searchModel.onSearchCancel = _onSearchCancel;

    _init();
  }

  void _init() {
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add('ping');
      } else {
        timer.cancel();
      }
    });

    webSocket.listen(
      (message) async {
        try {
          if (message == 'ping' || message == 'pong') return;

          if (!_isJson(message)) {
            webSocket.add(AppI18n.t('data_must_be_json'));
            unawaited(webSocket.close(1000, 'Search finish'));
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final key = data['key'] as String?;

          if (key == null || key.isEmpty) {
            webSocket.add(AppI18n.t('keyword_can_not_be_empty'));
            unawaited(webSocket.close(1000, _searchFinish));
            return;
          }

          // 调用 SearchModel.search（对应原项目 Line 69）
          // 需要获取 SearchScope 和 BookSourcePart 列表
          await _startSearch(key);
        } catch (e) {
          webSocket.add(I18nFmt.searchError(e));
          unawaited(webSocket.close(1000, 'Search finish'));
        }
      },
      onDone: () {
        _cleanup();
      },
      onError: (error) {
        _cleanup();
      },
    );
  }

  void _cleanup() {
    _heartbeatTimer?.cancel();
    // 关闭 SearchModel（对应原项目 Line 49）
    _searchModel.close();
  }

  bool _isJson(String str) {
    try {
      final decoded = jsonDecode(str);
      return decoded is Map || decoded is List;
    } catch (e) {
      return false;
    }
  }

  // ==================== 搜索功能实现 ====================

  /// 开始搜索（对应原项目 Line 69）
  Future<void> _startSearch(String key) async {
    try {
      // 获取 SearchScope（对应原项目 Line 83）
      final searchScope = SearchScope(AppConfig.instance.searchScope);

      // 获取书源列表（对应原项目 SearchScope.getBookSourceParts()）
      final sources = await searchScope.getBookSourceParts();

      if (sources.isEmpty) {
        webSocket.add(AppI18n.t('enabled_source_empty'));
        unawaited(webSocket.close(1000, _searchFinish));
        return;
      }

      // 调用 SearchModel.search（对应原项目 Line 69）
      await _searchModel.search(key, sources);

      // 注意：搜索结果会通过 onSearchSuccess 回调发送
      // 搜索完成后会自动关闭连接（在 onSearchFinish 中）
    } catch (e) {
      webSocket.add(I18nFmt.searchError(e));
      unawaited(webSocket.close(1000, _searchFinish));
    }
  }

  /// 搜索完成（对应上游 `onSearchFinish -> close(normalClosure, SEARCH_FINISH)`）
  void _onSearchFinish(bool isEmpty, bool hasMore) => _close(_searchFinish);

  /// 搜索取消（对应上游 `onSearchCancel`）
  void _onSearchCancel(Exception? exception) =>
      _close(exception?.toString() ?? _searchFinish);

  void _close(String reason) {
    if (webSocket.readyState != WebSocket.open) return;
    // WebSocket 关闭原因上限 123 字节，异常信息可能很长，先截断
    final text = reason.length > 120 ? reason.substring(0, 120) : reason;
    unawaited(webSocket.close(1000, text));
  }

  /// 搜索成功回调（对应原项目 Line 89-91）
  void _onSearchSuccess(List<SearchBook> searchBooks) {
    try {
      // 发送 JSON 格式的搜索结果（对应原项目 Line 90）
      final jsonData = jsonEncode(
        searchBooks.map((book) => book.toJson()).toList(),
      );
      webSocket.add(jsonData);
    } catch (e) {
      webSocket.add(I18nFmt.serializeError(e));
    }
  }
}
