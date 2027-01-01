import 'package:legava/helpers/ui/ios_back_gesture.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/view_models/read_book.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/ui/book/toc/rule/txt_toc_rule_dialog.dart';
import 'package:legava/utils/color_utils.dart';

import 'bookmark_fragment.dart';
import 'highlight_fragment.dart';
import 'chapter_list_fragment.dart';
import 'toc_view_model.dart';

/// 章节目录界面 - 对应原 Android 项目的 TocActivity
/// 包含两个标签页：章节列表（ChapterListFragment）和书签（BookmarkFragment）
class TocScreen extends ConsumerStatefulWidget {
  final String bookUrl;

  const TocScreen({super.key, required this.bookUrl});

  @override
  ConsumerState<TocScreen> createState() => _TocScreenState();
}

class _TocScreenState extends ConsumerState<TocScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    // 初始化 Notifier
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(tocProvider(widget.bookUrl).notifier).loadBook());
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// 搜索匹配数量（对应上游 toc_search_match_count）
  ///
  /// 上游格式为「匹配 N/总章 章」，本端此前只显示硬编码 `(N)`，
  /// 既不本地化也缺少总量上下文。
  String? _searchMatchCount(BuildContext context, TocState tocState) {
    if (_tabController.index != 0) return null;
    final query = _searchController.text.trim();
    if (query.isEmpty) return null;
    final total = tocState.book?.totalChapterNum ?? tocState.chapterList.length;
    return I18nFmt.tocSearchMatchCount(tocState.chapterList.length, total);
  }

  @override
  Widget build(BuildContext context) {
    final tocState = ref.watch(tocProvider(widget.bookUrl));
    final notifier = ref.read(tocProvider(widget.bookUrl).notifier);

    return Scaffold(
      appBar: AppBar(
        // 搜索框内嵌在 TitleBar（对应原项目 SearchView 内嵌 TitleBar）
        title: _isSearching
            ? TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  // 对应原项目 SearchView 未设置 queryHint,
                  // 默认使用 menu item title = R.string.search = "搜索"
                  hintText: 'search'.getString(context),
                  border: InputBorder.none,
                  hintStyle: TextStyle(
                    color: Theme.of(context).appBarTheme.foregroundColor
                        ?.withValues(alpha: 0.7),
                  ),
                  // 上游 2026/07/15：目录搜索时显示匹配数量
                  suffixText: _searchMatchCount(context, tocState),
                ),
                style: TextStyle(
                  color: Theme.of(context).appBarTheme.foregroundColor,
                ),
                onChanged: (value) {
                  // 实时搜索（对应原项目 onQueryTextChange）
                  final tabIndex = _tabController.index;
                  if (tabIndex == 0) {
                    unawaited(notifier.searchChapters(value));
                  } else {
                    unawaited(notifier.searchBookmarks(value));
                  }
                },
              )
            : Text(tocState.book?.name ?? 'chapter_list'.getString(context)),
        // 对应原项目 TocActivity.kt:78-82
        // 搜索展开时隐藏 TabLayout, 关闭时恢复
        bottom: _isSearching
            ? null
            : TabBar(
                controller: _tabController,
                // 对应原项目 TocActivity.kt:58
                // tabLayout.setSelectedTabIndicatorColor(accentColor)
                indicatorColor: Color(ThemeConfig.getAccentColor()),
                // 对应原项目 TabLayout tabTextColor 使用 accentColor
                labelColor: Color(ThemeConfig.getAccentColor()),
                tabs: [
                  Tab(text: 'chapter_list'.getString(context)),
                  Tab(text: 'bookmark'.getString(context)),
                  Tab(text: 'highlight'.getString(context)),
                ],
                onTap: (index) {
                  // 切换标签时清空搜索
                  if (_searchController.text.isNotEmpty) {
                    _searchController.clear();
                    notifier.clearSearch();
                  }
                },
              ),
        actions: [
          // 搜索/关闭搜索按钮（对应原项目 SearchView 展开/收起）
          if (_isSearching)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _searchController.clear();
                notifier.clearSearch();
                setState(() {
                  _isSearching = false;
                });
              },
            )
          else
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = true;
                });
              },
              tooltip: 'search'.getString(context),
            ),
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              unawaited(_onMenuSelected(value, notifier));
            },
            itemBuilder: (context) {
              final isBookmarkTab = _tabController.index == 1;
              final book = ref.read(tocProvider(widget.bookUrl)).book;
              final isLocalTxt = book?.isLocalTxt ?? false;

              // 弹出菜单图标颜色：按弹出菜单背景亮度计算对比色，保证可见。
              // PopupMenuButton 处于 AppBar 内，弹出路由可能继承 AppBar 的 IconTheme
              // （primaryTextColor，基于 primaryColor 计算）。当 primaryColor 偏深而弹出
              // 背景为 backgroundColor（偏浅）时，图标会渲染成浅色背景上的浅色 → 看不清。
              // 显式按弹出菜单背景（popupMenuTheme.color）计算对比色修复。
              final popupBg =
                  Theme.of(context).popupMenuTheme.color ??
                  Theme.of(context).colorScheme.surface;
              final menuIconColor = ColorUtils.getPrimaryTextColor(
                ColorUtils.isColorLight(popupBg),
              );
              // 选择框使用 accentColor（对齐原项目 checkable 菜单项 checkbox tint =
              // colorControlActivated = colorAccent），勾选态填充色醒目。
              final checkColor = Color(ThemeConfig.getAccentColor());

              return [
                // ===== menu_group_text（仅本地 TXT 书籍显示，对应原项目 menu_group_text）=====
                if (isLocalTxt && !isBookmarkTab) ...[
                  // 目录正则规则（对应原项目 menu_toc_regex）
                  PopupMenuItem(
                    value: 'toc_regex',
                    child: Row(
                      children: [
                        Icon(Icons.rule, color: menuIconColor),
                        const SizedBox(width: 8),
                        Text('txt_toc_rule'.getString(context)),
                      ],
                    ),
                  ),
                  // 分割长章节（对应原项目 menu_split_long_chapter，checkable）
                  PopupMenuItem(
                    value: 'split_long_chapter',
                    child: Row(
                      children: [
                        Icon(
                          (book?.getSplitLongChapter() ?? true)
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          color: checkColor,
                        ),
                        const SizedBox(width: 8),
                        Text('split_long_chapter'.getString(context)),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                ],

                // ===== menu_group_toc（章节列表标签页显示，对应原项目 menu_group_toc）=====
                if (!isBookmarkTab) ...[
                  // 反转目录（对应原项目 menu_reverse_toc）
                  // 上游 2026/09/09：目录菜单显示反转顺序的选中状态
                  PopupMenuItem(
                    value: 'reverse',
                    child: Row(
                      children: [
                        Icon(
                          (book?.getReverseToc() ?? false)
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          color: checkColor,
                        ),
                        const SizedBox(width: 8),
                        Text('reverse_toc'.getString(context)),
                      ],
                    ),
                  ),
                  // 使用替换（对应原项目 menu_use_replace，checkable）
                  PopupMenuItem(
                    value: 'use_replace',
                    child: Row(
                      children: [
                        Icon(
                          AppConfig.instance.tocUiUseReplace
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          color: checkColor,
                        ),
                        const SizedBox(width: 8),
                        Text('use_replace'.getString(context)),
                      ],
                    ),
                  ),
                  // 加载字数（对应原项目 menu_load_word_count，checkable）
                  PopupMenuItem(
                    value: 'load_word_count',
                    child: Row(
                      children: [
                        Icon(
                          AppConfig.instance.tocCountWords
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          color: checkColor,
                        ),
                        const SizedBox(width: 8),
                        Text('load_word_count'.getString(context)),
                      ],
                    ),
                  ),
                  // 折叠全部分卷（对应上游 2026/08/26 目录分卷折叠）
                  PopupMenuItem(
                    value: 'fold_all_volumes',
                    child: Row(
                      children: [
                        Icon(Icons.unfold_less, color: menuIconColor),
                        const SizedBox(width: 8),
                        Text('collapse_volume'.getString(context)),
                      ],
                    ),
                  ),
                  // 展开全部分卷（对应上游 2026/08/26 目录分卷折叠）
                  PopupMenuItem(
                    value: 'expand_all_volumes',
                    child: Row(
                      children: [
                        Icon(Icons.unfold_more, color: menuIconColor),
                        const SizedBox(width: 8),
                        Text('expand_volume'.getString(context)),
                      ],
                    ),
                  ),
                ],

                // ===== menu_group_bookmark（书签标签页显示，对应原项目 menu_group_bookmark）=====
                if (isBookmarkTab) ...[
                  PopupMenuItem(
                    value: 'export_bookmark',
                    child: Row(
                      children: [
                        Icon(Icons.file_download, color: menuIconColor),
                        const SizedBox(width: 8),
                        Text('export'.getString(context)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export_md',
                    child: Row(
                      children: [
                        Icon(Icons.description, color: menuIconColor),
                        const SizedBox(width: 8),
                        Text('export_md'.getString(context)),
                      ],
                    ),
                  ),
                ],

                // ===== 日志（对应原项目 menu_log）=====
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'log',
                  child: Row(
                    children: [
                      Icon(Icons.article, color: menuIconColor),
                      const SizedBox(width: 8),
                      Text('log'.getString(context)),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: tocState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : tocState.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(I18nFmt.errorArg(tocState.error)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.loadBook(),
                    child: Text('retry'.getString(context)),
                  ),
                ],
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                // 章节列表标签页 - 对应原项目 ChapterListFragment
                // ChapterListFragment 通过 tocProvider(widget.bookUrl) 共享状态,
                // 点击章节时直接 Navigator.pop(context, TocActivityResult)
                ChapterListFragment(bookUrl: widget.bookUrl),
                // 书签标签页 - 对应 BookmarkFragment
                BookmarkFragment(
                  durChapterIndex: tocState.currentChapterIndex ?? 0,
                  bookUrl: widget.bookUrl,
                ),
                // 标注标签页 - 对应 HighlightFragment
                HighlightFragment(
                  durChapterIndex: tocState.currentChapterIndex ?? 0,
                  bookUrl: widget.bookUrl,
                ),
              ],
            ),
    );
  }

  /// 菜单选择处理（对应原项目 TocActivity.onCompatOptionsItemSelected Line 127-171）
  Future<void> _onMenuSelected(String value, TocNotifier notifier) async {
    switch (value) {
      // 目录正则规则（对应原项目 Line 129-131）
      case 'toc_regex':
        final book = ref.read(tocProvider(widget.bookUrl)).book;
        final result = await showDialog<String>(
          context: context,
          builder: (context) => TxtTocRuleDialog(tocRegex: book?.tocUrl),
        );
        if (result != null && book != null) {
          // 对应原项目 onTocRegexDialogResult
          book.tocUrl = result;
          await _upBookAndToc(book, notifier);
        }
        break;

      // 分割长章节（对应原项目 Line 133-139，checkable 切换）
      case 'split_long_chapter':
        final book = ref.read(tocProvider(widget.bookUrl)).book;
        if (book != null) {
          final newValue = !book.getSplitLongChapter();
          book.setSplitLongChapter(newValue);
          await _upBookAndToc(book, notifier);
        }
        break;

      // 倒序（对应原项目 Line 141-147）
      case 'reverse':
        // 对应原项目 viewModel.reverseToc { ... }
        // 回调中调用 chapterListCallBack?.upChapterList(searchView?.query?.toString())
        // 原项目仅 setResult 不 finish, 用户仍停留在目录页
        await notifier.reverseToc(
          success: (book) async {
            // 对应原项目 viewModel.chapterListCallBack?.upChapterList(searchView?.query?.toString())
            // 用当前搜索词重新加载章节列表
            final currentQuery = _searchController.text;
            await notifier.searchChapters(
              currentQuery.isEmpty ? null : currentQuery,
            );
            // 不 Navigator.pop! 原项目仅 setResult 不 finish
          },
        );
        break;

      // 使用替换规则（对应原项目 Line 149-153，checkable 切换）
      case 'use_replace':
        AppConfig.instance.tocUiUseReplace =
            !AppConfig.instance.tocUiUseReplace;
        // 对应原项目: clearDisplayTitle() + upChapterList(searchView?.query?.toString())
        notifier.clearDisplayTitle();
        final useReplaceQuery = _searchController.text;
        await notifier.searchChapters(
          useReplaceQuery.isEmpty ? null : useReplaceQuery,
        );
        break;

      // 加载字数（对应原项目 Line 155-158，checkable 切换）
      case 'load_word_count':
        AppConfig.instance.tocCountWords = !AppConfig.instance.tocCountWords;
        // 对应原项目: viewModel.upChapterListAdapter() = adapter.notifyItemRangeChanged(0, itemCount)
        // 仅触发重建, 不清 displayTitleMap, 不重新加载列表
        notifier.notifyItemRangeChanged();
        break;

      // 折叠/展开全部分卷（对应上游 2026/08/26 目录分卷折叠）
      case 'fold_all_volumes':
        unawaited(notifier.setAllVolumesFolded(true));
        break;
      case 'expand_all_volumes':
        unawaited(notifier.setAllVolumesFolded(false));
        break;

      // 导出书签
      case 'export_bookmark':
        unawaited(notifier.exportBookmarks(context, false));
        break;

      // 导出为 Markdown
      case 'export_md':
        unawaited(notifier.exportBookmarks(context, true));
        break;

      // 日志（对应原项目 Line 168: showDialogFragment<AppLogDialog>()）
      case 'log':
        if (mounted) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => const AppLogDialog(),
            ),
          );
        }
        break;
    }
  }

  /// 更新书籍和目录（对应原项目 TocActivity.upBookAndToc Line 180-192）
  ///
  /// 显示等待对话框，调用 upBookAndToc，完成后隐藏对话框并通知 ReadBook
  Future<void> _upBookAndToc(Book book, TocNotifier notifier) async {
    // 显示等待对话框（对应原项目 waitDialog.show()）
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => PopScope(
          canPop: allowIosSystemBack(false),
          child: Dialog(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(width: 20),
                  Text('updating_toc'.getString(context)),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    try {
      // 调用 upBookAndToc（对应原项目 viewModel.upBookTocRule(book) { ... }）
      final error = await notifier.upBookAndToc(book);

      // 隐藏等待对话框（对应原项目 waitDialog.dismiss()）
      if (mounted) {
        Navigator.of(context).pop();

        // 通知 ReadBook（对应原项目 if (ReadBook.book == book) { ... }）
        final readBook = ReadBookNotifier.instance;
        if (readBook != null && readBook.book?.bookUrl == book.bookUrl) {
          if (error == null) {
            // 成功（对应原项目 ReadBook.upMsg(null)）
            readBook.upMsg(null);
          } else {
            // 失败（对应原项目 ReadBook.upMsg("LoadTocError:${it.localizedMessage}")）
            readBook.upMsg('LoadTocError:${error.toString()}');
          }
        }
      }
    } catch (e) {
      // 隐藏等待对话框
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }
}
