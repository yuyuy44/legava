/// 欢迎页 - 对应原项目的 WelcomeActivity.kt
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/prefer_key.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/book/read/read_activity.dart';
import 'package:legado_flutter/ui/main/main_activity.dart';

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

  @override
  void initState() {
    super.initState();
    _initWelcomePage();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// 初始化欢迎页
  Future<void> _initWelcomePage() async {
    // 加载自定义背景图片配置
    await _loadBackgroundConfig();

    // 延迟600ms后跳转
    _timer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      _startMainActivity();
    });
  }

  /// 加载背景图片配置
  Future<void> _loadBackgroundConfig() async {
    final prefs = AppConfig.instance.prefs;
    final customWelcome = prefs.getBool(PreferKey.customWelcome) ?? false;
    if (!customWelcome) return;

    try {
      final isNight = AppConfig.instance.isNightTheme;
      String? imagePath;
      bool showText;
      bool showIcon;

      if (isNight) {
        // Dark theme
        imagePath = prefs.getString(PreferKey.welcomeImageDark);
        showText = prefs.getBool('welcomeShowTextDark') ?? true;
        showIcon = prefs.getBool('welcomeShowIconDark') ?? true;
      } else {
        imagePath = prefs.getString(PreferKey.welcomeImage);
        showText = prefs.getBool('welcomeShowText') ?? true;
        showIcon = prefs.getBool('welcomeShowIcon') ?? true;
      }

      if (imagePath != null && imagePath.isNotEmpty && mounted) {
        setState(() {
          _backgroundImagePath = imagePath;
          _showText = showText;
          _showIcon = showIcon;
        });
      }
    } catch (e) {
      // 忽略错误，使用默认背景
    }
  }

  /// 跳转到主页面
  Future<void> _startMainActivity() async {
    // 导航到主页面
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const MainActivity()));

    // 如果设置了默认进入阅读，且存在最后阅读的书籍
    final prefs = AppConfig.instance.prefs;
    final defaultToRead = prefs.getBool(PreferKey.defaultToRead) ?? false;
    if (defaultToRead) {
      final lastBook = await appDb.bookDao.getLastReadBook();
      if (lastBook != null && mounted) {
        // 跳转到阅读页面（对应原项目 Line 82-84）
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => TextReaderActivity(book: lastBook)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration:
            _backgroundImagePath != null &&
                File(_backgroundImagePath!).existsSync()
            ? BoxDecoration(
                image: DecorationImage(
                  image: FileImage(File(_backgroundImagePath!)),
                  fit: BoxFit.cover,
                ),
              )
            : null,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo 图标
              if (_showIcon)
                Icon(
                  Icons.menu_book,
                  size: 80,
                  color: Theme.of(context).colorScheme.primary,
                ),
              const SizedBox(height: 16),
              // 标题文字
              if (_showText)
                Text(
                  'Legado',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              const SizedBox(height: 8),
              // 副标题
              if (_showText)
                Text(
                  '开源阅读',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
            ],
          ),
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
