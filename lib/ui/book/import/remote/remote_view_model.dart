import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/app_webdav.dart'; // AppWebDav
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/models/remote/remote_book.dart';
import 'package:legava/models/remote/remote_book_webdav.dart';
import 'package:legava/utils/alphanum_comparator.dart'; // AlphanumComparator
import 'package:legava/utils/app_i18n.dart';

import 'package:legava/view_models/local_book.dart'; // LocalBookUtils
import 'remote_book_sort.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'remote_view_model.g.dart';

/// 远程书籍状态
class RemoteBookState {
  final List<RemoteBook> books;
  final Set<RemoteBook> selectedBooks;
  final bool isLoading;
  final String? error;
  final String? currentPath;
  final RemoteBookSort sortKey;
  final bool sortAscending;

  const RemoteBookState({
    this.books = const [],
    this.selectedBooks = const {},
    this.isLoading = false,
    this.error,
    this.currentPath,
    this.sortKey = RemoteBookSort.defaultSort,
    this.sortAscending = false,
  });

  RemoteBookState copyWith({
    List<RemoteBook>? books,
    Set<RemoteBook>? selectedBooks,
    bool? isLoading,
    String? error,
    String? currentPath,
    RemoteBookSort? sortKey,
    bool? sortAscending,
  }) {
    return RemoteBookState(
      books: books ?? this.books,
      selectedBooks: selectedBooks ?? this.selectedBooks,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      currentPath: currentPath ?? this.currentPath,
      sortKey: sortKey ?? this.sortKey,
      sortAscending: sortAscending ?? this.sortAscending,
    );
  }
}

/// 远程书籍 Notifier - 对应原 Android 项目的 RemoteBookViewModel
@Riverpod(keepAlive: true)
class RemoteBookNotifier extends _$RemoteBookNotifier {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  RemoteBookWebDav? _remoteBookWebDav;
  bool isDefaultWebdav = false;

  /// 未过滤的完整书籍列表（对应原项目 dataFlow 的原始数据）
  List<RemoteBook> _allBooks = [];

  /// 当前搜索关键词（对应原项目 onSearchTextChange 的 newText）
  String _searchKey = '';

  @override

  RemoteBookState build() => const RemoteBookState();

  /// 初始化 WebDAV 配置（对应原项目 initData）
  Future<void> initData() async {
    // 先整体重置：本 Notifier 是 keepAlive，state 会跨页面留存
    //（books / selectedBooks / currentPath），再次进入远程导入页
    // 会先显示上一次的书籍列表与选中项。
    state = const RemoteBookState();

    try {
      // 获取配置的服务器 ID（对应原项目 Line 57-71）
      final serverId = AppConfig().remoteServerId;
      if (serverId != null) {
        final server = await _appDb.serverDao.get(serverId);
        if (server != null) {
          // 获取 WebDAV 配置（对应原项目 Line 62-67）
          final webDavConfig = server.getWebDavConfig();
          if (webDavConfig != null) {
            _remoteBookWebDav = RemoteBookWebDav(
              rootBookUrl: webDavConfig.url,
              authorization: WebDavAuthorization(
                username: webDavConfig.username,
                password: webDavConfig.password,
              ),
              serverID: serverId,
            );
            isDefaultWebdav = false;
            return;
          }
        }
      }

      // 使用默认 WebDAV（对应原项目 Line 73-80）
      // 从 AppConfig 获取配置并初始化 AppWebDav
      final appConfig = AppConfig.instance;
      final webDavUrl = appConfig.webDavUrl;
      final account = appConfig.webDavAccount;
      final password = appConfig.webDavPassword;

      if (account == null ||
          account.isEmpty ||
          password == null ||
          password.isEmpty) {
        throw Exception('请先配置 WebDAV 服务器');
      }

      // 初始化 AppWebDav
      await AppWebDav().init(
        url: webDavUrl,
        username: account,
        password: password,
      );

      // 获取默认书籍 WebDAV 管理器
      _remoteBookWebDav = AppWebDav().defaultBookWebDav;
      if (_remoteBookWebDav == null) {
        throw Exception('WebDAV 初始化失败');
      }

      isDefaultWebdav = true;
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('webdav_init_error_arg', [e]),
      );
      rethrow;
    }
  }

  /// 加载远程书籍列表（对应原项目 loadRemoteBookList）
  Future<void> loadRemoteBookList(String? path) async {
    if (_remoteBookWebDav == null) {
      state = state.copyWith(error: AppI18n.t('webdav_not_configured'));
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // 调用 RemoteBookWebDav.getRemoteBookList（对应原项目 Line 98-101）
      final bookWebDav = _remoteBookWebDav!;
      final url = path ?? bookWebDav.rootBookUrl;
      final bookList = await bookWebDav.getRemoteBookList(url);

      // 保存未过滤的完整列表
      _allBooks = List<RemoteBook>.from(bookList);
      _searchKey = '';

      state = state.copyWith(
        books: _sortBooks(bookList),
        currentPath: path,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('webdav_get_books_error_arg', [e]),
        isLoading: false,
      );
    }
  }

  /// 添加到书架（对应原项目 addToBookshelf）
  Future<void> addToBookshelf(Set<RemoteBook> remoteBooks) async {
    if (_remoteBookWebDav == null) {
      state = state.copyWith(error: AppI18n.t('webdav_not_configured'));
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final bookWebDav = _remoteBookWebDav!;

      for (final remoteBook in remoteBooks) {
        // 下载远程书籍（对应原项目 Line 130-131）
        final downloadBookUri = await bookWebDav.downloadRemoteBook(remoteBook);

        // 导入本地文件（对应原项目 Line 133-141）
        // 使用 LocalBookUtils.importFile 静态方法
        try {
          await LocalBookUtils.importFile(downloadBookUri);
          remoteBook.isOnBookShelf = true;
        } catch (e) {
          AppLog().put('导入远程书籍失败: ${remoteBook.filename}', error: e);
          remoteBook.isOnBookShelf = false;
        }
      }

      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('import_error_arg', [e]),
        isLoading: false,
      );
      rethrow;
    }
  }

  /// 更新过滤（对应原项目 updateCallBackFlow，由 onSearchTextChange 触发）
  void updateFilter(String? filterKey) {
    _searchKey = filterKey ?? '';
    if (_searchKey.isEmpty) {
      // 清除过滤，恢复完整列表
      state = state.copyWith(books: _sortBooks(_allBooks));
    } else {
      // 从完整列表中过滤书籍
      final filteredBooks = _allBooks
          .where((book) => book.filename.contains(_searchKey))
          .toList();
      state = state.copyWith(books: _sortBooks(filteredBooks));
    }
  }

  /// 切换选择状态
  void toggleSelection(RemoteBook book) {
    final newSelected = Set<RemoteBook>.from(state.selectedBooks);
    if (newSelected.contains(book)) {
      newSelected.remove(book);
    } else {
      newSelected.add(book);
    }
    state = state.copyWith(selectedBooks: newSelected);
  }

  /// 全选/取消全选
  void toggleSelectAll() {
    if (state.selectedBooks.length == state.books.length) {
      state = state.copyWith(selectedBooks: {});
    } else {
      state = state.copyWith(selectedBooks: Set.from(state.books));
    }
  }

  /// 设置排序方式
  void setSortKey(RemoteBookSort sortKey) {
    state = state.copyWith(sortKey: sortKey, books: _sortBooks(state.books));
  }

  /// 切换排序方向
  void toggleSortAscending() {
    state = state.copyWith(
      sortAscending: !state.sortAscending,
      books: _sortBooks(state.books),
    );
  }

  /// 排序书籍列表
  List<RemoteBook> _sortBooks(List<RemoteBook> books) {
    final sorted = List<RemoteBook>.from(books);

    if (state.sortAscending) {
      switch (state.sortKey) {
        case RemoteBookSort.name:
          sorted.sort((a, b) {
            // 目录优先，然后按名称排序
            final dirCompare = a.isDir == b.isDir ? 0 : (a.isDir ? -1 : 1);
            if (dirCompare != 0) return -dirCompare;
            return _alphanumCompare(a.filename, b.filename);
          });
          break;
        default:
          sorted.sort((a, b) {
            // 目录优先，然后按修改时间排序
            final dirCompare = a.isDir == b.isDir ? 0 : (a.isDir ? -1 : 1);
            if (dirCompare != 0) return -dirCompare;
            return a.lastModify.compareTo(b.lastModify);
          });
      }
    } else {
      switch (state.sortKey) {
        case RemoteBookSort.name:
          sorted.sort((a, b) {
            final dirCompare = b.isDir == a.isDir ? 0 : (b.isDir ? -1 : 1);
            if (dirCompare != 0) return dirCompare;
            return -_alphanumCompare(a.filename, b.filename);
          });
          break;
        default:
          sorted.sort((a, b) {
            final dirCompare = b.isDir == a.isDir ? 0 : (b.isDir ? -1 : 1);
            if (dirCompare != 0) return dirCompare;
            return b.lastModify.compareTo(a.lastModify);
          });
      }
    }

    return sorted;
  }

  /// 字母数字自然排序比较（对应原项目 AlphanumComparator.compare）
  int _alphanumCompare(String a, String b) {
    return AlphanumComparator.compare(a, b);
  }
}


