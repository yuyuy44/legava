import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/webview/webview_history.dart';

/// WebView 历史记录（自建，替代旧插件 getCopyBackForwardList）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WebViewHistoryTracker', () {
    late WebViewHistoryTracker tracker;

    setUp(() => tracker = WebViewHistoryTracker());

    test('按访问顺序记录，当前指针指向最后一条', () {
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageStarted('https://a.com/2');
      tracker.onPageStarted('https://a.com/3');

      expect(tracker.entries.map((e) => e.url), [
        'https://a.com/1',
        'https://a.com/2',
        'https://a.com/3',
      ]);
      expect(tracker.currentIndex, 2);
      expect(tracker.isEmpty, isFalse);
    });

    test('同一地址重复回调不产生重复条目', () {
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageStarted('https://a.com/1');
      expect(tracker.entries, hasLength(1));
    });

    test('http -> https 重定向只记一条，标题回填到最终条目', () async {
      tracker.titleProvider = () async => '真正标题';
      // 订阅源首屏：started 拿到 http，finished 拿到跳转后的 https
      tracker.onPageStarted('http://a.com/news');
      tracker.onPageFinished('https://a.com/news');
      await Future<void>.delayed(Duration.zero);

      expect(tracker.entries, hasLength(1));
      expect(tracker.entries.single.url, 'https://a.com/news');
      expect(tracker.entries.single.title, '真正标题');
      expect(tracker.currentIndex, 0);
    });

    test('尾部斜杠差异也归并为同一页', () {
      tracker.onPageStarted('https://a.com/news/');
      tracker.onPageFinished('https://a.com/news');
      expect(tracker.entries, hasLength(1));
      expect(tracker.entries.single.url, 'https://a.com/news');
    });

    test('不同路径不会误归并', () {
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageStarted('https://a.com/2');
      expect(tracker.entries, hasLength(2));
    });

    test('后退后再访问新地址会截断前进历史（与浏览器一致）', () {
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageStarted('https://a.com/2');
      tracker.onPageStarted('https://a.com/3');
      // 用户点后退回到 /2，再打开 /4
      tracker.onPageFinished('https://a.com/2');
      expect(tracker.currentIndex, 1);
      tracker.onPageStarted('https://a.com/4');
      expect(tracker.entries.map((e) => e.url), [
        'https://a.com/1',
        'https://a.com/2',
        'https://a.com/4',
      ]);
      expect(tracker.currentIndex, 2);
    });

    test('onPageFinished 会把指针移到对应条目（后退/前进跳转）', () {
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageStarted('https://a.com/2');
      tracker.onPageFinished('https://a.com/1');
      expect(tracker.currentIndex, 0);
    });

    test('onPageFinished 回填标题（titleProvider）', () async {
      tracker.titleProvider = () async => '标题A';
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageFinished('https://a.com/1');
      // titleProvider 是异步的，等一个事件循环
      await Future<void>.delayed(Duration.zero);
      expect(tracker.entries.first.title, '标题A');
      expect(tracker.entries.first.displayTitle, '标题A');
    });

    test('titleProvider 抛错时不崩溃', () async {
      tracker.titleProvider = () async => throw StateError('no title');
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageFinished('https://a.com/1');
      await Future<void>.delayed(Duration.zero);
      expect(tracker.entries.first.title, '');
      expect(tracker.entries.first.displayTitle, 'https://a.com/1');
    });

    test('removeAt 删除条目后指针保持合法', () {
      tracker.onPageStarted('https://a.com/1');
      tracker.onPageStarted('https://a.com/2');
      tracker.onPageStarted('https://a.com/3');

      tracker.removeAt(1); // 删除中间
      expect(tracker.entries.map((e) => e.url), [
        'https://a.com/1',
        'https://a.com/3',
      ]);
      expect(tracker.currentIndex, 1);

      tracker.removeAt(1); // 删除当前
      expect(tracker.entries, hasLength(1));
      expect(tracker.currentIndex, 0);

      tracker.removeAt(0); // 删空
      expect(tracker.isEmpty, isTrue);
      expect(tracker.currentIndex, -1);
    });

    test('clear 清空全部', () {
      tracker.onPageStarted('https://a.com/1');
      tracker.clear();
      expect(tracker.isEmpty, isTrue);
      expect(tracker.currentIndex, -1);
    });

    test('空地址被忽略', () {
      tracker.onPageStarted('');
      tracker.onPageFinished('');
      expect(tracker.isEmpty, isTrue);
    });
  });
}
