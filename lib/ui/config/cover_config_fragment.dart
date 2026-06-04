/// 封面设置页面 - 对应原 Android 项目的 CoverConfigFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/models/book_cover.dart';
import 'package:file_selector/file_selector.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:legado_flutter/utils/md5_utils.dart';
import 'cover_rule_config_dialog.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('封面设置')),
      body: ListView(
        children: [
          // ==================== 基本设置（对应原项目 XML Line 5-26）====================

          // 仅在 WiFi 下加载封面（对应原项目 XML Line 5-9）
          SwitchListTile(
            title: const Text('仅在 WiFi 下加载封面'),
            subtitle: const Text('节省流量，仅在连接 WiFi 时加载网络封面'),
            value: AppConfig.instance.loadCoverOnlyWifi,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.loadCoverOnlyWifi = value;
              });
            },
          ),

          // 封面规则配置（对应原项目 XML Line 11-17）
          ListTile(
            title: const Text('封面规则'),
            subtitle: const Text('自定义封面获取规则'),
            trailing: const Icon(Icons.rule),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const CoverRuleConfigDialog(),
              );
            },
          ),

          // 使用默认封面（对应原项目 XML Line 19-26）
          SwitchListTile(
            title: const Text('使用默认封面'),
            subtitle: const Text('当书籍没有封面时，使用默认封面'),
            value: AppConfig.instance.useDefaultCover,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.useDefaultCover = value;
              });
            },
          ),

          const Divider(),

          // ==================== 日间模式（对应原项目 XML Line 28-61）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '日间模式',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 日间默认封面（对应原项目 XML Line 36-41）
          ListTile(
            title: const Text('默认封面'),
            subtitle: Text(AppConfig.instance.defaultCover ?? '未设置'),
            trailing: const Icon(Icons.image),
            onTap: () => _selectCoverImage(true),
          ),

          // 日间显示书名（对应原项目 XML Line 43-50）
          SwitchListTile(
            title: const Text('显示书名'),
            subtitle: const Text('在封面上显示书籍名称'),
            value: AppConfig.instance.coverShowName,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.coverShowName = value;
                BookCover.updateDefaultCover(null);
              });
            },
          ),

          // 日间显示作者（对应原项目 XML Line 52-59）
          // enabled 状态依赖"显示书名"的开关状态（对应原项目 CoverConfigFragment Line 50-51）
          SwitchListTile(
            title: const Text('显示作者'),
            subtitle: const Text('在封面上显示作者名称'),
            value: AppConfig.instance.coverShowAuthor,
            onChanged: AppConfig.instance.coverShowName
                ? (value) {
                      setState(() {
                        AppConfig.instance.coverShowAuthor = value;
                        BookCover.updateDefaultCover(null);
                      });
                    }
                : null,
          ),

          const Divider(),

          // ==================== 夜间模式（对应原项目 XML Line 63-96）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '夜间模式',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 夜间默认封面（对应原项目 XML Line 71-76）
          ListTile(
            title: const Text('默认封面'),
            subtitle: Text(AppConfig.instance.defaultCoverDark ?? '未设置'),
            trailing: const Icon(Icons.image),
            onTap: () => _selectCoverImage(false),
          ),

          // 夜间显示书名（对应原项目 XML Line 78-85）
          SwitchListTile(
            title: const Text('显示书名'),
            subtitle: const Text('在封面上显示书籍名称'),
            value: AppConfig.instance.coverShowNameN,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.coverShowNameN = value;
                BookCover.updateDefaultCover(null);
              });
            },
          ),

          // 夜间显示作者（对应原项目 XML Line 87-94）
          // enabled 状态依赖"显示书名"的开关状态（对应原项目 CoverConfigFragment Line 52-53）
          SwitchListTile(
            title: const Text('显示作者'),
            subtitle: const Text('在封面上显示作者名称'),
            value: AppConfig.instance.coverShowAuthorN,
            onChanged: AppConfig.instance.coverShowNameN
                ? (value) {
                      setState(() {
                        AppConfig.instance.coverShowAuthorN = value;
                        BookCover.updateDefaultCover(null);
                      });
                    }
                : null,
          ),
        ],
      ),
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
          title: const Text('默认封面'),
          content: const Text('请选择操作'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 0),
              child: const Text('删除'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 1),
              child: const Text('选择图片'),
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
    final typeGroup = XTypeGroup(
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

      // 更新配置
      if (preferenceKey == 'defaultCover') {
        AppConfig.instance.defaultCover = coverFile.path;
      } else {
        AppConfig.instance.defaultCoverDark = coverFile.path;
      }

      // 更新默认封面
      await BookCover.updateDefaultCover(coverFile.path);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('封面设置成功')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('设置封面失败: $e')));
      }
    }
  }
}
