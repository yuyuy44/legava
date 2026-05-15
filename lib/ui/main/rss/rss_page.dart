/// RSS 订阅页面 - 对应原 Android 项目的 RssFragment
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart'; // launchUrl
import 'rss_view_model.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/rss_source.dart'; // RssSource
import 'package:legado_flutter/ui/rss/source/manage/rss_source_activity.dart'; // RssSourceActivity
import 'package:legado_flutter/ui/rss/read/read_rss_activity.dart'; // ReadRssActivity
import 'package:legado_flutter/ui/rss/article/rss_sort_activity.dart'; // RssSortActivity

/// RSS 订阅页面
class RssPage extends ConsumerStatefulWidget {
  const RssPage({super.key});

  @override
  ConsumerState<RssPage> createState() => _RssPageState();
}

class _RssPageState extends ConsumerState<RssPage> {
  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(rssViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('订阅'),
        actions: [
          // RSS 源管理按钮（对应原项目 Line 90: menu_rss_config）
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RssSourceActivity()),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<List<RssSource>>(
        future: appDb.rssSourceDao.flowEnabled(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('加载失败: ${snapshot.error}'));
          }

          final sources = snapshot.data ?? [];

          return ListView.builder(
            itemCount: sources.length, // 使用实际的 RSS 源数量
            itemBuilder: (context, index) {
              final source = sources[index];
              return _buildRssSourceItem(source, notifier);
            },
          );
        },
      ),
    );
  }

  /// 构建 RSS 源列表项
  ///
  /// 对应原项目 RssAdapter
  Widget _buildRssSourceItem(RssSource source, RssViewModel notifier) {
    return ListTile(
      leading: Icon(
        source.enabled ? Icons.rss_feed : Icons.rss_feed,
        color: source.enabled ? null : Colors.grey,
      ),
      title: Text(
        source.sourceName,
        style: TextStyle(color: source.enabled ? null : Colors.grey),
      ),
      subtitle: Text(
        source.sourceUrl,
        style: TextStyle(color: source.enabled ? null : Colors.grey),
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) => _handleMenuSelect(value, source, notifier),
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'top', child: Text('置顶')),
          const PopupMenuItem(value: 'bottom', child: Text('置底')),
          const PopupMenuItem(value: 'disable', child: Text('禁用')),
          const PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
      ),
      onTap: () {
        // 打开 RSS 源文章列表（对应原项目 Line 180-197: openRss）
        _openRss(source, notifier);
      },
    );
  }

  /// 处理菜单选择
  ///
  /// 对应原项目 RssAdapter.showMenu
  void _handleMenuSelect(
    String value,
    RssSource source,
    RssViewModel notifier,
  ) {
    switch (value) {
      case 'top':
        // 置顶 RSS 源（对应原项目 Line 200: toTop）
        notifier.topSource([source]);
        break;
      case 'bottom':
        // 置底 RSS 源（对应原项目 bottomSource）
        notifier.bottomSource([source]);
        break;
      case 'disable':
        // 禁用 RSS 源（对应原项目 Line 220: disable）
        _showDisableConfirmDialog(source, notifier);
        break;
      case 'delete':
        // 删除 RSS 源（对应原项目 Line 209-216: del）
        _showDeleteConfirmDialog(source, notifier);
        break;
    }
  }

  /// 显示禁用确认对话框
  Future<void> _showDisableConfirmDialog(
    RssSource source,
    RssViewModel notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('禁用 RSS 源'),
        content: Text('确定要禁用「${source.sourceName}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('禁用', style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await notifier.disable(source);
    }
  }

  /// 显示删除确认对话框
  Future<void> _showDeleteConfirmDialog(
    RssSource source,
    RssViewModel notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除 RSS 源'),
        content: Text('确定要删除「${source.sourceName}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await notifier.del([source]);
    }
  }

  /// 打开 RSS 源
  ///
  /// 对应原项目: RssFragment.openRss(rssSource: RssSource)
  Future<void> _openRss(RssSource source, RssViewModel notifier) async {
    if (source.singleUrl) {
      // 单个 URL 模式：获取 URL 并打开（对应原项目 Line 182-191）
      final url = await notifier.getSingleUrl(source);

      if (!mounted) return;

      if (url != null && url.isNotEmpty) {
        if (url.startsWith('http')) {
          // HTTP URL：跳转到阅读页面（对应原项目 Line 184-187）
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  ReadRssActivity(title: source.sourceName, origin: url),
            ),
          );
        } else {
          // 非 HTTP URL：使用浏览器打开（对应原项目 Line 189）
          await _openExternalUrl(url);
        }
      }
    } else {
      // 多个 URL 模式：跳转到文章列表页面（对应原项目 Line 193-195）
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RssSortActivity(url: source.sourceUrl),
        ),
      );
    }
  }

  /// 打开外部 URL
  ///
  /// 对应原项目: ContextExtensions.kt Line 350-356 (openUrl)
  Future<void> _openExternalUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication, // 在外部浏览器中打开
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('无法打开 URL: $url')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('打开 URL 失败: $e')));
    }
  }
}
