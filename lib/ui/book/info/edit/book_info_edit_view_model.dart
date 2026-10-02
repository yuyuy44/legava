import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'book_info_edit_view_model.g.dart';

/// 书籍编辑状态
class BookInfoEditState {
  final Book? book;
  final bool isLoading;
  final String? error;

  const BookInfoEditState({this.book, this.isLoading = false, this.error});

  BookInfoEditState copyWith({Book? book, bool? isLoading, String? error}) {
    return BookInfoEditState(
      book: book ?? this.book,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

/// 书籍编辑 Notifier - 对应原 Android 项目的 BookInfoEditViewModel
@Riverpod(keepAlive: true)
class BookInfoEditViewModel extends _$BookInfoEditViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  BookInfoEditState build() => const BookInfoEditState();

  /// 加载书籍信息
  Future<void> loadBook(String bookUrl) async {
    state = state.copyWith(isLoading: true);

    try {
      final book = await _appDb.bookDao.getBook(bookUrl);

      if (book != null) {
        state = state.copyWith(book: book, isLoading: false);
      } else {
        state = state.copyWith(
          error: AppI18n.t('book_not_found'),
          isLoading: false,
        );
      }
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('load_book_failed', [e]),
        isLoading: false,
      );
    }
  }

  /// 保存书籍信息
  Future<void> saveBook(Book book) async {
    state = state.copyWith(isLoading: true);

    try {
      // 通知 ReadBook 书籍信息已更新（对应原项目 Line 48-51）
      // 注意：由于这是 StateNotifier，无法直接访问 ref
      // 正确的做法是在 Activity 层调用 saveBook 后更新 ReadBook：
      // final book = await ref.read(bookInfoEditViewModelProvider.notifier).saveBook(updatedBook);
      // if (ref.read(readBookProvider).book?.bookUrl == book.bookUrl) {
      //   ref.read(readBookProvider.notifier).state = ref.read(readBookProvider.notifier).state.copyWith(book: book);
      // }

      // 更新数据库
      await _appDb.bookDao.updateBook(book: book);

      state = state.copyWith(book: book, isLoading: false);
    } catch (e) {
      // SQLiteConstraintException: 存在相同书名作者书籍
      final errorMessage = e.toString().contains('constraint')
          ? AppI18n.tFormat('book_info_save_failed_duplicate_arg', [e])
          : AppI18n.tFormat('book_info_save_failed_arg', [e]);

      state = state.copyWith(error: errorMessage, isLoading: false);
      rethrow;
    }
  }
}
