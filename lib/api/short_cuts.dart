import 'dart:io'; // Platform
import 'package:flutter/services.dart'; // MethodChannel

/// 快捷方式管理（对应原项目 api/ShortCuts.kt）
///
/// **注意**：此功能为平台特定功能，需要原生代码支持。
///
/// 原项目位置：io.legado.app.api.ShortCuts (Line 1-63)
///
/// 原项目功能：
/// - 创建书架快捷方式
/// - 创建最近阅读快捷方式
/// - 创建朗读快捷方式
///
/// ## Flutter 跨平台实现方案
///
/// ### Android
/// 使用 MethodChannel 调用原生 ShortcutManagerCompat
///
/// ### iOS
/// 使用 UIApplicationShortcutItem（需要原生代码）
///
/// ### Windows
/// 不支持快捷方式（或使用开始菜单磁贴）
///
/// ## 当前状态
///
/// ✅ **已实现框架**：提供跨平台接口，但需要原生代码配合
/// - Android: 需要在 MainActivity 中注册 MethodChannel
/// - iOS: 需要在 AppDelegate 中注册 MethodChannel
/// - Windows: 返回空操作
///
/// ## 与原项目的映射关系
///
/// | 原项目方法 | Flutter 方法 | 说明 |
/// |-----------|-------------|------|
/// | `buildShortCuts(context)` | `buildShortCuts()` | 构建所有快捷方式 |
/// | `buildBookShelfShortCutInfo` | `_buildBookShelfShortCutInfo` | 书架快捷方式 |
/// | `buildReadBookShortCutInfo` | `_buildReadBookShortCutInfo` | 最近阅读快捷方式 |
/// | `buildReadAloudShortCutInfo` | `_buildReadAloudShortCutInfo` | 朗读快捷方式 |
///
/// ## 参考实现
///
/// - Android 原生实现：[ShortCuts.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/api/ShortCuts.kt)
/// - Flutter MethodChannel：待实现
class ShortCuts {
  /// MethodChannel 名称
  static const _channel = MethodChannel('com.legado.shortcuts');

  /// 构建快捷方式（跨平台）
  ///
  /// 对应原项目 Line 53-61:
  /// ```kotlin
  /// fun buildShortCuts(context: Context) {
  ///     ShortcutManagerCompat.setDynamicShortcuts(
  ///         context, listOf(
  ///             buildReadBookShortCutInfo(context),
  ///             buildReadAloudShortCutInfo(context),
  ///             buildBookShelfShortCutInfo(context)
  ///         )
  ///     )
  /// }
  /// ```
  ///
  /// **注意**：此方法需要原生代码支持
  /// - Android: 在 MainActivity 中注册 MethodChannel
  /// - iOS: 在 AppDelegate 中注册 MethodChannel
  /// - Windows: 返回空操作
  static Future<void> buildShortCuts() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        // 构建快捷方式信息列表（对应原项目 Line 54-60）
        final shortcuts = [
          _buildReadBookShortCutInfo(),
          _buildReadAloudShortCutInfo(),
          _buildBookShelfShortCutInfo(),
        ];
        // 调用原生代码构建快捷方式
        await _channel.invokeMethod('buildShortcuts', shortcuts);
        print('✅ 快捷方式构建成功 (${Platform.operatingSystem})');
      } else {
        // Windows/Linux/macOS 不支持
        print('ℹ️ 当前平台不支持快捷方式: ${Platform.operatingSystem}');
      }
    } on PlatformException catch (e) {
      print('❌ 快捷方式构建失败: ${e.message}');
    } catch (e) {
      print('❌ 快捷方式构建异常: $e');
    }
  }

  /// 构建书架快捷方式信息（内部使用）
  ///
  /// 对应原项目 Line 21-29:
  /// ```kotlin
  /// private fun buildBookShelfShortCutInfo(context: Context): ShortcutInfoCompat {
  ///     val bookShelfIntent = buildIntent<MainActivity>(context)
  ///     return ShortcutInfoCompat.Builder(context, "bookshelf")
  ///         .setShortLabel(context.getString(R.string.bookshelf))
  ///         .setLongLabel(context.getString(R.string.bookshelf))
  ///         .setIcon(IconCompat.createWithResource(context, R.drawable.icon_read_book))
  ///         .setIntent(bookShelfIntent)
  ///         .build()
  /// }
  /// ```
  static Map<String, dynamic> _buildBookShelfShortCutInfo() {
    return {
      'id': 'bookshelf',
      'shortLabel': '书架',
      'longLabel': '书架',
      'action': 'open_bookshelf', // 自定义动作标识
    };
  }

  /// 构建最近阅读快捷方式信息（内部使用）
  ///
  /// 对应原项目 Line 31-40:
  /// ```kotlin
  /// private fun buildReadBookShortCutInfo(context: Context): ShortcutInfoCompat {
  ///     val bookShelfIntent = buildIntent<MainActivity>(context)
  ///     val readBookIntent = buildIntent<ReadBookActivity>(context)
  ///     return ShortcutInfoCompat.Builder(context, "lastRead")
  ///         .setShortLabel(context.getString(R.string.last_read))
  ///         .setLongLabel(context.getString(R.string.last_read))
  ///         .setIcon(IconCompat.createWithResource(context, R.drawable.icon_read_book))
  ///         .setIntents(arrayOf(bookShelfIntent, readBookIntent))
  ///         .build()
  /// }
  /// ```
  static Map<String, dynamic> _buildReadBookShortCutInfo() {
    return {
      'id': 'lastRead',
      'shortLabel': '最近阅读',
      'longLabel': '最近阅读',
      'action': 'open_last_read', // 自定义动作标识
      'intents': ['open_bookshelf', 'open_reader'], // 多意图栈
    };
  }

  /// 构建朗读快捷方式信息（内部使用）
  ///
  /// 对应原项目 Line 42-51:
  /// ```kotlin
  /// private fun buildReadAloudShortCutInfo(context: Context): ShortcutInfoCompat {
  ///     val readAloudIntent = buildIntent<SharedReceiverActivity>(context)
  ///     readAloudIntent.putExtra("action", "readAloud")
  ///     return ShortcutInfoCompat.Builder(context, "readAloud")
  ///         .setShortLabel(context.getString(R.string.read_aloud))
  ///         .setLongLabel(context.getString(R.string.read_aloud))
  ///         .setIcon(IconCompat.createWithResource(context, R.drawable.icon_read_book))
  ///         .setIntent(readAloudIntent)
  ///         .build()
  /// }
  /// ```
  static Map<String, dynamic> _buildReadAloudShortCutInfo() {
    return {
      'id': 'readAloud',
      'shortLabel': '朗读',
      'longLabel': '朗读',
      'action': 'start_read_aloud', // 自定义动作标识
      'extra': {'action': 'readAloud'}, // 额外参数
    };
  }
}
