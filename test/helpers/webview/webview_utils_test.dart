import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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

  test('夜间 CSS 保留图片反相', () {
    expect(darkModeCss, contains('invert(1)'));
    expect(darkModeCss, contains('img'));
  });

  group('WebViewFocusGuard', () {
    testWidgets('Windows 上自动聚焦子树里的第一个可聚焦节点', (tester) async {
      final node = FocusNode(debugLabel: 'fake webview');
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WebViewFocusGuard(
              child: Focus(
                focusNode: node,
                child: const SizedBox(width: 200, height: 200),
              ),
            ),
          ),
        ),
      );

      // 轮询间隔 100ms；surface attach 后第一轮即可聚焦。
      await tester.pump(const Duration(milliseconds: 150));

      expect(node.hasFocus, isTrue);
    }, skip: !Platform.isWindows);

    testWidgets('鼠标移入时补回被工具栏拿走的焦点', (tester) async {
      final node = FocusNode(debugLabel: 'fake webview');
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WebViewFocusGuard(
              child: Focus(
                focusNode: node,
                child: const SizedBox(
                  key: ValueKey('webview-area'),
                  width: 200,
                  height: 200,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(node.hasFocus, isTrue);

      node.unfocus();
      await tester.pump();
      expect(node.hasFocus, isFalse);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(500, 500));
      addTearDown(gesture.removePointer);
      await gesture.moveTo(
        tester.getCenter(find.byKey(const ValueKey('webview-area'))),
      );
      await tester.pump();

      expect(node.hasFocus, isTrue);
    }, skip: !Platform.isWindows);

    testWidgets('页面在鼠标下方出现时补发 hover，同步原生点击坐标', (tester) async {
      final hovers = <Offset>[];

      Widget build({required bool showGuard}) {
        final child = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerHover: (event) => hovers.add(event.localPosition),
          child: const SizedBox(
            key: ValueKey('webview-area'),
            width: 200,
            height: 200,
          ),
        );
        return MaterialApp(
          home: Scaffold(
            body: Center(
              child: showGuard ? WebViewFocusGuard(child: child) : child,
            ),
          ),
        );
      }

      await tester.pumpWidget(build(showGuard: false));

      // 鼠标先停在 WebView 将要出现的位置，之后不再移动。
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(
        location: tester.getCenter(find.byKey(const ValueKey('webview-area'))),
      );
      addTearDown(gesture.removePointer);
      await tester.pump();

      // WebView 在静止的鼠标下方出现：MouseTracker 只会触发 onEnter，
      // 不会产生真实的 hover 事件，必须由守卫补发一次。
      await tester.pumpWidget(build(showGuard: true));
      await tester.pump();
      await tester.pump();

      expect(hovers, isNotEmpty);
      expect(hovers.last, const Offset(100, 100));
    }, skip: !Platform.isWindows);

    testWidgets('按住鼠标时不补发 hover，抬起后再补', (tester) async {
      final hovers = <Offset>[];
      final node = FocusNode(debugLabel: 'fake webview');
      addTearDown(node.dispose);
      final refocus = ValueNotifier<int>(0);
      addTearDown(refocus.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: WebViewFocusGuard(
                refocus: refocus,
                child: Focus(
                  focusNode: node,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerHover: (event) => hovers.add(event.localPosition),
                    child: const SizedBox(
                      key: ValueKey('press-area'),
                      width: 200,
                      height: 200,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(
        location: tester.getCenter(find.byKey(const ValueKey('press-area'))),
      );
      addTearDown(gesture.removePointer);
      await tester.pump();
      await tester.pump();

      final baseline = hovers.length;
      expect(baseline, greaterThan(0));

      // 按下后（例如页面加载完成触发 refocus）不能再补发 hover，
      // 否则 down/up 之间插入移动会把点击取消。
      await gesture.down(
        tester.getCenter(find.byKey(const ValueKey('press-area'))),
      );
      await tester.pump();
      refocus.value++;
      await tester.pump();
      await tester.pump();
      expect(hovers.length, baseline, reason: '按住鼠标时不应补发 hover');

      // 抬起后补一次，保证下一次按下前原生坐标最新。
      await gesture.up();
      await tester.pump();
      await tester.pump();
      expect(hovers.length, greaterThan(baseline), reason: '抬起后应补发 hover');
    }, skip: !Platform.isWindows);

    testWidgets('refocus 通知后重新请求焦点', (tester) async {
      final node = FocusNode(debugLabel: 'fake webview');
      final trigger = ValueNotifier<int>(0);
      addTearDown(node.dispose);
      addTearDown(trigger.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WebViewFocusGuard(
              refocus: trigger,
              child: Focus(
                focusNode: node,
                child: const SizedBox(width: 200, height: 200),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(node.hasFocus, isTrue);

      node.unfocus();
      await tester.pump();
      expect(node.hasFocus, isFalse);

      trigger.value++;
      await tester.pump();
      expect(node.hasFocus, isTrue);
    }, skip: !Platform.isWindows);
  });
}
