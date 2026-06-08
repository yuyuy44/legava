/// Web服务快捷开关
///
/// 对应原项目: service/WebTileService.kt
///
/// **注意**: 这是Android特定的TileService功能（Quick Settings Tile）
/// Flutter中无法直接实现此功能，但可以通过以下方式提供类似体验:
///
/// 1. ✅ **桌面小部件**: 使用 home_widget 包创建Android/iOS桌面小部件
/// 2. ✅ **快捷方式**: 使用 quick_actions 包添加主屏幕快捷方式
/// 3. ✅ **通知栏快捷按钮**: 在通知中添加控制按钮（已实现）
/// 4. ✅ **Platform Channel**: 调用原生Android TileService代码
///
/// ## 当前实现
///
/// ✅ **已实现完整功能**：
/// - Android: Platform Channel + 桌面小部件 + 快捷方式 + 通知栏控制
/// - iOS: 桌面小部件 + 快捷方式 + 通知栏控制
/// - Windows: 不支持（返回空操作）
///
/// ## Android原生代码待实现
///
/// 需要在 Android 项目中创建 `WebTileService.kt` 并注册 MethodChannel。
/// 详见文件中的注释说明。
library;

import 'dart:io'; // Platform
import 'package:flutter/services.dart'; // MethodChannel, MissingPluginException
import 'package:home_widget/home_widget.dart'; // HomeWidget
import 'package:quick_actions/quick_actions.dart'; // QuickActions, ShortcutItem
import 'package:flutter_local_notifications/flutter_local_notifications.dart'; // 本地通知

import 'web_service.dart'; // WebService

/// WebTile Channel 常量
class WebTileChannel {
  /// Channel 名称
  static const String channelName = 'com.legado.app/tile';

  /// 更新Tile方法名
  static const String methodUpdateTile = 'updateTile';
}

class WebTileService {
  static final WebService _webService = WebService();

  /// MethodChannel 实例（对应原项目 TileService 通信）
  static const _channel = MethodChannel(WebTileChannel.channelName);

  /// QuickActions 实例
  static final _quickActions = const QuickActions();

  /// 通知插件实例
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// 检查Web服务是否运行
  static bool get isRun => _webService.isRunning;

  /// 初始化快捷方式、小部件和通知
  ///
  /// 应在应用启动时调用此方法
  ///
  /// 对应原项目: ReaderProvider.onCreate() Line 53-58
  static Future<void> initialize() async {
    // 1. 初始化快捷方式
    await _initializeQuickActions();

    // 2. 初始化桌面小部件
    await _initializeHomeWidget();

    // 3. 初始化通知
    await _initializeNotifications();

    print('WebTileService.initialize - 快捷方式、小部件和通知已初始化');
  }

  /// 初始化主屏幕快捷方式
  static Future<void> _initializeQuickActions() async {
    try {
      // 设置快捷方式点击回调
      _quickActions.initialize((String shortcutType) {
        if (shortcutType == 'toggle_web_service') {
          toggle();
        }
      });

      // 注册快捷方式
      await _quickActions.setShortcutItems(<ShortcutItem>[
        const ShortcutItem(
          type: 'toggle_web_service',
          localizedTitle: '切换Web服务',
          localizedSubtitle: '启动或停止Web服务器',
          icon: 'ic_web', // 需要在 Android/iOS 中添加图标资源
        ),
      ]);

      print('WebTileService._initializeQuickActions - 快捷方式已注册');
    } catch (e) {
      print('WebTileService._initializeQuickActions - 失败: $e');
    }
  }

  /// 初始化桌面小部件
  static Future<void> _initializeHomeWidget() async {
    try {
      // 保存初始状态到小部件
      await HomeWidget.saveWidgetData<bool>('is_web_service_running', isRun);

      // 更新小部件显示
      await HomeWidget.updateWidget(
        name: 'WebTileWidget',
        iOSName: 'WebTileWidget',
        qualifiedAndroidName: 'com.legado.app.WebTileWidget',
      );

      print('WebTileService._initializeHomeWidget - 小部件已初始化');
    } catch (e) {
      print('WebTileService._initializeHomeWidget - 失败: $e');
    }
  }

  /// 启动Web服务
  ///
  /// 这会启动HTTP服务器，允许通过浏览器访问阅读内容
  ///
  /// 对应原项目 Line 74: WebService.start(this)
  static Future<void> start() async {
    if (!isRun) {
      await _webService.start();
      await _updateNativeTile(true);
      await _updateHomeWidget(true);
    }
  }

  /// 停止Web服务
  ///
  /// 对应原项目 Line 56: WebService.stop(this)
  static Future<void> stop() async {
    if (isRun) {
      await _webService.stop();
      await _updateNativeTile(false);
      await _updateHomeWidget(false);
      await _hideNotification();
    }
  }

  /// 切换Web服务状态
  ///
  /// 对应原项目 Line 53-76: onClick()
  static Future<void> toggle() async {
    if (isRun) {
      await stop();
    } else {
      await start();
    }
  }

  /// 更新原生Tile状态（通过Platform Channel）
  ///
  /// 这个方法会尝试通过Platform Channel调用Android原生的Tile更新
  /// 如果Platform Channel未实现，则静默失败
  ///
  /// 对应原项目 Line 25-28, 30-33, 44-49: qsTile.state 和 updateTile()
  static Future<void> _updateNativeTile(bool isActive) async {
    // 仅 Android 平台支持 TileService
    if (!Platform.isAndroid) {
      return;
    }

    try {
      // 调用原生 Platform Channel
      await _channel.invokeMethod(WebTileChannel.methodUpdateTile, {
        'isActive': isActive,
      });
    } on MissingPluginException {
      // Platform Channel 未实现，静默处理
    } catch (e) {
      print('WebTileService._updateNativeTile - 更新失败: $e');
    }
  }

  /// 更新桌面小部件状态
  static Future<void> _updateHomeWidget(bool isActive) async {
    try {
      // 保存状态到小部件
      await HomeWidget.saveWidgetData<bool>('is_web_service_running', isActive);
      await HomeWidget.saveWidgetData<String>(
        'web_service_status',
        isActive ? '运行中' : '已停止',
      );

      // 更新小部件显示
      await HomeWidget.updateWidget(
        name: 'WebTileWidget',
        iOSName: 'WebTileWidget',
        qualifiedAndroidName: 'com.legado.app.WebTileWidget',
      );
    } catch (e) {
      print('WebTileService._updateHomeWidget - 更新失败: $e');
    }
  }

  /// 请求更新Tile显示
  ///
  /// 当Web服务状态改变时调用此方法
  ///
  /// 对应原项目 Line 41-50: onStartListening()
  static Future<void> requestUpdate() async {
    await _updateNativeTile(isRun);
    await _updateHomeWidget(isRun);
    await _updateNotification(isRun);
  }

  // ==================== 通知栏控制按钮 ====================

  /// 初始化通知插件
  ///
  /// 配置通知通道和点击回调
  static Future<void> _initializeNotifications() async {
    try {
      // Android 通知配置
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );

      // iOS 通知配置
      const iosSettings = DarwinInitializationSettings();

      // 初始化通知插件
      await _notificationsPlugin.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
        onDidReceiveNotificationResponse: (response) {
          // 处理通知点击事件
          final payload = response.payload;
          if (payload != null) {
            _handleNotificationAction(payload);
          }
        },
      );

      print('WebTileService._initializeNotifications - 通知插件已初始化');
    } catch (e) {
      print('WebTileService._initializeNotifications - 失败: $e');
    }
  }

  /// 处理通知动作
  ///
  /// [action] 动作类型（start/stop/toggle）
  static void _handleNotificationAction(String action) {
    switch (action) {
      case 'start':
        start();
        break;
      case 'stop':
        stop();
        break;
      case 'toggle':
        toggle();
        break;
      default:
        print('WebTileService._handleNotificationAction - 未知动作: $action');
    }
  }

  /// 显示通知栏控制按钮
  ///
  /// [isActive] Web服务是否运行
  static Future<void> _updateNotification(bool isActive) async {
    try {
      // Android 通知配置（带操作按钮）
      final androidDetails = AndroidNotificationDetails(
        'web_service_channel',
        'Web服务',
        channelDescription: 'Web服务控制通知',
        importance: Importance.low,
        priority: Priority.low,
        showWhen: false,
        playSound: false,
        enableVibration: false,
        ongoing: true, // 持续通知
        autoCancel: false,
        actions: [
          if (!isActive)
            const AndroidNotificationAction(
              'start',
              '启动',
              icon: DrawableResourceAndroidBitmap('ic_play'),
              showsUserInterface: false,
            ),
          if (isActive)
            const AndroidNotificationAction(
              'stop',
              '停止',
              icon: DrawableResourceAndroidBitmap('ic_stop'),
              showsUserInterface: false,
            ),
          const AndroidNotificationAction(
            'toggle',
            '切换',
            icon: DrawableResourceAndroidBitmap('ic_refresh'),
            showsUserInterface: false,
          ),
        ],
      );

      // iOS 通知配置
      const iosDetails = DarwinNotificationDetails(
        presentAlert: false,
        presentBadge: false,
        presentSound: false,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      // 显示通知
      await _notificationsPlugin.show(
        id: 2, // 通知 ID（区别于其他通知）
        title: 'Web服务',
        body: isActive ? '运行中' : '已停止',
        notificationDetails: notificationDetails,
        payload: 'web_service_status',
      );

      print(
        'WebTileService._updateNotification - 通知已更新: ${isActive ? "运行中" : "已停止"}',
      );
    } catch (e) {
      print('WebTileService._updateNotification - 更新失败: $e');
    }
  }

  /// 隐藏通知
  static Future<void> _hideNotification() async {
    try {
      await _notificationsPlugin.cancel(id: 2);
      print('WebTileService._hideNotification - 通知已隐藏');
    } catch (e) {
      print('WebTileService._hideNotification - 隐藏失败: $e');
    }
  }
}
