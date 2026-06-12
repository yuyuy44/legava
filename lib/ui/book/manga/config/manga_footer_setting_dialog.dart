import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/constants/event_bus.dart' as event_bus; // EventBus, postEvent
import 'dart:convert'; // jsonDecode, jsonEncode
import 'manga_footer_config.dart';

/// 漫画底部设置对话框 - 对应原项目 MangaFooterSettingDialog.kt
///
/// 实现功能：
/// - 章节标签显示开关
/// - 章节名称显示开关
/// - 页码显示开关
/// - 进度比例显示开关
/// - 底部对齐方式（居中/居左）
/// - 底部栏显示/隐藏
class MangaFooterSettingDialog extends ConsumerStatefulWidget {
  const MangaFooterSettingDialog({super.key});

  @override
  ConsumerState<MangaFooterSettingDialog> createState() =>
      _MangaFooterSettingDialogState();
}

class _MangaFooterSettingDialogState
    extends ConsumerState<MangaFooterSettingDialog> {
  late MangaFooterConfig config;

  @override
  void initState() {
    super.initState();
    // 从 AppConfig 加载配置（对应原项目 Line 20-21）
    final configJson = AppConfig.instance.mangaFooterConfig;
    if (configJson.isNotEmpty) {
      try {
        final Map<String, dynamic> data = jsonDecode(configJson);
        config = MangaFooterConfig.fromJson(data);
      } catch (e) {
        config = MangaFooterConfig();
      }
    } else {
      config = MangaFooterConfig();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('底部设置'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 章节标签
            SwitchListTile(
              title: const Text('隐藏章节标签'),
              value: config.hideChapterLabel,
              onChanged: (value) {
                setState(() {
                  config.hideChapterLabel = value;
                });
                // 对应原项目 postEvent(EventBus.UP_MANGA_CONFIG, config)
                event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
              },
            ),
            // 章节号（对应原项目 hideChapter）
            SwitchListTile(
              title: const Text('隐藏章节号'),
              value: config.hideChapter,
              onChanged: (value) {
                setState(() {
                  config.hideChapter = value;
                });
                event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
              },
            ),
            // 章节名称
            SwitchListTile(
              title: const Text('隐藏章节名称'),
              value: config.hideChapterName,
              onChanged: (value) {
                setState(() {
                  config.hideChapterName = value;
                });
                event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
              },
            ),
            // 页码标签
            SwitchListTile(
              title: const Text('隐藏页码标签'),
              value: config.hidePageNumberLabel,
              onChanged: (value) {
                setState(() {
                  config.hidePageNumberLabel = value;
                });
                event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
              },
            ),
            // 页码
            SwitchListTile(
              title: const Text('隐藏页码'),
              value: config.hidePageNumber,
              onChanged: (value) {
                setState(() {
                  config.hidePageNumber = value;
                });
                event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
              },
            ),
            // 进度比例标签
            SwitchListTile(
              title: const Text('隐藏进度比例标签'),
              value: config.hideProgressRatioLabel,
              onChanged: (value) {
                setState(() {
                  config.hideProgressRatioLabel = value;
                });
                event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
              },
            ),
            // 进度比例
            SwitchListTile(
              title: const Text('隐藏进度比例'),
              value: config.hideProgressRatio,
              onChanged: (value) {
                setState(() {
                  config.hideProgressRatio = value;
                });
                event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
              },
            ),
            const Divider(),
            // 底部对齐方式
            ListTile(
              title: const Text('对齐方式'),
              subtitle: RadioGroup<int>(
                onChanged: (value) {
                  setState(() {
                    config.footerOrientation = value!;
                  });
                  event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Radio<int>(
                            value: 0, // ALIGN_LEFT
                          ),
                          const Text('居左'),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Radio<int>(
                            value: 1, // ALIGN_CENTER
                          ),
                          const Text('居中'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            // 底部栏显示/隐藏
            ListTile(
              title: const Text('底部栏'),
              subtitle: RadioGroup<bool>(
                onChanged: (value) {
                  setState(() {
                    config.hideFooter = value!;
                  });
                  event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [Radio<bool>(value: false), const Text('显示')],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [Radio<bool>(value: true), const Text('隐藏')],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () {
            // 保存配置到 AppConfig（对应原项目 Line 110）
            AppConfig.instance.mangaFooterConfig = jsonEncode(config.toJson());
            Navigator.pop(context);
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
