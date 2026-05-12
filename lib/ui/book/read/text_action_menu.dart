import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:share_plus/share_plus.dart'; // Share
import 'package:url_launcher/url_launcher.dart'; // launchUrl

/// 文本操作菜单 - 对应原 Android 项目的 TextActionMenu.kt
///
/// 提供文本选择后的操作菜单，包括：复制、书签、笔记、分享、浏览器搜索等功能
class TextActionMenu extends StatefulWidget {
  final String selectedText;
  final VoidCallback? onCopy;
  final VoidCallback? onBookmark;
  final VoidCallback? onNote;
  final VoidCallback? onShare;
  final VoidCallback? onReplace;
  final VoidCallback? onReadAloud;
  final VoidCallback? onDict;
  final VoidCallback? onSearchContent;

  const TextActionMenu({
    super.key,
    required this.selectedText,
    this.onCopy,
    this.onBookmark,
    this.onNote,
    this.onShare,
    this.onReplace,
    this.onReadAloud,
    this.onDict,
    this.onSearchContent,
  });

  @override
  State<TextActionMenu> createState() => _TextActionMenuState();
}

class _TextActionMenuState extends State<TextActionMenu> {
  bool _showMore = false; // 是否显示更多菜单

  /// 复制文本到剪贴板（对应原项目 Line 215）
  Future<void> _copyToClipboard() async {
    await Clipboard.setData(ClipboardData(text: widget.selectedText));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已复制到剪贴板'),
          duration: Duration(seconds: 1),
        ),
      );
    }

    widget.onCopy?.call();
  }

  /// 分享文本（对应原项目 Line 216）
  Future<void> _shareText() async {
    await SharePlus.instance.share(ShareParams(text: widget.selectedText));
    widget.onShare?.call();
  }

  /// 在浏览器中搜索（对应原项目 Line 217-233）
  Future<void> _openInBrowser() async {
    final text = widget.selectedText.trim();

    try {
      Uri url;

      // 检查是否为 URL
      if (_isAbsoluteUrl(text)) {
        url = Uri.parse(text);
      } else {
        // 使用搜索引擎搜索
        url = Uri.parse(
          'https://www.google.com/search?q=${Uri.encodeComponent(text)}',
        );
      }

      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('无法打开链接: $text')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('打开浏览器失败: $e')));
      }
    }
  }

  /// 检查是否为绝对 URL（对应原项目 isAbsUrl）
  bool _isAbsoluteUrl(String text) {
    final urlPattern = RegExp(
      r'^(https?|ftp)://[^\s/$.?#].[^\s]*$',
      caseSensitive: false,
    );
    return urlPattern.hasMatch(text);
  }

  /// 替换文本（对应原项目 menu_replace）
  void _replaceText() {
    widget.onReplace?.call();
  }

  /// 添加书签（对应原项目 menu_bookmark）
  void _addBookmark() {
    widget.onBookmark?.call();
  }

  /// 朗读选中文本（对应原项目 menu_aloud）
  void _readAloud() {
    widget.onReadAloud?.call();
  }

  /// 查词典（对应原项目 menu_dict）
  void _openDict() {
    widget.onDict?.call();
  }

  /// 搜索内容（对应原项目 menu_search_content）
  void _searchContent() {
    widget.onSearchContent?.call();
  }

  /// 添加笔记（对应原项目 menu_note）
  void _addNote() {
    widget.onNote?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 主菜单
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                icon: const Icon(Icons.copy),
                onPressed: _copyToClipboard,
                tooltip: '复制',
              ),
              IconButton(
                icon: const Icon(Icons.bookmark_add),
                onPressed: _addBookmark,
                tooltip: '添加书签',
              ),
              IconButton(
                icon: const Icon(Icons.volume_up),
                onPressed: _readAloud,
                tooltip: '朗读',
              ),
              IconButton(
                icon: const Icon(Icons.menu_book),
                onPressed: _openDict,
                tooltip: '词典',
              ),
              // 更多按钮
              IconButton(
                icon: Icon(_showMore ? Icons.arrow_back : Icons.more_vert),
                onPressed: () {
                  setState(() {
                    _showMore = !_showMore;
                  });
                },
                tooltip: _showMore ? '返回' : '更多',
              ),
            ],
          ),

          // 更多菜单
          if (_showMore)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                IconButton(
                  icon: const Icon(Icons.find_replace),
                  onPressed: _replaceText,
                  tooltip: '替换',
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _searchContent,
                  tooltip: '搜索内容',
                ),
                IconButton(
                  icon: const Icon(Icons.language),
                  onPressed: _openInBrowser,
                  tooltip: '浏览器',
                ),
                IconButton(
                  icon: const Icon(Icons.share),
                  onPressed: _shareText,
                  tooltip: '分享',
                ),
                IconButton(
                  icon: const Icon(Icons.note_add),
                  onPressed: _addNote,
                  tooltip: '添加笔记',
                ),
              ],
            ),
        ],
      ),
    );
  }
}
