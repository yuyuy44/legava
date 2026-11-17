import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 有意偏离上游：删除界面首次弹窗；进入应用弹窗改网络读取
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('进入应用弹窗走网络读取，地址留空且有 TODO', () {
    final source = read('lib/ui/main/main_activity.dart');
    expect(source.contains('_showStartupMessageIfAny()'), isTrue);
    expect(source.contains('_startupMessageUrl'), isTrue);
    expect(source.contains('TODO: 填入实际的启动公告地址'), isTrue);
    // 框架保留：仍走 TextDialog 弹窗
    expect(source.contains('_showUpdateLogDialogImpl(context, text)'), isTrue);
    // 不再读本地资产、不再区分首次/升级
    expect(source.contains("assets/web/help/md/appHelp.md"), isFalse);
    expect(source.contains('isFirstOpenApp'), isFalse);
  });

  test('网络地址为空时静默跳过，读取失败也不弹窗', () {
    final source = read('lib/ui/main/main_activity.dart');
    final start = source.indexOf('Future<void> _showStartupMessageIfAny()');
    final body = source.substring(start, start + 900);
    expect(body.contains('url.isEmpty) return'), isTrue);
    expect(body.contains('catch (e)'), isTrue);
    expect(body.contains('text.isEmpty || !mounted'), isTrue);
  });

  test('5 处内部界面不再主动弹首次帮助，但都保留手动入口', () {
    final cases = {
      'lib/ui/config/backup_config_fragment.dart': [
        "unawaited(_showHelp('webDavHelp'))",
      ],
      'lib/ui/book/import/remote/remote_book_activity.dart': ["value: 'help'"],
      'lib/ui/book/source/manage/book_source_activity.dart': ["value: 'help'"],
      'lib/ui/rss/source/edit/rss_source_edit_activity.dart': ["value: 'help'"],
      'lib/ui/book/read/read_book_activity.dart': ['_showReadMenuHelp'],
    };
    for (final entry in cases.entries) {
      final source = read(entry.key);
      expect(source.contains('【有意偏离上游】') || source.contains('_showReadMenuHelp'), isTrue, reason: '${entry.key} 缺偏离注释');
      for (final token in entry.value) {
        expect(source.contains(token), isTrue, reason: '${entry.key} 缺手动入口 $token');
      }
      // 关键：不再有 HelpVersionIsLast 的自动触发
      expect(
        source.contains('if (!LocalConfig.') &&
            source.contains('HelpVersionIsLast'),
        isFalse,
        reason: '${entry.key} 仍在首次自动弹窗',
      );
    }
  });
}
