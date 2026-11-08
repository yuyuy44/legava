/// 欢迎页 - 对应原项目的 WelcomeActivity.kt
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/book/read/open_read_book.dart';
import 'package:legava/ui/main/main_activity.dart';

/// 欢迎页（启动页）
class WelcomeActivity extends StatefulWidget {
  const WelcomeActivity({super.key});

  @override
  State<WelcomeActivity> createState() => _WelcomeActivityState();
}

class _WelcomeActivityState extends State<WelcomeActivity> {
  Timer? _timer;
  bool _showText = true;
  bool _showIcon = true;
  String? _backgroundImagePath;

  /// 背景图是否真实存在。
  ///
  /// 原先在 build() 里直接 `File(path).existsSync()`，会在首屏渲染的关键路径上
  /// 发起一次同步系统调用。改为在异步加载配置时校验一次并缓存结果。
  bool _backgroundImageExists = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initWelcomePage());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// 初始化欢迎页
  Future<void> _initWelcomePage() async {
    // FLAG_ACTIVITY_BROUGHT_TO_FRONT 处理
    // 对应原项目 WelcomeActivity：从桌面重启时直接 finish，避免重复实例化入口类
    if (Platform.isAndroid) {
      try {
        const platform = MethodChannel('com.legava.flutter/platform');
        final broughtToFront =
            await platform.invokeMethod<bool>('isBroughtToFront') ?? false;
        if (broughtToFront && mounted) {
          Navigator.of(context).pop();
          return;
        }
      } catch (_) {}
    }

    // 加载自定义背景图片配置
    await _loadBackgroundConfig();

    // 对应原项目 WelcomeActivity: getPrefInt(PreferKey.welcomeShowTime, 500)，
    // 0 表示不显示欢迎页、直接进主界面；此前本端硬编码 600ms 且不可配。
    final showTime = AppConfig.instance.welcomeShowTime;
    if (showTime <= 0) {
      if (mounted) unawaited(_startMainActivity());
      return;
    }
    _timer = Timer(Duration(milliseconds: showTime), () {
      if (!mounted) return;
      unawaited(_startMainActivity());
    });
  }

  /// 加载背景图片与文字/图标开关（对应原项目 upBackgroundImage）
  ///
  /// 上游 08/04 修复：文字/图标开关必须在非自定义背景下也读取，
  /// 否则用户关闭「显示文字」后仍会看到文字。
  Future<void> _loadBackgroundConfig() async {
    final prefs = AppConfig.instance.prefs;
    final customWelcome = prefs.getBool(PreferKey.customWelcome) ?? false;

    try {
      final isNight = AppConfig.instance.isNightTheme;
      String? imagePath;
      bool showText;
      bool showIcon;

      if (isNight) {
        imagePath = prefs.getString(PreferKey.welcomeImageDark);
        showText = prefs.getBool('welcomeShowTextDark') ?? true;
        showIcon = prefs.getBool('welcomeShowIconDark') ?? true;
      } else {
        imagePath = prefs.getString(PreferKey.welcomeImage);
        showText = prefs.getBool('welcomeShowText') ?? true;
        showIcon = prefs.getBool('welcomeShowIcon') ?? true;
      }

      var imageExists = false;
      if (customWelcome && imagePath != null && imagePath.isNotEmpty) {
        // 本方法已是 async，在此校验可把同步 IO 移出 build()
        imageExists = await File(imagePath).exists();
      }
      if (!mounted) return;
      setState(() {
        _backgroundImagePath = customWelcome ? imagePath : null;
        _backgroundImageExists = imageExists;
        _showText = showText;
        _showIcon = showIcon;
      });
    } catch (e) {
      // 忽略错误，使用默认背景
    }
  }

  /// 跳转到主页面（对应原项目 startMainActivity）
  Future<void> _startMainActivity() async {
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const MainActivity()));

    // 如果设置了默认进入阅读，且存在最后阅读的书籍
    final prefs = AppConfig.instance.prefs;
    final defaultToRead = prefs.getBool(PreferKey.defaultToRead) ?? false;
    if (defaultToRead) {
      final lastBook = await appDb.bookDao.getLastReadBook();
      if (lastBook != null && mounted) {
        await openReadBook(context, book: lastBook);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 WelcomeActivity.kt:33-34:
    //   binding.ivBook.setColorFilter(accentColor)
    //   binding.vwTitleLine.setBackgroundColor(accentColor)
    // accentColor 来自 ThemeStore.accentColor(context) = ThemeConfig.getAccentColor()
    final accentColor = Color(ThemeConfig.getAccentColor());

    return Scaffold(
      body: DecoratedBox(
        decoration: _backgroundImageExists
            ? BoxDecoration(
                image: DecorationImage(
                  // 按屏幕宽度降采样，避免高分辨率背景图全量解码浪费内存
                  // （对应原项目 Glide 自动降采样到 View 尺寸）
                  image: ResizeImage(
                    FileImage(File(_backgroundImagePath!)),
                    width:
                        (MediaQuery.sizeOf(context).width *
                                MediaQuery.devicePixelRatioOf(context))
                            .round(),
                  ),
                  fit: BoxFit.cover,
                ),
              )
            : const BoxDecoration(),
        // 对应原项目 activity_welcome.xml: ConstraintLayout 竖直排列
        child: Column(
          children: [
            // 上方弹性空间（对应原项目 vertical_bias="0.4"）
            const Spacer(flex: 4),
            // 标题区域：竖线 + 竖排"阅读" + 竖排"享受美好时光"
            // 对应原项目 activity_welcome.xml: ConstraintLayout(tv_legado)
            // 原项目使用 android:ems="1" 实现竖排文字
            if (_showText)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 左侧竖线装饰（对应原项目 vw_title_line: 6dp宽，accent颜色）
                    Container(
                      width: 6,
                      constraints: const BoxConstraints(
                        // 与标题文字高度对齐（49sp * 2行 + 行间距）
                        minHeight: 49 * 2.2,
                      ),
                      color: accentColor,
                    ),
                    const SizedBox(width: 6),
                    // 竖排标题"阅读"（对应原项目 tv_title: 49sp, ems="1"）
                    // ems="1" 表示每行只显示一个字符，实现竖排效果
                    Text(
                      'welcome_title'.getString(context),
                      style: TextStyle(
                        fontSize: 49,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                        height: 1.1,
                        letterSpacing: 0,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(width: 6),
                    // 竖排副标题"享受美好时光"（对应原项目 tv_sub_title: 16sp, marginTop=60dp, ems="1"）
                    Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child: Text(
                        'welcome_subtitle'.getString(context),
                        style: TextStyle(
                          fontSize: 16,
                          color: accentColor,
                          height: 1.1,
                          letterSpacing: 0,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            // 中间弹性空间
            const Spacer(),
            // 图标（对应原项目 iv_book: 120dp, icon_read_book, accent颜色滤镜）
            if (_showIcon)
              Icon(Icons.auto_stories, size: 120, color: accentColor),
            const Spacer(),
            // 底部公众号信息（对应原项目 tv_gzh: AccentTextView, marginBottom=32dp）
            // 原项目文本: "关注公众号[开源阅读]\n看文章点广告支持作者"
            if (_showText)
              Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'follow_official_account'.getString(context),
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                          TextSpan(
                            text: AppI18n.t('official_account'),
                            style: TextStyle(fontSize: 14, color: accentColor),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () {
                                unawaited(
                                  Clipboard.setData(
                                    ClipboardData(
                                      text: AppI18n.t('official_account'),
                                    ),
                                  ),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      AppI18n.t('official_account_copied'),
                                    ),
                                  ),
                                );
                              },
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      AppI18n.t('ad_support_author'),
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Launcher 别名（用于 Android Manifest）
class Launcher1 extends WelcomeActivity {
  const Launcher1({super.key});
}

class Launcher2 extends WelcomeActivity {
  const Launcher2({super.key});
}

class Launcher3 extends WelcomeActivity {
  const Launcher3({super.key});
}

class Launcher4 extends WelcomeActivity {
  const Launcher4({super.key});
}

class Launcher5 extends WelcomeActivity {
  const Launcher5({super.key});
}

class Launcher6 extends WelcomeActivity {
  const Launcher6({super.key});
}
