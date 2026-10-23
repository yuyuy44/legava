import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/search_rule.dart'; // SearchRule
import 'package:legava/models/web_book/book_list.dart';
import 'package:legava/view_models/web_book.dart';

/// 精确搜索的错误文案（对应上游 WebBook.preciseSearchAwait / preciseSearch）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 测试框架默认把所有 HTTP 请求挡成 400，这里恢复真实网络（本地回环）
  HttpOverrides.global = null;

  const name = '测试书';
  const author = '测试作者';

  group('preciseSearchAwaitAll', () {
    test('全部书源都搜不到时抛「没有搜索到<书名>作者>」', () async {
      // 空列表即可覆盖「循环跑完 → 抛错」这条路径，不需要数据库/网络
      await expectLater(
        WebBook.preciseSearchAwaitAll(const [], name, author),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('没有搜索到<$name>$author'),
          ),
        ),
      );
    });
  });

  group('preciseSearchAwait', () {
    test('搜不到时抛「未搜索到 书名(作者) 书籍」', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        // 页面里没有任何书，规则匹配不到 → results 为空
        request.response.write('<html><body><div class="none"></div></body></html>');
        await request.response.close();
      });

      final base = 'http://127.0.0.1:${server.port}';
      final source = BookSource(
        bookSourceUrl: base,
        bookSourceName: 'precision-test',
        searchUrl: '$base/search?q={{key}}',
        ruleSearch: SearchRule(bookList: '.item', name: 'h2@text'),
      );

      try {
        await expectLater(
          WebBook.preciseSearchAwait(source, name, author),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('未搜索到 $name($author) 书籍'),
            ),
          ),
        );
      } finally {
        await server.close(force: true);
      }
    });

    test('页面为空时抛的是响应为空/解析失败，而不是「未搜索到」', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        request.response.statusCode = 500;
        await request.response.close();
      });
      final base = 'http://127.0.0.1:${server.port}';
      final source = BookSource(
        bookSourceUrl: base,
        bookSourceName: 'precision-test-2',
        searchUrl: '$base/search?q={{key}}',
        ruleSearch: SearchRule(bookList: '.item', name: 'h2@text'),
      );

      try {
        await expectLater(
          WebBook.preciseSearchAwait(source, name, author),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              isNot(contains('未搜索到')),
            ),
          ),
        );
      } finally {
        await server.close(force: true);
      }
    });
  });
}
