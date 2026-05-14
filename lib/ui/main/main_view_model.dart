/// 主界面 ViewModel - 对应原 Android 项目的 MainViewModel.kt
library;

import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';

/// 主界面状态
class MainState {
  final int upBooksCount;
  final bool isLoading;
  final String? error;

  const MainState({this.upBooksCount = 0, this.isLoading = false, this.error});

  MainState copyWith({int? upBooksCount, bool? isLoading, String? error}) {
    return MainState(
      upBooksCount: upBooksCount ?? this.upBooksCount,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 主界面 ViewModel
class MainViewModel extends StateNotifier<MainState> {
  MainViewModel() : super(const MainState()) {
    _init();
  }

  /// 等待更新的书籍队列
  final List<String> _waitUpTocBooks = [];

  /// 正在更新的书籍集合
  final Set<String> _onUpTocBooks = {};

  /// 更新目录任务
  Timer? _upTocTimer;

  /// 初始化
  Future<void> _init() async {
    // 删除不在书架的书籍
    await _deleteNotShelfBook();

    // 检查默认数据
    await _checkDefaultData();
  }

  /// 删除不在书架的书籍
  Future<void> _deleteNotShelfBook() async {
    try {
      // TODO: 实现 deleteNotShelfBook
      // 对应原项目: appDb.bookDao.deleteNotShelfBook()
      print('TODO: 实现删除不在书架的书籍');
    } catch (e) {
      print('删除不在书架的书籍失败: $e');
    }
  }

  /// 检查默认数据
  Future<void> _checkDefaultData() async {
    try {
      // 检查 HTTP TTS 数据
      // TODO: 确认 HttpTTSDao 的正确方法名
      // final count = await appDb.httpTTSDao.count;
      final count = 0; // 临时硬编码
      if (count == 0) {
        // TODO: 插入默认 HTTP TTS 数据
        // 对应原项目: DefaultData.httpTTS
        print('TODO: 插入默认 HTTP TTS 数据');
      }
    } catch (e) {
      print('检查默认数据失败: $e');
    }
  }

  /// 更新线程池配置
  void upPool() {
    final threadCount = AppConfig.instance.threadCount;
    // TODO: 实现线程池更新逻辑
    print('TODO: 更新线程池配置，threadCount: $threadCount');
  }

  /// 检查书籍是否正在更新
  bool isUpdate(String bookUrl) {
    return _onUpTocBooks.contains(bookUrl);
  }

  /// 更新所有书籍目录
  Future<void> upAllBookToc() async {
    try {
      // TODO: 获取需要更新的书籍列表
      // 对应原项目: appDb.bookDao.hasUpdateBooks
      print('TODO: 获取需要更新的书籍列表');

      // addToWaitUp(books);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('更新所有书籍目录失败: $e');
    }
  }

  /// 更新指定书籍目录（对应原项目 Line 96-104: upToc）
  Future<void> upToc(List<dynamic> books) async {
    try {
      // 过滤本地书籍和不可更新的书籍（对应原项目 Line 98-100）
      final filteredBooks = books.where((book) {
        return !book.isLocal && book.canUpdate;
      }).toList();

      if (filteredBooks.isEmpty) {
        print('没有需要更新的书籍');
        return;
      }

      // 添加到等待更新队列（对应原项目 Line 101）
      addToWaitUp(filteredBooks);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('更新书籍目录失败: $e');
    }
  }

  /// 添加到等待更新队列
  void addToWaitUp(List<dynamic> books) {
    for (final book in books) {
      final bookUrl = _getBookUrl(book);
      if (!_waitUpTocBooks.contains(bookUrl) &&
          !_onUpTocBooks.contains(bookUrl)) {
        _waitUpTocBooks.add(bookUrl);
      }
    }

    // 启动更新任务
    if (_upTocTimer == null) {
      _startUpTocJob();
    }
  }

  /// 启动更新目录任务
  void _startUpTocJob() {
    upPool();
    _postUpBooksLiveData();

    // TODO: 实现并发更新逻辑
    // 原项目使用 Flow + onEachParallel 实现并发更新
    // Flutter 可以使用 isolate 或 compute

    _upTocTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_waitUpTocBooks.isEmpty) {
        timer.cancel();
        _upTocTimer = null;

        // 所有目录更新完后，开始缓存章节
        _cacheBook();
      } else {
        // 处理下一个书籍
        _processNextBook();
      }
    });
  }

  /// 处理下一本待更新的书籍
  Future<void> _processNextBook() async {
    if (_waitUpTocBooks.isEmpty) return;

    final bookUrl = _waitUpTocBooks.removeAt(0);
    _onUpTocBooks.add(bookUrl);

    // TODO: 发送事件通知 UI 更新
    // 对应原项目: postEvent(EventBus.UP_BOOKSHELF, bookUrl)

    try {
      await _updateToc(bookUrl);
    } catch (e) {
      print('更新书籍 $bookUrl 目录失败: $e');
    } finally {
      _onUpTocBooks.remove(bookUrl);
      _postUpBooksLiveData();
    }
  }

  /// 更新单本书籍目录
  Future<void> _updateToc(String bookUrl) async {
    // TODO: 实现完整的目录更新逻辑
    // 1. 获取书籍信息
    // 2. 获取书源
    // 3. 调用 WebBook.getChapterListAwait
    // 4. 同步书籍信息
    // 5. 更新数据库
    // 6. 添加预下载任务

    print('TODO: 更新书籍目录: $bookUrl');
  }

  /// 更新待更新书籍数量
  void _postUpBooksLiveData({bool reset = false}) {
    // TODO: 确认 AppConfig.showWaitUpCount 是否存在
    state = state.copyWith(
      upBooksCount: _waitUpTocBooks.length + _onUpTocBooks.length,
    );
    if (reset) {
      state = state.copyWith(upBooksCount: 0);
    }
  }

  /// 添加预下载任务
  void addDownload(dynamic source, dynamic book) {
    // TODO: 实现预下载逻辑
    // 对应原项目: CacheBook.getOrCreate(source, book).addDownload(...)
    print('TODO: 添加预下载任务');
  }

  /// 缓存书籍
  void _cacheBook() {
    if (AppConfig.instance.preDownloadNum == 0) return;

    // TODO: 实现书籍缓存逻辑
    // 对应原项目: CacheBook.startProcessJob(upTocPool)
    print('TODO: 开始缓存书籍');
  }

  /// 恢复 WebDav 备份
  Future<void> restoreWebDav(String name) async {
    try {
      // TODO: 实现 WebDav 恢复
      // 对应原项目: AppWebDav.restoreWebDav(name)
      print('TODO: 恢复 WebDav 备份: $name');
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('恢复 WebDav 备份失败: $e');
    }
  }

  /// 获取书籍 URL
  String _getBookUrl(dynamic book) {
    // TODO: 根据实际 Book 实体实现
    return book.bookUrl?.toString() ?? '';
  }
}

/// MainViewModel Provider
final mainViewModelProvider = StateNotifierProvider<MainViewModel, MainState>(
  (ref) => MainViewModel(),
);
