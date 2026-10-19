import 'package:flutter_test/flutter_test.dart';
import 'package:legava/api/controller/book_controller.dart';

/// WiFi 传书（Web 上传）入口参数校验测试
///
/// 只覆盖纯校验分支：真实写盘/解析依赖平台与文件系统。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('isUploadTooLarge', () {
    test('上限内为 false', () {
      expect(BookController.isUploadTooLarge(0), false);
      expect(BookController.isUploadTooLarge(1024), false);
      expect(
        BookController.isUploadTooLarge(BookController.maxUploadBytes),
        false,
      );
    });

    test('超过上限 1 字节为 true', () {
      expect(
        BookController.isUploadTooLarge(BookController.maxUploadBytes + 1),
        true,
      );
    });

    test('上限为 200MB', () {
      expect(BookController.maxUploadBytes, 200 * 1024 * 1024);
    });
  });

  group('addLocalBookFromBytes 校验', () {
    test('文件名为空返回错误', () async {
      final result = await BookController.addLocalBookFromBytes('', [1, 2, 3]);
      expect(result.isSuccess, false);
      expect(result.errorMsg, isNotEmpty);
    });

    test('文件名为 null 返回错误', () async {
      final result = await BookController.addLocalBookFromBytes(null, [1]);
      expect(result.isSuccess, false);
    });

    test('字节为空返回错误', () async {
      final result = await BookController.addLocalBookFromBytes(
        'a.txt',
        const [],
      );
      expect(result.isSuccess, false);
      expect(result.errorMsg, isNotEmpty);
    });

    test('字节为 null 返回错误', () async {
      final result = await BookController.addLocalBookFromBytes('a.txt', null);
      expect(result.isSuccess, false);
    });

    test('旧字符串入口缺文件数据时返回错误', () async {
      final result = await BookController.addLocalBook(
        {'fileName': ['a.txt']},
        const {},
      );
      expect(result.isSuccess, false);
    });
  });
}
