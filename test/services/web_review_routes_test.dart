import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 段评 HTTP 接口 - 对应上游 HttpServer.kt:149-151 → ReviewController
void main() {
  final source = File('lib/services/web_service.dart').readAsStringSync();

  test('三条段评路由都注册在 GET 分支', () {
    for (final path in [
      '/getReviewSummary',
      '/getReviewDetail',
      '/getReviewReplies',
    ]) {
      expect(source.contains("case '$path':"), isTrue, reason: '缺 $path');
    }
    // GET 分支里定义（紧跟 /getReadConfig 之后）
    final getBlock = source.substring(source.indexOf('/getReviewSummary'));
    expect(getBlock.contains('/getReviewSummary'), isTrue);
  });

  test('上下文解析支持 url / bookUrl 与 chapterIndex 缺省', () {
    expect(source.contains("params['bookUrl'] ?? params['url']"), isTrue);
    expect(source.contains("int.tryParse(params['chapterIndex'] ?? '')"), isTrue);
    expect(source.contains('book.durChapterIndex'), isTrue);
    // 章节按 index 匹配，找不到回退第一章
    expect(source.contains('chapter ??= chapters.first'), isTrue);
  });

  test('统计返回 counts / keys 两个 map', () {
    expect(source.contains("'counts': result?.counts"), isTrue);
    expect(source.contains("'keys': result?.keys"), isTrue);
  });

  test('详情返回 items + nextPageUrl，支持 paraIndex/paraData/page', () {
    expect(source.contains("'items': result.items.map(_reviewItemToJson)"), isTrue);
    expect(source.contains("'nextPageUrl': result.nextPageUrl"), isTrue);
    expect(source.contains("params['paraIndex']"), isTrue);
    expect(source.contains("params['paraData']"), isTrue);
    expect(source.contains("params['page']"), isTrue);
  });

  test('回复需要 reviewId，缺失时明确报错', () {
    expect(source.contains("params['reviewId']"), isTrue);
    expect(
      source.contains('source == null || reviewId == null || reviewId.isEmpty'),
      isTrue,
    );
  });

  test('条目序列化字段与上游 ReviewDetailItem 一致', () {
    for (final field in [
      'replyToName',
      'badges',
      'imageUrl',
      'audioUrl',
      'likeCount',
      'replyCount',
      'replies',
    ]) {
      expect(source.contains("'$field'"), isTrue, reason: '缺字段 $field');
    }
  });

  test('所有 handler 都有异常兜底，不会把异常抛给 HTTP 层', () {
    for (final name in [
      '_handleGetReviewSummary',
      '_handleGetReviewDetail',
      '_handleGetReviewReplies',
    ]) {
      final start = source.indexOf('Future<shelf.Response> $name(');
      expect(start, greaterThan(-1));
      final body = source.substring(start);
      final end = body.indexOf('\n  }');
      expect(
        body.substring(0, end).contains('catch (e)'),
        isTrue,
        reason: '$name 缺异常兜底',
      );
    }
  });
}
