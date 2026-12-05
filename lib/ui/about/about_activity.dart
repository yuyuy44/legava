/// 关于页面 - AboutActivity + AboutFragment
///
/// 功能：
/// - 显示应用信息（版本号、更新日志）
/// - 检查更新
/// - 显示许可证、隐私政策、免责声明
/// - 查看崩溃日志
/// - 贡献者链接
///
/// **跨平台适配**：
/// - 堆转储：仅支持 Android 平台（使用 CrashHandler.doHeapDump）
/// - Logcat 日志：仅支持 Android 平台，其他平台写入提示信息
/// - Android SAF 支持：通过 MethodChannel('com.legava.app/saf') 实现
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:legava/utils/markdown_theme_bridge.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/ui/help/help_page.dart';
import 'package:legava/utils/app_i18n.dart';

import '../../helpers/config/app_config.dart';
import '../../helpers/config/theme_config.dart';
import '../../helpers/update/app_update.dart';
import '../../constants/app_log.dart'; // AppLog
import '../../utils/zip_utils.dart';
import 'crash_logs_dialog.dart';
import 'update_dialog.dart';

/// 关于页面
class AboutActivity extends StatefulWidget {
  const AboutActivity({super.key});

  @override
  State<AboutActivity> createState() => _AboutActivityState();
}

class _AboutActivityState extends State<AboutActivity> {
  String _versionName = '';

  // ==================== 项目相关链接 ====================
  // 这些信息指向 gedoor/legado；本项目为独立仓库，故填入自己的地址。
  static const String _repoUrl = 'https://github.com/yuyuy44/legava';
  static const String _releasesUrl =
      'https://github.com/yuyuy44/legava/releases';
  static const String _contributorsUrl =
      'https://github.com/yuyuy44/legava/graphs/contributors';
  static const String _developerUrl = 'https://github.com/yuyuy44';
  // TODO: 填入本项目官方公众号名称；为空时不展示该入口。
  static const String _officialAccount = '';
  static const String _scoringUrl =
      'https://github.com/yuyuy44/legava/releases';

  @override
  void initState() {
    super.initState();
    _versionName = AppI18n.t('loading_dots');
    unawaited(_loadVersionInfo());
  }

  /// 加载版本信息
  Future<void> _loadVersionInfo() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _versionName = '${packageInfo.version} (${packageInfo.buildNumber})';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _versionName = '3.0.0';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('about'.getString(context)),
        actions: [
          // 分享菜单（about.xml menu_share_it，showAsAction="always"）
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'share'.getString(context),
            onPressed: () => _shareApp(context),
          ),
        ],
      ),
      body: ListView(
        children: [
          // 应用信息卡片
          _buildAppInfoCard(context),
          const SizedBox(height: 16),

          // 顶层列表项（about.xml 中 PreferenceCategory 外的项，iconSpaceReserved=false）
          _buildListAdapter(
            context,
            title: 'contributors'.getString(context),
            subtitle: 'view_contributors_list'.getString(context),
            onTap: () => _openContributorsUrl(context),
          ),
          const Divider(height: 1),
          // 开发者主页
          _buildListAdapter(
            context,
            title: 'developer'.getString(context),
            subtitle: 'github.com/yuyuy44',
            onTap: () => _openUrl(context, _developerUrl),
          ),
          const Divider(height: 1),
          // 源代码仓库
          _buildListAdapter(
            context,
            title: 'source_code'.getString(context),
            subtitle: 'github.com/yuyuy44/legava',
            onTap: () => _openUrl(context, _repoUrl),
          ),
          const Divider(height: 1),
          // 发布地址（各平台预构建产物）
          _buildListAdapter(
            context,
            title: 'release_page'.getString(context),
            subtitle: 'github.com/yuyuy44/legava/releases',
            onTap: () => _openUrl(context, _releasesUrl),
          ),
          const Divider(height: 1),
          _buildListAdapter(
            context,
            title: 'update_log'.getString(context),
            subtitle: I18nFmt.versionName(_getVersionName()),
            onTap: () => _showUpdateLog(context),
          ),
          const Divider(height: 1),
          _buildListAdapter(
            context,
            title: 'check_update'.getString(context),
            onTap: () => _checkUpdate(context),
          ),
          const Divider(height: 1),
          // AboutActivity menu_scoring：market:// 评分；
          // 桌面/开源版无应用商店，指向发布页。
          _buildListAdapter(
            context,
            title: 'scoring'.getString(context),
            subtitle: 'github.com/yuyuy44/legava/releases',
            onTap: () => _openUrl(context, _scoringUrl),
          ),
          const Divider(height: 1),
          // 帮助文档中心（D8）
          _buildListAdapter(
            context,
            title: 'help_docs'.getString(context),
            subtitle: 'search_docs_hint'.getString(context),
            onTap: () {
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const HelpPage()));
            },
          ),

          // "其他"分组（PreferenceCategory "other"）
          _buildSection(context, 'other'.getString(context), [
            _buildListAdapter(
              context,
              title: 'crash_log'.getString(context),
              onTap: () => _showCrashLogs(context),
            ),
            _buildListAdapter(
              context,
              title: 'save_log'.getString(context),
              onTap: () => _saveLog(context),
            ),
            _buildListAdapter(
              context,
              title: 'privacy_policy'.getString(context),
              onTap: () => _showMarkdownFile(
                context,
                'privacy_policy'.getString(context),
                'assets/docs/privacyPolicy.md',
              ),
            ),
            _buildListAdapter(
              context,
              title: 'license'.getString(context),
              onTap: () => _showMarkdownFile(
                context,
                'license'.getString(context),
                'assets/docs/LICENSE.md',
              ),
            ),
            _buildListAdapter(
              context,
              title: 'disclaimer'.getString(context),
              onTap: () => _showMarkdownFile(
                context,
                'disclaimer'.getString(context),
                'assets/docs/disclaimer.md',
              ),
            ),
            // TODO: 本项目暂无官方公众号，填入名称后恢复此入口。
            if (_officialAccount.isNotEmpty)
              _buildListAdapter(
                context,
                title: 'official_account'.getString(context),
                subtitle: _officialAccount,
                onTap: () => _copyToClipboard(context, _officialAccount),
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
            Text(
              'app_name'.getString(context),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              I18nFmt.versionName(_getVersionName()),
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'app_description_short'.getString(context),
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建分组（PreferenceCategory，无 Card 外框）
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
              // AboutActivity.kt: PreferenceCategory title 色 = accentColor
              color: Color(ThemeConfig.getAccentColor()),
            ),
          ),
        ),
        // PreferenceCategory，无 Card 外框，仅包含列表项和分隔线
        ..._insertDividers(children),
      ],
    );
  }

  /// 在列表项之间插入分隔线
  List<Widget> _insertDividers(List<Widget> children) {
    final result = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      result.add(children[i]);
      if (i < children.length - 1) {
        result.add(const Divider(height: 1, indent: 16, endIndent: 16));
      }
    }
    return result;
  }

  /// 构建列表项（iconSpaceReserved=false，不保留图标空间）
  ///
  /// [highlightSubstring] 用于精确高亮副标题中的指定子串（ForegroundColorSpan）。
  /// 当指定时，仅高亮该子串部分，其余部分使用默认颜色。
  Widget _buildListAdapter(
    BuildContext context, {
    required String title,
    String? subtitle,
    bool enabled = true,
    bool highlightSubtitle = false,
    String? highlightSubstring,
    required VoidCallback onTap,
  }) {
    // 副标题 Widget 构建
    Widget? subtitleWidget;
    if (subtitle != null) {
      final defaultColor = enabled ? Colors.grey[600] : Colors.grey;
      // AboutActivity.kt: ForegroundColorSpan(accentColor) 高亮公众号名
      final highlightColor = Color(ThemeConfig.getAccentColor());

      if (highlightSubstring != null && highlightSubstring.isNotEmpty) {
        // 精确子串高亮（AboutActivity.kt ForegroundColorSpan）
        // 使用 RichText + TextSpan 仅高亮指定子串部分
        final startIndex = subtitle.indexOf(highlightSubstring);
        if (startIndex >= 0) {
          final beforeText = subtitle.substring(0, startIndex);
          final highlightText = subtitle.substring(
            startIndex,
            startIndex + highlightSubstring.length,
          );
          final afterText = subtitle.substring(
            startIndex + highlightSubstring.length,
          );

          subtitleWidget = RichText(
            text: TextSpan(
              style: TextStyle(fontSize: 12, color: defaultColor),
              children: [
                if (beforeText.isNotEmpty) TextSpan(text: beforeText),
                TextSpan(
                  text: highlightText,
                  style: TextStyle(color: highlightColor),
                ),
                if (afterText.isNotEmpty) TextSpan(text: afterText),
              ],
            ),
          );
        } else {
          // 子串未找到，回退为普通文本
          subtitleWidget = Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: defaultColor),
          );
        }
      } else if (highlightSubtitle) {
        // 整个副标题高亮（保留旧逻辑兼容其他调用点）
        subtitleWidget = Text(
          subtitle,
          style: TextStyle(fontSize: 12, color: highlightColor),
        );
      } else {
        subtitleWidget = Text(
          subtitle,
          style: TextStyle(fontSize: 12, color: defaultColor),
        );
      }
    }

    return ListTile(
      title: Text(title, style: TextStyle(color: enabled ? null : Colors.grey)),
      subtitle: subtitleWidget,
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
    await _showMarkdownFile(
      context,
      'update_log'.getString(context),
      'assets/docs/updateLog.md',
    );
  }

  /// 检查更新
  ///
  /// : AboutFragment.checkUpdate() 调用 AppUpdate.check()
  Future<void> _checkUpdate(BuildContext context) async {
    // 显示加载对话框
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Text('checking_update'.getString(context)),
            ],
          ),
        ),
      ),
    );

    try {
      final gitHubUpdate = AppUpdate.gitHubUpdate;
      if (gitHubUpdate == null) {
        if (!mounted) return;
        Navigator.of(context).pop();
        _showToast(context, 'is_latest_version'.getString(context));
        return;
      }

      final updateInfo = await gitHubUpdate.check();

      if (!context.mounted) return;
      // 关闭加载对话框
      Navigator.of(context).pop();

      // 显示更新对话框（有新版本）
      unawaited(
        showDialog(
          context: context,
          builder: (context) => UpdateDialog(updateInfo: updateInfo),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      // 关闭加载对话框
      Navigator.of(context).pop();

      final msg = e.toString();
      if (msg.contains('已是最新版本')) {
        _showToast(context, 'is_latest_version'.getString(context));
      } else {
        _showToast(context, I18nFmt.checkUpdateFailedFormat(msg));
      }
    }
  }

  /// 用外部浏览器打开指定链接
  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        _showToast(context, 'cannot_open_link'.getString(context));
      }
    }
  }

  /// 打开贡献者页面
  Future<void> _openContributorsUrl(BuildContext context) async {
    await _openUrl(context, _contributorsUrl);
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

      unawaited(
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              // MarkdownBody 自身不提供滚动，直接放进固定高度的 SizedBox 时，
              // 内容超出即溢出（开源许可文本远超一屏，实测溢出 8324px）。
              // 故用 SingleChildScrollView 包裹，使其在限定高度内可滚动。
              child: SingleChildScrollView(
                child: MarkdownBody(
                  data: content,
                  selectable: true,
                  styleSheet: _licenseStyleSheet(context),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('close'.getString(context)),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        unawaited(
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Text(I18nFmt.loadFailedWithPathFormat(e, assetPath)),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('close'.getString(context)),
                ),
              ],
            ),
          ),
        );
      }
    }
  }

  /// 许可文本样式：在主题样式上定制字号，保留主题文字色
  MarkdownStyleSheet _licenseStyleSheet(BuildContext context) {
    final base = markdownStyleSheet(Theme.of(context));
    return base.copyWith(
      p: base.p?.copyWith(fontSize: 14),
      h1: base.h1?.copyWith(fontSize: 18),
      h2: base.h2?.copyWith(fontSize: 16),
      h3: base.h3?.copyWith(fontSize: 14),
    );
  }

  /// 显示崩溃日志
  void _showCrashLogs(BuildContext context) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => const CrashLogsDialog(),
      ),
    );
  }

  /// 保存日志
  Future<void> _saveLog(BuildContext context) async {
    try {
      // 显示加载对话框
      unawaited(
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            content: Row(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(width: 16),
                Text('saving_log'.getString(context)),
              ],
            ),
          ),
        ),
      );

      // 调用内联的 _saveLogInternal() 方法
      await _saveLogInternal();

      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(context, 'log_saved_to_backup'.getString(context));
      }
    } catch (e) {
      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(context, I18nFmt.saveLogFailedFormat(e));
      }
    }
  }

  /// 分享应用
  ///
  /// `AboutActivity` 的 `menu_share_it` →
  /// `share(getString(R.string.app_share_description), getString(R.string.app_name))`。
  ///
  /// 文案走 `share_app_text_format`（应用名 + 版本 + 下载地址）而不是的
  /// 固定文本 `app_share_description`：版本号随构建变化，写死会过期。
  Future<void> _shareApp(BuildContext context) async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final appName = packageInfo.appName;
      final version = packageInfo.version;

      // 分享文本
      final params = ShareParams(
        text: I18nFmt.shareAppTextFormat(appName, version),
        subject: AppI18n.t('share_app_subject'),
      );
      await SharePlus.instance.share(params);
    } catch (e) {
      if (context.mounted) {
        _showToast(context, I18nFmt.shareFailedArg(e));
      }
    }
  }

  /// 复制到剪贴板（对应sendToClip）
  Future<void> _copyToClipboard(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    _showToast(context, 'copy_complete'.getString(context));
  }

  /// 显示 Toast
  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  // ==================== 日志保存功能（AboutFragment）====================

  /// 保存日志到备份目录
  ///
  /// : AboutFragment.saveLog() L124-141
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

      // 判断备份路径是否为 SAF URI（FileDoc.fromUri(Uri.parse(backupPath), true)）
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

  /// 复制日志文件到备份目录
  ///
  /// : AboutFragment.copyLogs() L167-187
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
      // ：copyLogs 没有 try-catch
    }
  }

  /// 复制堆转储文件到备份目录
  ///
  /// : AboutFragment.copyHeapDump() L189-201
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
      // ：copyHeapDump 没有 try-catch，返回 false 即可
      return false;
    }
  }

  /// 导出 logcat 日志
  ///
  /// : AboutFragment.dumpLogcat() L203-212
  Future<void> _dumpLogcat(File logcatFile) async {
    try {
      if (Platform.isAndroid) {
        // Android 平台：执行 logcat 命令
        final result = await Process.run('logcat', ['-d']);
        await logcatFile.writeAsString(result.stdout as String);
      } else {
        // 其它平台没有 logcat：导出应用内存中的 AppLog，保证导出的文件
        // 始终含真实日志，而不是一句「仅 Android 支持」的占位文本。
        await logcatFile.writeAsString(AppLog.exportText(AppLog().logs));
      }
    } catch (e) {
      AppLog().put('保存 Logcat 失败\n$e', error: e);
    }
  }

  // ==================== Android SAF 支持 ====================

  /// Android SAF MethodChannel（与 LogSaveHelper、CrashLogsDialog 等共用）
  static const MethodChannel _safChannel = MethodChannel('com.legava.app/saf');

  /// 通过 SAF 复制日志文件到备份目录
  ///
  /// : AboutFragment.copyLogs(doc: FileDoc) L167-187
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

        // 删除备份目录中已有的 logs.zip（doc.find("logs.zip")?.delete()）
        await _safChannel.invokeMethod<void>('deleteFile', {
          'uri': backupUri,
          'fileName': 'logs.zip',
        });

        // 通过 SAF 写入 zip 文件（doc.createFileIfNotExist("logs.zip").openOutputStream()）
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
  /// : AboutFragment.copyHeapDump(doc: FileDoc) L189-201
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

      // 删除备份目录中已有的 heapDump 文件夹（doc.find("heapDump")?.delete()）
      await _safChannel.invokeMethod<void>('deleteFile', {
        'uri': backupUri,
        'fileName': 'heapDump',
      });

      // 创建 heapDump 文件夹并写入堆转储文件（doc.createFolderIfNotExist("heapDump") + createFileIfNotExist）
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
