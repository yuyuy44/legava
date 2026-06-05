/// 配置页面 - 对应原 Android 项目的 ConfigActivity.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/constants/event_bus.dart' as event_bus_constants;
import 'package:legado_flutter/utils/event_bus_extensions.dart';
import 'config_tag.dart';
import 'other_config_fragment.dart';
import 'theme_config_fragment.dart';
import 'backup_config_fragment.dart';
import 'cover_config_fragment.dart';
import 'welcome_config_fragment.dart';

/// 配置页面
class ConfigActivity extends ConsumerStatefulWidget {
  /// 配置标签
  final String configTag;

  const ConfigActivity({super.key, required this.configTag});

  @override
  ConsumerState<ConfigActivity> createState() => _ConfigActivityState();
}

class _ConfigActivityState extends ConsumerState<ConfigActivity> {
  StreamSubscription? _recreateSubscription;

  @override
  void initState() {
    super.initState();
    // 监听 RECREATE 事件（对应原项目 ConfigActivity.observeLiveBus 中的 RECREATE 监听）
    _recreateSubscription = eventBus.listen(
      event_bus_constants.EventBus.recreate,
      (_) {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  @override
  void dispose() {
    _recreateSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_getTitle(widget.configTag))),
      body: _buildConfigContent(widget.configTag),
    );
  }

  /// 根据配置标签获取标题
  String _getTitle(String configTag) {
    switch (configTag) {
      case ConfigTag.otherConfig:
        return '其他设置';
      case ConfigTag.themeConfig:
        return '主题设置';
      case ConfigTag.backupConfig:
        return '备份设置';
      case ConfigTag.coverConfig:
        return '封面设置';
      case ConfigTag.welcomeConfig:
        return '启动页设置';
      default:
        return '配置';
    }
  }

  /// 根据配置标签构建内容
  Widget _buildConfigContent(String configTag) {
    switch (configTag) {
      case ConfigTag.otherConfig:
        return const OtherConfigFragment();
      case ConfigTag.themeConfig:
        return const ThemeConfigFragment();
      case ConfigTag.backupConfig:
        return const BackupConfigFragment();
      case ConfigTag.coverConfig:
        return const CoverConfigFragment();
      case ConfigTag.welcomeConfig:
        return const WelcomeConfigFragment();
      default:
        return const Center(child: Text('未知的配置类型'));
    }
  }
}
