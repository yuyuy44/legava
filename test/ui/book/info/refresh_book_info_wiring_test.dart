import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书源 java.refreshBookInfo() / java.reGetBook() 从只 post 无监听补齐
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('书籍详情页监听 refreshBookInfo 并调 refreshBook', () {
    final source = read('lib/ui/book/info/book_info_activity.dart');
    expect(source.contains('observeEvent('), isTrue);
    expect(source.contains('EventBus.refreshBookInfo'), isTrue);
    expect(source.contains('.refreshBook(book)'), isTrue);
    expect(source.contains('_refreshBookInfoSubscription?.call()'), isTrue);
  });

  test('编辑书籍信息允许作者为空', () {
    final edit = read('lib/ui/book/info/edit/book_info_edit_activity.dart');
    expect(edit.contains('please_input_author'), isFalse);
    expect(edit.contains('author: book.author'), isTrue);
  });

  test('按 sourceKey 过滤，避免别的书源脚本误刷当前页', () {
    final source = read('lib/ui/book/info/book_info_activity.dart');
    final start = source.indexOf('_refreshBookInfoSubscription = observeEvent(');
    expect(start, greaterThan(0));
    final body = source.substring(start, start + 700);
    expect(body.contains('book.origin'), isTrue);
    expect(body.contains('key != book.origin'), isTrue);
    // 空键仍需刷新（旧脚本取不到 source key）
    expect(body.contains('key.isNotEmpty &&'), isTrue);
  });

  test('首屏简介为空时也会取详情，避免发现页进入后需刷新才显示', () {
    final vm = read('lib/ui/book/info/book_info_view_model.dart');
    expect(vm.contains('book.tocUrl.isEmpty ||'), isTrue);
    expect(vm.contains("book.getDisplayIntro()?.trim().isEmpty"), isTrue);
    expect(vm.contains('var resolvedBook = book;'), isTrue);
    expect(vm.contains('resolvedBook = loaded;'), isTrue);
    expect(vm.contains('book: resolvedBook'), isTrue);
    expect(vm.contains('state = state.copyWith(bookSource: bookSource)'), isTrue);
  });

  test('简介折叠按实际排版溢出判断，useweb 不参与', () {
    final activity = read('lib/ui/book/info/book_info_activity.dart');
    expect(activity.contains('BookIntro.parse(raw).collapsible && _introHasOverflow'), isTrue);
    expect(activity.contains('class _IntroOverflowProbe'), isTrue);
    expect(activity.contains('didExceedMaxLines'), isTrue);
  });

  test('DSBridge HTML 加载完成兜底关闭 loading 遮罩', () {
    final bridge = read('lib/helpers/webview/java_bridge_web_view.dart');
    expect(bridge.contains('widget.onPageFinished?.call();'), isTrue);
  });

  test('iOS 启动时显式注册 WKWebViewPlatform，避免 PlatformView viewType 为空', () {
    final main = read('lib/main.dart');
    expect(main.contains('Platform.isIOS'), isTrue);
    expect(
      main.contains('wkwebview.WebKitWebViewPlatform.registerWith()'),
      isTrue,
    );
  });

  test('详情页监听 refreshBookToc 并调 refreshToc', () {
    final activity = read('lib/ui/book/info/book_info_activity.dart');
    expect(activity.contains('EventBus.refreshBookToc'), isTrue);
    expect(activity.contains('.refreshToc()'), isTrue);
    expect(activity.contains('_refreshTocSubscription?.call()'), isTrue);
  });

  test('目录更新后通知阅读器，换源后处理 WebFile', () {
    final vm = read('lib/ui/book/info/book_info_view_model.dart');
    expect(vm.contains('ReadBookNotifier.instance?.onChapterListUpdated'), isTrue);
    expect(vm.contains('if (newBook.isWebFile)'), isTrue);
    expect(vm.contains('await loadWebFile(newBook)'), isTrue);
  });

  test('Markdown 简介链接走统一分发', () {
    final activity = read('lib/ui/book/info/book_info_activity.dart');
    expect(activity.contains('_buildMarkdownIntro(String data, Book book'), isTrue);
    expect(activity.contains('_handleIntroLink(href, book)'), isTrue);
  });

  test('本地书刷新检查 WebDAV 远端版本', () {
    final vm = read('lib/ui/book/info/book_info_view_model.dart');
    expect(vm.contains('book.getRemoteUrl()'), isTrue);
    expect(vm.contains('AppWebDav().defaultBookWebDav'), isTrue);
    expect(vm.contains('remote.lastModify > book.lastCheckTime'), isTrue);
    expect(vm.contains('LocalBookUtils.downloadRemoteBook(book)'), isTrue);
  });

  test('删除书籍支持同时删除 WebDAV 远端文件', () {
    final vm = read('lib/ui/book/info/book_info_view_model.dart');
    final parts = read('lib/ui/book/info/book_info_activity_parts.dart');
    expect(vm.contains('bool deleteRemote = false,'), isTrue);
    expect(vm.contains('AppWebDav().deleteFile(remoteUrl)'), isTrue);
    expect(parts.contains("'delete_webdav_book_file'.getString"), isTrue);
    expect(parts.contains('deleteRemote: canDeleteRemote && deleteRemote'), isTrue);
  });

  test('上传只对已存在的远端同名书弹覆盖确认', () {
    final activity = read('lib/ui/book/info/book_info_activity.dart');
    expect(activity.contains('getRemoteBookList(webDav.rootBookUrl)'), isTrue);
    expect(activity.contains('findExactRemoteBook(remoteBooks, fileName)'), isTrue);
    expect(activity.contains('if (remoteExists)'), isTrue);
  });

  test('简介纯文本按段落首行缩进，HTML 图片支持长按预览', () {
    final activity = read('lib/ui/book/info/book_info_activity.dart');
    expect(activity.contains("RegExp(r'^(\\S)', multiLine: true)"), isTrue);
    expect(activity.contains('onLongPressImage: (url)'), isTrue);

    final htmlView = read('lib/ui/widget/html_view.dart');
    expect(htmlView.contains('void Function(String url)? onLongPressImage'), isTrue);
    expect(htmlView.contains('onLongPress: onLongPressImage == null'), isTrue);
  });

  test('桥层两个入口都 post 该事件', () {
    final bridge = read('lib/helpers/js_bridge.dart');
    expect(bridge.contains('postRefresh(EventBus.refreshBookInfo)'), isTrue);
    final stubs = read('lib/helpers/rule_context_stubs.dart');
    expect(stubs.contains('postEvent(EventBus.refreshBookInfo, sourceUrl)'), isTrue);
  });
}
