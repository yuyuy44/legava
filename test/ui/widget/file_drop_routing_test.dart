// 拖入分流回归：书架=书籍导入/其余走分享窗口，文件管理器=直接保存，
// 其它页面=分享窗口。同时锁住闪退修复（onDrop 内不冒泡异常）。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('书架拖入：书籍导入，非书籍走接收分享窗口', () {
    final drop = read('lib/ui/widget/book_file_drop_target.dart');
    expect(drop.contains('onNonBookFiles'), isTrue);
    expect(drop.contains('isSupportedBookFile(item.name)'), isTrue);

    final main = read('lib/ui/main/main_activity.dart');
    expect(main.contains('onNonBookFiles: _handleNonBookDrop'), isTrue);
    expect(main.contains("path: '/sharedFiles'"), isTrue);
  });

  test('书架拖入异常不冒泡到 onDrop，且 stopListening 必定恢复', () {
    final src = read('lib/ui/widget/book_file_drop_target.dart');
    final start = src.indexOf('Future<void> _importDropped(');
    final body = src.substring(start, start + 2200);
    expect(body.contains('try {'), isTrue);
    expect(body.contains('finally {'), isTrue);
    expect(body.contains('notifier.startListening();'), isTrue);
    // 刷新/回调的异常也不能冒泡
    expect(body.contains("AppLog().put('拖入后刷新书架失败'"), isTrue);
  });

  test('文件管理器拖入：直接保存到当前目录并刷新', () {
    final src = read('lib/ui/file/file_manage_activity.dart');
    expect(src.contains('onDrop: _handleDrop'), isTrue);
    final start = src.indexOf('Future<void> _handleDrop(');
    final body = src.substring(start, start + 1400);
    expect(body.contains('item.saveTo(target.path)'), isTrue);
    expect(body.contains('upLastDir()'), isTrue);
  });

  test('其它页面拖入：统一走接收分享窗口', () {
    final src = read('lib/ui/main/main_activity.dart');
    expect(src.contains('SharedFileDropTarget(child: ExplorePage())'), isTrue);
    expect(src.contains('SharedFileDropTarget(child: RssPage())'), isTrue);
    expect(src.contains('SharedFileDropTarget(child: MyPage())'), isTrue);

    final widget = read('lib/ui/widget/shared_file_drop_target.dart');
    expect(widget.contains("path: '/sharedFiles'"), isTrue);
    expect(widget.contains('item.saveTo(target.path)'), isTrue);
  });
}
