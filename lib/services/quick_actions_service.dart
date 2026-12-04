import 'dart:async';
import 'dart:io';

import 'package:quick_actions/quick_actions.dart';

import '../constants/app_log.dart';
import '../data/app_database.dart';
import '../receivers/shared_receiver_activity.dart';
import '../ui/app_router.dart';
import '../utils/app_i18n.dart';

/// 主屏幕快捷方式（对应上游 `ShortCuts.kt`）
///
/// 上游注册三项动态快捷方式：最近阅读 / 朗读 / 书架，在
/// `ReaderProvider.onCreate` 时调用。本端在启动时注册同一组。
/// Windows 不支持系统快捷方式，直接跳过。
class QuickActionsService {
  QuickActionsService._();

  static const String lastRead = 'lastRead';
  static const String readAloud = 'readAloud';
  static const String bookshelf = 'bookshelf';

  static const QuickActions _actions = QuickActions();
  static bool _initialized = false;

  /// 供测试注入的导航/动作回调，避免单测依赖路由与数据库
  static void Function(String type)? onActionForTest;

  static Future<void> register() async {
    if (_initialized) return;
    if (!Platform.isAndroid && !Platform.isIOS) return;
    _initialized = true;

    try {
      await _actions.initialize(handleAction);
      await _actions.setShortcutItems([
        ShortcutItem(
          type: lastRead,
          localizedTitle: AppI18n.t('last_read'),
          localizedSubtitle: AppI18n.t('shortcut_last_read_subtitle'),
        ),
        ShortcutItem(
          type: readAloud,
          localizedTitle: AppI18n.t('read_aloud'),
          localizedSubtitle: AppI18n.t('shortcut_read_aloud_subtitle'),
        ),
        ShortcutItem(
          type: bookshelf,
          localizedTitle: AppI18n.t('bookshelf'),
          localizedSubtitle: AppI18n.t('shortcut_bookshelf_subtitle'),
        ),
      ]);
    } catch (e) {
      AppLog().put('注册快捷方式失败\n$e', error: e);
    }
  }

  /// 处理快捷方式点击（对应上游各 ShortcutInfo 的 Intent）
  static void handleAction(String type) {
    final testHandler = onActionForTest;
    if (testHandler != null) {
      testHandler(type);
      return;
    }
    unawaited(_handleActionAsync(type));
  }

  static Future<void> _handleActionAsync(String type) async {
    try {
      switch (type) {
        case lastRead:
          // 上游 lastRead 是 MainActivity + ReadBookActivity 的返回栈，
          // 本端路由等价：先回到书架，再打开最近阅读的书。
          final book = await appDb.bookDao.getLastReadBook();
          if (book == null) {
            appRouter.go('/');
            return;
          }
          appRouter.go('/');
          appRouter.go('/reader/${Uri.encodeComponent(book.bookUrl)}');
          break;
        case readAloud:
          // 上游 SharedReceiverActivity(action=readAloud)
          await SharedReceiverActivity.handleReadAloudRequest();
          break;
        case bookshelf:
          // 上游 MainActivity
          appRouter.go('/');
          break;
      }
    } catch (e) {
      AppLog().put('处理快捷方式失败: $type\n$e', error: e);
    }
  }
}
