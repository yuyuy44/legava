import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:async/async.dart';
import 'package:path_provider/path_provider.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/app_webdav.dart'; // WebDAV 文件删除
import 'package:legava/view_models/local_book.dart';
import 'package:legava/view_models/web_book.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/utils/http_header_utils.dart';
part 'bookshelf_manage_view_model.g.dart';

/// 书架管理状态
class BookshelfManageState {
  final bool isBatchChangingSource;
  final String batchChangeSourceProcess;
  final List<Book> selectedBooks;
  final bool selectAll;
  final int groupId;
  final String? groupName;

  const BookshelfManageState({
    this.isBatchChangingSource = false,
    this.batchChangeSourceProcess = '',
    this.selectedBooks = const [],
    this.selectAll = false,
    this.groupId = -1,
    this.groupName,
  });

  BookshelfManageState copyWith({
    bool? isBatchChangingSource,
    String? batchChangeSourceProcess,
    List<Book>? selectedBooks,
    bool? selectAll,
    int? groupId,
    String? groupName,
  }) {
    return BookshelfManageState(
      isBatchChangingSource:
          isBatchChangingSource ?? this.isBatchChangingSource,
      batchChangeSourceProcess:
          batchChangeSourceProcess ?? this.batchChangeSourceProcess,
      selectedBooks: selectedBooks ?? this.selectedBooks,
      selectAll: selectAll ?? this.selectAll,
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
    );
  }
}

/// 书架管理 Notifier（对应原项目 BookshelfManageViewModel）
@Riverpod(keepAlive: true)
class BookshelfManageViewModel extends _$BookshelfManageViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get _bookDao => _appDb.bookDao;
  BookChapterDao get _bookChapterDao => _appDb.bookChapterDao;

  /// 批量换源任务（对应原项目 batchChangeSourceCoroutine）
  CancelableOperation<void>? batchChangeSourceJob;

  @override

  BookshelfManageState build() => const BookshelfManageState();

  /// 取消批量换源（对应原项目 waitDialog.setOnCancelListener）
  void cancelBatchChangeSource() {
    unawaited(batchChangeSourceJob?.cancel());
    batchChangeSourceJob = null;
    state = state.copyWith(
      isBatchChangingSource: false,
      batchChangeSourceProcess: '',
    );
  }

  /// 更新书籍的 canUpdate 属性（对应原项目 upCanUpdate）
  Future<void> upCanUpdate(List<Book> books, bool canUpdate) async {
    try {
      final updatedBooks = books.map((book) {
        final updatedBook = book.copyWith(canUpdate: canUpdate);
        if (!canUpdate) {
          updatedBook.removeType([BookType.updateError]);
        }
        return updatedBook;
      }).toList();

      await _bookDao.updateBook(booksList: updatedBooks);
    } catch (e) {
      AppLog().put('BookshelfManage: 更新 canUpdate 失败', error: e);
    }
  }

  /// 更新书籍（对应原项目 updateBook）
  Future<void> updateBook(Book book) async {
    try {
      await _bookDao.insertBook(book: book);
    } catch (e) {
      AppLog().put('BookshelfManage: 更新书籍失败', error: e);
    }
  }

  /// 批量更新书籍（对应原项目 updateBook）
  Future<void> updateBooks(List<Book> books) async {
    try {
      await _bookDao.updateBook(booksList: books);
    } catch (e) {
      AppLog().put('BookshelfManage: 批量更新书籍失败', error: e);
    }
  }

  /// 批量保存网络封面到本地（对应 D12「批量保存网络封面」）
  ///
  /// 只处理网络封面：本地封面本来就在磁盘上，无需再存。封面多来自书源，
  /// 下载要带书源的 Referer（见 CoverImageView 的加载方式），否则会被防盗链拒绝。
  ///
  /// 返回成功保存的张数与保存目录，供界面提示结果。
  Future<({int count, String dir})> saveBookCovers(List<Book> books) async {
    final dir = await _coverSaveDir();
    var count = 0;
    for (final book in books) {
      final url = book.getDisplayCover();
      if (url == null || url.isEmpty) continue;
      if (!url.startsWith('http://') && !url.startsWith('https://')) continue;
      try {
        final bytes = await _downloadCover(url, book.origin);
        if (bytes == null) continue;
        await File('$dir/${_coverFileName(book)}').writeAsBytes(bytes);
        count++;
      } catch (e) {
        AppLog().put('BookshelfManage: 保存封面失败 ${book.name}', error: e);
      }
    }
    return (count: count, dir: dir);
  }

  /// 恢复网络封面（对应上游 restoreNetworkCovers）：清掉本地固化封面
  Future<int> restoreNetworkCovers(List<Book> books) async {
    final updated = books
        .where((b) => b.persistedCoverUrl != null && b.persistedCoverUrl!.isNotEmpty)
        .map((b) => b.copyWith(persistedCoverUrl: ''))
        .toList();
    if (updated.isEmpty) return 0;
    await updateBooks(updated);
    return updated.length;
  }

  /// 恢复书源封面（对应上游 restoreSourceCovers）：清掉固化封面与自定义封面
  Future<int> restoreSourceCovers(List<Book> books) async {
    final updated = books
        .where(
          (b) =>
              (b.persistedCoverUrl != null && b.persistedCoverUrl!.isNotEmpty) ||
              (b.customCoverUrl != null && b.customCoverUrl!.isNotEmpty),
        )
        .map(
          (b) => b.copyWith(persistedCoverUrl: '', customCoverUrl: ''),
        )
        .toList();
    if (updated.isEmpty) return 0;
    await updateBooks(updated);
    return updated.length;
  }

  /// 下载封面字节，带书源 Referer
  Future<Uint8List?> _downloadCover(String url, String? origin) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      if (origin != null && origin.isNotEmpty) {
        request.headers.set('Referer', refererOf(origin));
      }
      final response = await request.close();
      if (response.statusCode != 200) return null;
      final builder = BytesBuilder(copy: false);
      await response.forEach(builder.add);
      return builder.takeBytes();
    } finally {
      client.close();
    }
  }

  /// 封面保存目录（应用文档目录下的 covers/）
  Future<String> _coverSaveDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/covers');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  /// 封面文件名：书名_作者.jpg，去掉路径非法字符
  String _coverFileName(Book book) {
    String safe(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final name = safe(book.name);
    final author = book.author.isEmpty ? '' : '_${safe(book.author)}';
    return '$name$author.jpg';
  }

  /// 删除书籍（对应原项目 BookshelfManageViewModel.deleteBook）
  ///
  /// [deleteOriginal] 是否同时删除本地原文件（对应原项目 deleteOriginal 参数）
  Future<void> deleteBook(Book book, {bool deleteOriginal = false}) async {
    try {
      await _bookDao.deleteBook(book: book);
      // 始终清理缓存的章节数据（应用内部数据）
      await _bookChapterDao.deleteByBook(book.bookUrl);
      if (book.isLocal) {
        // 清理缓存内容（对应原项目 BookHelp.clearCacheByBook）
        await BookHelp.clearCacheByBook(book);
        // 删除本地原文件（对应原项目 LocalBook.deleteBook）
        await LocalBookUtils.deleteBook(book, deleteFile: deleteOriginal);
        // C9：删除本地书可选同删 WebDAV 同名文件
        if (deleteOriginal && book.origin.startsWith(BookType.webDavTag)) {
          final webDavUrl = book.origin.substring(
            BookType.webDavTag.length,
          );
          try {
            await AppWebDav().deleteFile(webDavUrl);
          } catch (e) {
            // 上游 delete_webdav_book_file_fail：WebDAV 删除失败单独提示，
            // 不能再被外层统一吞成「删除书籍失败」（用户会误以为本地也没删掉）。
            AppLog().put(
              '${AppI18n.t('delete_webdav_book_file_fail')}: $e',
              error: e,
              toast: true,
            );
          }
        }
      }
      // 通知书架刷新
      postEvent(EventBus.upBookShelf, book.bookUrl);
    } catch (e) {
      AppLog().put('BookshelfManage: 删除书籍失败', error: e);
    }
  }

  /// 批量删除书籍（对应原项目 BookshelfManageViewModel.deleteBook）
  ///
  /// [deleteOriginal] 是否同时删除本地原文件
  Future<void> deleteBooks(List<Book> books, {bool deleteOriginal = false}) async {
    for (final book in books) {
      await deleteBook(book, deleteOriginal: deleteOriginal);
    }
    // 通知书架刷新
    postEvent(EventBus.upBookShelf, '');
  }

  /// 保存所有使用的书源到文件（对应原项目 saveAllUseBookSourceToFile）
  Future<String?> saveAllUseBookSourceToFile() async {
    try {
      final sourceMaps = await _bookDao.getAllUseBookSource();
      final jsonString = const JsonEncoder.withIndent('  ').convert(sourceMaps);

      final tempDir = await Directory.systemTemp.createTemp(
        'booksource_export_',
      );
      final file = File('${tempDir.path}/bookSource.json');
      await file.writeAsString(jsonString);

      return file.path;
    } catch (e) {
      AppLog().put('BookshelfManage: 保存书源失败', error: e);
      return null;
    }
  }

  /// 批量换源（对应原项目 changeSource）
  Future<void> changeSource(List<Book> books, BookSource source) async {
    if (state.isBatchChangingSource) return;

    unawaited(batchChangeSourceJob?.cancel());
    batchChangeSourceJob = CancelableOperation<void>.fromFuture(
      _changeSourceInternal(books, source),
    );

    state = state.copyWith(isBatchChangingSource: true);

    try {
      await batchChangeSourceJob!.value;
    } catch (e) {
      if (batchChangeSourceJob?.isCanceled != true) {
        AppLog().put('BookshelfManage: 批量换源异常', error: e);
      }
    } finally {
      batchChangeSourceJob = null;
      state = state.copyWith(
        isBatchChangingSource: false,
        batchChangeSourceProcess: '',
      );
    }
  }

  Future<void> _changeSourceInternal(
    List<Book> books,
    BookSource source,
  ) async {
    final changeSourceDelay = AppConfig.instance.batchChangeSourceDelay * 1000;

    for (var index = 0; index < books.length; index++) {
      if (batchChangeSourceJob?.isCanceled == true) break;

      state = state.copyWith(
        batchChangeSourceProcess: '${index + 1} / ${books.length}',
      );

      final book = books[index];
      if (book.isLocal) continue;
      if (book.origin == source.bookSourceUrl) continue;

      try {
        final Book newBook;
        try {
          newBook = await WebBook.preciseSearchAwait(
            source,
            book.name,
            book.author,
          );
        } catch (e) {
          // 对应上游 BookshelfManageViewModel.kt:138 的
          // `.onFailure { AppLog.put("搜索书籍出错\n…", it, toast = true) }`
          // 然后 `getOrNull() ?: return@forEachIndexed` —— 记录后跳过本书。
          AppLog().put('搜索书籍出错\n$e', error: e, toast: true);
          continue;
        }

        if (newBook.tocUrl.isEmpty) {
          await WebBook.getBookInfoAwait(source, newBook);
        }

        final toc = await WebBook.getChapterListAwait(source, newBook);
        if (toc.isEmpty) continue;

        await book.migrateTo(newBook, toc);
        newBook.removeType([BookType.updateError]);
        await _bookDao.insertBook(book: newBook);
        await _bookChapterDao.insertChapter(chaptersList: toc);

        if (changeSourceDelay > 0 && index < books.length - 1) {
          await Future<void>.delayed(Duration(milliseconds: changeSourceDelay));
        }
      } catch (e) {
        AppLog().put('BookshelfManage: 书籍 ${book.name} 换源失败', error: e);
      }
    }
  }

  /// 清除缓存（对应原项目 clearCache）
  Future<void> clearCache(List<Book> books) async {
    try {
      for (final book in books) {
        await BookHelp.clearCacheByBook(book);
      }
    } catch (e) {
      AppLog().put('BookshelfManage: 清除缓存失败', error: e);
    }
  }

  /// 选择/取消选择书籍
  void toggleBookSelection(Book book) {
    final selectedBooks = List<Book>.from(state.selectedBooks);

    if (selectedBooks.contains(book)) {
      selectedBooks.remove(book);
    } else {
      selectedBooks.add(book);
    }

    state = state.copyWith(selectedBooks: selectedBooks);
  }

  /// 全选/取消全选（对应原项目 SelectActionBar selectAll）
  void setSelectAll(bool selectAll, List<Book> allBooks) {
    if (selectAll) {
      state = state.copyWith(
        selectedBooks: List.from(allBooks),
        selectAll: true,
      );
    } else {
      state = state.copyWith(selectedBooks: [], selectAll: false);
    }
  }

  /// 反向选择
  void revertSelection(List<Book> allBooks) {
    final selectedBooks = List<Book>.from(state.selectedBooks);
    final reverted = <Book>[];

    for (final book in allBooks) {
      if (selectedBooks.contains(book)) {
        selectedBooks.remove(book);
      } else {
        reverted.add(book);
      }
    }

    state = state.copyWith(selectedBooks: reverted);
  }

  /// 检查选中区间（对应原项目 checkSelectedInterval）
  void checkSelectedInterval(List<Book> allBooks) {
    final selectedBooks = state.selectedBooks;
    if (selectedBooks.isEmpty) return;

    int minIndex = -1;
    int maxIndex = -1;

    for (int i = 0; i < allBooks.length; i++) {
      if (selectedBooks.contains(allBooks[i])) {
        if (minIndex == -1) minIndex = i;
        maxIndex = i;
      }
    }

    if (minIndex == -1 || maxIndex == -1) return;

    final newSelected = List<Book>.from(selectedBooks);
    for (int i = minIndex; i <= maxIndex; i++) {
      newSelected.add(allBooks[i]);
    }

    final uniqueSelected = newSelected.toSet().toList();
    state = state.copyWith(selectedBooks: uniqueSelected);
  }
}


