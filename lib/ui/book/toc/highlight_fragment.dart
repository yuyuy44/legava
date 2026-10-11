import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'toc_view_model.dart';
import 'package:legava/ui/book/read/highlight_preset_sheet.dart';
import 'highlight_note_dialog.dart';
import 'package:legava/utils/app_i18n.dart';

/// 长按标注后的编辑入口
enum _HighlightEditAction { note, style }

/// 目录里的标注排序：章节序号 → 正文位置 → 创建时间
///
/// 对应原项目 Line 120-126 的 compareBy。抽成顶层函数是为了可测：排序错了
/// 列表就会乱序，而这种错误在真机上一眼很难看出来。
List<BookHighlight> sortHighlightsForToc(List<BookHighlight> list) {
  final ordered = [...list]..sort((a, b) {
      final c = a.chapterIndex.compareTo(b.chapterIndex);
      if (c != 0) return c;
      final p = a.chapterPos.compareTo(b.chapterPos);
      if (p != 0) return p;
      return a.time.compareTo(b.time);
    });
  return ordered;
}

/// 标注片段 - 对应原 Android 项目的 HighlightFragment.kt
///
/// 与 [BookmarkFragment] 同构：搜索栏 + 列表，点击进入正文位置，长按编辑/删除。
/// 差异是标注带有**样式**，列表项要显示样式色，长按可换样式。
class HighlightFragment extends ConsumerStatefulWidget {
  final int durChapterIndex;

  /// 目录 provider 已改为 family，需携带书籍地址才能取到对应实例
  final String bookUrl;

  const HighlightFragment({
    super.key,
    required this.durChapterIndex,
    required this.bookUrl,
  });

  @override
  ConsumerState<HighlightFragment> createState() => _HighlightFragmentState();
}

class _HighlightFragmentState extends ConsumerState<HighlightFragment> {
  final _scrollController = ScrollController();
  final _listController = ListController();

  String? _searchKey;
  List<BookHighlight> _highlights = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadHighlights());
  }

  @override
  void dispose() {
    _listController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 加载标注（对应原项目 upHighlight Line 99-137）
  Future<void> _loadHighlights() async {
    final book = ref.read(tocProvider(widget.bookUrl)).book;
    if (book == null) return;

    final key = _searchKey;
    try {
      final list = (key == null || key.isEmpty)
          ? await appDb.highlightDao.getByBook(book.bookUrl)
          : await appDb.highlightDao.search(book.bookUrl, key);

      final ordered = sortHighlightsForToc(list);

      if (!mounted) return;
      setState(() => _highlights = ordered);
      _scrollToCurrentChapter(ordered);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('error_arg', [e]))),
      );
    }
  }

  /// 滚动到当前章节之前的那条标注（对应原项目 Line 128-134）
  void _scrollToCurrentChapter(List<BookHighlight> list) {
    if (list.isEmpty) return;
    var pos = 0;
    for (var i = 0; i < list.length; i++) {
      if (list[i].chapterIndex >= widget.durChapterIndex) break;
      pos = i;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && pos < list.length) {
        _listController.jumpToItem(
          index: pos,
          scrollController: _scrollController,
          alignment: 0.0,
        );
      }
    });
  }

  /// 长按后的动作选择：编辑备注 / 换样式
  ///
  /// 上游长按直接进 HighlightNoteDialog。这里多一层：样式与备注是两个独立
  /// 的编辑入口，塞进同一个菜单会互相挤占。
  Future<void> _showEditSheet(BookHighlight highlight) async {
    final action = await showModalBottomSheet<_HighlightEditAction>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: Text(AppI18n.t('highlight_note')),
              onTap: () => Navigator.of(context).pop(
                _HighlightEditAction.note,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.palette),
              title: Text(AppI18n.t('highlight_style')),
              onTap: () => Navigator.of(context).pop(
                _HighlightEditAction.style,
              ),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    if (action == _HighlightEditAction.note) {
      final changed = await showHighlightNoteDialog(
        context,
        highlight,
        onSave: (h) => appDb.highlightDao.updateHighlight(h),
        onDelete: (h) => appDb.highlightDao.deleteHighlight(h),
      );
      if (changed == true) await _loadHighlights();
      return;
    }
    if (action != _HighlightEditAction.style) return;

    final result = await showHighlightPresetSheet(
      context,
      current: highlight.styleObj(),
    );
    if (result == null) return;

    if (result.deleted) {
      await appDb.highlightDao.deleteHighlight(highlight);
      await _loadHighlights();
      return;
    }

    final style = result.style;
    if (style == null || style == highlight.styleObj()) return;
    highlight.applyStyle(style);
    await appDb.highlightDao.updateHighlight(highlight);
    await _loadHighlights();
  }

  @override
  Widget build(BuildContext context) {
    if (_highlights.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.border_color, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              'no_highlight'.getString(context),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'search_highlight'.getString(context),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchKey != null
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        setState(() => _searchKey = null);
                        unawaited(_loadHighlights());
                      },
                    )
                  : null,
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) {
              setState(() => _searchKey = value.isEmpty ? null : value);
              unawaited(_loadHighlights());
            },
          ),
        ),
        Expanded(
          child: SuperListView.builder(
            listController: _listController,
            controller: _scrollController,
            itemCount: _highlights.length,
            itemBuilder: (context, index) {
              final h = _highlights[index];
              return ListTile(
                leading: _HighlightSwatch(style: h.styleObj()),
                title: Text(
                  h.bookText.isEmpty ? h.chapterName : h.bookText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(h.chapterName),
                onTap: () {
                  // 跳转（对应原项目 onClick Line 139-160）
                  Navigator.pop(context, {
                    'index': h.chapterIndex,
                    'chapterPos': h.chapterPos,
                  });
                },
                onLongPress: () => unawaited(_showEditSheet(h)),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 标注样式的色块
///
/// 有填充色就用填充色；没有则按下划线/删除线/着重号的颜色显示，全都没有时
/// 用主题色，保证列表里每条都可辨认。
class _HighlightSwatch extends StatelessWidget {
  const _HighlightSwatch({required this.style});

  final HighlightStyle style;

  @override
  Widget build(BuildContext context) {
    final color = style.fill != 0
        ? Color(style.fill)
        : (style.underline?.color ?? 0) != 0
            ? Color(style.underline!.color)
            : (style.strike?.color ?? 0) != 0
                ? Color(style.strike!.color)
                : (style.emphasis?.color ?? 0) != 0
                    ? Color(style.emphasis!.color)
                    : Theme.of(context).colorScheme.primary;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
    );
  }
}
