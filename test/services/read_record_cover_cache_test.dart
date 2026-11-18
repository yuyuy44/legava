import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 阅读记录封面快照（对应上游 ReadRecordCoverCache）
/// 核心行为：内容寻址安装、ownedFile 只认自有目录、条件更新防陈旧写回。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('内容寻址安装：流式 MD5 + 临时文件 + 原子 rename', () {
    final src = read('lib/services/read_record_cover_cache.dart');
    expect(src.contains("static const String directory = 'readRecordCovers'"), isTrue);
    expect(src.contains('MD5Utils.md5EncodeFileStream(source)'), isTrue);
    expect(src.contains("File('\$root/\$digest.cover')"), isTrue);
    expect(src.contains('await pending.rename(target.path)'), isTrue);
    expect(src.contains('await source.delete()'), isTrue);
  });

  test('ownedFile 判定只认缓存目录，防误删', () {
    final src = read('lib/services/read_record_cover_cache.dart');
    final start = src.indexOf('static File? _ownedFile(');
    final body = src.substring(start, start + 500);
    expect(body.contains('file.isAbsolute'), isTrue);
    expect(body.contains("endsWith('/\$directory')"), isTrue);
  });

  test('条件更新：下载期间记录改了封面则不写回过期快照', () {
    final dao = read('lib/data/dao/read_record_dao.dart');
    final start = dao.indexOf('Future<int> updateCoverIfUnchanged(');
    final body = dao.substring(start, start + 600);
    expect(body.contains('t.coverUrl.equals(expected)'), isTrue);
    expect(body.contains('ReadRecordsCompanion(coverUrl: Value(coverUrl))'), isTrue);
  });

  test('阅读页与漫画页落库后请求快照，阅读记录页打开时清理', () {
    final book = read('lib/view_models/read_book.dart');
    final manga = read('lib/view_models/read_manga.dart');
    final page = read('lib/ui/about/read_record_activity.dart');
    expect(book.contains('ReadRecordCoverCache.request('), isTrue);
    expect(book.contains('state.book?.getCoverSourceOrigin()'), isTrue);
    expect(manga.contains('ReadRecordCoverCache.request(record)'), isTrue);
    expect(page.contains('ReadRecordCoverCache.prune()'), isTrue);
  });

  test('单本任务跳编辑页而非直接 upsert', () {
    final src = read('lib/ui/book/info/book_info_activity.dart');
    final start = src.indexOf('Future<void> _generateAutoTask(');
    final body = src.substring(start, start + 900);
    expect(body.contains('AutoTaskEditPage(task: task)'), isTrue);
    expect(body.contains('Navigator.of(context).push('), isTrue);
    expect(body.contains('AutoTask.upsert('), isFalse);
  });
}
