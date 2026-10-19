import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/read/read_aloud_follow_bar.dart';
import 'package:legava/utils/app_i18n.dart';

/// 对应上游 ReadAloudBarVisibility 与 ViewReadAloudFloatBar 的
/// llBackToSpeech / llReadFromHere 两个入口。
void main() {
  testWidgets('显示「回到朗读位置 / 从此处朗读」两个按钮', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ReadAloudFollowBar(
              onBackToSpeakingPosition: () {},
              onReadFromHere: () {},
            ),
          ),
        ),
      ),
    );

    expect(
      find.text(AppI18n.t('back_to_speaking_position')),
      findsOneWidget,
    );
    expect(find.text(AppI18n.t('read_aloud_from_here')), findsOneWidget);
  });

  testWidgets('点击两个按钮分别触发回调', (tester) async {
    var back = 0;
    var here = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ReadAloudFollowBar(
              onBackToSpeakingPosition: () => back++,
              onReadFromHere: () => here++,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text(AppI18n.t('back_to_speaking_position')));
    await tester.tap(find.text(AppI18n.t('read_aloud_from_here')));
    expect(back, 1);
    expect(here, 1);
  });

  group('ReadAloudFollowBar.shouldShow（对应 ReadAloudBarVisibility）', () {
    test('运行中且脱离跟随时显示', () {
      expect(
        ReadAloudFollowBar.shouldShow(
          isRun: true,
          following: false,
          menuVisible: false,
        ),
        isTrue,
      );
    });

    test('未朗读时不显示', () {
      expect(
        ReadAloudFollowBar.shouldShow(
          isRun: false,
          following: false,
          menuVisible: false,
        ),
        isFalse,
      );
    });

    test('仍跟随显示页时不需要回位条', () {
      expect(
        ReadAloudFollowBar.shouldShow(
          isRun: true,
          following: true,
          menuVisible: false,
        ),
        isFalse,
      );
    });

    test('菜单展开时让位给菜单', () {
      expect(
        ReadAloudFollowBar.shouldShow(
          isRun: true,
          following: false,
          menuVisible: true,
        ),
        isFalse,
      );
    });

    test('设置项关闭回位条后不显示（A#25）', () {
      expect(
        ReadAloudFollowBar.shouldShow(
          isRun: true,
          following: false,
          menuVisible: false,
          positionEnabled: false,
        ),
        isFalse,
      );
    });

    test('设置项开启回位条时按原条件显示（A#25）', () {
      expect(
        ReadAloudFollowBar.shouldShow(
          isRun: true,
          following: false,
          menuVisible: false,
          positionEnabled: true,
        ),
        isTrue,
      );
    });
  });
}
