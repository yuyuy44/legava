import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/ui/rss/source/manage/rss_source_sort.dart';

void main() {
  List<RssSource> sample() => [
    RssSource(
      sourceUrl: 'https://c.example',
      sourceName: '丙源',
      customOrder: 3,
      lastUpdateTime: 300,
      enabled: false,
    ),
    RssSource(
      sourceUrl: 'https://a.example',
      sourceName: '甲源',
      customOrder: 1,
      lastUpdateTime: 100,
      enabled: true,
    ),
    RssSource(
      sourceUrl: 'https://b.example',
      sourceName: '乙源',
      customOrder: 2,
      lastUpdateTime: 200,
      enabled: true,
    ),
  ];

  List<String> urls(List<RssSource> sources) =>
      sources.map((source) => source.sourceUrl.split('//').last).toList();

  test('手动排序按 customOrder，不改传入列表', () {
    final original = sample();
    final result = sortRssSources(original, RssSourceSort.custom, true);
    expect(urls(result), ['a.example', 'b.example', 'c.example']);
    expect(urls(original), ['c.example', 'a.example', 'b.example']);
  });

  test('按名称与 URL 排序支持升降序', () {
    // cnCompare 按拼音：丙(bing) < 甲(jia) < 乙(yi)
    expect(urls(sortRssSources(sample(), RssSourceSort.name, true)), [
      'c.example',
      'a.example',
      'b.example',
    ]);
    expect(urls(sortRssSources(sample(), RssSourceSort.name, false)), [
      'b.example',
      'a.example',
      'c.example',
    ]);
    expect(urls(sortRssSources(sample(), RssSourceSort.url, true)), [
      'a.example',
      'b.example',
      'c.example',
    ]);
  });

  test('按更新时间：升序时最新在前（对齐书源页语义）', () {
    expect(urls(sortRssSources(sample(), RssSourceSort.update, true)), [
      'c.example',
      'b.example',
      'a.example',
    ]);
    expect(urls(sortRssSources(sample(), RssSourceSort.update, false)), [
      'a.example',
      'b.example',
      'c.example',
    ]);
  });

  test('按启用状态：启用的在前，同状态按名称', () {
    expect(urls(sortRssSources(sample(), RssSourceSort.enable, true)), [
      'a.example',
      'b.example',
      'c.example',
    ]);
    expect(urls(sortRssSources(sample(), RssSourceSort.enable, false)), [
      'c.example',
      'a.example',
      'b.example',
    ]);
  });

  test('视图排序不写回 customOrder', () {
    final sources = sample();
    sortRssSources(sources, RssSourceSort.name, false);
    expect(sources.first.customOrder, 3, reason: '原列表顺序与字段都应保持不变');
  });

  test('页面：排序菜单接入且非手动排序禁用拖拽', () {
    final src = File('lib/ui/rss/source/manage/rss_source_activity.dart')
        .readAsStringSync();
    expect(src.contains('RssSourceSort.values.map('), isTrue);
    expect(src.contains("value: 'sort_desc'"), isTrue);
    expect(
      src.contains('reorderEnabled: _sortType == RssSourceSort.custom'),
      isTrue,
    );
    expect(
      src.contains('if (_sortType != RssSourceSort.custom) return;'),
      isTrue,
      reason: '拖拽回调也要挡一层，避免误写 customOrder',
    );
  });
}
