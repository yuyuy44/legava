import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/constants/app_log.dart';
import 'package:intl/intl.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/bookmark_dao.dart';
part 'all_bookmark_view_model.g.dart';

/// 所有书签状态
class AllBookmarkState {
  final List<Bookmark> bookmarks;
  final bool isLoading;
  final String? error;

  const AllBookmarkState({
    this.bookmarks = const [],
    this.isLoading = false,
    this.error,
  });

  AllBookmarkState copyWith({
    List<Bookmark>? bookmarks,
    bool? isLoading,
    String? error,
  }) {
    return AllBookmarkState(
      bookmarks: bookmarks ?? this.bookmarks,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
@Riverpod(keepAlive: true)
class AllBookmarkViewModel extends _$AllBookmarkViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookmarkDao get _bookmarkDao => _appDb.bookmarkDao;
  StreamSubscription<List<Bookmark>>? _bookmarkSubscription;

  @override
  AllBookmarkState build() {
    // 初始化逻辑原本在构造函数里；Notifier 在 build() 期间不允许读写 state，
    // 因此延迟到下一个 microtask 执行（时序上仍在首帧之前）
    unawaited(
      Future.microtask(() {
        _observeBookmarks();
      }),
    );

    ref.onDispose(() {
      unawaited(_bookmarkSubscription?.cancel());
    });
    return const AllBookmarkState();
  }

  /// 通过 Flow 实时监听书签数据变化（对应原项目使用 LiveData 观察数据）
  void _observeBookmarks() {
    state = state.copyWith(isLoading: true);

    _bookmarkSubscription = _bookmarkDao.flowAll().listen(
      (bookmarks) {
        state = state.copyWith(bookmarks: bookmarks, isLoading: false);
      },
      onError: (e) {
        state = state.copyWith(
          isLoading: false,
          error: I18nFmt.loadBookmarkFailedArg(e),
        );
      },
    );
  }

  /// 加载所有书签（手动刷新用）
  Future<void> loadAllBookmarks() async {
    // Flow 已自动监听，此方法保留用于手动刷新场景
    state = state.copyWith(isLoading: true);
    try {
      final bookmarks = await _bookmarkDao.all;
      state = state.copyWith(bookmarks: bookmarks, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.loadBookmarkFailedArg(e),
      );
    }
  }

  /// 删除书签
  Future<void> deleteBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.deleteBookmark(bookmark: bookmark);

      // 从列表中移除（使用 time 作为唯一标识）
      final newBookmarks = state.bookmarks
          .where((b) => b.time != bookmark.time)
          .toList();
      state = state.copyWith(bookmarks: newBookmarks);
    } catch (e) {
      // 删除书签失败（原项目无日志）
    }
  }

  /// 更新书签（对应原项目 BookmarkDialog Line 58-66）
  Future<void> updateBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.updateBookmark(bookmark);

      // 更新列表中的书签
      final newBookmarks = state.bookmarks.map((b) {
        return b.time == bookmark.time ? bookmark : b;
      }).toList();
      state = state.copyWith(bookmarks: newBookmarks);
    } catch (e) {
      rethrow;
    }
  }

  /// 导出书签为 JSON（对应原项目 exportBookmark Line 24-37）
  Future<void> exportBookmarkJson(String directoryPath) async {
    try {
      final dateFormat = DateFormat('yyMMddHHmmss');
      final fileName = 'bookmark-${dateFormat.format(DateTime.now())}.json';
      final filePath = '$directoryPath/$fileName';

      // 获取所有书签
      final bookmarks = await _bookmarkDao.all;

      // 转换为 JSON
      final jsonList = bookmarks.map((b) => b.toJson()).toList();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);

      // 写入文件
      final file = File(filePath);
      await file.writeAsString(jsonString);
    } catch (e) {
      // 对应原项目 AppLog.put("导出失败\n${it.localizedMessage}", it, true)
      AppLog().put('导出书签失败\n$e', error: e, toast: true);
      rethrow;
    }
  }

  /// 导出书签为 Markdown（对应原项目 exportBookmarkMd Line 40-65）
  Future<void> exportBookmarkMd(String directoryPath) async {
    try {
      final dateFormat = DateFormat('yyMMddHHmmss');
      final fileName = 'bookmark-${dateFormat.format(DateTime.now())}.md';
      final filePath = '$directoryPath/$fileName';

      // 获取所有书签
      final bookmarks = await _bookmarkDao.all;

      // 按书籍分组
      final buffer = StringBuffer();
      String lastName = '';
      String lastAuthor = '';

      for (final bookmark in bookmarks) {
        // 如果书籍名称或作者变化，添加书籍标题
        if (bookmark.bookName != lastName ||
            bookmark.bookAuthor != lastAuthor) {
          lastName = bookmark.bookName;
          lastAuthor = bookmark.bookAuthor;
          buffer.writeln('## ${bookmark.bookName} ${bookmark.bookAuthor}\n');
        }

        // 添加章节标题
        buffer.writeln('#### ${bookmark.chapterName}\n');

        // 添加原文
        buffer.writeln(
          '###### ${AppI18n.t("bookmark_original_text")}\n ${bookmark.bookText}\n',
        );

        // 添加摘要
        buffer.writeln(
          '###### ${AppI18n.t("bookmark_summary")}\n ${bookmark.content}\n',
        );
      }

      // 写入文件
      final file = File(filePath);
      await file.writeAsString(buffer.toString());
    } catch (e) {
      // 对应原项目 AppLog.put("导出失败\n${it.localizedMessage}", it, true)
      AppLog().put('导出书签失败\n$e', error: e, toast: true);
      rethrow;
    }
  }
}
