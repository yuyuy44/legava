import 'dart:ui' show TextAlign;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/content_rule.dart';
import 'package:legava/data/entities/rule/flex_child_style.dart';

/// P0 纯逻辑对齐项，逐条对应上游源码
void main() {
  group('MAX_CONTENT_BATCH_SIZE（上游 BookSource.kt:303）', () {
    test('上限为 50', () {
      expect(BookSource.maxContentBatchSize, 50);
    });

    test('书源声明超过上限时收敛到 50', () {
      final source = BookSource(
        bookSourceUrl: 'https://example.com',
        ruleContent: ContentRule()..maxBatchSize = 1000,
      );
      // 普通书源还要有 contentBatch 规则才启用批量
      source.ruleContent!.contentBatch = '{{}}';
      expect(source.contentBatchSize(), 50);
    });

    test('未启用批量时为 1', () {
      final source = BookSource(bookSourceUrl: 'https://example.com');
      expect(source.contentBatchSize(), 1);
    });
  });

  group('getLoginJs 覆写（上游 BookSource.kt:265-267）', () {
    test('JS 单文件书源返回 mainJs', () {
      final source = BookSource(
        bookSourceUrl: 'https://example.com',
        mainJs: 'function getBooks() {}',
      );
      expect(source.getLoginJs(), 'function getBooks() {}');
    });

    test('普通书源仍走 loginUrl 的 @js: 解析', () {
      final source = BookSource(
        bookSourceUrl: 'https://example.com',
        loginUrl: '@js:Java.log("hi")',
      );
      expect(source.getLoginJs(), 'Java.log("hi")');
    });

    test('普通书源 loginUrl 为空时返回 null', () {
      final source = BookSource(bookSourceUrl: 'https://example.com');
      expect(source.getLoginJs(), isNull);
    });
  });

  group('FlexChildStyle.layout_justifySelf（上游 FlexChildStyle.kt:13）', () {
    test('默认 auto，JSON 往返保留', () {
      const style = FlexChildStyle();
      expect(style.layoutJustifySelf, 'auto');
      final restored = FlexChildStyle.fromJson(style.toJson());
      expect(restored.layoutJustifySelf, 'auto');
      expect(style.toJson()['layout_justifySelf'], 'auto');
    });

    test('从书源 JSON 读入各取值', () {
      final style = FlexChildStyle.fromJson(<String, dynamic>{
        'layout_justifySelf': 'flex_end',
        'layout_flexBasisPercent': '0.5',
      });
      expect(style.layoutJustifySelf, 'flex_end');
      expect(style.layoutFlexBasisPercent, 0.5);
      expect(style.justifyAlign, TextAlign.right);
    });

    test('对齐映射与上游 ExploreAdapter.kt:209-213 一致', () {
      expect(FlexChildStyle.justifyTextAlign('flex_start'), TextAlign.left);
      expect(FlexChildStyle.justifyTextAlign('flex_end'), TextAlign.right);
      expect(FlexChildStyle.justifyTextAlign('auto'), TextAlign.center);
      expect(FlexChildStyle.justifyTextAlign('unknown'), TextAlign.center);
    });

    test('copyWith 保留/覆盖新字段', () {
      const style = FlexChildStyle(layoutJustifySelf: 'flex_start');
      expect(style.copyWith().layoutJustifySelf, 'flex_start');
      expect(
        style.copyWith(layoutJustifySelf: 'flex_end').layoutJustifySelf,
        'flex_end',
      );
    });
  });
}
