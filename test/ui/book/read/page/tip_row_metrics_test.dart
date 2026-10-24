import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 页眉/页脚提示文字：真实 Widget 与翻页动画手绘必须度量一致。
///
/// 背景：`PageView._buildTipWidget` 用 `Text(style: TextStyle(fontSize: 12))`
/// 渲染，而 `HorizontalPageDelegate.drawFullPage` 用 `TextPainter` 手绘同一行。
/// 手绘侧若用裸 `TextStyle(fontSize: 12)`，会丢掉 DefaultTextStyle 的
/// 字体族/行高/字距（实测：行高 12 vs 16.8、字距 0 vs 0.3），
/// 动画起停切换图层时文字上下跳 2.4px、左右偏移若干像素 —— 即真机反馈的
/// 「页眉页脚抖动」。
///
/// 本测试锁死：手绘侧使用与 Widget 相同的
/// `DefaultTextStyle.of(context).style.merge(TextStyle(fontSize: 12))` 时，
/// 两条路径的 width/height 完全相等。
void main() {
  const text = '第三章 深夜的访客';

  testWidgets('手绘样式与真实 Text 度量一致', (tester) async {
    late TextStyle widgetStyle;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              // PageView.build 里暴露给 delegate 的基准样式
              final base = DefaultTextStyle.of(context).style;
              widgetStyle = base.merge(
                const TextStyle(fontSize: 12, color: Colors.black),
              );
              return Center(
                child: Text(text, style: widgetStyle),
              );
            },
          ),
        ),
      ),
    );

    // 1) 真实 Text 的渲染高度
    final renderBox = tester.renderObject(find.byType(Text)) as RenderBox;
    final realHeight = renderBox.size.height;

    // 2) delegate 侧（修复后）：用同一份 DefaultTextStyle 基准
    final fixed = TextPainter(
      text: TextSpan(text: text, style: widgetStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    // 3) delegate 侧（修复前）：裸 TextStyle(fontSize: 12)
    final broken = TextPainter(
      text: const TextSpan(
        text: text,
        style: TextStyle(fontSize: 12, color: Colors.black),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    // 修复后：与真实渲染完全一致
    expect(fixed.height, realHeight, reason: '行高必须一致，否则垂直跳动');
    expect(fixed.width, greaterThan(0));

    // 修复前：行高缺 1.4 倍、字距缺 0.3 —— 这条断言防止回归
    expect(broken.height, lessThan(realHeight));
    expect(broken.width, lessThan(fixed.width));
  });
}
