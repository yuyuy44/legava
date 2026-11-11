import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/services/paragraph_read_aloud.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_aloud_highlight.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_read_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    await ReadBookConfig.initConfigs();
  });

  testWidgets('高亮把剩余未读部分染成强调色，起始字之前保持原样', (tester) async {
    final view = GlobalKey<ParagraphReadViewState>();
    await tester.pumpWidget(
      MaterialApp(
        home: ParagraphReadView(
          key: view,
          chapter: null,
          message: '载入中',
          initialPosition: 0,
          chapterIndex: 0,
          chaptersSize: 1,
          isPlaying: true,
          book: null,
          onMenu: () {},
          onPreviousChapter: () {},
          onNextChapter: () {},
          onPlayPause: () {},
          onImageTap: (_) {},
        ),
      ),
    );

    // 直接驱动 _highlightedSpan，避免为了测富文本而构造完整 TextChapter。
    const item = ParagraphItem(
      id: 'a',
      text: '甲乙丙丁',
      chapterPosition: 10,
      positionRanges: <ParagraphPositionRange>[
        ParagraphPositionRange(0, 4, 10),
      ],
    );
    const highlight = ParagraphAloudHighlight(
      bookUrl: 'b',
      chapterUrl: 'c',
      itemId: 'a',
      chapterPosition: 12,
    );
    final span = view.currentState!.testHighlightedSpan(
      item,
      highlight,
      const TextStyle(color: Colors.black),
    );
    expect(span.children!.length, 2);
    expect((span.children![0] as TextSpan).text, '甲乙');
    expect((span.children![1] as TextSpan).text, '丙丁');
    expect((span.children![1] as TextSpan).style!.color, isNotNull);
  });

  testWidgets('无高亮时是单一 TextSpan，不改变原有渲染', (tester) async {
    final view = GlobalKey<ParagraphReadViewState>();
    await tester.pumpWidget(
      MaterialApp(
        home: ParagraphReadView(
          key: view,
          chapter: null,
          message: '载入中',
          initialPosition: 0,
          chapterIndex: 0,
          chaptersSize: 1,
          isPlaying: false,
          book: null,
          onMenu: () {},
          onPreviousChapter: () {},
          onNextChapter: () {},
          onPlayPause: () {},
          onImageTap: (_) {},
        ),
      ),
    );
    const item = ParagraphItem(id: 'a', text: '甲乙丙丁', chapterPosition: 10);
    final span = view.currentState!.testHighlightedSpan(
      item,
      null,
      const TextStyle(color: Colors.black),
    );
    expect(span.text, '甲乙丙丁');
    expect(span.children, isNull);
  });

  test('高亮章节校验必须同时匹配 bookUrl 与 chapterUrl', () {
    const highlight = ParagraphAloudHighlight(
      bookUrl: 'b',
      chapterUrl: 'c',
      itemId: 'a',
      chapterPosition: 12,
    );
    expect(highlight.matchesChapter('b', 'c'), isTrue);
    expect(highlight.matchesChapter('b', 'other'), isFalse);
    expect(highlight.matchesChapter('other', 'c'), isFalse);
  });

  test('ParagraphTtsStart 带 chapterUrl，map 往返不丢失', () {
    const event = ParagraphTtsStart(
      bookUrl: 'b',
      chapterUrl: 'c',
      chapterIndex: 2,
      itemId: 'a',
      chapterPosition: 12,
    );
    final restored = ParagraphTtsStart.maybeFromMap(event.toMap());
    expect(restored, isNotNull);
    expect(restored!.chapterUrl, 'c');
    // 缺 chapterUrl 的老事件必须被拒绝，避免高亮章节校验被绕过
    expect(
      ParagraphTtsStart.maybeFromMap(<String, dynamic>{
        'bookUrl': 'b',
        'chapterIndex': 2,
        'itemId': 'a',
        'chapterPosition': 12,
      }),
      isNull,
    );
  });

  test('视图与宿主的段落朗读接线护栏', () {
    final view = File(
      'lib/ui/book/read/paragraph/paragraph_read_view.dart',
    ).readAsStringSync();
    final page = File(
      'lib/ui/book/read/paragraph/paragraph_read_page.dart',
    ).readAsStringSync();

    expect(view.contains('void followSpeech(String itemId)'), isTrue);
    expect(view.contains('void updateReadAloudHighlight('), isTrue);
    expect(view.contains('Text.rich('), isTrue);
    expect(view.contains('AppConfig.instance.isEInkMode'), isTrue);
    expect(page.contains('EventBus.paragraphTtsStart'), isTrue);
    expect(page.contains('EventBus.ttsProgress'), isTrue);
    expect(page.contains('EventBus.aloudState'), isTrue);
    expect(page.contains('EventBus.paragraphTtsStop'), isTrue);
    expect(page.contains('followSpeech(event.itemId)'), isTrue);
    expect(page.contains('detachReadAloudFollow()'), isTrue);

    final activity = File(
      'lib/ui/book/read/read_book_activity.dart',
    ).readAsStringSync();
    final parts = File(
      'lib/ui/book/read/read_book_activity_parts.dart',
    ).readAsStringSync();

    // 段落模式下按键/滚轮/自动翻页改道或禁用
    expect(parts.contains('scrollByPixels(distance)'), isTrue);
    expect(parts.contains('scrollScreen('), isTrue);
    expect(parts.contains('if (AppConfig.instance.paragraphReadMode) {'), isTrue);
    // 自动翻页禁用与菜单收起不恢复，都在 activity 里
    expect(
      activity.contains('if (AppConfig.instance.paragraphReadMode) return;'),
      isTrue,
    );
    // 模式切换时朗读运行中重建队列
    expect(parts.contains('if (aloud.isRun)'), isTrue);
    expect(parts.contains('.readAloud()'), isTrue);
  });
}
