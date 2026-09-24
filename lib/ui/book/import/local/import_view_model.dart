import 'dart:io';
import 'package:legava/data/app_database.dart';
import 'package:legava/utils/app_i18n.dart';
import 'import_book.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_view_model.g.dart';

/// 导入书籍状态
class ImportBookState {
  final List<ImportBook> books;
  final Set<ImportBook> selectedBooks;
  final bool isLoading;
  final String? error;
  final Directory? currentDirectory;

  const ImportBookState({
    this.books = const [],
    this.selectedBooks = const {},
    this.isLoading = false,
    this.error,
    this.currentDirectory,
  });

  ImportBookState copyWith({
    List<ImportBook>? books,
    Set<ImportBook>? selectedBooks,
    bool? isLoading,
    String? error,
    Directory? currentDirectory,
  }) {
    return ImportBookState(
      books: books ?? this.books,
      selectedBooks: selectedBooks ?? this.selectedBooks,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      currentDirectory: currentDirectory ?? this.currentDirectory,
    );
  }
}

/// 导入书籍 Notifier - 对应原 Android 项目的 ImportBookViewModel
@Riverpod(keepAlive: true)
class ImportBookNotifier extends _$ImportBookNotifier {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ImportBookState build() => const ImportBookState();

  /// 加载指定目录的书籍文件
  Future<void> loadDirectory(Directory directory) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final books = <ImportBook>[];
      final entities = await directory.list().toList();

      for (final entity in entities) {
        if (entity is File) {
          // 检查是否为支持的书籍格式
          final extension = entity.path.split('.').last.toLowerCase();
          if (_isSupportedFormat(extension)) {
            final importBook = ImportBook(file: entity);

            // 检查是否已在书架上
            importBook.isOnBookShelf = await _isOnBookShelf(entity.path);

            // 在扫描阶段就把文件属性取好，避免列表首次构建时集中触发 stat
            importBook.prefetchStat();

            books.add(importBook);
          }
        } else if (entity is Directory) {
          // 添加子目录
          final importBook = ImportBook(file: File(entity.path));
          importBook.prefetchStat();
          books.add(importBook);
        }
      }

      // 排序（按名称自然排序）
      books.sort((a, b) => _naturalCompare(a.name, b.name));

      if (state.currentDirectory != directory) {
        // 切换目录时清空选择
        state = ImportBookState(
          books: books,
          selectedBooks: {},
          isLoading: false,
          currentDirectory: directory,
        );
      } else {
        state = state.copyWith(books: books, isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.tFormat('load_dir_error_arg', [e]),
      );
    }
  }

  /// 切换书籍选择状态
  void toggleSelection(ImportBook book) {
    if (book.isDir || book.isOnBookShelf) {
      return; // 目录和已在书架的书籍不可选
    }

    final newSelected = Set<ImportBook>.from(state.selectedBooks);
    if (newSelected.contains(book)) {
      newSelected.remove(book);
    } else {
      newSelected.add(book);
    }

    state = state.copyWith(selectedBooks: newSelected);
  }

  /// 全选/取消全选
  void selectAll(bool selectAll) {
    if (selectAll) {
      final newSelected = <ImportBook>{};
      for (final book in state.books) {
        if (!book.isDir && !book.isOnBookShelf) {
          newSelected.add(book);
        }
      }
      state = state.copyWith(selectedBooks: newSelected);
    } else {
      state = state.copyWith(selectedBooks: {});
    }
  }

  /// 反选
  void revertSelection() {
    final newSelected = <ImportBook>{};
    for (final book in state.books) {
      if (!book.isDir && !book.isOnBookShelf) {
        if (state.selectedBooks.contains(book)) {
          // 已选中，取消选择
        } else {
          newSelected.add(book);
        }
      }
    }
    state = state.copyWith(selectedBooks: newSelected);
  }

  /// 移除已选择的书籍
  void removeSelected() {
    final newBooks = state.books
        .where((book) => !state.selectedBooks.contains(book))
        .toList();
    state = state.copyWith(books: newBooks, selectedBooks: {});
  }

  /// 获取可选择的数量
  int get checkableCount {
    return state.books
        .where((book) => !book.isDir && !book.isOnBookShelf)
        .length;
  }

  /// 检查是否为支持的书籍格式
  bool _isSupportedFormat(String extension) {
    const supportedFormats = [
      'txt',
      'epub',
      'pdf',
      'umd',
      'mobi',
      'azw3',
      'fb2',
      'html',
      'htm',
      'xml',
      'xhtml',
      'json',
    ];
    return supportedFormats.contains(extension);
  }

  /// 检查书籍是否已在书架上
  Future<bool> _isOnBookShelf(String filePath) async {
    try {
      final fileName = filePath.split('/').last;
      final books = await _appDb.bookDao.all;
      return books.any((book) => book.name == fileName);
    } catch (e) {
      return false;
    }
  }

  /// 自然排序比较（字母数字混合排序）
  int _naturalCompare(String a, String b) {
    final regex = RegExp(r'(\d+)|(\D+)');
    final matchesA = regex.allMatches(a);
    final matchesB = regex.allMatches(b);

    for (int i = 0; i < matchesA.length && i < matchesB.length; i++) {
      final partA = matchesA.elementAt(i).group(0)!;
      final partB = matchesB.elementAt(i).group(0)!;

      // 如果都是数字，按数值比较
      if (RegExp(r'^\d+$').hasMatch(partA) &&
          RegExp(r'^\d+$').hasMatch(partB)) {
        final numA = int.parse(partA);
        final numB = int.parse(partB);
        if (numA != numB) {
          return numA.compareTo(numB);
        }
      } else {
        // 否则按字符串比较
        final result = partA.toLowerCase().compareTo(partB.toLowerCase());
        if (result != 0) {
          return result;
        }
      }
    }

    return a.length.compareTo(b.length);
  }
}


