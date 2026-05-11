/// 书架 ViewModel - 对应原 Android 项目的 BookshelfViewModel.kt
///
/// 负责管理书架上的书籍列表，包括加载、添加、删除、更新等操作
library;

import 'package:flutter_riverpod/legacy.dart';
import '../../../data/app_database.dart';
import '../../../data/entities/book.dart';

/// 书架状态
class BookshelfState {
  final List<Book> books;
  final bool isLoading;
  final String? error;
  final int addBookProgress; // -1 表示未在进行中，>=0 表示进度

  const BookshelfState({
    this.books = const [],
    this.isLoading = false,
    this.error,
    this.addBookProgress = -1,
  });

  BookshelfState copyWith({
    List<Book>? books,
    bool? isLoading,
    String? error,
    int? addBookProgress,
  }) {
    return BookshelfState(
      books: books ?? this.books,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      addBookProgress: addBookProgress ?? this.addBookProgress,
    );
  }
}

/// 书架 ViewModel（对应原项目 BookshelfViewModel）
class BookshelfViewModel extends StateNotifier<BookshelfState> {
  BookshelfViewModel() : super(const BookshelfState());

  /// 加载所有书籍（对应原项目 BookDao.getAll）
  Future<void> loadBooks() async {
    state = state.copyWith(isLoading: true);
    try {
      final books = await appDb.bookDao.getAll();
      state = state.copyWith(books: books, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载书籍失败: $e');
    }
  }

  /// 添加书籍（对应原项目 BookDao.insert）
  Future<void> addBook(Book book) async {
    try {
      await appDb.bookDao.insert(book);
      await loadBooks(); // 重新加载列表
    } catch (e) {
      state = state.copyWith(error: '添加书籍失败: $e');
    }
  }

  /// 删除书籍（对应原项目 BookDao.delete）
  Future<void> deleteBook(Book book) async {
    try {
      await appDb.bookDao.delete(book);
      await loadBooks(); // 重新加载列表
    } catch (e) {
      state = state.copyWith(error: '删除书籍失败: $e');
    }
  }

  /// 更新书籍（对应原项目 BookDao.update）
  Future<void> updateBook(Book book) async {
    try {
      await appDb.bookDao.update(book);
      await loadBooks(); // 重新加载列表
    } catch (e) {
      state = state.copyWith(error: '更新书籍失败: $e');
    }
  }

  /// 搜索书籍（对应原项目 BookDao.search）
  Future<List<Book>> searchBooks(String keyword) async {
    try {
      return await appDb.bookDao.search(keyword);
    } catch (e) {
      state = state.copyWith(error: '搜索失败: $e');
      return [];
    }
  }

  /// 根据 URL 获取书籍（对应原项目 BookDao.getByUrl）
  Future<Book?> getBookByUrl(String bookUrl) async {
    try {
      return await appDb.bookDao.getByUrl(bookUrl);
    } catch (e) {
      state = state.copyWith(error: '获取书籍失败: $e');
      return null;
    }
  }

  /// 清除状态
  void clear() {
    state = const BookshelfState();
  }
}

/// Bookshelf Provider（对应原项目 BookshelfViewModel）
final bookshelfProvider =
    StateNotifierProvider<BookshelfViewModel, BookshelfState>((ref) {
      return BookshelfViewModel();
    });
