import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/read/page/api/data_source.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/provider/text_page_factory.dart';

/// 章节交界处的相邻页
///
/// 现象（真机）：滑动翻页在**章节末页附近**拖动会出现一张空白页。
/// 根因：`nextPage` / `prevPage` 在相邻章节内容还没就绪时返回
/// `TextPage()`（完全空白），动画里就滑进来一张纯背景页。
/// 上游此时显示 message（「加载数据中…」），这里对齐该行为。
void main() {
  /// 已排版完成、但没有页面的空章节（模拟「本章已到末页」）
  TextChapter emptyChapter(String title) {
    return TextChapter(
      chapter: null,
      position: 0,
      title: title,
      chaptersSize: 1,
    )..isCompleted = true;
  }

  test('末页往后翻：下一章未就绪时返回加载提示页，而不是空白页', () {
    final factory = TextPageFactory(
      _FakeDataSource(
        currentChapter: emptyChapter('第三章'),
        pageIndex: 0,
        nextAvailable: true,
      ),
    );

    // 不能只看 lines：纯单测环境没有排版上下文，format() 产不出行；
    // text 为空才是真正的「空白页」
    expect(factory.nextPage.text, isNotEmpty);
  });

  test('首页往前翻：上一章未就绪时返回加载提示页', () {
    final factory = TextPageFactory(
      _FakeDataSource(
        currentChapter: emptyChapter('第三章'),
        pageIndex: 0,
        prevAvailable: true,
      ),
    );

    expect(factory.prevPage.text, isNotEmpty);
  });
}

class _FakeDataSource implements DataSource {
  _FakeDataSource({
    required this.currentChapter,
    required this.pageIndex,
    this.nextAvailable = false,
    this.prevAvailable = false,
  });

  @override
  TextChapter? currentChapter;

  @override
  int pageIndex;

  final bool nextAvailable;
  final bool prevAvailable;

  @override
  final TextChapter? nextChapter = null;

  @override
  final TextChapter? prevChapter = null;

  @override
  String? msg;

  @override
  bool isScroll = false;

  @override
  bool hasNextChapter() => nextAvailable;

  @override
  bool hasPrevChapter() => prevAvailable;

  @override
  void upContent({int relativePosition = 0, bool resetPageOffset = true}) {}

  @override
  void setPageIndex(int index) => pageIndex = index;

  @override
  void moveToNextChapter({
    bool upContent = false,
    bool upContentInPlace = false,
  }) {}

  @override
  void moveToPrevChapter({
    bool upContent = false,
    bool upContentInPlace = false,
  }) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
