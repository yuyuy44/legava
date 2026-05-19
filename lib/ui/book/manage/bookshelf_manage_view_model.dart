import 'dart:io';
import 'dart:convert';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/constants/book_type.dart';
import 'package:legado_flutter/models/local_book/local_book.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';

/// 书架管理状态
class BookshelfManageState {
  final bool isBatchChangingSource;
  final String batchChangeSourceProcess;
  final List<Book> selectedBooks;
  final bool selectAll;

  const BookshelfManageState({
    this.isBatchChangingSource = false,
    this.batchChangeSourceProcess = '',
    this.selectedBooks = const [],
    this.selectAll = false,
  });

  BookshelfManageState copyWith({
    bool? isBatchChangingSource,
    String? batchChangeSourceProcess,
    List<Book>? selectedBooks,
    bool? selectAll,
  }) {
    return BookshelfManageState(
      isBatchChangingSource:
          isBatchChangingSource ?? this.isBatchChangingSource,
      batchChangeSourceProcess:
          batchChangeSourceProcess ?? this.batchChangeSourceProcess,
      selectedBooks: selectedBooks ?? this.selectedBooks,
      selectAll: selectAll ?? this.selectAll,
    );
  }
}

/// 书架管理 Notifier（对应原项目 BookshelfManageViewModel）
class BookshelfManageViewModel extends StateNotifier<BookshelfManageState> {
  final _bookDao = appDb.bookDao;
  final _bookChapterDao = appDb.bookChapterDao;

  BookshelfManageViewModel() : super(const BookshelfManageState());

  /// 更新书籍的 canUpdate 属性（对应原项目 upCanUpdate）
  Future<void> upCanUpdate(List<Book> books, bool canUpdate) async {
    try {
      final updatedBooks = books.map((book) {
        final updatedBook = book.copyWith(canUpdate: canUpdate);
        if (!canUpdate) {
          // 移除 updateError 类型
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

  /// 删除书籍（对应原项目 deleteBook）
  Future<void> deleteBook(Book book, {bool deleteOriginal = false}) async {
    try {
      // 如果是本地书籍，使用 LocalBook.deleteBook
      if (book.isLocal) {
        await LocalBookUtils.deleteBook(book, deleteFile: deleteOriginal);
      } else {
        // 在线书籍，只删除数据库记录
        await _bookDao.deleteBook(book: book);
        await _bookChapterDao.deleteByBook(book.bookUrl);
      }
    } catch (e) {
      AppLog().put('BookshelfManage: 删除书籍失败', error: e);
    }
  }

  /// 批量删除书籍
  Future<void> deleteBooks(
    List<Book> books, {
    bool deleteOriginal = false,
  }) async {
    for (final book in books) {
      await deleteBook(book, deleteOriginal: deleteOriginal);
    }
  }

  /// 保存所有使用的书源到文件（对应原项目 saveAllUseBookSourceToFile）
  Future<String?> saveAllUseBookSourceToFile() async {
    try {
      // 获取所有有书籍使用的书源
      final books = await _bookDao.getAll();
      final usedOrigins = books
          .map((b) => b.origin)
          .where((o) => o.isNotEmpty)
          .toSet();

      // 获取这些书源的详细信息
      final sources = <BookSource>[];
      for (final origin in usedOrigins) {
        final source = await appDb.bookSourceDao.getBookSource(origin);
        if (source != null) {
          sources.add(source);
        }
      }

      // 转换为 JSON
      final jsonList = sources.map((s) => s.toJson()).toList();
      final jsonString = JsonEncoder.withIndent('  ').convert(jsonList);

      // 保存到临时文件
      final tempDir = await Directory.systemTemp.createTemp(
        'booksource_export_',
      );
      final file = File('${tempDir.path}/bookSource.json');
      await file.writeAsString(jsonString);

      print('BookshelfManage: 书源导出成功: ${file.path}');
      return file.path;
    } catch (e) {
      AppLog().put('BookshelfManage: 保存书源失败', error: e);
      return null;
    }
  }

  /// 批量换源（对应原项目 changeSource）
  Future<void> changeSource(List<Book> books, BookSource source) async {
    if (state.isBatchChangingSource) return;

    state = state.copyWith(isBatchChangingSource: true);

    try {
      for (final book in books) {
        // 使用 WebBook.preciseSearchAwait 精确搜索书籍
        final newBook = await WebBook.preciseSearchAwait(
          source,
          book.name,
          book.author,
        );

        if (newBook != null) {
          // 更新书籍的 origin
          final updatedBook = book.copyWith(
            origin: newBook.origin,
            originName: newBook.originName,
            bookUrl: newBook.bookUrl,
            tocUrl: newBook.tocUrl,
            coverUrl: newBook.coverUrl,
            intro: newBook.intro,
            kind: newBook.kind,
            wordCount: newBook.wordCount,
          );

          // 保存到数据库
          await _bookDao.insertBook(book: updatedBook);

          print('BookshelfManage: 书籍 ${book.name} 换源成功');
        } else {
          AppLog().put('BookshelfManage: 书籍 ${book.name} 换源失败，未找到匹配');
        }
      }
    } catch (e) {
      AppLog().put('BookshelfManage: 批量换源异常', error: e);
    } finally {
      state = state.copyWith(isBatchChangingSource: false);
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

  /// 全选/取消全选
  void selectAllBooks(List<Book> allBooks) {
    if (state.selectAll) {
      state = state.copyWith(selectedBooks: [], selectAll: false);
    } else {
      state = state.copyWith(
        selectedBooks: List.from(allBooks),
        selectAll: true,
      );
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

    // 找到选中的最小和最大索引
    int minIndex = -1;
    int maxIndex = -1;

    for (int i = 0; i < allBooks.length; i++) {
      if (selectedBooks.contains(allBooks[i])) {
        if (minIndex == -1) minIndex = i;
        maxIndex = i;
      }
    }

    if (minIndex == -1 || maxIndex == -1) return;

    // 选中区间内的所有书籍
    final newSelected = List<Book>.from(selectedBooks);
    for (int i = minIndex; i <= maxIndex; i++) {
      newSelected.add(allBooks[i]);
    }

    // 去重
    final uniqueSelected = newSelected.toSet().toList();
    state = state.copyWith(selectedBooks: uniqueSelected);
  }
}

/// Provider
final bookshelfManageProvider =
    StateNotifierProvider<BookshelfManageViewModel, BookshelfManageState>(
      (ref) => BookshelfManageViewModel(),
    );
