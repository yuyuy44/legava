/// 书单导入协调器（对应上游 BookListImportCoordinator.kt）
///
/// 负责书单 JSON 的解析/去重、并发受控导入、「导入中 / 导入失败」占位书
/// 管理、中断恢复与失败重试；跨平台不依赖 Android 后台进程。
library;

import 'dart:async';
import 'dart:convert';

import '../constants/book_type.dart';
import '../data/entities/book.dart';

import 'package:semaphore/semaphore.dart';

/// 书单条目（对应上游 BookListItem）
class BookListItem {
  final String name;
  final String author;
  final String intro;

  const BookListItem({
    required this.name,
    required this.author,
    this.intro = '',
  });

  String get key => '$name\u0000$author';

  factory BookListItem.fromJson(Map<String, dynamic> json) => BookListItem(
    name: (json['name'] ?? '').toString().trim(),
    author: (json['author'] ?? '').toString().trim(),
    intro: (json['intro'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'author': author,
    'intro': intro,
  };
}

/// 解析书单 JSON（数组格式，按 name+author 去重）
List<BookListItem> parseBookListJson(String jsonText) {
  final decoded = jsonDecode(jsonText);
  if (decoded is! List) throw const FormatException('书单不是 JSON 数组');
  final seen = <String>{};
  final items = <BookListItem>[];
  for (final raw in decoded) {
    if (raw is! Map<String, dynamic>) continue;
    final item = BookListItem.fromJson(raw);
    if (item.name.isEmpty || !seen.add(item.key)) continue;
    items.add(item);
  }
  return items;
}

/// 导出书单 JSON（对应上游 writeBookListJson，跳过导入中/失败占位书）
String writeBookListJson(Iterable<Book> books) {
  final seen = <String>{};
  final rows = <Map<String, dynamic>>[];
  for (final book in books) {
    if (book.type & (BookType.importing | BookType.importFailed) != 0) continue;
    final key = '${book.name}\u0000${book.author}';
    if (!seen.add(key)) continue;
    rows.add({
      'name': book.name,
      'author': book.author,
      'intro': book.getDisplayIntro(),
    });
  }
  return const JsonEncoder.withIndent('  ').convert(rows);
}

/// 一次书单导入会话状态
class BookListImportSession {
  final List<BookListItem> items;
  final Set<String> failedKeys = {};
  final Set<String> importingKeys = {};
  bool cancelled = false;

  BookListImportSession(this.items);

  int get successCount =>
      items.length - failedKeys.length - importingKeys.length;
  bool get isFinished => importingKeys.isEmpty && !cancelled;
}

/// 导入回调集合（由书架 ViewModel 提供真实书源/数据库能力）
class BookListImportCallbacks {
  /// 创建「导入中 / 导入失败」占位书（返回占位书 bookUrl）
  final Future<String> Function(BookListItem item, bool failed)
  createPlaceholder;

  /// 多源精确搜索并保存真实书籍；返回保存后的书籍，失败返回 null
  final Future<Book?> Function(BookListItem item) resolveAndSave;

  /// 删除占位书
  final Future<void> Function(String bookUrl) removePlaceholder;

  /// 导入完成刷新
  final Future<void> Function() onFinished;

  const BookListImportCallbacks({
    required this.createPlaceholder,
    required this.resolveAndSave,
    required this.removePlaceholder,
    required this.onFinished,
  });
}

class BookListImportCoordinator {
  BookListImportCoordinator._();

  static final instance = BookListImportCoordinator._();

  final Map<String, BookListImportSession> _sessions = {};
  final Map<String, Completer<void>> _done = {};

  BookListImportSession? sessionOf(String id) => _sessions[id];

  /// 等待会话结束（供调用方在导入完成后刷新 UI）
  Future<void> wait(String id) => _done[id]?.future ?? Future<void>.value();

  /// 取消指定会话（仅阻止尚未开始的条目）
  void cancel(String id) {
    final session = _sessions[id];
    if (session == null) return;
    session.cancelled = true;
  }

  /// 启动书单导入；返回会话 id 与初始会话
  (String, BookListImportSession) start(
    String jsonText, {
    required int groupId,
    Set<String> existingKeys = const {},
    int concurrency = 4,
    required BookListImportCallbacks callbacks,
  }) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final items = parseBookListJson(jsonText)
        .where((item) => !existingKeys.contains(item.key))
        .toList();
    final session = BookListImportSession(items);
    _sessions[id] = session;
    _done[id] = Completer<void>();
    unawaited(
      _run(
        id,
        session,
        groupId: groupId,
        concurrency: concurrency,
        callbacks: callbacks,
      ),
    );
    return (id, session);
  }

  /// 重试「导入失败」条目
  Future<void> retry(
    String id, {
    required int groupId,
    int concurrency = 4,
    required BookListImportCallbacks callbacks,
  }) async {
    final session = _sessions[id];
    if (session == null) return;
    final failed = session.items
        .where((item) => session.failedKeys.contains(item.key))
        .toList();
    session.failedKeys.clear();
    session.cancelled = false;
    final semaphore = LocalSemaphore(concurrency);
    await Future.wait(
      failed.map((item) async {
        await semaphore.acquire();
        try {
          await _importOne(item, session, callbacks);
        } finally {
          semaphore.release();
        }
      }),
    );
    await callbacks.onFinished();
    if (!(_done[id]?.isCompleted ?? true)) _done[id]?.complete();
  }

  /// 重启后把遗留在「导入中」的占位书转为「导入失败」
  Future<void> recoverInterruptedImports(
    BookListImportCallbacks callbacks, {
    Iterable<BookListItem>? interrupted,
  }) async {
    if (interrupted == null) return;
    for (final item in interrupted) {
      await callbacks.createPlaceholder(item, true);
    }
    await callbacks.onFinished();
  }

  Future<void> _run(
    String id,
    BookListImportSession session, {
    required int groupId,
    required int concurrency,
    required BookListImportCallbacks callbacks,
  }) async {
    final semaphore = LocalSemaphore(concurrency < 1 ? 1 : concurrency);
    await Future.wait(
      session.items.map((item) async {
        await semaphore.acquire();
        try {
          if (session.cancelled) return;
          await _importOne(item, session, callbacks);
        } finally {
          semaphore.release();
        }
      }),
    );
    await callbacks.onFinished();
    if (!(_done[id]?.isCompleted ?? true)) _done[id]?.complete();
  }

  Future<void> _importOne(
    BookListItem item,
    BookListImportSession session,
    BookListImportCallbacks callbacks,
  ) async {
    session.importingKeys.add(item.key);
    final placeholderUrl = await callbacks.createPlaceholder(item, false);
    try {
      final saved = await callbacks.resolveAndSave(item);
      await callbacks.removePlaceholder(placeholderUrl);
      session.importingKeys.remove(item.key);
      if (saved == null) {
        await callbacks.createPlaceholder(item, true);
        session.failedKeys.add(item.key);
      }
    } catch (_) {
      await callbacks.removePlaceholder(placeholderUrl);
      await callbacks.createPlaceholder(item, true);
      session.importingKeys.remove(item.key);
      session.failedKeys.add(item.key);
    }
  }
}
