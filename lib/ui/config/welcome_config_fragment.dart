/// 启动页设置页面 - 对应原 Android 项目的 WelcomeConfigFragment.kt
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

/// 启动页设置 Fragment
class WelcomeConfigFragment extends ConsumerStatefulWidget {
  const WelcomeConfigFragment({super.key});

  @override
  ConsumerState<WelcomeConfigFragment> createState() =>
      _WelcomeConfigFragmentState();
}

class _WelcomeConfigFragmentState extends ConsumerState<WelcomeConfigFragment> {
  @override
  Widget build(BuildContext context) {
    return ListView(
        children: [
          // ==================== 通用设置（对应原项目 XML Line 5-12）====================

          // 自定义启动页（对应原项目 XML Line 5-12）
          SwitchListTile(
            title: const Text('自定义启动页'),
            subtitle: const Text('是否使用自定义欢迎页'),
            value: AppConfig.instance.customWelcome,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.customWelcome = value;
              });
            },
          ),

          const Divider(),

          // ==================== 日间模式（对应原项目 XML Line 14-47）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '日间模式',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 背景图片（对应原项目 XML Line 22-27）
          ListTile(
            title: const Text('背景图片'),
            subtitle: Text(AppConfig.instance.welcomeImage ?? '未设置'),
            trailing: const Icon(Icons.image),
            onTap: () => _showImagePickerDialog(true),
          ),

          // 显示文字（对应原项目 XML Line 29-36）
          // enabled 状态依赖"背景图片"是否已设置（对应原项目 WelcomeConfigFragment Line 51-53）
          SwitchListTile(
            title: const Text('显示文字'),
            subtitle: const Text('阅读|享受美好时光'),
            value: AppConfig.instance.welcomeShowText,
            onChanged: !(AppConfig.instance.welcomeImage == null ||
                    AppConfig.instance.welcomeImage!.isEmpty)
                ? (value) {
                    setState(() {
                      AppConfig.instance.welcomeShowText = value;
                    });
                  }
                : null,
          ),

          // 显示图标（对应原项目 XML Line 38-45）
          // enabled 状态依赖"背景图片"是否已设置（对应原项目 WelcomeConfigFragment Line 54-56）
          SwitchListTile(
            title: const Text('显示图标'),
            subtitle: const Text('显示默认书籍图标'),
            value: AppConfig.instance.welcomeShowIcon,
            onChanged: !(AppConfig.instance.welcomeImage == null ||
                    AppConfig.instance.welcomeImage!.isEmpty)
                ? (value) {
                    setState(() {
                      AppConfig.instance.welcomeShowIcon = value;
                    });
                  }
                : null,
          ),

          const Divider(),

          // ==================== 夜间（对应原项目 XML Line 49-82，标题为"夜间"）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '夜间',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 背景图片（对应原项目 XML Line 57-62）
          ListTile(
            title: const Text('背景图片'),
            subtitle: Text(AppConfig.instance.welcomeImageDark ?? '未设置'),
            trailing: const Icon(Icons.image),
            onTap: () => _showImagePickerDialog(false),
          ),

          // 显示文字（对应原项目 XML Line 64-71）
          // enabled 状态依赖"背景图片"是否已设置（对应原项目 WelcomeConfigFragment Line 57-59）
          SwitchListTile(
            title: const Text('显示文字'),
            subtitle: const Text('阅读|享受美好时光'),
            value: AppConfig.instance.welcomeShowTextDark,
            onChanged: !(AppConfig.instance.welcomeImageDark == null ||
                    AppConfig.instance.welcomeImageDark!.isEmpty)
                ? (value) {
                    setState(() {
                      AppConfig.instance.welcomeShowTextDark = value;
                    });
                  }
                : null,
          ),

          // 显示图标（对应原项目 XML Line 73-80）
          // enabled 状态依赖"背景图片"是否已设置（对应原项目 WelcomeConfigFragment Line 60-62）
          SwitchListTile(
            title: const Text('显示图标'),
            subtitle: const Text('显示默认书籍图标'),
            value: AppConfig.instance.welcomeShowIconDark,
            onChanged: !(AppConfig.instance.welcomeImageDark == null ||
                    AppConfig.instance.welcomeImageDark!.isEmpty)
                ? (value) {
                    setState(() {
                      AppConfig.instance.welcomeShowIconDark = value;
                    });
                  }
                : null,
          ),
        ],
    );
  }

  /// 显示图片选择对话框（对应原项目 Line 110-176）
  void _showImagePickerDialog(bool isDayMode) {
    final currentImage = isDayMode
        ? AppConfig.instance.welcomeImage
        : AppConfig.instance.welcomeImageDark;

    if (currentImage == null || currentImage.isEmpty) {
      // 没有图片，直接选择
      _pickAndSaveCover(isDayMode);
    } else {
      // 有图片，显示删除/重新选择选项
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('背景图片'),
          content: const Text('请选择操作'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _deleteCover(isDayMode);
              },
              child: const Text('删除'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _pickAndSaveCover(isDayMode);
              },
              child: const Text('重新选择'),
            ),
          ],
        ),
      );
    }
  }

  /// 选择并保存启动页背景图片（对应原项目 Line 194-211）
  Future<void> _pickAndSaveCover(bool isDayMode) async {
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
      if (isDayMode) {
        AppConfig.instance.welcomeImage = coverFile.path;
        // 重置显示选项为默认值（对应原项目 Line 126-133）
        AppConfig.instance.welcomeShowText = true;
        AppConfig.instance.welcomeShowIcon = true;
      } else {
        AppConfig.instance.welcomeImageDark = coverFile.path;
        // 重置显示选项为默认值（对应原项目 Line 159-166）
        AppConfig.instance.welcomeShowTextDark = true;
        AppConfig.instance.welcomeShowIconDark = true;
      }

      // 更新默认封面（对应原项目 Line 134, 167）
      await BookCover.updateDefaultCover(coverFile.path);

      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('背景图片设置成功')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('设置背景图片失败: $e')));
      }
    }
  }

  /// 删除启动页背景图片（对应原项目 Line 124-134, 157-167）
  void _deleteCover(bool isDayMode) {
    // 清除配置
    if (isDayMode) {
      AppConfig.instance.welcomeImage = null;
      // 重置显示选项为默认值（对应原项目 Line 126-133）
      AppConfig.instance.welcomeShowText = true;
      AppConfig.instance.welcomeShowIcon = true;
    } else {
      AppConfig.instance.welcomeImageDark = null;
      // 重置显示选项为默认值（对应原项目 Line 159-166）
      AppConfig.instance.welcomeShowTextDark = true;
      AppConfig.instance.welcomeShowIconDark = true;
    }

    // 更新默认封面（对应原项目 Line 134, 167）
    BookCover.updateDefaultCover(null);

    setState(() {});

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('背景图片已删除')));
  }
}
