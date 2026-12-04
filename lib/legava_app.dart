import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart'; // flutter_localization
import 'package:pip_kit/pip_kit.dart'; // iOS 系统画中画的宿主
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/app_router.dart';
import 'package:legava/ui/login/source_login_v2_dialog.dart';
import 'package:legava/ui/theme_adapter.dart';
import 'package:legava/utils/app_navigator_key.dart';
import 'package:legava/utils/localization_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:toastification/toastification.dart'; // ToastificationWrapper（全平台 Toast 支持）

/// 新阅 应用主 Widget
class LegavaApp extends StatefulWidget {
  const LegavaApp({super.key});

  @override
  State<LegavaApp> createState() => _LegavaAppState();
}

class _LegavaAppState extends State<LegavaApp>
    with WidgetsBindingObserver {
  /// 订阅原项目 RECREATE 事件（对应 Activity.recreate()）
  void Function()? _recreateSubscription;
  void Function()? _reLoginSubscription;
  void Function()? _ruleSubImportSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 设置语言切换回调（对应原项目语言变更后的重启逻辑）
    // 当调用 translate() 切换语言时，会触发此回调
    // 必须调用 setState() 重建 Widget 树，才能看到新的翻译
    // flutter_localization 1.0.0 起 FlutterLocalization 是 ChangeNotifier，
    // onTranslatedLanguage 已废弃（赋值会覆盖上一个回调）。改用 addListener，
    // 记得在 dispose 里 removeListener，否则实例是单例会泄漏监听。
    FlutterLocalization.instance.addListener(_onTranslatedLanguage);

    // 初始化 flutter_localization（配置 JSON 资源路径）
    AppLocalizationsConfig.init(
      defaultLocale: AppConfig.instance.localeNotifier.value,
    );

    // 监听 AppConfig.localeNotifier 变化，动态切换语言
    // 替代原项目的 appCtx.restart()，无需重启应用
    AppConfig.instance.localeNotifier.addListener(_onLocaleChanged);

    // 监听主题变更（对应原项目 postEvent(RECREATE) 触发 Activity.recreate()）
    // 主题色/主题模式变更时 ThemeConfig.applyTheme 会递增 themeNotifier，
    // 此监听器触发 MaterialApp 重建，使 ThemeAdapter.lightTheme/darkTheme/themeMode 重新求值
    AppConfig.instance.themeNotifier.addListener(_onThemeChanged);

    // 原项目 postEvent(RECREATE) 触发 Activity.recreate()，主题、字体缩放、
    // 沉浸式开关都会重新求值。本端之前只有 ConfigActivity 监听，且只
    // setState 设置页自己，MaterialApp 不重建 -> 改了设置看不到变化。
    // appRouter 是全局单例，重建 MaterialApp.router 不会丢路由栈。
    _recreateSubscription = observeEvent(EventBus.recreate, (_) {
      if (mounted) setState(() {});
    });

    // 书源脚本 java.reLoginView()：登录过期时弹出对应书源的登录框。
    // 上游由 Activity 监听；本端事件可能在任意页面发出，因此在 App 根节点
    // 用全局 navigator 打开对话框（与 java.showBrowser 的落地方式一致）。
    _reLoginSubscription = observeEvent(EventBus.reLoginView, (data) {
      final sourceKey = data is Map ? data['sourceKey']?.toString() ?? '' : '';
      if (sourceKey.isEmpty) return;
      final context = appNavigatorKey.currentContext;
      if (context == null) return;
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => SourceLoginV2Dialog(
            sourceKey: sourceKey,
            sourceType: 'bookSource',
          ),
        ),
      );
    });

    // 规则订阅自动更新发现新内容：打开在线导入页（上游 openImportUi）。
    // 事件带 type/url，但导入页会自行解析 URL 内容并弹出对应类型的导入对话框。
    _ruleSubImportSubscription = observeEvent(EventBus.ruleSubImport, (data) {
      final url = data is Map ? data['url']?.toString() ?? '' : '';
      if (url.isEmpty) return;
      unawaited(
        appRouter.push(
          '/onLineImport?url=${Uri.encodeComponent(url)}',
        ),
      );
    });
  }

  @override
  void didChangePlatformBrightness() {
    // 跟随系统模式下，系统亮度变化需要重建 MaterialApp：
    // ThemeAdapter.lightTheme/darkTheme 的 accent 是构建时确定的，
    // 且阅读页等依赖 isNightTheme 实时取色也需要重建。
    if (mounted && ThemeAdapter.themeMode == ThemeMode.system) {
      setState(() {});
    }
    super.didChangePlatformBrightness();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FlutterLocalization.instance.removeListener(_onTranslatedLanguage);
    AppConfig.instance.localeNotifier.removeListener(_onLocaleChanged);
    AppConfig.instance.themeNotifier.removeListener(_onThemeChanged);
    _recreateSubscription?.call();
    _reLoginSubscription?.call();
    _ruleSubImportSubscription?.call();
    super.dispose();
  }

  /// 语言切换回调（flutter_localization 翻译完成后触发）
  void _onTranslatedLanguage() {
    if (!mounted) return;
    setState(() {});
  }

  /// AppConfig.localeNotifier 变化回调
  ///
  /// 当用户在设置中切换语言时，AppConfig.language setter 会更新 localeNotifier，
  /// 此回调负责调用 flutter_localization 的 translate() 方法加载新语言资源，
  /// 然后通过 onTranslatedLanguage 回调触发 setState 重建 UI
  void _onLocaleChanged() {
    final locale = AppConfig.instance.localeNotifier.value;
    // 使用 flutter_localization 切换语言（会自动触发 onTranslatedLanguage 回调）
    AppLocalizationsConfig.changeLanguage(locale.languageCode);
    // 同步全局 AppI18n 资源（供无 BuildContext 的业务层访问）
    unawaited(AppI18n.changeLocale(locale));
  }

  /// AppConfig.themeNotifier 变化回调
  ///
  /// 主题色或主题模式变更时，ThemeConfig.applyTheme 递增 themeNotifier，
  /// 此回调触发 setState 重建 MaterialApp，使 ThemeAdapter 重新求值
  void _onThemeChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // 使用 ValueListenableBuilder 监听 localeNotifier 变化
    // 当语言切换时，重建 MaterialApp 以应用新的 locale
    return ValueListenableBuilder<Locale>(
      valueListenable: AppConfig.instance.localeNotifier,
      builder: (context, locale, _) {
        // 监听 themeNotifier 变化（主题色/主题模式切换时重建 MaterialApp）
        // 对应原项目 Activity.recreate()：使 ThemeAdapter.lightTheme/darkTheme/themeMode 重新求值
        return ValueListenableBuilder<int>(
          valueListenable: AppConfig.instance.themeNotifier,
          builder: (context, _, _) {
            // 使用 ToastificationWrapper 包裹 MaterialApp
            // 对应 AppLog 中 toastification.show() 的全局 Overlay 宿主
            // （toastification 3.x 要求应用根部包裹 ToastificationWrapper，
            //   否则 toastification.show() 抛出 _debugInitialized 断言异常）
            return ToastificationWrapper(
              child: MaterialApp.router(
                title: AppI18n.t('app_name'),
                debugShowCheckedModeBanner: false,
                // iOS 系统画中画：pip_kit 要求 PipHost 挂在 Navigator 之上，
                // 用于承载浮窗内容（Android 走自己的原生 PiP，不需要）
                builder: (context, child) {
                  var content = child ?? const SizedBox.shrink();
                  if (defaultTargetPlatform == TargetPlatform.iOS) {
                    content = PipHost(child: content);
                  }
                  // 全局字体大小（对应原项目 AppContextWrapper.fontScale）：
                  // fontScale 存 0~16（÷10），0 或超出 0.8~1.6 时跟随系统。
                  // 阅读页也从 MediaQuery 读这个值，与上游 spToPx 一致。
                  final configured = AppConfig.instance.fontScale / 10.0;
                  final scale = configured >= 0.8 && configured <= 1.6
                      ? configured
                      : MediaQuery.textScalerOf(context).scale(1.0);
                  return MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                    ),
                    child: content,
                  );
                },
                routerConfig: appRouter,
                theme: ThemeAdapter.lightTheme,
                darkTheme: ThemeAdapter.darkTheme,
                themeMode: ThemeAdapter.themeMode,
                // 国际化配置（使用 flutter_localization 提供的配置）
                localizationsDelegates: [
                  ...FlutterLocalization.instance.localizationsDelegates,
                  // 新包 Global* delegate：不补则非英语系统文案退回英文。
                  ...AppLocalizationsConfig.materialUiDelegates,
                ],
                supportedLocales: FlutterLocalization.instance.supportedLocales,
                locale: locale,
              ),
            );
          },
        );
      },
    );
  }
}
