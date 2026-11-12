import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 20 个书源事件常量的消费点覆盖护栏
///
/// 分发器定义了常量不等于真的有人调用；这里逐个检查 UI/ViewModel 侧
/// 是否出现 `SourceCallBack.<常量名>`，防止「框架齐、接线漏」。
void main() {
  const consumers = [
    'lib/ui/book/info/book_info_activity.dart',
    'lib/ui/book/audio/audio_play_activity.dart',
    'lib/ui/book/read/read_book_activity.dart',
    'lib/ui/book/read/read_book_activity_parts.dart',
    'lib/ui/book/read/read_menu.dart',
    'lib/ui/video/video_player_activity.dart',
    'lib/ui/main/main_view_model.dart',
    'lib/view_models/read_book.dart',
    'lib/view_models/audio_play.dart',
    'lib/data/repository/book_repository.dart',
    'lib/helpers/source/source_call_back.dart',
  ];

  const events = [
    // 点击类
    'clickAuthor',
    'longClickAuthor',
    'clickBookName',
    'longClickBookName',
    'clickCustomButton',
    'longClickCustomButton',
    'clickShareBook',
    'clickClearCache',
    'clickCopyBookUrl',
    'clickCopyTocUrl',
    'clickCopyPlayUrl',
    'clickBookLabel',
    'longClickBookLabel',
    // 书籍生命周期
    'addBookShelf',
    'delBookShelf',
    'saveRead',
    'startRead',
    'endRead',
    // 书源级
    'startShelfRefresh',
    'endShelfRefresh',
  ];

  test('20 个事件常量都在消费侧被引用', () {
    // 定义处不算消费，去掉分发器文件后再查
    final consumerText = consumers
        .where((p) => !p.endsWith('source_call_back.dart'))
        .map((p) => File(p).readAsStringSync())
        .join('\n');
    final missing = <String>[];
    for (final event in events) {
      if (!consumerText.contains('SourceCallBack.$event')) {
        missing.add(event);
      }
    }
    expect(
      missing,
      isEmpty,
      reason: '以下事件只有常量定义、没有调用点：\n${missing.join('\n')}',
    );
    expect(events.length, 20);
  });

  test('LabelsBar 提供可选的点击/长按回调', () {
    final source = File('lib/ui/widget/labels_bar.dart').readAsStringSync();
    expect(source.contains('onLabelTap'), isTrue);
    expect(source.contains('onLabelLongPress'), isTrue);
    expect(source.contains('GestureDetector('), isTrue);
    // 默认 null，不影响其它纯展示场景
    expect(source.contains('this.onLabelTap,'), isTrue);
  });

  test('阅读菜单自定义按钮支持点击与长按', () {
    final menu = File('lib/ui/book/read/read_menu.dart').readAsStringSync();
    expect(menu.contains('hasCustomButton'), isTrue);
    expect(menu.contains('onCustomButtonLongPress'), isTrue);
    expect(menu.contains("'custom_button'.getString(context)"), isTrue);

    final parts = File(
      'lib/ui/book/read/read_book_activity_parts.dart',
    ).readAsStringSync();
    expect(parts.contains('menu.bookSource?.customButton'), isTrue);
    expect(parts.contains('state._onReadMenuCustomButton(true)'), isTrue);
  });

  test('书架刷新 start/end 在目录更新任务的边界', () {
    final source = File(
      'lib/ui/main/main_view_model.dart',
    ).readAsStringSync();
    expect(source.contains('SourceCallBack.startShelfRefresh'), isTrue);
    expect(source.contains('SourceCallBack.endShelfRefresh'), isTrue);
    expect(source.contains('_shelfRefreshNotified'), isTrue);
    // 只在整轮结束（队列空）时发 end
    expect(source.contains('if (_waitUpTocBooks.isNotEmpty)'), isTrue);

    final callback = File(
      'lib/helpers/source/source_call_back.dart',
    ).readAsStringSync();
    expect(callback.contains('notifyShelfRefresh('), isTrue);
    expect(callback.contains('callBackSource(event, source)'), isTrue);
  });

  test('视频页与音频页的生命周期事件', () {
    final video = File(
      'lib/ui/video/video_player_activity.dart',
    ).readAsStringSync();
    expect(video.contains('SourceCallBack.startRead'), isTrue);
    expect(video.contains('SourceCallBack.saveRead'), isTrue);
    expect(video.contains('_notifyVideoEvent('), isTrue);

    final audio = File(
      'lib/ui/book/audio/audio_play_activity.dart',
    ).readAsStringSync();
    expect(audio.contains('SourceCallBack.clickCopyPlayUrl'), isTrue);
    expect(audio.contains('_handleCopyPlayUrl('), isTrue);
  });

  test('分发器里常量名与消费侧拼写一致', () {
    final source = File(
      'lib/helpers/source/source_call_back.dart',
    ).readAsStringSync();
    for (final event in events) {
      expect(
        source.contains("static const String $event = '$event'"),
        isTrue,
        reason: '$event 常量定义缺失或值不匹配',
      );
    }
  });
}
