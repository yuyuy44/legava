/// 关于页面 - 对应原项目 AboutActivity + AboutFragment
///
/// 功能：
/// - 显示应用信息（版本号、更新日志）
/// - 检查更新
/// - 显示许可证、隐私政策、免责声明
/// - 查看崩溃日志、应用日志
/// - 阅读记录
/// - 贡献者链接
/// - 加入 QQ 群
///
/// **注意**：部分 Android 特定功能（堆转储、日志保存的 SAF 支持）标记为 TODO
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../helpers/log_save_helper.dart';
import 'app_log_dialog.dart';
import 'crash_logs_dialog.dart';
import 'read_record_activity.dart';
import 'update_dialog.dart';

/// 关于页面
class AboutActivity extends StatefulWidget {
  const AboutActivity({super.key});

  @override
  State<AboutActivity> createState() => _AboutActivityState();
}

class _AboutActivityState extends State<AboutActivity> {
  String _versionName = '加载中...';

  @override
  void initState() {
    super.initState();
    _loadVersionInfo();
  }

  /// 加载版本信息
  Future<void> _loadVersionInfo() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      setState(() {
        _versionName = '${packageInfo.version} (${packageInfo.buildNumber})';
      });
    } catch (e) {
      setState(() {
        _versionName = '3.0.0';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('关于'),
        actions: [
          // 评分菜单（Android/iOS 特定）
          IconButton(
            icon: const Icon(Icons.star),
            tooltip: '评分',
            onPressed: () {
              _openStoreRating(context);
            },
          ),
          // 分享菜单
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: '分享',
            onPressed: () {
              _shareApp(context);
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          // 应用信息卡片
          _buildAppInfoCard(context),
          const SizedBox(height: 16),

          // 功能列表
          _buildSection(context, '应用信息', [
            _buildListAdapter(
              context,
              icon: Icons.update,
              title: '更新日志',
              subtitle: '版本 ${_getVersionName()}',
              onTap: () => _showUpdateLog(context),
            ),
            _buildListAdapter(
              context,
              icon: Icons.system_update,
              title: '检查更新',
              onTap: () => _checkUpdate(context),
            ),
            _buildListAdapter(
              context,
              icon: Icons.people,
              title: '贡献者',
              onTap: () => _openContributorsUrl(context),
            ),
          ]),

          _buildSection(context, '法律信息', [
            _buildListAdapter(
              context,
              icon: Icons.description,
              title: '许可证',
              onTap: () =>
                  _showMarkdownFile(context, '许可证', 'assets/docs/LICENSE.md'),
            ),
            _buildListAdapter(
              context,
              icon: Icons.privacy_tip,
              title: '隐私政策',
              onTap: () => _showMarkdownFile(
                context,
                '隐私政策',
                'assets/docs/privacyPolicy.md',
              ),
            ),
            _buildListAdapter(
              context,
              icon: Icons.gavel,
              title: '免责声明',
              onTap: () => _showMarkdownFile(
                context,
                '免责声明',
                'assets/docs/disclaimer.md',
              ),
            ),
          ]),

          _buildSection(context, '日志与诊断', [
            _buildListAdapter(
              context,
              icon: Icons.bug_report,
              title: '崩溃日志',
              onTap: () => _showCrashLogs(context),
            ),
            _buildListAdapter(
              context,
              icon: Icons.list_alt,
              title: '应用日志',
              onTap: () => _showAppLog(context),
            ),
            // 保存日志
            _buildListAdapter(
              context,
              icon: Icons.save,
              title: '保存日志',
              onTap: () => _saveLog(context),
            ),
            // 创建堆转储（Android 特定）
            _buildListAdapter(
              context,
              icon: Icons.memory,
              title: '创建堆转储',
              subtitle: Platform.isAndroid ? null : '仅支持 Android 平台',
              enabled: Platform.isAndroid,
              onTap: () {
                if (Platform.isAndroid) {
                  _createHeapDump(context);
                }
              },
            ),
          ]),

          _buildSection(context, '其他', [
            _buildListAdapter(
              context,
              icon: Icons.history,
              title: '阅读记录',
              onTap: () => _navigateToReadRecord(context),
            ),
            // 联系开发者（平台特定）
            _buildListAdapter(
              context,
              icon: Icons.email,
              title: '联系开发者',
              subtitle: Platform.isAndroid || Platform.isIOS
                  ? '点击发送邮件'
                  : '仅支持移动平台',
              enabled: Platform.isAndroid || Platform.isIOS,
              onTap: () {
                if (Platform.isAndroid || Platform.isIOS) {
                  _sendEmail(context);
                }
              },
            ),
            // 关注公众号（中国特定功能）
            _buildListAdapter(
              context,
              icon: Icons.wechat,
              title: '关注公众号',
              subtitle: '复制到剪贴板',
              onTap: () => _copyWeChatId(context),
            ),
            // 加入 QQ 群（Android/iOS 特定）
            _buildListAdapter(
              context,
              icon: Icons.group,
              title: '加入 QQ 群',
              subtitle: Platform.isAndroid || Platform.isIOS
                  ? '点击加入'
                  : '仅支持移动平台',
              enabled: Platform.isAndroid || Platform.isIOS,
              onTap: () {
                if (Platform.isAndroid || Platform.isIOS) {
                  _joinQQGroup(context);
                }
              },
            ),
          ]),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  /// 构建应用信息卡片
  Widget _buildAppInfoCard(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Icon(Icons.menu_book, size: 64, color: Colors.green),
            const SizedBox(height: 16),
            const Text(
              '开源阅读',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '版本 ${_getVersionName()}',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text(
              '一个自由定制的阅读软件',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建分组
  Widget _buildSection(
    BuildContext context,
    String title,
    List<Widget> children,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).primaryColor,
            ),
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: children),
        ),
      ],
    );
  }

  /// 构建列表项
  Widget _buildListAdapter(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    bool enabled = true,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: enabled ? null : Colors.grey),
      title: Text(title, style: TextStyle(color: enabled ? null : Colors.grey)),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: enabled ? Colors.grey[600] : Colors.grey,
              ),
            )
          : null,
      trailing: const Icon(Icons.chevron_right),
      enabled: enabled,
      onTap: enabled ? onTap : null,
    );
  }

  /// 获取版本号
  String _getVersionName() {
    return _versionName;
  }

  /// 显示更新日志
  Future<void> _showUpdateLog(BuildContext context) async {
    await _showMarkdownFile(context, '更新日志', 'assets/docs/updateLog.md');
  }

  /// 检查更新
  Future<void> _checkUpdate(BuildContext context) async {
    showDialog(context: context, builder: (context) => const UpdateDialog());
  }

  /// 打开贡献者页面
  Future<void> _openContributorsUrl(BuildContext context) async {
    const url = ''; //'https://github.com/gedoor/legado/graphs/contributors';
    final uri = Uri.parse(url);

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        _showToast(context, '无法打开链接');
      }
    }
  }

  /// 显示 Markdown 文件
  Future<void> _showMarkdownFile(
    BuildContext context,
    String title,
    String assetPath,
  ) async {
    try {
      // 从 assets 加载 Markdown 文件
      final content = await rootBundle.loadString(assetPath);

      if (!context.mounted) return;

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: MarkdownBody(
              data: content,
              selectable: true,
              styleSheet: MarkdownStyleSheet(
                p: const TextStyle(fontSize: 14),
                h1: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                h2: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                h3: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Text('加载失败: $e\n\n文件路径: $assetPath'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          ),
        );
      }
    }
  }

  /// 显示崩溃日志
  void _showCrashLogs(BuildContext context) {
    showDialog(context: context, builder: (context) => const CrashLogsDialog());
  }

  /// 显示应用日志
  void _showAppLog(BuildContext context) {
    showDialog(context: context, builder: (context) => const AppLogDialog());
  }

  /// 导航到阅读记录
  void _navigateToReadRecord(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ReadRecordActivity()),
    );
  }

  /// 保存日志
  Future<void> _saveLog(BuildContext context) async {
    try {
      // 显示加载对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('正在保存日志...'),
            ],
          ),
        ),
      );

      // 调用 LogSaveHelper.saveLog()
      await LogSaveHelper.saveLog();

      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(context, '日志已保存到备份目录');
      }
    } catch (e) {
      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(context, '保存日志失败: $e');
      }
    }
  }

  /// 创建堆转储（Android 特定）
  Future<void> _createHeapDump(BuildContext context) async {
    if (!Platform.isAndroid) {
      _showToast(context, '堆转储功能仅支持 Android 平台');
      return;
    }

    try {
      // 显示加载对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('正在创建堆转储...'),
            ],
          ),
        ),
      );

      // 调用 LogSaveHelper.createHeapDump()
      await LogSaveHelper.createHeapDump();

      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(context, '堆转储已创建');
      }
    } catch (e) {
      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(context, '创建堆转储失败: $e');
      }
    }
  }

  /// 打开应用商店评分
  Future<void> _openStoreRating(BuildContext context) async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final packageName = packageInfo.packageName;

      String url;
      if (Platform.isAndroid) {
        // Google Play 评分页面
        url = 'https://play.google.com/store/apps/details?id=$packageName';
      } else if (Platform.isIOS) {
        // App Store 评分页面
        url = 'https://apps.apple.com/app/id$packageName?action=write-review';
      } else {
        if (context.mounted) {
          _showToast(context, '评分功能仅支持移动平台');
        }
        return;
      }

      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          _showToast(context, '无法打开应用商店');
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showToast(context, '打开评分页面失败: $e');
      }
    }
  }

  /// 发送邮件
  Future<void> _sendEmail(BuildContext context) async {
    const email = 'gedoor.legado@gmail.com';
    const subject = '开源阅读反馈';
    final body =
        '''
设备信息:
- 平台: ${Platform.operatingSystem}
- 版本: $_versionName

问题描述:

''';

    final uri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {'subject': subject, 'body': body},
    );

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (context.mounted) {
          _showToast(context, '无法打开邮件客户端');
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showToast(context, '发送邮件失败: $e');
      }
    }
  }

  /// 复制微信号到剪贴板
  void _copyWeChatId(BuildContext context) {
    const wechatId = 'LegadoReader';

    // 使用 Flutter 的 Clipboard API
    Clipboard.setData(ClipboardData(text: wechatId));

    if (context.mounted) {
      _showToast(context, '已复制微信号: $wechatId');
    }
  }

  /// 分享应用
  Future<void> _shareApp(BuildContext context) async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final appName = packageInfo.appName;
      final version = packageInfo.version;

      // 分享文本
      final params = ShareParams(
        text: '推荐你使用 $appName v$version - 一个自由定制的阅读软件',
        subject: '开源阅读推荐',
      );
      await SharePlus.instance.share(params);
    } catch (e) {
      if (context.mounted) {
        _showToast(context, '分享失败: $e');
      }
    }
  }

  /// 显示 Toast
  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  /// 加入 QQ 群
  ///
  /// 对应原项目: AboutFragment.joinQQGroup() L109-122
  Future<void> _joinQQGroup(BuildContext context) async {
    // QQ 群链接格式：mqqopensdkapi://bizAgent/qm/qr?url=http%3A%2F%2Fqm.qq.com%2Fcgi-bin%2Fqm%2Fqr%3Ffrom%3Dapp%26p%3Dandroid%26k%3D{key}
    // 这里使用一个示例 key，实际使用时需要替换为真实的 QQ 群 key
    const qqGroupKey = 'YOUR_QQ_GROUP_KEY'; // TODO: 替换为实际的 QQ 群 key

    try {
      // 构造 QQ 群链接
      final url =
          'mqqopensdkapi://bizAgent/qm/qr?url=http%3A%2F%2Fqm.qq.com%2Fcgi-bin%2Fqm%2Fqr%3Ffrom%3Dapp%26p%3D${Platform.isAndroid ? 'android' : 'ios'}%26k%3D$qqGroupKey';

      final uri = Uri.parse(url);

      // 尝试打开链接
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        // 如果无法打开，提示用户手动添加
        if (context.mounted) {
          _showToast(context, '无法打开 QQ，请手动搜索群号添加');
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showToast(context, '加入 QQ 群失败: $e');
      }
    }
  }
}
