import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/ui/book/read/highlight_preset_sheet.dart';
import 'package:legava/utils/app_i18n.dart';

class _ResultHolder {
  HighlightPresetResult? value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// 弹窗结果要等用户点击后才产生，因此返回**持有者**而不是当时的值：
  /// 直接返回结果值的话，拿到的是弹窗刚打开时的 null。
  final result = _ResultHolder();

  Future<_ResultHolder> open(
    WidgetTester tester, {
    required HighlightStyle current,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result.value = await showHighlightPresetSheet(
                  context,
                  current: current,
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
    return result;
  }

  testWidgets('列出全部预设，并标记当前样式', (tester) async {
    final current = HighlightStyles.presets.first;
    await open(tester, current: current);

    // 7 个预设 + 1 个"清除样式（保留笔记）" + 1 个删除
    expect(
      find.byType(ListTile),
      findsNWidgets(HighlightStyles.presets.length + 2),
    );
    // 当前项有勾选图标
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('点清除样式返回 cleared 且不删除', (tester) async {
    await open(tester, current: HighlightStyles.presets.first);

    await tester.tap(find.text(AppI18n.t('highlight_clear_style_keep_note')));
    await tester.pumpAndSettle();

    expect(result.value, isNotNull);
    expect(result.value!.cleared, isTrue);
    expect(result.value!.deleted, isFalse);
  });

  testWidgets('选中某个预设会返回该样式', (tester) async {
    final current = HighlightStyles.presets.first;
    await open(tester, current: current);

    // 点第 2 个预设（圆角）
    await tester.tap(find.byType(ListTile).at(1));
    await tester.pumpAndSettle();

    expect(result.value, isNotNull);
    expect(result.value!.deleted, isFalse);
    expect(result.value!.style, HighlightStyles.presets[1]);
    expect(result.value!.style, isNot(current));
  });

  testWidgets('点删除返回 deleted', (tester) async {
    await open(tester, current: HighlightStyles.presets.first);

    await tester.tap(find.text(AppI18n.t('delete')));
    await tester.pumpAndSettle();

    expect(result.value, isNotNull);
    expect(result.value!.deleted, isTrue);
    expect(result.value!.style, isNull);
  });

  testWidgets('预设都有可见的名称', (tester) async {
    await open(tester, current: HighlightStyles.presets.first);
    for (final preset in HighlightStyles.presets) {
      expect(preset.isEmpty, isFalse);
    }
    // 每个预设条目都能渲染出文字（名称来自既有 i18n，不应为空）
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .toList();
    expect(texts.length, greaterThanOrEqualTo(HighlightStyles.presets.length));
    expect(texts.any((t) => t.trim().isEmpty), isFalse);
  });
}
