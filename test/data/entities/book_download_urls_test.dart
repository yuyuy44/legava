import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';

/// Book.downloadUrls 序列化回归测试
///
/// 背景：downloadUrls 曾缺 @JsonKey，Book.fromJson 入口的 camelToSnakeKeys
/// 会把 toJson 输出的 camelCase 键转成 snake，导致往返丢失 —— JS 书源
/// getBookInfo 返回的下载链接（Web 文件类书源导入）因此被静默丢弃。
void main() {
  group('Book.downloadUrls 序列化', () {
    test('toJson → fromJson 往返保留 downloadUrls', () {
      final book = Book(
        bookUrl: 'https://a.com/book/1',
        name: '书A',
        downloadUrls: ['https://a.com/f1.epub', 'https://a.com/f2.zip'],
      );
      final restored = Book.fromJson(book.toJson());
      expect(restored.downloadUrls, book.downloadUrls);
    });

    test('camelCase 输入（JS getBookInfo 风格）解析出 downloadUrls', () {
      // JS 侧返回 camelCase 键；Book.fromJson 内部 camelToSnakeKeys 归一
      final book = Book.fromJson({
        'bookUrl': 'https://a.com/book/1',
        'name': '书A',
        'downloadUrls': ['https://a.com/f1.epub'],
      });
      expect(book.downloadUrls, ['https://a.com/f1.epub']);
    });

    test('snake_case 输入（数据库/备份风格）解析出 downloadUrls', () {
      final book = Book.fromJson({
        'book_url': 'https://a.com/book/1',
        'name': '书A',
        'download_urls': ['https://a.com/f1.epub'],
      });
      expect(book.downloadUrls, ['https://a.com/f1.epub']);
    });

    test('无 downloadUrls 时为 null', () {
      final book = Book.fromJson({'book_url': 'https://a.com/1', 'name': 'x'});
      expect(book.downloadUrls, isNull);
    });
  });
}
