import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 视频页「更多」菜单：对齐上游 video_play.xml 的可移植入口
void main() {
  late String source;
  setUp(() => source = File('lib/ui/video/video_player_activity.dart').readAsStringSync());

  test('五个可移植入口都在菜单里，且复用已有文案键', () {
    for (final value in [
      'custom_button',
      'login',
      'copy_url',
      'edit_source',
      'log',
    ]) {
      expect(
        source.contains("value: '$value'"),
        isTrue,
        reason: '更多菜单缺少 $value',
      );
    }
    for (final key in ['login', 'copy_play_url', 'edit_source', 'app_log', 'action_show_menu']) {
      expect(source.contains("AppI18n.t('$key')"), isTrue, reason: '未复用 $key');
    }
  });

  test('登录/编辑源复用现成页面，日志复用 AppLogDialog', () {
    // 登录统一走 SourceLoginActivity 分派 v1/v2/WebView
    expect(source.contains('SourceLoginActivity('), isTrue);
    expect(source.contains('BookSourceEditActivity('), isTrue);
    expect(source.contains('const AppLogDialog()'), isTrue);
    expect(source.contains('bookSourceDao.getBookSource(book.origin)'), isTrue);
  });

  test('复制播放地址走剪贴板并给提示', () {
    expect(source.contains('Clipboard.setData(ClipboardData(text: url))'), isTrue);
    expect(source.contains("AppI18n.t('copied_play_url')"), isTrue);
  });

  test('定制按钮：customButton 为真才显示，点击发 clickCustomButton', () {
    // 菜单构建时一次取源，同时判断 customButton 与 hasLogin
    expect(source.contains('menuSource?.customButton ?? false'), isTrue);
    expect(source.contains('SourceCallBack.clickCustomButton'), isTrue);
    expect(source.contains('bookType: BookType.video'), isTrue);
  });

  test('结构不适用的入口没有硬塞进来', () {
    // Android ACTION_VIEW 无法跨端等价，不做伪实现
    expect(source.contains('action_view'), isFalse);
    expect(source.contains('launchUrl(externalApplication'), isFalse);
  });
}
