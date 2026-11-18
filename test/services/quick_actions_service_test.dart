import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/quick_actions_service.dart';

/// 主屏幕快捷方式（对齐上游 ShortCuts.kt 的三项动态快捷方式）
void main() {
  test('注册三项快捷方式：最近阅读 / 朗读 / 书架，文案走 i18n', () {
    final source = File(
      'lib/services/quick_actions_service.dart',
    ).readAsStringSync();
    expect(source.contains("static const String lastRead = 'lastRead';"), isTrue);
    expect(source.contains("static const String readAloud = 'readAloud';"), isTrue);
    expect(source.contains("static const String bookshelf = 'bookshelf';"), isTrue);
    for (final key in ['last_read', 'read_aloud', 'bookshelf']) {
      expect(
        source.contains("AppI18n.t('$key')"),
        isTrue,
        reason: key,
      );
    }
  });

  test('Windows 平台跳过注册；启动时在 main 中调用', () {
    final service = File(
      'lib/services/quick_actions_service.dart',
    ).readAsStringSync();
    expect(
      service.contains('if (!Platform.isAndroid && !Platform.isIOS) return;'),
      isTrue,
    );
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('QuickActionsService.register()'), isTrue);
  });

  test('三项点击都能分发到对应 type', () {
    final received = <String>[];
    QuickActionsService.onActionForTest = received.add;
    addTearDown(() => QuickActionsService.onActionForTest = null);

    for (final type in [
      QuickActionsService.lastRead,
      QuickActionsService.readAloud,
      QuickActionsService.bookshelf,
    ]) {
      QuickActionsService.handleAction(type);
    }

    expect(received, [
      QuickActionsService.lastRead,
      QuickActionsService.readAloud,
      QuickActionsService.bookshelf,
    ]);
  });
}
