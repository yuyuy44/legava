import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/ui/highlight/highlight_edit_sheet.dart';
import 'package:legava/utils/app_i18n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BookHighlight hl() => BookHighlight(
        time: 1,
        chapterName: '第一章',
        bookText: '划中的字',
        note: '备注',
      );

  Future<_Recorder> open(WidgetTester tester, BookHighlight h) async {
    final rec = _Recorder();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showHighlightEditSheet(
                context,
                highlight: h,
                onSave: (x) async => rec.saved = x,
                onDelete: (x) async => rec.deleted = x,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return rec;
  }

  testWidgets('列出备注、样式、删除三个入口', (tester) async {
    await open(tester, hl());

    expect(find.text(AppI18n.t('highlight_note')), findsOneWidget);
    expect(find.text(AppI18n.t('highlight_style')), findsOneWidget);
    // 上游 HighlightNoteDialog 底部就有删除按钮，埋进二级会让人以为"不能删"
    expect(find.text(AppI18n.t('delete')), findsOneWidget);
  });

  testWidgets('列出复制/备注/样式/创建规则/分享/删除六个入口', (tester) async {
    await open(tester, hl());

    for (final entry in [
      'copy',
      'highlight_note',
      'highlight_style',
      'highlight_create_rule',
      'share',
      'delete',
    ]) {
      expect(
        find.text(AppI18n.t(entry)),
        findsOneWidget,
        reason: '标注编辑面板应提供 $entry',
      );
    }
  });

  testWidgets('直接点删除就触发 onDelete，不再弹别的', (tester) async {
    final h = hl();
    final rec = await open(tester, h);

    // 面板可滚：删除项可能位于折叠处，先滚到可见再点
    await tester.ensureVisible(find.text(AppI18n.t('delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppI18n.t('delete')));
    await tester.pumpAndSettle();

    expect(rec.deleted, same(h));
    expect(rec.saved, isNull);
    // 动作面板应已关闭，不应再出现预设面板
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('选备注后改内容并保存，会触发 onSave', (tester) async {
    final h = hl();
    final rec = await open(tester, h);

    await tester.tap(find.text(AppI18n.t('highlight_note')));
    await tester.pumpAndSettle();

    expect(find.text('第一章'), findsOneWidget, reason: '应打开备注编辑对话框');
    await tester.enterText(find.text('备注'), '新备注');
    await tester.tap(find.byIcon(Icons.save));
    await tester.pumpAndSettle();

    expect(h.note, '新备注');
    expect(rec.saved, same(h));
    expect(rec.deleted, isNull);
  });

  testWidgets('在样式面板里删除，会触发 onDelete', (tester) async {
    final h = hl();
    final rec = await open(tester, h);

    await tester.tap(find.text(AppI18n.t('highlight_style')));
    await tester.pumpAndSettle();

    // i18n 在测试里未加载，删除按钮按文字找不到，用图标定位
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    expect(rec.deleted, same(h));
    expect(rec.saved, isNull);
  });

  testWidgets('选样式会写回实体并触发 onSave', (tester) async {
    final h = hl();
    final rec = await open(tester, h);

    await tester.tap(find.text(AppI18n.t('highlight_style')));
    await tester.pumpAndSettle();

    // 第 2 个预设（圆角）
    await tester.tap(find.byType(ListTile).at(1));
    await tester.pumpAndSettle();

    expect(
      h.styleObj().resolvedFillShape,
      HighlightFillShape.rounded,
      reason: '样式必须写回实体',
    );
    expect(rec.saved, same(h));
  });
}

class _Recorder {
  BookHighlight? saved;
  BookHighlight? deleted;
}
