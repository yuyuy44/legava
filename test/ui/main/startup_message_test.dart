import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 有意偏离上游：删除界面首次弹窗；进入应用弹窗改网络读取且内容决定是否弹
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('进入应用弹窗走网络读取 + 内容解析，地址留空且有 TODO', () {
    final source = read('lib/ui/main/main_activity.dart');
    expect(source.contains('_showStartupMessageIfAny()'), isTrue);
    expect(source.contains('_startupMessageUrl'), isTrue);
    expect(source.contains("static const String _startupMessageUrl = ''"), isTrue);
    expect(source.contains('TODO: 填入实际的启动公告地址'), isTrue);
    expect(source.contains('parseStartupMessage(raw)'), isTrue);
    // 框架保留：仍走 TextDialog(Markdown)
    expect(source.contains('_showUpdateLogDialogImpl(context,'), isTrue);
    // 不再读本地资产、不再区分首次/升级
    expect(source.contains('assets/web/help/md/appHelp.md'), isFalse);
    expect(source.contains('isFirstOpenApp'), isFalse);
  });

  test('地址为空 / 读取失败 / show=false / 已弹过 id 都不弹', () {
    final source = read('lib/ui/main/main_activity.dart');
    final start = source.indexOf('Future<void> _showStartupMessageIfAny()');
    final body = source.substring(start, start + 1400);
    expect(body.contains('url.isEmpty) return'), isTrue);
    expect(body.contains('catch (e)'), isTrue);
    expect(body.contains('!message.shouldShow) return'), isTrue);
    expect(
      body.contains('LocalConfig.startupMessageId == message.id'),
      isTrue,
    );
    expect(body.contains('LocalConfig.startupMessageId = message.id'), isTrue);
  });

  test('本地 updateLog.md 保留手动入口，不在启动时弹', () {
    final about = read('lib/ui/about/about_activity.dart');
    expect(about.contains("'assets/docs/updateLog.md'"), isTrue);
    expect(about.contains("_showUpdateLog(context)"), isTrue);
    expect(File('assets/docs/updateLog.md').existsSync(), isTrue);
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
      expect(
        source.contains('【有意偏离上游】') ||
            source.contains('_showReadMenuHelp'),
        isTrue,
        reason: '${entry.key} 缺偏离注释',
      );
      for (final token in entry.value) {
        expect(
          source.contains(token),
          isTrue,
          reason: '${entry.key} 缺手动入口 $token',
        );
      }
      expect(
        source.contains('if (!LocalConfig.') &&
            source.contains('HelpVersionIsLast'),
        isFalse,
        reason: '${entry.key} 仍在首次自动弹窗',
      );
    }
  });
}
