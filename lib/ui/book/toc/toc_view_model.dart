import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/audio/audio_cache_manager.dart';
import 'package:legava/helpers/book/content_processor.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/storage/export_file.dart';
import 'package:legava/view_models/local_book.dart';
import 'package:legava/view_models/web_book.dart';
import 'package:file_drop/file_selector.dart';

import 'dart:convert';

import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/bookmark_dao.dart';
import 'package:legava/utils/app_toast.dart';
part 'toc_view_model.g.dart';

/// 目录页状态
class TocState {
  final Book? book;
  final List<BookChapter> chapterList;
  final List<Bookmark> bookmarkList;
  final bool isLoading;
  final String? error;
  final int? currentChapterIndex;

  /// 已缓存章节文件名集合（对应原项目 ChapterListAdapter.cacheFileNames）
  final Set<String> cacheFileNames;

  /// 章节标题替换映射（对应原项目 ChapterListAdapter.displayTitleMap）
  final Map<String, String> displayTitleMap;

  /// 已折叠的分卷章节索引集合（对应上游 2026/08/26 目录分卷折叠）
  ///
  /// 只存"已折叠"的分卷，默认全部展开；按书持久化于 AppConfig。
  final Set<int> foldedVolumes;

  /// 当前搜索关键词（空表示未搜索；搜索时忽略折叠保证匹配可见）
  final String searchKey;

  const TocState({
    this.book,
    this.chapterList = const [],
    this.bookmarkList = const [],
    this.isLoading = false,
    this.error,
    this.currentChapterIndex,
    this.cacheFileNames = const {},
    this.displayTitleMap = const {},
    this.foldedVolumes = const {},
    this.searchKey = '',
  });

  TocState copyWith({
    Book? book,
    List<BookChapter>? chapterList,
    List<Bookmark>? bookmarkList,
    bool? isLoading,
    String? error,
    int? currentChapterIndex,
    Set<String>? cacheFileNames,
    Map<String, String>? displayTitleMap,
    Set<int>? foldedVolumes,
    String? searchKey,
  }) {
    return TocState(
      book: book ?? this.book,
      chapterList: chapterList ?? this.chapterList,
      bookmarkList: bookmarkList ?? this.bookmarkList,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      currentChapterIndex: currentChapterIndex ?? this.currentChapterIndex,
      cacheFileNames: cacheFileNames ?? this.cacheFileNames,
      displayTitleMap: displayTitleMap ?? this.displayTitleMap,
      foldedVolumes: foldedVolumes ?? this.foldedVolumes,
      searchKey: searchKey ?? this.searchKey,
    );
  }
}

/// 目录页 Notifier（对应原项目 TocViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开目录不会残留上一本的章节列表/书签。
/// autoDispose 使页面关闭即释放（章节列表可能很长）。
@Riverpod()
class TocNotifier extends _$TocNotifier {
  /// family 参数：书籍地址
  late final String _bookUrl;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get _bookDao => _appDb.bookDao;
  BookChapterDao get _chapterDao => _appDb.bookChapterDao;
  BookmarkDao get _bookmarkDao => _appDb.bookmarkDao;

  @override
  TocState build(String bookUrl) {
    _bookUrl = bookUrl;
    return const TocState();
  }

  /// 加载书籍和章节列表
  Future<void> loadBook() async {
    final bookUrl = _bookUrl;
    state = state.copyWith(isLoading: true);

    try {
      // 1. 加载书籍信息
      final book = await _bookDao.getBook(bookUrl);
      if (book == null) {
        if (!ref.mounted) return;
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('book_not_found'),
        );
        AppLog().put('Toc: 未找到书籍 - bookUrl: $bookUrl');
        return;
      }

      // 2. 加载章节列表
      List<BookChapter> chapterList = await _chapterDao.getChapterList(bookUrl);

      // 3. 加载书签列表
      final bookmarkList = await _bookmarkDao.getByBook(book.name, book.author);

      // 4. 加载缓存文件列表（对应原项目 ChapterListAdapter.cacheFileNames）
      final cacheFileNames = await _loadCacheFileNames(book);

      // 5. 初始化标题替换映射（对应原项目 ChapterListAdapter.upDisplayTitles）
      final displayTitleMap = <String, String>{};

      if (!ref.mounted) return;
      state = state.copyWith(
        book: book,
        chapterList: chapterList,
        bookmarkList: bookmarkList,
        currentChapterIndex: book.durChapterIndex,
        cacheFileNames: cacheFileNames,
        displayTitleMap: displayTitleMap,
        foldedVolumes: _loadFoldedVolumes(book, chapterList),
        searchKey: '',
        isLoading: false,
      );

      // 6. 异步更新显示标题（对应原项目 upDisplayTitles）
      await _updateDisplayTitles(chapterList, 0);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, error: I18nFmt.loadFailedArg(e));
      AppLog().put('Toc: 加载异常', error: e, toast: true);
    }
  }

  /// 加载缓存文件名集合（对应原项目 BookHelp.getChapterFiles）
  Future<Set<String>> _loadCacheFileNames(Book book) async {
    try {
      // 本地书籍不需要缓存检查
      if (book.isLocalTxt) {
        return {};
      }
      final names = await BookHelp.getChapterFiles(book);
      // 音频书：把已缓存章节 key 也加入集合，目录页显示缓存标记
      if (book.isAudio) {
        names.addAll(
          (await AudioCacheManager.listCachedChapterKeys(book.bookUrl))
              .map((key) => key.value),
        );
      }
      return names;
    } catch (e) {
      return {};
    }
  }

  /// 更新显示标题映射（对应原项目 ChapterListAdapter.upDisplayTitles）
  Future<void> _updateDisplayTitles(
    List<BookChapter> chapters,
    int startIndex,
  ) async {
    final book = state.book;
    if (book == null) return;

    final contentProcessor = await ContentProcessor.getAsync(book);
    final replaceRules = contentProcessor.getTitleReplaceRules();
    final useReplace =
        AppConfig.instance.tocUiUseReplace && book.getUseReplaceRule();

    final newMap = Map<String, String>.from(state.displayTitleMap);

    for (int i = startIndex; i < chapters.length; i++) {
      final chapter = chapters[i];
      if (!newMap.containsKey(chapter.title)) {
        final displayTitle = chapter.getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: useReplace,
        );
        newMap[chapter.title] = displayTitle;
      }
    }

    state = state.copyWith(displayTitleMap: newMap);
  }

  /// 刷新目录（对应原项目 upBookTocRule Line 38-53）
  Future<void> refreshToc() async {
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isLoading: true);

    try {
      List<BookChapter> newChapterList;

      if (book.isLocal) {
        // 本地书籍：重新解析文件获取章节列表（对应原项目 Line 41）
        AppLog().put('Toc: 刷新本地书籍目录 - ${book.name}');
        newChapterList = await LocalBookUtils.getChapterList(book);
      } else {
        // 在线书籍：从书源获取章节列表（对应原项目 BookInfoViewModel Line 233-260）
        AppLog().put('Toc: 刷新在线书籍目录 - ${book.name}');

        // 获取书源
        final bookSource = await _appDb.bookSourceDao.getBookSource(
          book.origin,
        );
        if (bookSource == null) {
          throw Exception(AppI18n.t('book_source_not_found'));
        }

        // 调用 WebBook.getChapterListAwait 获取新章节列表
        newChapterList = await WebBook.getChapterListAwait(bookSource, book);

        // 更新书籍信息（书源可能会修改 bookUrl）
        await _appDb.bookDao.updateBook(book: book);
      }

      // 删除旧的章节数据（对应原项目 Line 42 / BookInfoViewModel Line 250）
      await _chapterDao.deleteByBook(book.bookUrl);

      // 插入新的章节数据（对应原项目 Line 43 / BookInfoViewModel Line 251）
      await _chapterDao.insertChapter(chaptersList: newChapterList);

      // 通知 ReadBook 章节列表已更新（对应原项目 ReadBook.onChapterListUpdated(book) Line 45）
      // 通过 EventBus 发送通知，阅读页监听此事件后刷新章节列表
      postEvent(EventBus.upBookShelf, book.bookUrl);

      // 加载缓存文件列表
      final cacheFileNames = await _loadCacheFileNames(book);

      // 更新状态
      _searchGeneration++;
      if (!ref.mounted) return;
      state = state.copyWith(
        chapterList: newChapterList,
        cacheFileNames: cacheFileNames,
        displayTitleMap: const {},
        isLoading: false,
      );

      // 更新显示标题
      await _updateDisplayTitles(newChapterList, 0);

      AppLog().put('Toc: 目录刷新成功 - ${newChapterList.length} 章');
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.refreshFailedArg(e),
      );
      AppLog().put('Toc: 刷新目录异常', error: e, toast: true);
    }
  }

  /// 倒序章节列表（对应原项目 TocViewModel.reverseToc Line 55-68）
  /// 原项目在数据库中真正反转章节顺序（修改每个 BookChapter.index），是持久化的
  ///
  /// [success] 成功回调，参数为更新后的书籍（对应原项目 success: (book: Book) -> Unit）
  Future<void> reverseToc({Future<void> Function(Book book)? success}) async {
    final book = state.book;
    if (book == null) return;

    try {
      // 1. 切换反转标志（对应原项目 setReverseToc(!getReverseToc())）
      book.setReverseToc(!book.getReverseToc());

      // 2. 从数据库获取章节列表并反转（对应原项目 Line 59-63）
      final toc = await _chapterDao.getChapterList(book.bookUrl);
      final newToc = toc.reversed.toList();
      for (int i = 0; i < newToc.length; i++) {
        newToc[i].index = i;
      }

      // 3. 持久化到数据库（对应原项目 Line 64）
      // 更新书籍的 durChapterIndex 以反映反转后的位置
      final oldIndex = book.durChapterIndex;
      book.durChapterIndex = newToc.length - 1 - oldIndex;
      await _chapterDao.insertChapter(chaptersList: newToc);

      // 4. 更新书籍信息
      await _bookDao.updateBook(book: book);

      // 5. 更新状态（反转后章节索引已更新，保持当前阅读位置不变）
      if (!ref.mounted) return;
      state = state.copyWith(
        chapterList: newToc,
        currentChapterIndex: book.durChapterIndex,
      );

      // 6. 更新显示标题
      await _updateDisplayTitles(newToc, 0);

      // 7. 成功回调（对应原项目 .onSuccess { it?.let(success) }）
      if (success != null) {
        await success(book);
      }
    } catch (e) {
      AppLog().put('Toc: 倒序章节异常', error: e, toast: true);
    }
  }

  /// 更新书籍和目录规则（对应原项目 TocActivity.upBookAndToc Line 180-192）
  ///
  /// 返回：null 表示成功，Exception 表示失败（对应原项目 complete: (Throwable?) -> Unit）
  Future<Exception?> upBookAndToc(Book book) async {
    state = state.copyWith(isLoading: true);

    try {
      // 更新书籍信息
      await _bookDao.updateBook(book: book);

      // 刷新目录
      await refreshToc();
      return null;
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.updateTocFailedArg(e),
      );
      AppLog().put('Toc: 更新目录异常', error: e, toast: true);
      return e is Exception ? e : Exception(e.toString());
    }
  }

  /// 刷新章节列表显示（对应原项目 chapterListCallBack?.upChapterList）
  /// 用于切换"使用替换规则"或"加载字数"后刷新显示
  Future<void> refreshChapterDisplay() async {
    // 清除显示标题缓存（对应原项目 ChapterListAdapter.clearDisplayTitle）
    state = state.copyWith(displayTitleMap: {});
    // 重新计算显示标题（对应原项目 upDisplayTitles）
    await _updateDisplayTitles(state.chapterList, 0);
  }

  /// 清除显示标题缓存（对应原项目 ChapterListAdapter.clearDisplayTitle）
  /// 仅清除缓存, 不重新计算, 配合 searchChapters 使用
  void clearDisplayTitle() {
    state = state.copyWith(displayTitleMap: {});
  }

  /// 触发章节列表全量刷新（对应原项目 adapter.notifyItemRangeChanged(0, itemCount)）
  /// 用于"加载字数"切换后让所有 item 重新绑定数据, 不清空 displayTitleMap
  void notifyItemRangeChanged() {
    // 通过创建新的 state 副本触发 Riverpod 重建
    state = state.copyWith();
  }

  // ==================== 分卷折叠（对应上游 2026/08/26 目录分卷折叠）====================

  /// 读取按书持久化的折叠分卷，并自动展开当前章节所在卷
  Set<int> _loadFoldedVolumes(Book book, List<BookChapter> chapterList) {
    final folded = AppConfig.instance.getTocFoldedVolumes(book.bookUrl);
    // 自动展开当前章节所在卷（对应上游默认展开并自动展开当前章节所在卷）
    final current = book.durChapterIndex;
    if (folded.isNotEmpty) {
      final volumeIndex = _volumeIndexOf(chapterList, current);
      if (volumeIndex != null && folded.remove(volumeIndex)) {
        unawaited(
          AppConfig.instance.saveTocFoldedVolumes(book.bookUrl, folded),
        );
      }
    }
    return folded;
  }

  /// 目标章节所在的分卷索引（无分卷返回 null）
  static int? _volumeIndexOf(List<BookChapter> chapters, int chapterIndex) {
    int? volumeIndex;
    for (final chapter in chapters) {
      if (chapter.index > chapterIndex) break;
      if (chapter.isVolume) volumeIndex = chapter.index;
    }
    return volumeIndex;
  }

  /// 计算折叠后的显示列表（分卷标题始终显示，折叠卷的章节隐藏）
  ///
  /// [ignoreFold] 搜索时传入 true：忽略折叠状态，保证匹配项可见
  /// （对应上游搜索时补充分卷上下文）。
  static List<BookChapter> visibleChapters(
    List<BookChapter> chapters,
    Set<int> folded, {
    bool ignoreFold = false,
  }) {
    if (folded.isEmpty || ignoreFold) return chapters;
    final result = <BookChapter>[];
    var hiding = false;
    for (final chapter in chapters) {
      if (chapter.isVolume) {
        hiding = folded.contains(chapter.index);
        result.add(chapter);
        continue;
      }
      if (!hiding) result.add(chapter);
    }
    return result;
  }

  /// 切换分卷折叠状态并持久化（对应上游卷标题右侧折叠按钮）
  Future<void> toggleVolumeFold(int volumeChapterIndex) async {
    final book = state.book;
    if (book == null) return;
    final folded = Set<int>.from(state.foldedVolumes);
    if (!folded.remove(volumeChapterIndex)) {
      folded.add(volumeChapterIndex);
    }
    state = state.copyWith(foldedVolumes: folded);
    await AppConfig.instance.saveTocFoldedVolumes(book.bookUrl, folded);
  }

  /// 全部折叠 / 全部展开（对应上游目录菜单）
  Future<void> setAllVolumesFolded(bool foldedAll) async {
    final book = state.book;
    if (book == null) return;
    final folded = <int>{};
    if (foldedAll) {
      for (final chapter in state.chapterList) {
        if (chapter.isVolume) folded.add(chapter.index);
      }
      // 保留当前章节所在卷展开
      final volumeIndex = _volumeIndexOf(
        state.chapterList,
        book.durChapterIndex,
      );
      if (volumeIndex != null) folded.remove(volumeIndex);
    }
    state = state.copyWith(foldedVolumes: folded);
    await AppConfig.instance.saveTocFoldedVolumes(book.bookUrl, folded);
  }

  /// 搜索代次：慢查询返回时只接受最新一次请求。
  int _searchGeneration = 0;

  /// 搜索章节
  Future<void> searchChapters(String? key) async {
    final book = state.book;
    if (book == null) return;

    final generation = ++_searchGeneration;
    state = state.copyWith(isLoading: true);

    try {
      List<BookChapter> chapterList;
      if (key == null || key.isEmpty) {
        // 清空搜索，加载所有章节
        chapterList = await _chapterDao.getChapterList(book.bookUrl);
      } else {
        // 搜索章节
        final end = book.simulatedTotalChapterNum() - 1;
        chapterList = await _chapterDao.searchWithRange(
          book.bookUrl,
          key,
          0,
          end,
        );
      }

      if (generation != _searchGeneration) return;
      if (!ref.mounted) return;
      state = state.copyWith(
        chapterList: chapterList,
        searchKey: (key == null || key.isEmpty) ? '' : key,
        isLoading: false,
      );

      // 更新显示标题
      await _updateDisplayTitles(chapterList, 0);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, error: I18nFmt.searchFailed(e));
      AppLog().put('Toc: 搜索章节异常', error: e, toast: true);
    }
  }

  /// 搜索书签
  Future<void> searchBookmarks(String? key) async {
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isLoading: true);

    try {
      List<Bookmark> bookmarkList;
      if (key == null || key.isEmpty) {
        // 清空搜索，加载所有书签
        bookmarkList = await _bookmarkDao.getByBook(book.name, book.author);
      } else {
        // 搜索书签
        bookmarkList = await _bookmarkDao.search(book.name, book.author, key);
      }

      if (!ref.mounted) return;
      state = state.copyWith(bookmarkList: bookmarkList, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: I18nFmt.searchFailed(e));
      AppLog().put('Toc: 搜索书签异常', error: e, toast: true);
    }
  }

  /// 更新书签列表（供 BookmarkFragment 使用）
  void updateBookmarkList(List<Bookmark> bookmarks) {
    state = state.copyWith(bookmarkList: bookmarks);
  }

  /// 添加缓存文件名（对应原项目 ChapterListAdapter.cacheFileNames.add）
  ///
  /// 用于 SAVE_CONTENT 事件监听，当章节内容保存后更新缓存状态
  void addCacheFileName(String fileName) {
    if (state.cacheFileNames.contains(fileName)) return;
    final newSet = <String>{...state.cacheFileNames, fileName};
    state = state.copyWith(cacheFileNames: newSet);
  }

  /// 清空搜索
  void clearSearch() {
    unawaited(loadBook());
  }

  /// 导出书签（对应原项目 saveBookmark / saveBookmarkMd Line 83-123）
  Future<void> exportBookmarks(BuildContext context, bool asMarkdown) async {
    final book = state.book;
    if (book == null || state.bookmarkList.isEmpty) {
      AppToast.showMessage(AppI18n.t('no_bookmark_to_export'));
      return;
    }

    try {
      // 对应原项目 treeUri：桌面弹保存对话框，移动端写入导出目录
      final fileName =
          'bookmark-${book.name} ${book.author}${asMarkdown ? '.md' : '.json'}';

      // 生成导出内容
      String content;
      if (asMarkdown) {
        // Markdown 格式（对应原项目 saveBookmarkMd Line 101-123）
        final buffer = StringBuffer();
        buffer.writeln('## ${book.name} ${book.author}\n');

        for (final bookmark in state.bookmarkList) {
          buffer.writeln('#### ${bookmark.chapterName}\n');
          buffer.writeln(I18nFmt.originalTextArg(bookmark.bookText));
          buffer.writeln(I18nFmt.summaryTextArg(bookmark.content));
        }

        content = buffer.toString();
      } else {
        // JSON 格式（对应原项目 saveBookmark Line 83-99）
        // 将书签列表转换为 JSON
        final bookmarksJson = state.bookmarkList
            .map((bookmark) => bookmark.toJson())
            .toList();

        content = const JsonEncoder.withIndent('  ').convert({
          'bookName': book.name,
          'bookAuthor': book.author,
          'bookmarks': bookmarksJson,
        });
      }

      final savedPath = await saveExportText(
        content: content,
        suggestedName: fileName,
        acceptedTypeGroups: [
          XTypeGroup(
            label: asMarkdown ? 'Markdown' : 'JSON',
            extensions: [asMarkdown ? 'md' : 'json'],
          ),
        ],
      );
      if (savedPath == null) return; // 用户取消

      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppI18n.t('export_success'))));

      AppLog().put('Toc: 导出书签成功 - $fileName');
    } catch (e) {
      AppLog().put('Toc: 导出书签失败', error: e, toast: true);
      if (!context.mounted) return;
      AppToast.showMessage(I18nFmt.exportFailedArg(e));
    }
  }

  /// 跳转到指定章节
  void jumpToChapter(int index) {
    if (index < 0 || index >= state.chapterList.length) return;

    state = state.copyWith(currentChapterIndex: index);
  }

  /// 添加书签
  Future<void> addBookmark(BookChapter chapter, int pageIndex) async {
    final book = state.book;
    if (book == null) return;

    try {
      final bookmark = Bookmark(
        bookName: book.name,
        bookAuthor: book.author,
        chapterIndex: chapter.index,
        chapterPos: pageIndex,
        chapterName: chapter.title,
      );

      await _bookmarkDao.insertBookmark(bookmark: bookmark);

      // 重新加载书签列表
      final bookmarkList = await _bookmarkDao.getByBook(book.name, book.author);
      if (!ref.mounted) return;
      state = state.copyWith(bookmarkList: bookmarkList);
    } catch (e) {
      AppLog().put('Toc: 添加书签失败', error: e, toast: true);
      rethrow;
    }
  }

  /// 删除书签
  Future<void> deleteBookmark(int time) async {
    try {
      // 根据 time 查找书签
      final bookmark = state.bookmarkList.firstWhere((b) => b.time == time);
      await _bookmarkDao.deleteBookmark(bookmark: bookmark);

      // 从列表中移除
      if (!ref.mounted) return;
      state = state.copyWith(
        bookmarkList: state.bookmarkList.where((b) => b.time != time).toList(),
      );
    } catch (e) {
      AppLog().put('Toc: 删除书签失败', error: e, toast: true);
      rethrow;
    }
  }
}
