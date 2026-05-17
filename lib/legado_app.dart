import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart'; // flutter_localization
import 'package:legado_flutter/ui/app_router.dart';
import 'package:legado_flutter/ui/theme_adapter.dart';
import 'package:legado_flutter/ui/localization_config.dart';

/// Legado 应用主 Widget
class LegadoApp extends StatefulWidget {
  const LegadoApp({super.key});

  @override
  State<LegadoApp> createState() => _LegadoAppState();
}

class _LegadoAppState extends State<LegadoApp> {
  @override
  void initState() {
    super.initState();
    // 设置语言切换回调（对应原项目语言变更后的重启逻辑）
    // 当调用 translate() 切换语言时，会触发此回调
    // 必须调用 setState() 重建 Widget 树，才能看到新的翻译
    FlutterLocalization.instance.onTranslatedLanguage = _onTranslatedLanguage;

    // 初始化 flutter_localization（配置 JSON 资源路径）
    AppLocalizationsConfig.init(
      defaultLocale: const Locale('zh'), // 默认使用简体中文
    );
  }

  /// 语言切换回调
  void _onTranslatedLanguage(Locale? locale) {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // 使用 go_router 配置路由
    return MaterialApp.router(
      title: '开源阅读',
      debugShowCheckedModeBanner: false,
      routerConfig: appRouter,
      theme: ThemeAdapter.lightTheme,
      darkTheme: ThemeAdapter.darkTheme,
      themeMode: ThemeAdapter.themeMode,
      // 国际化配置（使用 flutter_localization 提供的配置）
      localizationsDelegates:
          FlutterLocalization.instance.localizationsDelegates,
      supportedLocales: FlutterLocalization.instance.supportedLocales,
      locale: FlutterLocalization.instance.currentLocale,
    );
  }
}
