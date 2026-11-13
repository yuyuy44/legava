/// WebView 历史记录（自建，替代旧插件的 `getCopyBackForwardList`）
///
/// `webview_all` 只提供 `canGoBack/canGoForward/goBack/goForward`，
/// 拿不到历史列表。为了让「历史记录」按钮保持原有行为
/// （列出访问过的页面、点击跳转、可删除条目），这里在页面侧自己维护一份：
/// - `onPageStarted` 记录新地址（并截断「前进」分支，与浏览器一致）；
/// - `onPageFinished` 回填标题；后退/前进跳转时把当前指针移到对应条目；
/// - 跳转由调用方执行（`loadUrl`），因为跳转后页面会再次回调
///   `onPageStarted/onPageFinished`，指针会自动跟上。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

class WebViewHistoryEntry {
  WebViewHistoryEntry({required this.url, this.title = ''});

  final String url;
  String title;

  String get displayTitle => title.isNotEmpty ? title : url;
}

class WebViewHistoryTracker {
  final List<WebViewHistoryEntry> _entries = <WebViewHistoryEntry>[];
  int _index = -1;

  /// 取当前页面标题（由页面在建好控制器后赋值，失败返回 null）
  Future<String?> Function()? titleProvider;

  List<WebViewHistoryEntry> get entries =>
      List<WebViewHistoryEntry>.unmodifiable(_entries);
  int get currentIndex => _index;
  bool get isEmpty => _entries.isEmpty;

  /// 页面开始加载（对应 `onPageStarted`）
  void onPageStarted(String url) {
    if (url.isEmpty) return;
    if (_index >= 0 && _entries[_index].url == url) return;

    // 截断前进历史：在新地址处另起一支（与浏览器行为一致）
    if (_index + 1 < _entries.length) {
      _entries.removeRange(_index + 1, _entries.length);
    }
    _entries.add(WebViewHistoryEntry(url: url));
    _index = _entries.length - 1;
  }

  /// 页面加载完成（对应 `onPageFinished`）：回填标题，并校正当前指针
  void onPageFinished(String url) {
    if (url.isEmpty) return;
    final existing = _entries.indexWhere((e) => e.url == url);
    if (existing >= 0) {
      _index = existing;
    } else {
      onPageStarted(url);
    }
    final provider = titleProvider;
    if (provider == null || _index < 0) return;
    unawaited(
      provider()
          .then((title) {
            final trimmed = title?.trim() ?? '';
            if (trimmed.isNotEmpty && _index >= 0 && _index < _entries.length) {
              _entries[_index].title = trimmed;
            }
          })
          .catchError((_) {}),
    );
  }

  void removeAt(int index) {
    if (index < 0 || index >= _entries.length) return;
    final wasCurrent = index == _index;
    _entries.removeAt(index);
    if (_entries.isEmpty) {
      _index = -1;
    } else if (wasCurrent) {
      _index = (_index - 1).clamp(0, _entries.length - 1);
    } else if (index < _index) {
      _index -= 1;
    }
  }

  void clear() {
    _entries.clear();
    _index = -1;
  }
}

/// 显示历史记录对话框：点击条目跳转，右侧图标删除条目
///
/// [onJump] 由调用方实现（一般是 `wv.loadUrl(controller, url)`）。
Future<void> showWebViewHistoryDialog(
  BuildContext context,
  WebViewHistoryTracker tracker, {
  required Future<void> Function(String url) onJump,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (builderContext, setDialogState) {
          final entries = tracker.entries;
          return AlertDialog(
            title: Text('history'.getString(builderContext)),
            content: SizedBox(
              width: double.maxFinite,
              child: entries.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('no_history'.getString(builderContext)),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: entries.length,
                      itemBuilder: (itemContext, index) {
                        // 倒序展示：最近访问的在上（与浏览器一致）
                        final entry = entries[entries.length - 1 - index];
                        final realIndex = entries.length - 1 - index;
                        final isCurrent = realIndex == tracker.currentIndex;
                        return ListTile(
                          dense: true,
                          selected: isCurrent,
                          leading: const Icon(Icons.history),
                          title: Text(
                            entry.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            entry.url,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'delete'.getString(builderContext),
                            onPressed: () {
                              tracker.removeAt(realIndex);
                              setDialogState(() {});
                            },
                          ),
                          onTap: () {
                            Navigator.pop(builderContext);
                            unawaited(onJump(entry.url));
                          },
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('close'.getString(builderContext)),
              ),
            ],
          );
        },
      );
    },
  );
}
