import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/webview/webview_utils.dart';
import 'package:webview_all/webview_all.dart';

/// `webview_all` 迁移后新增的公共工具（纯逻辑部分）
void main() {
  group('isLikelyDownloadUrl', () {
    test('常见下载扩展名', () {
      expect(isLikelyDownloadUrl('https://a.com/book.zip'), isTrue);
      expect(isLikelyDownloadUrl('https://a.com/a.EPUB'), isTrue);
      expect(isLikelyDownloadUrl('https://a.com/v.mp4?x=1'), isTrue);
      expect(isLikelyDownloadUrl('https://a.com/x.apk'), isTrue);
    });

    test('blob/data 协议视为下载', () {
      expect(isLikelyDownloadUrl('blob:https://a.com/uuid'), isTrue);
      expect(isLikelyDownloadUrl('data:text/plain,abc'), isTrue);
    });

    test('普通网页不算下载', () {
      expect(isLikelyDownloadUrl('https://a.com/chapter/1'), isFalse);
      expect(isLikelyDownloadUrl('https://a.com/index.html'), isFalse);
      expect(isLikelyDownloadUrl(''), isFalse);
    });
  });

  group('shouldHandleNavigationRequest', () {
    test('只处理主框架导航', () {
      expect(
        shouldHandleNavigationRequest(
          const NavigationRequest(url: 'https://a.com/', isMainFrame: true),
        ),
        isTrue,
      );
      expect(
        shouldHandleNavigationRequest(
          const NavigationRequest(
            url: 'https://ads.example/frame',
            isMainFrame: false,
          ),
        ),
        isFalse,
      );
    });
  });

  group('injectCss', () {
    test('插入到 head 之后', () {
      final out = injectCss(
        '<html><head><title>t</title></head></html>',
        'a{}',
      );
      expect(
        out,
        '<html><head><style>a{}</style><title>t</title></head></html>',
      );
    });

    test('大写 HEAD 与无 head 兜底', () {
      expect(
        injectCss('<HTML><HEAD></HEAD></HTML>', 'a{}'),
        '<HTML><HEAD><style>a{}</style></HEAD></HTML>',
      );
      expect(
        injectCss('<div>x</div>', 'a{}'),
        '<style>a{}</style><div>x</div>',
      );
    });

    test('空内容不处理', () {
      expect(injectCss('', 'a{}'), '');
      expect(injectCss('<div/>', ''), '<div/>');
    });
  });

  group('PageLoadWaiter', () {
    test('complete 后返回 true', () async {
      final waiter = PageLoadWaiter(timeout: const Duration(seconds: 5));
      waiter.complete();
      expect(await waiter.future, isTrue);
      waiter.dispose();
    });

    test('fail / dispose 返回 false', () async {
      final w1 = PageLoadWaiter(timeout: const Duration(seconds: 5));
      w1.fail();
      expect(await w1.future, isFalse);

      final w2 = PageLoadWaiter(timeout: const Duration(seconds: 5));
      w2.dispose();
      expect(await w2.future, isFalse);
    });

    test('超时返回 false', () async {
      final waiter = PageLoadWaiter(timeout: const Duration(milliseconds: 20));
      expect(await waiter.future, isFalse);
    });
  });

  test('夜间 CSS 不对整页或图片做反色', () {
    expect(darkModeCss, isNot(contains('invert(')));
    expect(darkModeCss, contains('color-scheme: dark'));
    expect(darkModeCss, contains('#121212'));
  });
}
