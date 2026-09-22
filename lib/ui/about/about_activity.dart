/// 关于页面 - 对应原项目 AboutActivity + AboutFragment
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

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/utils/app_i18n.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/config/theme_config.dart';
import '../../helpers/crash_handler.dart';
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
  // 原项目这些信息指向 gedoor/legado；本项目为独立仓库，故填入自己的地址。
  static const String _repoUrl = 'https://github.com/yuyuy44/legava';
  static const String _releasesUrl =
      'https://github.com/yuyuy44/legava/releases';
  static const String _contributorsUrl =
      'https://github.com/yuyuy44/legava/graphs/contributors';
  static const String _developerUrl = 'https://github.com/yuyuy44';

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
          // 分享菜单（对应原项目 about.xml menu_share_it，showAsAction="always"）
          //
          // 暂时禁用：onPressed: null 使按钮呈禁用态（置灰且不可点击）。
          // 待分享内容/渠道确认后再启用（恢复为 () => _shareApp(context)）。
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'share'.getString(context),
            onPressed: null,
          ),
          // 评分菜单（对应原项目 about.xml menu_scoring，showAsAction="always"）
          //
          // 暂时禁用：应用商店评分链接尚未配置（_openStoreRating 内为 TODO），
          // 点击无实际效果，故先置为不可点击。
          IconButton(
            icon: const Icon(Icons.star),
            tooltip: 'scoring'.getString(context),
            onPressed: null,
          ),
        ],
      ),
      body: ListView(
        children: [
          // 应用信息卡片
          _buildAppInfoCard(context),
          const SizedBox(height: 16),

          // 顶层列表项（对应原项目 about.xml 中 PreferenceCategory 外的项，iconSpaceReserved=false）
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
            subtitle: AppI18n.tFormat('version_name', [_getVersionName()]),
            onTap: () => _showUpdateLog(context),
          ),
          const Divider(height: 1),
          _buildListAdapter(
            context,
            title: 'check_update'.getString(context),
            onTap: () => _checkUpdate(context),
          ),

          // "其他"分组（对应原项目 PreferenceCategory "other"）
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
              title: 'create_heap_dump'.getString(context),
              subtitle: Platform.isAndroid
                  ? null
                  : 'only_support_android'.getString(context),
              enabled: Platform.isAndroid,
              onTap: () {
                if (Platform.isAndroid) {
                  unawaited(_createHeapDump(context));
                }
              },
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
          ]),

          _buildSection(context, 'contact'.getString(context), [
            // 联系开发者（平台特定）
            //
            // 暂时禁用：联系方式尚未确定，故置为不可点击（enabled: false）。
            // 恢复时改回 enabled: Platform.isAndroid || Platform.isIOS。
            _buildListAdapter(
              context,
              title: 'contact_developer'.getString(context),
              subtitle: 'only_support_mobile'.getString(context),
              enabled: false,
              onTap: () {
                unawaited(_sendEmail(context));
              },
            ),
            // 关注公众号（对应原项目 gzGzh）
            // 对齐原项目 AboutActivity.kt: 使用 ForegroundColorSpan 精确高亮文本中"公众号"部分
            // TODO: 原作者信息已清除，新项目所有者可在此配置自己的公众号名称
            //
            // 暂时禁用：公众号未配置（subtitle 亦提示未配置），点击无意义。
            _buildListAdapter(
              context,
              title: 'follow_official_account'.getString(context),
              subtitle: 'official_account_not_configured'.getString(context),
              highlightSubstring: 'not_configured'.getString(context),
              enabled: false,
              onTap: () => _copyWeChatId(context),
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
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppI18n.tFormat('version_name', [_getVersionName()]),
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text(
              'app_description_short'.getString(context),
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建分组（对应原项目 PreferenceCategory，无 Card 外框）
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
              // 对齐原项目 AboutActivity.kt: PreferenceCategory title 色 = accentColor
              color: Color(ThemeConfig.getAccentColor()),
            ),
          ),
        ),
        // 对应原项目 PreferenceCategory，无 Card 外框，仅包含列表项和分隔线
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

  /// 构建列表项（对应原项目 iconSpaceReserved=false，不保留图标空间）
  ///
  /// [highlightSubstring] 用于精确高亮副标题中的指定子串（对应原项目 ForegroundColorSpan）。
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
      // 对齐原项目 AboutActivity.kt: ForegroundColorSpan(accentColor) 高亮公众号名
      final highlightColor = Color(ThemeConfig.getAccentColor());

      if (highlightSubstring != null && highlightSubstring.isNotEmpty) {
        // 精确子串高亮（对应原项目 AboutActivity.kt ForegroundColorSpan）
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
                if (beforeText.isNotEmpty)
                  TextSpan(text: beforeText),
                TextSpan(text: highlightText, style: TextStyle(color: highlightColor)),
                if (afterText.isNotEmpty)
                  TextSpan(text: afterText),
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
  /// 对应原项目: AboutFragment.checkUpdate() 调用 AppUpdate.check()
  Future<void> _checkUpdate(BuildContext context) async {
    // 显示加载对话框
    unawaited(showDialog(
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
    ));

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
      unawaited(showDialog(
        context: context,
        builder: (context) => UpdateDialog(updateInfo: updateInfo),
      ));
    } catch (e) {
      if (!context.mounted) return;
      // 关闭加载对话框
      Navigator.of(context).pop();

      final msg = e.toString();
      if (msg.contains('已是最新版本')) {
        _showToast(context, 'is_latest_version'.getString(context));
      } else {
        _showToast(
          context,
          AppI18n.tFormat('check_update_failed_format', [msg]),
        );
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

      unawaited(showDialog(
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
                // 关闭内部收缩 wrap，避免与外层滚动产生布局冲突
                shrinkWrap: true,
                styleSheet: MarkdownStyleSheet(
                  p: const TextStyle(fontSize: 14),
                  h1: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  h2: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  h3: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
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
      ));
    } catch (e) {
      if (context.mounted) {
        unawaited(showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Text(
                AppI18n.tFormat('load_failed_with_path_format', [
                  e,
                  assetPath,
                ]),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('close'.getString(context)),
              ),
            ],
          ),
        ));
      }
    }
  }

  /// 显示崩溃日志
  void _showCrashLogs(BuildContext context) {
    unawaited(showDialog(context: context, builder: (context) => const CrashLogsDialog()));
  }

  /// 保存日志
  Future<void> _saveLog(BuildContext context) async {
    try {
      // 显示加载对话框
      unawaited(showDialog(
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
      ));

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
        _showToast(
          context,
          AppI18n.tFormat('save_log_failed_format', [e]),
        );
      }
    }
  }

  /// 创建堆转储（Android 特定）
  Future<void> _createHeapDump(BuildContext context) async {
    if (!Platform.isAndroid) {
      _showToast(context, 'heap_dump_only_android'.getString(context));
      return;
    }

    try {
      // 显示加载对话框
      unawaited(showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Text('creating_heap_dump'.getString(context)),
            ],
          ),
        ),
      ));

      // 调用内联的 _createHeapDumpInternal() 方法
      await _createHeapDumpInternal();

      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(context, 'heap_dump_created'.getString(context));
      }
    } catch (e) {
      // 关闭加载对话框
      if (context.mounted) {
        Navigator.pop(context);
        _showToast(
          context,
          AppI18n.tFormat('creating_heap_dump_failed_format', [e]),
        );
      }
    }
  }

  /// 打开应用商店评分
  ///
  /// 暂未被调用（评分入口已禁用），但保留实现以备恢复：
  /// 恢复时把 AppBar 评分按钮的 onPressed 改回 () => _openStoreRating(context)。
  // TODO(入口恢复): 商店评分链接仍为空（见下方 url），需补齐后重新启用入口；
  // 长期不启用则应删除本方法与其 ignore 标记。
  // ignore: unused_element
  Future<void> _openStoreRating(BuildContext context) async {
    try {
      // 评分链接待配置（下方 url 为 TODO），故 packageName 暂未使用
      // TODO(入口恢复): 商店链接就绪后，packageName 应参与拼接评分地址，
      // 届时移除本 ignore 标记。
      // ignore: unused_local_variable
      final packageName = await PackageInfo.fromPlatform().then((i) => i.packageName);


      //TODO: 应用商店评分页面
      String url;
      if (Platform.isAndroid) {
        // Google Play 评分页面
        url = '';
      } else if (Platform.isIOS) {
        // App Store 评分页面
        url = '';
      } else {
        if (context.mounted) {
          _showToast(context, 'rating_only_mobile'.getString(context));
        }
        return;
      }

      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          _showToast(context, 'cannot_open_app_store'.getString(context));
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showToast(
          context,
          AppI18n.tFormat('open_rating_failed_format', [e]),
        );
      }
    }
  }

  /// 发送邮件
  Future<void> _sendEmail(BuildContext context) async {
    // TODO: 原作者信息已清除，新项目所有者可在此填写自己的反馈邮箱
    const email = '';
    if (email.isEmpty) {
      if (context.mounted) {
        _showToast(context, 'feedback_email_not_configured'.getString(context));
      }
      return;
    }
    final subject = AppI18n.t('feedback_subject');
    final body =
        '''
${AppI18n.t('device_info_label')}
- ${AppI18n.t('platform_label')}: ${Platform.operatingSystem}
- ${AppI18n.t('version')}: $_versionName

${AppI18n.t('problem_description_label')}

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
          _showToast(context, 'cannot_open_email_client'.getString(context));
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showToast(
          context,
          AppI18n.tFormat('send_email_failed_format', [e]),
        );
      }
    }
  }

  /// 复制微信号到剪贴板
  void _copyWeChatId(BuildContext context) {
    // TODO: 原作者信息已清除，新项目所有者可在此填写自己的微信公众号 ID
    const wechatId = '';

    if (wechatId.isEmpty) {
      if (context.mounted) {
        _showToast(context, 'official_account_not_set'.getString(context));
      }
      return;
    }

    // 使用 Flutter 的 Clipboard API
    unawaited(Clipboard.setData(const ClipboardData(text: wechatId)));

    if (context.mounted) {
      _showToast(
        context,
        AppI18n.tFormat('wechat_id_copied_format', [wechatId]),
      );
    }
  }

  /// 分享应用
  ///
  /// 暂未被调用（分享入口已禁用），但保留实现以备恢复：
  /// 恢复时把 AppBar 分享按钮的 onPressed 改回 () => _shareApp(context)。
  // TODO(入口恢复): 决定是否重新启用分享入口；长期不启用应删除本方法及
  // 其 ignore 标记，避免死代码堆积。
  // ignore: unused_element
  Future<void> _shareApp(BuildContext context) async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final appName = packageInfo.appName;
      final version = packageInfo.version;

      // 分享文本
      final params = ShareParams(
        text: AppI18n.tFormat('share_app_text_format', [appName, version]),
        subject: AppI18n.t('share_app_subject'),
      );
      await SharePlus.instance.share(params);
    } catch (e) {
      if (context.mounted) {
        _showToast(context, AppI18n.tFormat('share_failed_arg', [e]));
      }
    }
  }

  /// 显示 Toast
  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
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
        await logcatFile.writeAsString('${AppI18n.t('logcat_only_android')}\n');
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
