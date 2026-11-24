import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 视频页退出加书架 + 其它播放器打开（对齐上游 finish / menu_open_other）
void main() {
  late String source;
  setUp(
    () =>
        source = File('lib/ui/video/video_player_activity.dart')
            .readAsStringSync(),
  );

  test('其它播放器打开：Android ACTION_VIEW / iOS 分享面板 / 桌面 external', () {
    expect(source.contains("value: 'open_other'"), isTrue);
    expect(source.contains("AndroidIntent("), isTrue);
    expect(source.contains("action: 'android.intent.action.VIEW'"), isTrue);
    expect(source.contains("type: 'video/*'"), isTrue);
    expect(
      source.contains('SharePlus.instance.share(ShareParams(uri: uri))'),
      isTrue,
    );
    expect(source.contains('LaunchMode.externalApplication'), isTrue);
  });

  test('外部打开使用网络 URL（与上游 VideoPlay.videoUrl 一致）', () {
    expect(
      source.contains('final url = _resolvedPlayUrl ?? _chapter?.url'),
      isTrue,
    );
    expect(source.contains("AppI18n.t('no_play_url')"), isTrue);
  });

  test('退出加书架：三分支与上游一致', () {
    expect(source.contains('if (!entered) unawaited(_handleExit())'), isTrue);
    expect(source.contains('widget.inBookshelf'), isTrue);
    expect(source.contains('AppConfig.instance.showAddToShelfAlert'), isTrue);
    // 取消/不加入 → 移出书架；加入 → 清 notShelf 标记
    expect(source.contains('removeType([BookType.notShelf])'), isTrue);
    expect(source.contains('appDb.bookDao.deleteBook(book: book)'), isTrue);
    expect(source.contains('SourceCallBack.endRead'), isTrue);
  });

  test('无播放源失败页保留返回/重试按钮且返回键可退出', () {
    expect(source.contains("onPressed: _requestExit"), isTrue);
    expect(source.contains("onPressed: _retryAfterError"), isTrue);
    expect(source.contains("AppI18n.t('back')"), isTrue);
    expect(source.contains("AppI18n.t('retry')"), isTrue);
    expect(
      source.contains('canPop: !_isFullscreen && (!_pipSupported || unplayable)'),
      isTrue,
    );
    expect(source.contains('MediaButtonReceiver.onVideoStop = _requestExit'), isTrue);
  });

  test('退出确认框复用已有 8 语言文案', () {
    for (final key in [
      'add_to_bookshelf',
      'check_add_bookshelf',
      'not_add',
      'add',
    ]) {
      final camel =
          key.split('_').first +
          key
              .split('_')
              .skip(1)
              .map(
                (part) => part.isEmpty
                    ? ''
                    : part[0].toUpperCase() + part.substring(1),
              )
              .join();
      expect(
        source.contains("'$key'") || source.contains('I18nFmt.$camel('),
        isTrue,
        reason: '缺 $key（t / I18nFmt 均可）',
      );
      for (final lang in [
        'zh',
        'en',
        'zh_TW',
        'zh_HK',
        'ja',
        'pt',
        'es',
        'vi',
      ]) {
        expect(
          File('assets/i18n/$lang.json').readAsStringSync().contains('"$key"'),
          isTrue,
          reason: '$lang 缺 $key',
        );
      }
    }
  });
}
