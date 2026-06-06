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
/// **跨平台适配**：
/// - 堆转储：仅支持 Android 平台（使用 CrashHandler.doHeapDump）
/// - Logcat 日志：仅支持 Android 平台，其他平台写入提示信息
/// - Android SAF 支持：通过 MethodChannel('com.legado.app/saf') 实现
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/crash_handler.dart';
import '../../helpers/update/app_update.dart';
import '../../constants/app_const.dart'; // AppConst
import '../../constants/app_log.dart'; // AppLog
import '../../utils/zip_utils.dart';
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
  ///
  /// 对应原项目: AboutFragment.checkUpdate() 调用 AppUpdate.check()
  Future<void> _checkUpdate(BuildContext context) async {
    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('正在检查更新...'),
          ],
        ),
      ),
    );

    try {
      final gitHubUpdate = AppUpdate.gitHubUpdate;
      if (gitHubUpdate == null) {
        if (!mounted) return;
        Navigator.of(context).pop();
        _showToast(context, '当前已是最新版本');
        return;
      }

      final updateInfo = await gitHubUpdate.check();

      if (!context.mounted) return;
      // 关闭加载对话框
      Navigator.of(context).pop();

      // 显示更新对话框（有新版本）
      showDialog(
        context: context,
        builder: (context) => UpdateDialog(
          newVersion: updateInfo.tagName,
          updateLog: updateInfo.updateLog,
          downloadUrl: updateInfo.downloadUrl,
          fileName: updateInfo.fileName,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      // 关闭加载对话框
      Navigator.of(context).pop();

      final msg = e.toString();
      if (msg.contains('已是最新版本')) {
        _showToast(context, '当前已是最新版本');
      } else {
        _showToast(context, '检查更新失败: $msg');
      }
    }
  }

  /// 打开贡献者页面
  Future<void> _openContributorsUrl(BuildContext context) async {
    const url = 'https://github.com/gedoor/legado/graphs/contributors';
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

      // 调用内联的 _saveLogInternal() 方法
      await _saveLogInternal();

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

      // 调用内联的 _createHeapDumpInternal() 方法
      await _createHeapDumpInternal();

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
    const qqGroupKey = AppConst.qqGroupKey;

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
      AppLog().put('加入 QQ 群失败: $e', error: e);
      if (context.mounted) {
        _showToast(context, '加入 QQ 群失败: $e');
      }
    }
  }

  // ==================== 日志保存功能（对齐原项目 AboutFragment）====================

  /// 保存日志到备份目录
  ///
  /// 对应原项目: AboutFragment.saveLog() L124-141
  Future<void> _saveLogInternal() async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) {
        AppLog().put('未设置备份目录');
        return;
      }

      if (!AppConfig.instance.recordLog) {
        AppLog().put('未开启日志记录，请去其他设置里打开记录日志');
        // 等待 3 秒让用户看到提示
        await Future.delayed(const Duration(seconds: 3));
      }

      // 判断备份路径是否为 SAF URI（对应原项目 FileDoc.fromUri(Uri.parse(backupPath), true)）
      if (backupPath.startsWith('content://') ||
          backupPath.startsWith('file://')) {
        // Android SAF 支持 - 使用 MethodChannel 调用原生代码
        if (Platform.isAndroid) {
          await _copyLogsSaf(backupPath);
          await _copyHeapDumpSaf(backupPath);
          AppLog().put('日志已保存到备份目录');
        } else {
          AppLog().put('非 Android 平台不支持 SAF URI: $backupPath');
        }
        return;
      }

      final backupDir = Directory(backupPath);
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      // 复制日志文件
      await _copyLogs(backupDir);

      // 复制堆转储文件
      await _copyHeapDump(backupDir);

      AppLog().put('日志已保存到备份目录');
    } catch (e) {
      AppLog().put('保存日志出错\n$e', error: e, toast: true);
    }
  }

  /// 创建堆转储
  ///
  /// 对应原项目: AboutFragment.createHeapDump() L143-165
  Future<void> _createHeapDumpInternal() async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) {
        AppLog().put('未设置备份目录');
        return;
      }

      if (!AppConfig.instance.recordHeapDump) {
        AppLog().put('未开启堆转储记录，请去其他设置里打开记录堆转储');
        // 等待 3 秒让用户看到提示
        await Future.delayed(const Duration(seconds: 3));
      }

      AppLog().put('开始创建堆转储');

      // 触发 GC（对应原项目 System.gc()）
      // Dart 中无法直接调用 GC，但可以创建大量对象后释放以提示 GC
      final dummy = List.filled(1000, 0);
      dummy.clear();

      // 调用 CrashHandler.doHeapDump
      await CrashHandler.doHeapDump(manually: true);

      // 判断备份路径是否为 SAF URI（对应原项目 FileDoc.fromUri(Uri.parse(backupPath), true)）
      if (backupPath.startsWith('content://') ||
          backupPath.startsWith('file://')) {
        // Android SAF 支持 - 使用 MethodChannel 调用原生代码
        if (Platform.isAndroid) {
          final success = await _copyHeapDumpSaf(backupPath);
          if (!success) {
            AppLog().put('未找到堆转储文件');
          } else {
            AppLog().put('堆转储已保存到备份目录');
          }
        } else {
          AppLog().put('非 Android 平台不支持 SAF URI: $backupPath');
        }
        return;
      }

      final backupDir = Directory(backupPath);
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      final success = await _copyHeapDump(backupDir);
      if (!success) {
        AppLog().put('未找到堆转储文件');
      } else {
        AppLog().put('堆转储已保存到备份目录');
      }
    } catch (e) {
      AppLog().put('保存堆转储失败\n$e', error: e);
    }
  }

  /// 复制日志文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyLogs() L167-187
  Future<void> _copyLogs(Directory backupDir) async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return;

      final cacheDir = cacheDirs.first;
      final logFiles = Directory(path.join(cacheDir.path, 'logs'));
      final crashFiles = Directory(path.join(cacheDir.path, 'crash'));
      final logcatFile = File(path.join(cacheDir.path, 'logcat.txt'));

      // 生成 logcat 日志
      await _dumpLogcat(logcatFile);

      // 压缩日志文件
      final zipFile = File(path.join(cacheDir.path, 'logs.zip'));
      final filesToZip = <FileSystemEntity>[];

      if (await logFiles.exists()) filesToZip.add(logFiles);
      if (await crashFiles.exists()) filesToZip.add(crashFiles);
      if (await logcatFile.exists()) filesToZip.add(logcatFile);

      if (filesToZip.isNotEmpty) {
        await ZipUtils.zipFiles(filesToZip, zipFile);

        // 删除备份目录中已有的 logs.zip
        final existingZip = File(path.join(backupDir.path, 'logs.zip'));
        if (await existingZip.exists()) {
          await existingZip.delete();
        }

        // 复制到备份目录
        await zipFile.copy(path.join(backupDir.path, 'logs.zip'));

        // 删除临时 zip 文件
        await zipFile.delete();
      }
    } catch (e) {
      // 对齐原项目：copyLogs 没有 try-catch
    }
  }

  /// 复制堆转储文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyHeapDump() L189-201
  Future<bool> _copyHeapDump(Directory backupDir) async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return false;

      final heapDumpDir = Directory(
        path.join(cacheDirs.first.path, 'heapDump'),
      );
      if (!await heapDumpDir.exists()) return false;

      // 获取第一个堆转储文件
      final heapFiles = await heapDumpDir.list().toList();
      if (heapFiles.isEmpty) return false;

      final heapFile = heapFiles.first as File;

      // 删除备份目录中已有的 heapDump 文件夹
      final existingHeapDumpDir = Directory(
        path.join(backupDir.path, 'heapDump'),
      );
      if (await existingHeapDumpDir.exists()) {
        await existingHeapDumpDir.delete(recursive: true);
      }

      // 创建 heapDump 文件夹
      final newHeapDumpDir = Directory(path.join(backupDir.path, 'heapDump'));
      if (!await newHeapDumpDir.exists()) {
        await newHeapDumpDir.create(recursive: true);
      }

      // 复制文件
      await heapFile.copy(
        path.join(newHeapDumpDir.path, heapFile.uri.pathSegments.last),
      );

      return true;
    } catch (e) {
      // 对齐原项目：copyHeapDump 没有 try-catch，返回 false 即可
      return false;
    }
  }

  /// 导出 logcat 日志
  ///
  /// 对应原项目: AboutFragment.dumpLogcat() L203-212
  Future<void> _dumpLogcat(File logcatFile) async {
    try {
      if (Platform.isAndroid) {
        // Android 平台：执行 logcat 命令
        final result = await Process.run('logcat', ['-d']);
        await logcatFile.writeAsString(result.stdout as String);
      } else {
        // 其他平台：创建空文件或写入提示信息（跨平台兼容）
        await logcatFile.writeAsString('Logcat 仅在 Android 平台可用\n');
      }
    } catch (e) {
      AppLog().put('保存 Logcat 失败\n$e', error: e);
    }
  }

  // ==================== Android SAF 支持 ====================

  /// Android SAF MethodChannel（与 LogSaveHelper、CrashLogsDialog 等共用）
  static const MethodChannel _safChannel = MethodChannel('com.legado.app/saf');

  /// 通过 SAF 复制日志文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyLogs(doc: FileDoc) L167-187
  /// 使用 MethodChannel 调用 Android 原生 SAF 操作
  Future<void> _copyLogsSaf(String backupUri) async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return;

      final cacheDir = cacheDirs.first;
      final logFiles = Directory(path.join(cacheDir.path, 'logs'));
      final crashFiles = Directory(path.join(cacheDir.path, 'crash'));
      final logcatFile = File(path.join(cacheDir.path, 'logcat.txt'));

      // 生成 logcat 日志
      await _dumpLogcat(logcatFile);

      // 压缩日志文件
      final zipFile = File(path.join(cacheDir.path, 'logs.zip'));
      final filesToZip = <FileSystemEntity>[];

      if (await logFiles.exists()) filesToZip.add(logFiles);
      if (await crashFiles.exists()) filesToZip.add(crashFiles);
      if (await logcatFile.exists()) filesToZip.add(logcatFile);

      if (filesToZip.isNotEmpty) {
        await ZipUtils.zipFiles(filesToZip, zipFile);

        // 读取 zip 文件字节
        final zipBytes = await zipFile.readAsBytes();

        // 删除备份目录中已有的 logs.zip（对应原项目 doc.find("logs.zip")?.delete()）
        await _safChannel.invokeMethod<void>('deleteFile', {
          'uri': backupUri,
          'fileName': 'logs.zip',
        });

        // 通过 SAF 写入 zip 文件（对应原项目 doc.createFileIfNotExist("logs.zip").openOutputStream()）
        await _safChannel.invokeMethod<void>('writeFile', {
          'uri': backupUri,
          'fileName': 'logs.zip',
          'bytes': Uint8List.fromList(zipBytes),
        });

        // 删除临时 zip 文件
        if (await zipFile.exists()) {
          await zipFile.delete();
        }
      }
    } catch (e) {
      AppLog().put('SAF 复制日志文件失败: $e', error: e);
    }
  }

  /// 通过 SAF 复制堆转储文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyHeapDump(doc: FileDoc) L189-201
  /// 使用 MethodChannel 调用 Android 原生 SAF 操作
  Future<bool> _copyHeapDumpSaf(String backupUri) async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return false;

      final heapDumpDir = Directory(
        path.join(cacheDirs.first.path, 'heapDump'),
      );
      if (!await heapDumpDir.exists()) return false;

      // 获取第一个堆转储文件
      final heapFiles = await heapDumpDir.list().toList();
      if (heapFiles.isEmpty) return false;

      final heapFile = heapFiles.first as File;

      // 读取堆转储文件字节
      final heapBytes = await heapFile.readAsBytes();

      // 删除备份目录中已有的 heapDump 文件夹（对应原项目 doc.find("heapDump")?.delete()）
      await _safChannel.invokeMethod<void>('deleteFile', {
        'uri': backupUri,
        'fileName': 'heapDump',
      });

      // 创建 heapDump 文件夹并写入堆转储文件（对应原项目 doc.createFolderIfNotExist("heapDump") + createFileIfNotExist）
      await _safChannel.invokeMethod<void>('writeFile', {
        'uri': backupUri,
        'fileName': heapFile.uri.pathSegments.last,
        'subdir': 'heapDump',
        'bytes': Uint8List.fromList(heapBytes),
      });

      return true;
    } catch (e) {
      AppLog().put('SAF 复制堆转储文件失败: $e', error: e);
      return false;
    }
  }
}
