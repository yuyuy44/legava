import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/ui/book/toc/highlight_note_dialog.dart';

/// 记录对话框触发的持久化动作与返回值
class _Recorder {
  bool? result;
  BookHighlight? saved;
  BookHighlight? deleted;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BookHighlight hl({
    int time = 1,
    String chapterName = '第一章',
    String bookText = '划中的字',
    String note = '原备注',
  }) =>
      BookHighlight(
        time: time,
        chapterName: chapterName,
        bookText: bookText,
        note: note,
      );

  /// 打开对话框。[saved] / [deleted] 由调用方持有，用来验证是否触发持久化。
  Future<void> open(
    WidgetTester tester,
    BookHighlight h, {
    required _Recorder rec,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                rec.result = await showHighlightNoteDialog(
                  context,
                  h,
                  onSave: (x) async => rec.saved = x,
                  onDelete: (x) async => rec.deleted = x,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('显示章节名与原有内容', (tester) async {
    await open(tester, hl(), rec: _Recorder());

    expect(find.text('第一章'), findsOneWidget);
    expect(find.text('划中的字'), findsOneWidget);
    expect(find.text('原备注'), findsOneWidget);
  });

  testWidgets('保存时把改动写回实体并 pop(true)', (tester) async {
    final h = hl();
    final rec = _Recorder();
    await open(tester, h, rec: rec);

    await tester.enterText(find.text('原备注'), '新备注');
    await tester.tap(find.byIcon(Icons.save));
    await tester.pumpAndSettle();

    expect(h.note, '新备注', reason: '保存必须写回实体');
    expect(rec.saved, same(h), reason: '必须触发持久化回调');
    expect(rec.deleted, isNull);
    expect(rec.result, isTrue);
  });

  testWidgets('删除触发 onDelete 并 pop(false)', (tester) async {
    final h = hl();
    final rec = _Recorder();
    await open(tester, h, rec: rec);

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();

    expect(rec.deleted, same(h));
    expect(rec.saved, isNull);
    expect(rec.result, isFalse);
  });

  testWidgets('取消不写回', (tester) async {
    final h = hl();
    final rec = _Recorder();
    await open(tester, h, rec: rec);

    await tester.enterText(find.text('原备注'), '不该保存');
    // 测试里 i18n 未加载，getString 返回空串，按文字找不到按钮；
    // 底部行里最后一个 TextButton 就是「取消」
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(h.note, '原备注');
    expect(rec.saved, isNull);
    expect(rec.deleted, isNull);
  });
}
