import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/ui/file/file_picker_dialog.dart';
import 'package:legava/ui/file/handle_file_contract.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/bookmark_dao.dart';
part 'bookmark_view_model.g.dart';

/// 所有书签状态
class BookmarkState {
  final List<Bookmark> bookmarkList;
  final bool isLoading;
  final String? error;

  const BookmarkState({
    this.bookmarkList = const [],
    this.isLoading = false,
    this.error,
  });

  BookmarkState copyWith({
    List<Bookmark>? bookmarkList,
    bool? isLoading,
    String? error,
  }) {
    return BookmarkState(
      bookmarkList: bookmarkList ?? this.bookmarkList,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
@Riverpod(keepAlive: true)
class BookmarkViewModel extends _$BookmarkViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookmarkDao get _bookmarkDao => _appDb.bookmarkDao;
  StreamSubscription<List<Bookmark>>? _bookmarkSubscription;

  @override
  BookmarkState build() {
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
    return const BookmarkState();
  }

  /// 通过 Flow 实时监听书签数据变化
  /// 对应原项目 appDb.bookmarkDao.flowAll().flowOn(IO).collect { adapter.setItems(it) }
  void _observeBookmarks() {
    state = state.copyWith(isLoading: true);

    _bookmarkSubscription = _bookmarkDao.flowAll().listen(
      (bookmarks) {
        state = state.copyWith(bookmarkList: bookmarks, isLoading: false);
      },
      onError: (e) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.tFormat('load_bookmark_failed_arg', [e]),
        );
      },
    );
  }

  /// 加载所有书签（手动刷新用）
  Future<void> loadAllBookmarks() async {
    state = state.copyWith(isLoading: true);
    try {
      final bookmarkList = await _bookmarkDao.all;
      state = state.copyWith(bookmarkList: bookmarkList, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.tFormat('load_failed_arg', [e]),
      );
    }
  }

  /// 删除书签
  Future<void> deleteBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.deleteBookmark(bookmark: bookmark);

      // 从列表中移除
      state = state.copyWith(
        bookmarkList: state.bookmarkList
            .where((b) => b.time != bookmark.time)
            .toList(),
      );
    } catch (e) {
      rethrow;
    }
  }

  /// 更新书签内容
  Future<void> updateBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.updateBookmark(bookmark);

      // 更新列表中的书签
      final updatedList = state.bookmarkList.map((b) {
        return b.time == bookmark.time ? bookmark : b;
      }).toList();

      state = state.copyWith(bookmarkList: updatedList);
    } catch (e) {
      rethrow;
    }
  }

  /// 导出书签为 JSON（对应原项目 exportBookmark）
  Future<void> exportBookmarks(BuildContext context) async {
    if (state.bookmarkList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_bookmark_to_export'.getString(context))),
      );
      return;
    }

    try {
      // 使用 file_picker 选择保存位置（对应原项目 Line 95-103）
      final directory = await _pickDirectory(context);
      if (directory == null || !context.mounted) return;

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'bookmark-$timestamp.json';
      final file = File('${directory.path}/$fileName');

      // 转换为 JSON
      final jsonList = state.bookmarkList.map((b) => b.toJson()).toList();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);

      await file.writeAsString(jsonString);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('exported_to_arg', [file.path])),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
      );
    }
  }

  /// 导出书签为 Markdown（对应原项目 exportBookmarkMd）
  Future<void> exportBookmarksMd(BuildContext context) async {
    if (state.bookmarkList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_bookmark_to_export'.getString(context))),
      );
      return;
    }

    try {
      // 使用 file_picker 选择保存位置（对应原项目 Line 127-135）
      final directory = await _pickDirectory(context);
      if (directory == null || !context.mounted) return;

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'bookmark-$timestamp.md';
      final file = File('${directory.path}/$fileName');

      final buffer = StringBuffer();
      String lastName = '';
      String lastAuthor = '';

      for (final bookmark in state.bookmarkList) {
        // 如果书籍名称或作者变化，添加书籍标题
        if (bookmark.bookName != lastName ||
            bookmark.bookAuthor != lastAuthor) {
          lastName = bookmark.bookName;
          lastAuthor = bookmark.bookAuthor;
          buffer.writeln('## ${bookmark.bookName} ${bookmark.bookAuthor}\n');
        }

        buffer.writeln('#### ${bookmark.chapterName}\n');
        buffer.writeln(
          '###### ${AppI18n.t("bookmark_original_text")}\n ${bookmark.bookText}\n',
        );
        buffer.writeln(
          '###### ${AppI18n.t("bookmark_summary")}\n ${bookmark.content}\n',
        );
      }

      await file.writeAsString(buffer.toString());

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('exported_to_arg', [file.path])),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
      );
    }
  }

  /// 选择目录（对应原项目 Line 95-103）
  Future<Directory?> _pickDirectory(BuildContext context) async {
    // 显示文件选择器
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        title: 'select_export_dir'.getString(context),
        callback: _BookmarkFilePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result == null || result.isEmpty) return null;
    return Directory(result);
  }
}

/// 文件选择器回调实现（对应 FilePickerCallbackImpl）
class _BookmarkFilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _BookmarkFilePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
