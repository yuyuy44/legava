import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_progress.dart';
import 'package:legado_flutter/models/read_aloud.dart';
import 'package:legado_flutter/models/read_book.dart';
import 'package:legado_flutter/ui/book/bookmark/bookmark_dialog.dart';
import 'package:legado_flutter/ui/book/read/base_read_book_activity.dart';
import 'package:legado_flutter/ui/book/read/config/auto_read_dialog.dart';
import 'package:legado_flutter/ui/book/read/config/more_config_dialog.dart';
import 'package:legado_flutter/ui/book/read/config/read_aloud_dialog.dart';
import 'package:legado_flutter/ui/book/read/config/read_style_dialog.dart';
import 'package:legado_flutter/ui/book/read/page/auto_pager.dart';
import 'package:legado_flutter/ui/book/read/page/page_view.dart' as legado_page;
import 'package:legado_flutter/ui/book/read/page/read_view.dart';
import 'package:legado_flutter/ui/book/read/read_book_search_bar.dart';
import 'package:legado_flutter/ui/book/read/read_menu.dart';
import 'package:legado_flutter/ui/book/searchContent/search_content_activity.dart';
import 'package:legado_flutter/ui/book/searchContent/search_content_view_model.dart';
import 'package:legado_flutter/ui/book/searchContent/search_result.dart';
import '../toc/toc_activity_result.dart';

/// 阅读界面 - 对应原 Android 项目的 ReadBookActivity.kt
class ReadBookActivity extends BaseReadBookActivity {
  final Book? book;
  final String? bookUrl;
  final bool inBookshelf;

  const ReadBookActivity({
    super.key,
    this.book,
    this.bookUrl,
    this.inBookshelf = true,
  });

  @override
  ConsumerState<ReadBookActivity> createState() => _ReadBookActivityState();
}

class _ReadBookActivityState extends BaseReadBookActivityState<ReadBookActivity>
    implements ReadViewCallBack {
  bool _showMenu = false;
  bool _initStarted = false;
  bool _isShowingSearchResult = false;
  List<SearchResult> _searchResults = [];
  int _searchResultIndex = 0;
  String _searchContentQuery = '';

  AutoPager? _autoPager;

  ReadBookState get _readState => ref.watch(readBookProvider);
  ReadBookNotifier get _readNotifier => ref.read(readBookProvider.notifier);

  bool get _isAutoPage => _autoPager?.isRunning ?? false;

  AutoReadDialogCallBack get _autoReadCallBack => AutoReadDialogCallBack(
        showMenuBar: () => setState(() => _showMenu = true),
        openChapterList: _openChapterList,
        autoPageStop: autoPageStop,
      );

  ReadAloudDialogCallBack get _readAloudCallBack => ReadAloudDialogCallBack(
        showMenuBar: () => setState(() => _showMenu = true),
        openChapterList: _openChapterList,
        onClickReadAloud: _onClickReadAloud,
        finish: _exitReaderWhileAloud,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initRead());
  }

  Future<void> _initRead() async {
    if (_initStarted) return;
    _initStarted = true;

    Book? book = widget.book;
    final url = widget.bookUrl ?? book?.bookUrl;
    if (book == null && url != null) {
      book = await appDb.bookDao.getBook(url);
    }
    if (book == null) {
      _readNotifier.upMsg('未找到书籍');
      return;
    }

    await _readNotifier.initBookForRead(
      book,
      inBookshelf: widget.inBookshelf,
    );

    if (widget.inBookshelf && mounted) {
      await _readNotifier.syncProgress(
        newProgressAction: (progress) {
          if (mounted) sureNewProgress(progress);
        },
      );
    }
  }

  @override
  void dispose() {
    autoPageStop();
    _readNotifier.saveProgress();
    super.dispose();
  }

  @override
  void onMenuShow() {
    _autoPager?.pause();
  }

  @override
  void onMenuHide() {
    _autoPager?.resume();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          if (_isShowingSearchResult) {
            _exitSearchMode();
          }
          _readNotifier.saveProgress();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: Theme.of(context).colorScheme.surface,
        ),
        child: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              buildReadContent(context),
              if (_showMenu && !_isShowingSearchResult)
                Positioned.fill(child: buildReadMenu(context)!),
              if (_isShowingSearchResult)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ReadBookSearchBar(
                    currentIndex: _searchResultIndex,
                    total: _searchResults.length,
                    query: _searchContentQuery,
                    onPrevious: () => _navigateSearch(-1),
                    onNext: () => _navigateSearch(1),
                    onOpenSearch: () => openSearchActivity(_searchContentQuery),
                    onExit: _exitSearchMode,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget buildReadContent(BuildContext context) {
    return ReadView(
      callBack: this,
      onAutoPagerReady: (pager) => _autoPager = pager,
    );
  }

  @override
  Widget? buildReadMenu(BuildContext context) {
    if (!_showMenu) return null;

    final book = _readState.book;
    final chapter = _readState.currentChapter;

    return ReadMenu(
      chapterName: chapter?.title ?? book?.durChapterTitle,
      chapterUrl: chapter?.url,
      onClose: () => setState(() {
        _showMenu = false;
        bottomDialog = 0;
      }),
      onPreviousChapter: () {
        _readNotifier.moveToPrevChapter(false);
        setState(() => _showMenu = false);
      },
      onNextChapter: () {
        _readNotifier.moveToNextChapter(false);
        setState(() => _showMenu = false);
      },
      pageProgress: _readState.chapterList.isEmpty
          ? 0
          : _readState.durChapterIndex /
              (_readState.chapterList.length - 1).clamp(1, 999999),
      onPageProgressChanged: (value) {
        final max = _readState.chapterList.length - 1;
        if (max <= 0) return;
        final index = (value * max).round();
        _readNotifier.loadContentAwait(index, upContent: true);
      },
      onCatalog: _openChapterList,
      onReadAloud: _showReadAloudDialog,
      onSearchContent: () => openSearchActivity(null),
      onAutoPage: _autoPage,
      onInterfaceSettings: () {
        setState(() => _showMenu = false);
        showDialog(
          context: context,
          builder: (_) => const ReadStyleDialog(),
        );
      },
      onMoreSettings: () {
        setState(() => _showMenu = false);
        showDialog(
          context: context,
          builder: (_) => MoreConfigDialog(
            readAloudCallBack: _readAloudCallBack,
            autoReadCallBack: _autoReadCallBack,
            onAutoPageStart: _autoPage,
          ),
        );
      },
    );
  }

  void _autoPage() {
    ref.read(readAloudProvider.notifier).stop();
    if (_isAutoPage) {
      autoPageStop();
    } else {
      _autoPager?.start();
      setState(() => _showMenu = false);
      showDialog<void>(
        context: context,
        builder: (_) => AutoReadDialog(callBack: _autoReadCallBack),
      );
    }
  }

  void _showAutoReadDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => AutoReadDialog(callBack: _autoReadCallBack),
    );
  }

  void _showReadAloudDialog() {
    setState(() => _showMenu = false);
    showDialog<void>(
      context: context,
      builder: (_) => ReadAloudDialog(callBack: _readAloudCallBack),
    );
  }

  Future<void> _onClickReadAloud() async {
    final aloud = ref.read(readAloudProvider);
    final notifier = ref.read(readAloudProvider.notifier);

    if (!aloud.isSpeaking) {
      await _readNotifier.readAloud();
      return;
    }
    await notifier.toggle();
  }

  void _exitReaderWhileAloud() {
    if (!mounted) return;
    Navigator.pop(context);
  }

  void _openChapterList() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;

    Navigator.pushNamed(context, '/toc/${book.bookUrl}').then((result) {
      if (result is TocActivityResult && mounted) {
        _readNotifier.saveCurrentBookProgress();
        _readNotifier.loadContentAwait(
          result.index,
          upContent: true,
          resetPageOffset: true,
        );
      }
    });
  }

  @override
  void showActionMenu() {
    final aloud = ref.read(readAloudProvider);
    if (aloud.isSpeaking) {
      _showReadAloudDialog();
      return;
    }
    if (_isAutoPage) {
      _showAutoReadDialog();
      return;
    }
    if (_isShowingSearchResult) {
      return;
    }

    setState(() {
      _showMenu = !_showMenu;
      bottomDialog = _showMenu ? 1 : 0;
    });
    upSystemUiVisibility(toolBarHide: !_showMenu);
  }

  @override
  void addBookmark() {
    final book = _readState.book;
    if (book == null) return;

    final bookmark = book.createBookMark();
    bookmark.chapterIndex = _readState.durChapterIndex;
    bookmark.chapterPos = _readState.durChapterPos;
    bookmark.chapterName = _readState.currentChapter?.title ?? '';

    showDialog(
      context: context,
      builder: (context) => BookmarkDialog(
        bookmark: bookmark,
        position: -1,
        onDelete: () => Navigator.pop(context),
        onUpdate: (updated) async {
          await appDb.bookmarkDao.insertBookmark(bookmark: updated);
          if (!context.mounted) return;
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('书签已保存')),
          );
        },
      ),
    );
  }

  @override
  void changeReplaceRuleState() {}

  @override
  void openChapterList() => _openChapterList();

  @override
  void openSearchActivity(String? keyword) {
    unawaited(_openSearchActivity(keyword));
  }

  Future<void> _openSearchActivity(String? keyword) async {
    final book = _readState.book;
    if (book == null) return;

    final searchNotifier = ref.read(searchContentViewModelProvider.notifier);
    await searchNotifier.initBook(book.bookUrl);

    final result = await Navigator.push<SearchResult>(
      context,
      MaterialPageRoute(
        builder: (_) => SearchContentScreen(bookUrl: book.bookUrl),
      ),
    );

    if (!mounted || result == null) return;
    await _enterSearchMode(result);
  }

  Future<void> _enterSearchMode(SearchResult first) async {
    final searchNotifier = ref.read(searchContentViewModelProvider.notifier);
    final searchState = ref.read(searchContentViewModelProvider);

    var list = searchState.searchResults;
    if (list.isEmpty && first.query.isNotEmpty) {
      await searchNotifier.searchContent(first.query);
      list = ref.read(searchContentViewModelProvider).searchResults;
    }
    if (list.isEmpty) {
      list = [first];
    }

    var index = list.indexWhere(
      (r) =>
          r.chapterIndex == first.chapterIndex &&
          r.queryIndexInChapter == first.queryIndexInChapter,
    );
    if (index < 0) index = 0;

    setState(() {
      _searchResults = list;
      _searchResultIndex = index;
      _searchContentQuery = first.query;
      _isShowingSearchResult = true;
      _showMenu = false;
      bottomDialog = 0;
    });

    await _skipToSearch(list[index]);
  }

  void _navigateSearch(int delta) {
    final newIndex = _searchResultIndex + delta;
    if (newIndex < 0 || newIndex >= _searchResults.length) return;
    setState(() => _searchResultIndex = newIndex);
    _skipToSearch(_searchResults[newIndex]);
  }

  Future<void> _skipToSearch(SearchResult result) async {
    _readNotifier.saveCurrentBookProgress();
    await _readNotifier.openChapter(result.chapterIndex, success: () {
      final pageIndex = _readState.curTextChapter
              ?.getPageIndexByCharIndex(result.queryIndexInChapter) ??
          0;
      _readNotifier.skipToPage(pageIndex);
    });
  }

  void _exitSearchMode() {
    setState(() {
      _isShowingSearchResult = false;
      _searchResults = [];
      _searchResultIndex = 0;
      _searchContentQuery = '';
    });
    _readNotifier.clearSearchResult();
  }

  @override
  void sureNewProgress(dynamic progress) {
    if (progress is! BookProgress) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('同步阅读进度'),
        content: Text(
          '云端进度（第 ${progress.durChapterIndex + 1} 章）领先于当前进度，是否跳转？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _readNotifier.setProgress(progress);
            },
            child: const Text('跳转'),
          ),
        ],
      ),
    );
  }

  @override
  void showTextActionMenu() {}

  @override
  void upSystemUiVisibility({
    bool isInMultiWindow = false,
    bool toolBarHide = true,
    bool useBgMeanColor = false,
  }) {
    super.upSystemUiVisibility(
      isInMultiWindow: isInMultiWindow,
      toolBarHide: !_showMenu,
      useBgMeanColor: useBgMeanColor,
    );
  }

  @override
  void screenOffTimerStart() {}

  @override
  void autoPageStop() {
    if (_isAutoPage) {
      _autoPager?.stop();
    }
  }

  @override
  bool hasPrevChapter() => _readState.hasPrevChapter;

  @override
  bool hasNextChapter() => _readState.hasNextChapter;

  @override
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    _readNotifier.moveToNextChapter(false, upContentInPlace: upContentInPlace);
  }

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    _readNotifier.moveToPrevChapter(false, upContentInPlace: upContentInPlace);
  }

  @override
  String? get msg => _readState.msg;

  @override
  legado_page.PageViewState? get prevPage => null;

  @override
  legado_page.PageViewState? get curPage => null;

  @override
  legado_page.PageViewState? get nextPage => null;
}
