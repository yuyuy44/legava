/// 订阅源调试主页面 - 对应原项目的 RssSourceDebugActivity.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';

import 'rss_source_debug_view_model.dart';

/// 订阅源调试主页面
class RssSourceDebugActivity extends ConsumerStatefulWidget {
  final String? sourceUrl;

  const RssSourceDebugActivity({super.key, this.sourceUrl});

  @override
  ConsumerState<RssSourceDebugActivity> createState() =>
      _RssSourceDebugActivityState();
}

class _RssSourceDebugActivityState
    extends ConsumerState<RssSourceDebugActivity> {
  @override
  void initState() {
    super.initState();

    // 加载数据并自动启动调试（对应原项目 Line 42-44）
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref
          .read(
            rssSourceDebugViewModelProvider(widget.sourceUrl ?? '').notifier,
          )
          .initData();
      // 自动启动调试
      if (mounted) {
        unawaited(
          ref
              .read(
                rssSourceDebugViewModelProvider(widget.sourceUrl ?? '')
                    .notifier,
              )
              .startDebug(),
        );
      }
    });
  }

  /// 弹出输入框，按 key 调试（分类 URL / 文章地址 / 关键词）
  ///
  /// 对应上游 `Debug.startDebug(rssSource, key)` 的三种形态，
  /// 用于排查「不是首个分类」「单篇文章」「搜索结果」的问题。
  Future<void> _debugByKey() async {
    final controller = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('debug_by_key'.getString(dialogContext)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '分类名::url / https://... / 关键词',
          ),
          onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text('ok'.getString(dialogContext)),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = key?.trim() ?? '';
    if (trimmed.isEmpty) return;
    if (!mounted) return;
    await ref
        .read(rssSourceDebugViewModelProvider(widget.sourceUrl ?? '').notifier)
        .startDebug(key: trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      rssSourceDebugViewModelProvider(widget.sourceUrl ?? ''),
    );

    return Scaffold(
      appBar: AppBar(
        // 对齐原项目 activity_source_debug.xml:17: app:title="@string/debug_source"
        // R.string.debug_source = "调试源"
        title: Text('debug_source'.getString(context)),
        actions: [
          // 重新加载：清空日志并重新调试当前分类（对应 startDebug）
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'refresh'.getString(context),
            onPressed: () => unawaited(
              ref
                  .read(
                    rssSourceDebugViewModelProvider(widget.sourceUrl ?? '')
                        .notifier,
                  )
                  .startDebug(),
            ),
          ),
          // 分类选择：原项目固定调试 sortUrls().first，多分类源无法调试其它分类，
          // 问题若出在非首个分类就完全无法定位（只能手动改源）。
          // 分类多于一个时提供切换入口，切换后自动重新调试该分类。
          if (state.sortNames.length > 1)
            PopupMenuButton<int>(
              onSelected: (index) {
                unawaited(
                  ref
                      .read(
                        rssSourceDebugViewModelProvider(widget.sourceUrl ?? '')
                            .notifier,
                      )
                      .selectSort(index),
                );
              },
              itemBuilder: (context) => [
                for (var i = 0; i < state.sortNames.length; i++)
                  PopupMenuItem<int>(
                    value: i,
                    child: Text(
                      state.sortNames[i].isEmpty ? '(默认)' : state.sortNames[i],
                    ),
                  ),
              ],
              // 直接显示当前分类名，无需额外文案即可看出在切什么
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.list, size: 20),
                    const SizedBox(width: 4),
                    Text(
                      (state.selectedSortIndex < state.sortNames.length
                                  ? state.sortNames[state.selectedSortIndex]
                                  : '')
                              .isEmpty
                          ? '(默认)'
                          : state.sortNames[state.selectedSortIndex],
                    ),
                  ],
                ),
              ),
            ),
          // 溢出菜单（对应原项目 R.menu.rss_source_debug，showAsAction="never"）
          // 对齐原项目 onCompatOptionsItemSelected Line 52-58:
          //   menu_list_src / menu_content_src 都是 never 项，应在 PopupMenu 中展示
          PopupMenuButton<String>(
            // 不显式指定时不会继承 AppBar 前景色，会退回默认黑
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            itemBuilder: (context) => [
              // 按 key 调试（对应上游 Debug.startDebug(rssSource, key)）：
              // 分类 URL / 文章地址 / 关键词三选一
              PopupMenuItem(
                value: 'debug_key',
                child: Text('debug_by_key'.getString(context)),
              ),
              // 列表源码（对应原项目 R.id.menu_list_src）
              if (state.listSrc != null && state.listSrc!.isNotEmpty)
                PopupMenuItem(
                  value: 'list_src',
                  // R.string.list_src = "列表源码"
                  child: Text('list_src'.getString(context)),
                ),
              // 正文源码（对应原项目 R.id.menu_content_src）
              if (state.contentSrc != null && state.contentSrc!.isNotEmpty)
                PopupMenuItem(
                  value: 'content_src',
                  // R.string.content_src = "正文源码"
                  child: Text('content_src'.getString(context)),
                ),
            ],
            onSelected: (value) {
              switch (value) {
                case 'debug_key':
                  unawaited(_debugByKey());
                case 'list_src':
                  unawaited(
                    showDialog(
                      context: context,
                      builder: (context) => TextDialog(
                        title: 'Html',
                        content: state.listSrc,
                        mode: TextDialogMode.html,
                      ),
                    ),
                  );
                case 'content_src':
                  unawaited(
                    showDialog(
                      context: context,
                      builder: (context) => TextDialog(
                        title: 'Html',
                        content: state.contentSrc,
                        mode: TextDialogMode.html,
                      ),
                    ),
                  );
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // 日志列表（对应原项目 Line 60-63）
          ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: state.logs.length,
            itemBuilder: (context, index) {
              final log = state.logs[index];
              return _buildLogItem(log);
            },
          ),
          // 加载动画（对应原项目 Line 64, 74）
          if (state.isLoading)
            ColoredBox(
              color: Colors.black.withValues(alpha: 0.3),
              // 对齐原项目 RssSourceDebugActivity.kt:64:
              //   binding.rotateLoading.loadingColor = accentColor
              child: Center(
                child: CircularProgressIndicator(
                  color: Color(ThemeConfig.getAccentColor()),
                ),
              ),
            ),
        ],
      ),
      // 对齐原项目: 无 FAB（自动 startDebug 在 initData 完成回调中触发）
    );
  }

  /// 构建日志项
  Widget _buildLogItem(DebugLogItem log) {
    Color textColor;
    IconData? icon;

    // 根据状态码设置颜色（对应原项目的不同状态）
    switch (log.state) {
      case -1:
        textColor = Colors.red;
        icon = Icons.error;
        break;
      case 1000:
        textColor = Colors.green;
        icon = Icons.check_circle;
        break;
      case 10:
      case 20:
        textColor = Colors.blue;
        icon = Icons.info;
        break;
      default:
        textColor =
            Theme.of(context).textTheme.bodyMedium?.color ?? Colors.black;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Icon(icon, size: 16, color: textColor),
            ),
          Expanded(
            child: SelectableText(
              log.msg,
              style: TextStyle(color: textColor, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
