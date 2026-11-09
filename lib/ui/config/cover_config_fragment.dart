/// 封面设置页面 - 对应原 Android 项目的 CoverConfigFragment.kt
library;

import 'settings_anchor_list.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/book_cover.dart';
import 'package:file_selector/file_selector.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/md5_utils.dart';
import 'cover_rule_config_dialog.dart';
import 'config_activity.dart';
import 'config_tag.dart';

/// 封面设置 Fragment
class CoverConfigFragment extends ConsumerStatefulWidget {
  const CoverConfigFragment({super.key});

  @override
  ConsumerState<CoverConfigFragment> createState() =>
      _CoverConfigFragmentState();
}

class _CoverConfigFragmentState extends ConsumerState<CoverConfigFragment> {
  @override
  Widget build(BuildContext context) {
    return SettingsAnchorList(
        configTag: ConfigTag.coverConfig,
        children: [
          // 默认书名样式子页（对应原项目 pref_config_cover_font.xml 独立页面）
          ListTile(
            title: Text('cover_font_config'.getString(context)),
            subtitle: Text('cover_font_select'.getString(context)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const ConfigActivity(
                  configTag: ConfigTag.coverFontConfig,
                ),
              ),
            ),
          ),
          const Divider(),

          // 阅读记录封面（对应上游 pref_config_cover.xml readRecordCoverCategory）
          ListTile(
            key: const ValueKey('read_record_cover_day'),
            title: Text('read_record_cover_day'.getString(context)),
            subtitle: Text('read_record_cover_summary'.getString(context)),
            trailing: const Icon(Icons.image),
            onTap: () => unawaited(_pickAndSaveCover('readRecordCover')),
            onLongPress: () => setState(() {
              AppConfig.instance.readRecordCover = '';
            }),
          ),
          ListTile(
            key: const ValueKey('read_record_cover_night'),
            title: Text('read_record_cover_night'.getString(context)),
            subtitle: Text('read_record_cover_summary'.getString(context)),
            trailing: const Icon(Icons.image),
            onTap: () => unawaited(_pickAndSaveCover('readRecordCoverDark')),
            onLongPress: () => setState(() {
              AppConfig.instance.readRecordCoverDark = '';
            }),
          ),
          const Divider(),

          // ==================== 基本设置（对应原项目 XML Line 5-26）====================

          // 仅WiFi（对应原项目 XML Line 5-9，标题为"仅WiFi"）
          SwitchListTile(
            title: Text('wifi_only'.getString(context)),
            subtitle: Text('wifi_only_summary'.getString(context)),
            value: AppConfig.instance.loadCoverOnlyWifi,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.loadCoverOnlyWifi = value;
              });
            },
          ),

          // 封面规则配置（对应原项目 XML Line 11-17）
          ListTile(
            title: Text('cover_rule'.getString(context)),
            subtitle: Text('cover_rule_summary'.getString(context)),
            trailing: const Icon(Icons.rule),
            onTap: () {
              unawaited(showDialog(
                context: context,
                builder: (context) => const CoverRuleConfigDialog(),
              ));
            },
          ),

          // 总是使用默认封面（对应原项目 XML Line 19-26，标题为"总是使用默认封面"）
          SwitchListTile(
            title: Text('use_default_cover'.getString(context)),
            subtitle: Text('use_default_cover_s'.getString(context)),
            value: AppConfig.instance.useDefaultCover,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.useDefaultCover = value;
              });
            },
          ),

          const Divider(),

          // ==================== 白天（对应原项目 XML Line 28-61，标题为"白天"）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'day'.getString(context),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 日间默认封面（对应原项目 XML Line 36-41，空值时summary为"选择图片"）
          ListTile(
            title: Text('default_cover'.getString(context)),
            subtitle: Text(AppConfig.instance.defaultCover ?? 'select_image'.getString(context)),
            trailing: const Icon(Icons.image),
            onTap: () => _selectCoverImage(true),
          ),

          // 日间显示书名（对应原项目 XML Line 43-50）
          SwitchListTile(
            title: Text('cover_show_name'.getString(context)),
            subtitle: Text('cover_show_name_summary'.getString(context)),
            value: AppConfig.instance.coverShowName,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.coverShowName = value;
                unawaited(BookCover.updateDefaultCover(null));
              });
            },
          ),

          // 日间显示作者（对应原项目 XML Line 52-59）
          // enabled 状态依赖"显示书名"的开关状态（对应原项目 CoverConfigFragment Line 50-51）
          SwitchListTile(
            title: Text('cover_show_author'.getString(context)),
            subtitle: Text('cover_show_author_summary'.getString(context)),
            value: AppConfig.instance.coverShowAuthor,
            onChanged: AppConfig.instance.coverShowName
                ? (value) {
                      setState(() {
                        AppConfig.instance.coverShowAuthor = value;
                        unawaited(BookCover.updateDefaultCover(null));
                      });
                    }
                : null,
          ),

          // 保留书名和作者标点（对应上游 pref_config_cover_font.xml）
          SwitchListTile(
            title: Text('cover_keep_punctuation'.getString(context)),
            subtitle: Text('cover_keep_punctuation_summary'.getString(context)),
            value: AppConfig.instance.coverKeepPunctuation,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.coverKeepPunctuation = value;
                unawaited(BookCover.updateDefaultCover(null));
              });
            },
          ),

          const Divider(),

          // ==================== 夜间（对应原项目 XML Line 63-96，标题为"夜间"）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'night'.getString(context),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 夜间默认封面（对应原项目 XML Line 71-76，空值时summary为"选择图片"）
          ListTile(
            title: Text('default_cover'.getString(context)),
            subtitle: Text(AppConfig.instance.defaultCoverDark ?? 'select_image'.getString(context)),
            trailing: const Icon(Icons.image),
            onTap: () => _selectCoverImage(false),
          ),

          // 夜间显示书名（对应原项目 XML Line 78-85）
          SwitchListTile(
            title: Text('cover_show_name'.getString(context)),
            subtitle: Text('cover_show_name_summary'.getString(context)),
            value: AppConfig.instance.coverShowNameN,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.coverShowNameN = value;
                unawaited(BookCover.updateDefaultCover(null));
              });
            },
          ),

          // 夜间显示作者（对应原项目 XML Line 87-94）
          // enabled 状态依赖"显示书名"的开关状态（对应原项目 CoverConfigFragment Line 52-53）
          SwitchListTile(
            title: Text('cover_show_author'.getString(context)),
            subtitle: Text('cover_show_author_summary'.getString(context)),
            value: AppConfig.instance.coverShowAuthorN,
            onChanged: AppConfig.instance.coverShowNameN
                ? (value) {
                      setState(() {
                        AppConfig.instance.coverShowAuthorN = value;
                        unawaited(BookCover.updateDefaultCover(null));
                      });
                    }
                : null,
          ),
        ],
    );
  }

  /// 选择封面图片（对应原项目 Line 103-151）
  Future<void> _selectCoverImage(bool isDayMode) async {
    final preferenceKey = isDayMode ? 'defaultCover' : 'defaultCoverDark';
    final currentPath = isDayMode
        ? AppConfig.instance.defaultCover
        : AppConfig.instance.defaultCoverDark;

    if (currentPath == null || currentPath.isEmpty) {
      // 当前没有设置，直接选择图片
      await _pickAndSaveCover(preferenceKey);
    } else {
      // 当前已设置，显示选项：删除或重新选择
      if (!mounted) return;

      final choice = await showDialog<int>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('default_cover'.getString(context)),
          content: Text('please_select_action'.getString(context)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 0),
              child: Text('delete'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 1),
              child: Text('select_image'.getString(context)),
            ),
          ],
        ),
      );

      if (choice == null) return;

      if (choice == 0) {
        // 删除封面
        if (isDayMode) {
          AppConfig.instance.defaultCover = null;
        } else {
          AppConfig.instance.defaultCoverDark = null;
        }
        await BookCover.updateDefaultCover(null);
      } else {
        // 重新选择图片
        await _pickAndSaveCover(preferenceKey);
      }
    }
  }

  /// 选择并保存封面图片（对应原项目 Line 170-188）
  Future<void> _pickAndSaveCover(String preferenceKey) async {
    const typeGroup = XTypeGroup(
      label: 'Images',
      extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'],
    );

    final file = await openFile(acceptedTypeGroups: [typeGroup]);

    if (file == null || !mounted) return;

    try {
      // 读取文件内容
      final bytes = await File(file.path).readAsBytes();

      // 计算 MD5 哈希值作为文件名
      final md5Hash = MD5Utils.md5EncodeBytes(bytes);
      final suffix = path.extension(file.path);
      final fileName = '$md5Hash$suffix';

      // 获取外部存储目录
      final appDocDir = await getApplicationDocumentsDirectory();
      final coverDir = Directory(path.join(appDocDir.path, 'covers'));

      // 创建目录（如果不存在）
      if (!await coverDir.exists()) {
        await coverDir.create(recursive: true);
      }

      // 保存文件
      final coverFile = File(path.join(coverDir.path, fileName));
      await coverFile.writeAsBytes(bytes);

      // 更新配置：阅读记录背景图与默认封面共用选图/落盘流程，
      // 但只有 defaultCover 系列才需要刷新 BookCover 默认封面。
      switch (preferenceKey) {
        case 'defaultCover':
          AppConfig.instance.defaultCover = coverFile.path;
          await BookCover.updateDefaultCover(coverFile.path);
        case 'defaultCoverDark':
          AppConfig.instance.defaultCoverDark = coverFile.path;
          await BookCover.updateDefaultCover(coverFile.path);
        case 'readRecordCover':
          AppConfig.instance.readRecordCover = coverFile.path;
        case 'readRecordCoverDark':
          AppConfig.instance.readRecordCoverDark = coverFile.path;
      }

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('cover_set_success'))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('set_cover_failed_arg', [e]))));
      }
    }
  }
}
