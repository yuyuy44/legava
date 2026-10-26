import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/read/page/provider/text_page_factory.dart';

/// 相邻章预取阈值
///
/// 上游 `ReadBook.loadOrUpContent` 只在打开书籍/切章时预取前后各一章；
/// 本端额外在「翻到末页前两页」时补一次，避免长章节读到末尾时
/// 相邻章已被回收，翻页动画滑入「加载数据中…」提示页。
void main() {
  group('shouldPreloadNextChapter', () {
    test('末页及其前一页触发预取', () {
      expect(shouldPreloadNextChapter(9, 10), isTrue); // 末页
      expect(shouldPreloadNextChapter(8, 10), isTrue); // 倒数第二页
    });

    test('远离末页不触发（避免频繁加载）', () {
      expect(shouldPreloadNextChapter(0, 10), isFalse);
      expect(shouldPreloadNextChapter(7, 10), isFalse);
    });

    test('章节还没排版（pageSize 为 0）不触发', () {
      expect(shouldPreloadNextChapter(0, 0), isFalse);
    });
  });

  group('shouldPreloadPrevChapter', () {
    test('前两页触发', () {
      expect(shouldPreloadPrevChapter(0), isTrue);
      expect(shouldPreloadPrevChapter(1), isTrue);
    });

    test('其余页码不触发', () {
      expect(shouldPreloadPrevChapter(2), isFalse);
      expect(shouldPreloadPrevChapter(9), isFalse);
    });
  });
}
