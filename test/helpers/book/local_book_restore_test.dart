import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/book/local_book_restore.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/remote/remote_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 恢复缺失的本地书（webDavBookAutoRestore）回归。
///
/// 上游 LocalBook.downloadRemoteBook 的语义：带 webDav:: 地址的书总是恢复，
/// 没有地址时只有开关打开才去默认 books 目录按**精确文件名**找。
/// 同时锁住「配置 → UI → 业务消费方 → 搜索索引 → i18n」整条链路不断。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  RemoteBook file(String name) => RemoteBook(
        filename: name,
        path: '/dav/books/$name',
        size: 123,
        lastModify: 0,
        contentType: 'txt',
      );

  RemoteBook dir(String name) => RemoteBook(
        filename: name,
        path: '/dav/books/$name',
        size: 0,
        lastModify: 0,
      );

  group('是否尝试自动恢复', () {
    test('本地文件还在时一律不联网', () {
      for (final enabled in [true, false]) {
        for (final hasUrl in [true, false]) {
          expect(
            shouldRestoreFromWebDav(
              autoRestoreEnabled: enabled,
              hasRemoteUrl: hasUrl,
              localFileMissing: false,
            ),
            isFalse,
          );
        }
      }
    });

    test('带明确远程地址时，不论开关都恢复（上游原有行为）', () {
      expect(
        shouldRestoreFromWebDav(
          autoRestoreEnabled: false,
          hasRemoteUrl: true,
          localFileMissing: true,
        ),
        isTrue,
      );
    });

    test('无远程地址时，只在开关开启后恢复', () {
      expect(
        shouldRestoreFromWebDav(
          autoRestoreEnabled: false,
          hasRemoteUrl: false,
          localFileMissing: true,
        ),
        isFalse,
      );
      expect(
        shouldRestoreFromWebDav(
          autoRestoreEnabled: true,
          hasRemoteUrl: false,
          localFileMissing: true,
        ),
        isTrue,
      );
    });
  });

  group('默认书库精确匹配', () {
    test('只认同名文件，目录与前缀相似项都不算', () {
      final books = [
        dir('小说'),
        file('第一章.txt'),
        file('第一章（修订）.txt'),
        file('目标.txt'),
      ];
      expect(findExactRemoteBook(books, '目标.txt')?.filename, '目标.txt');
      expect(findExactRemoteBook(books, '小说'), isNull,
          reason: '同名目录不能当文件下载');
      expect(findExactRemoteBook(books, '第一章.txt')?.filename, '第一章.txt');
      expect(findExactRemoteBook(books, '第一章.txt.bak'), isNull);
    });

    test('空文件名不恢复任何文件', () {
      expect(findExactRemoteBook([file('a.txt')], ''), isNull);
      expect(findExactRemoteBook(<RemoteBook>[], 'a.txt'), isNull);
    });

    test('拼接文件 URL 不会产生双斜杠', () {
      expect(
        webDavBookFileUrl('https://dav.example.com/dav/books/', '书.txt'),
        'https://dav.example.com/dav/books/书.txt',
      );
      expect(
        webDavBookFileUrl('https://dav.example.com/dav/books', 'a.epub'),
        'https://dav.example.com/dav/books/a.epub',
      );
    });
  });

  group('配置持久化', () {
    test('默认关闭，与上游一致且升级前后行为不变', () {
      expect(PreferKey.webDavBookAutoRestore, 'webDavBookAutoRestore');
      expect(AppConfig.instance.webDavBookAutoRestore, isFalse);
    });

    test('开启后可写回', () {
      AppConfig.instance.webDavBookAutoRestore = true;
      expect(AppConfig.instance.webDavBookAutoRestore, isTrue);
      AppConfig.instance.webDavBookAutoRestore = false;
      expect(AppConfig.instance.webDavBookAutoRestore, isFalse);
    });
  });

  group('链路护栏（防止又变成空开关）', () {
    String read(String path) => File(path).readAsStringSync();

    test('备份页开关写入 AppConfig，业务侧读取该配置', () {
      final ui = read('lib/ui/config/backup_config_fragment.dart');
      expect(ui.contains("'webdav_book_auto_restore_t'"), isTrue);
      expect(ui.contains('AppConfig.instance.webDavBookAutoRestore = value'),
          isTrue);
      expect(ui.contains('_bookAutoRestore = AppConfig.instance.webDavBookAutoRestore'),
          isTrue);

      final business = read('lib/view_models/local_book.dart');
      expect(business.contains('AppConfig.instance.webDavBookAutoRestore'),
          isTrue);
      expect(business.contains('findExactRemoteBook('), isTrue);
    });

    test('阅读器确实通过 checkLocalBookFileExist 走输入流回退', () {
      final reader = read('lib/view_models/read_book_parts.dart');
      expect(reader.contains('checkLocalBookFileExist(book)'), isTrue);
      expect(reader.contains('LocalBookUtils.getBookInputStream(book)'), isTrue);
    });

    test('下载成功但文件未落盘时不递归，避免阅读器卡死', () {
      final business = read('lib/view_models/local_book.dart');
      expect(business.contains('await File(book.bookUrl).exists()'), isTrue);
    });

    test('搜索索引与 8 语言文案齐全', () {
      final index = read('lib/ui/config/settings_search_index.dart');
      expect(index.contains("titleKey: 'webdav_book_auto_restore_t'"), isTrue);
      expect(index.contains('ConfigTag.backupConfig'), isTrue);

      for (final name in [
        'zh.json',
        'zh_TW.json',
        'zh_HK.json',
        'en.json',
        'es.json',
        'pt.json',
        'vi.json',
        'ja.json',
      ]) {
        final map = jsonDecode(read('assets/i18n/$name')) as Map<String, dynamic>;
        expect(map.containsKey('webdav_book_auto_restore_t'), isTrue,
            reason: '$name 缺标题');
        expect(map.containsKey('webdav_book_auto_restore_s'), isTrue,
            reason: '$name 缺摘要');
      }
    });
  });
}
