/// 我的页面 - 对应原 Android 项目的 MyFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // rootBundle
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/ui/book/source/manage/book_source_activity.dart'; // BookSourceManageScreen
import 'package:legado_flutter/ui/book/toc/rule/txt_toc_rule_activity.dart'; // TxtTocRuleActivity
import 'package:legado_flutter/ui/replace/replace_rule_activity.dart'; // ReplaceRuleActivity
import 'package:legado_flutter/ui/dict/rule/dict_rule_activity.dart'; // DictRuleActivity
import 'package:legado_flutter/ui/book/bookmark/all_bookmark_activity.dart'; // AllBookmarkActivity
import 'package:legado_flutter/ui/config/config_activity.dart'; // ConfigActivity
import 'package:legado_flutter/ui/file/file_manage_activity.dart'; // FileManageActivity
import 'package:legado_flutter/ui/about/read_record_activity.dart'; // ReadRecordActivity
import 'package:legado_flutter/ui/about/about_activity.dart'; // AboutActivity
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart'; // TextDialog, TextDialogMode

/// 我的页面
class MyPage extends ConsumerWidget {
  const MyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的'),
        actions: [
          // 帮助按钮（对应原项目 Line 70: showHelp("appHelp")）
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () {
              _showHelp(context);
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          // 书源管理（对应原项目 Line 147: bookSourceManage）
          ListTile(
            leading: const Icon(Icons.source),
            title: const Text('书源管理'),
            subtitle: const Text('管理书籍书源'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const BookSourceManageScreen(),
                ),
              );
            },
          ),

          // TXT 目录规则（对应原项目 Line 150: txtTocRuleManage）
          ListTile(
            leading: const Icon(Icons.list_alt),
            title: const Text('TXT 目录规则'),
            subtitle: const Text('管理 TXT 书籍目录识别规则'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TxtTocRuleActivity()),
              );
            },
          ),

          // 净化替换（对应原项目 Line 148: replaceManage）
          ListTile(
            leading: const Icon(Icons.cleaning_services),
            title: const Text('净化替换'),
            subtitle: const Text('管理文本替换规则'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ReplaceRuleActivity()),
              );
            },
          ),

          // 词典规则（对应原项目 Line 149: dictRuleManage）
          ListTile(
            leading: const Icon(Icons.translate),
            title: const Text('词典规则'),
            subtitle: const Text('管理词典查询规则'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DictRuleActivity()),
              );
            },
          ),

          const Divider(),

          // 备份与恢复（对应原项目 Line 156-158: web_dav_setting）
          ListTile(
            leading: const Icon(Icons.backup),
            title: const Text('备份与恢复'),
            subtitle: const Text('WebDav、本地备份'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ConfigActivity(configTag: 'backup'),
                ),
              );
            },
          ),

          // 主题设置（对应原项目 Line 160-162: theme_setting）
          ListTile(
            leading: const Icon(Icons.palette),
            title: const Text('主题设置'),
            subtitle: const Text('日间/夜间模式、主题颜色'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ConfigActivity(configTag: 'theme'),
                ),
              );
            },
          ),

          // 其他设置（对应原项目 Line 152-154: setting）
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('其他设置'),
            subtitle: const Text('应用配置、阅读设置等'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ConfigActivity(configTag: 'other'),
                ),
              );
            },
          ),

          const Divider(),

          // 书签（对应原项目 Line 151: bookmark）
          ListTile(
            leading: const Icon(Icons.bookmark),
            title: const Text('书签'),
            subtitle: const Text('查看所有书签'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AllBookmarkActivity()),
              );
            },
          ),

          // 阅读记录（对应原项目 Line 165: readRecord）
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('阅读记录'),
            subtitle: const Text('查看阅读历史记录'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ReadRecordActivity()),
              );
            },
          ),

          // 文件管理（对应原项目 Line 164: fileManage）
          ListTile(
            leading: const Icon(Icons.folder),
            title: const Text('文件管理'),
            subtitle: const Text('管理本地书籍文件'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FileManageActivity()),
              );
            },
          ),

          // 关于（对应原项目 Line 166: about）
          ListTile(
            leading: const Icon(Icons.info),
            title: const Text('关于'),
            subtitle: const Text('版本信息、开源许可'),
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const AboutActivity()));
            },
          ),

          // 退出（对应原项目 Line 167: exit）
          ListTile(
            leading: const Icon(Icons.exit_to_app),
            title: const Text('退出'),
            onTap: () {
              _exitApp(context);
            },
          ),
        ],
      ),
    );
  }

  /// 显示帮助文档
  ///
  /// 对应原项目: FragmentExtensions.kt Line 108-111 (showHelp)
  Future<void> _showHelp(BuildContext context) async {
    try {
      // 读取 assets/web/help/md/appHelp.md 文件（对应原项目 Line 109）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/appHelp.md',
      );

      if (!context.mounted) return;

      // 使用 TextDialog 显示（对应原项目 Line 110）
      showDialog(
        context: context,
        builder: (_) =>
            TextDialog(title: '帮助', content: mdText, mode: TextDialogMode.md),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加载帮助文档失败: $e')));
    }
  }

  /// 退出应用
  ///
  /// 对应原项目: MyFragment.kt Line 167 (activity?.finish())
  void _exitApp(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('退出应用'),
        content: const Text('确定要退出应用吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              // Flutter 中退出应用的标准方式
              SystemNavigator.pop();
            },
            child: const Text('退出', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
