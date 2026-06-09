/// 其他设置页面 - 对应原 Android 项目的 OtherConfigFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/localization_config.dart';
import 'package:legado_flutter/constants/prefer_key.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/helpers/direct_link_upload.dart';
import 'package:legado_flutter/services/web_service.dart';
import 'package:legado_flutter/ui/config/config_view_model.dart';
import 'check_source_config_dialog.dart';

/// 其他设置 Fragment
class OtherConfigFragment extends ConsumerStatefulWidget {
  const OtherConfigFragment({super.key});

  @override
  ConsumerState<OtherConfigFragment> createState() =>
      _OtherConfigFragmentState();
}

class _OtherConfigFragmentState extends ConsumerState<OtherConfigFragment> {
  @override
  Widget build(BuildContext context) {
    final viewModel = ref.read(configViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('其他设置')),
      body: ListView(
        children: [
          // ==================== 语言设置（对应原项目 XML Line 5-10）====================
          ListTile(
            title: const Text('语言'),
            subtitle: Text(_getLanguageName(AppConfig.instance.language)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showLanguageDialog(),
          ),

          // ==================== 主界面设置（对应原项目 XML Line 12-54）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '主界面',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 自动刷新（对应原项目 XML Line 19-24）
          SwitchListTile(
            title: const Text('自动刷新'),
            subtitle: const Text('启动时自动刷新书架'),
            value: AppConfig.instance.autoRefresh,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.autoRefresh = value;
              });
            },
          ),

          // 默认打开上次阅读（对应原项目 XML Line 26-31）
          SwitchListTile(
            title: const Text('默认打开上次阅读'),
            subtitle: const Text('启动时自动打开上次阅读的书籍'),
            value: AppConfig.instance.defaultToRead,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.defaultToRead = value;
              });
            },
          ),

          // 显示发现页（对应原项目 XML Line 33-37）
          SwitchListTile(
            title: const Text('显示发现页'),
            value: AppConfig.instance.showDiscovery,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.showDiscovery = value;
              });
              // 通知主界面刷新（对应原项目 OtherConfigFragment.kt Line 200）
              postEvent(EventBus.notifyMain, true);
            },
          ),

          // 显示订阅源（对应原项目 XML Line 39-43）
          SwitchListTile(
            title: const Text('显示订阅源'),
            value: AppConfig.instance.showRss,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.showRss = value;
              });
              // 通知主界面刷新（对应原项目 OtherConfigFragment.kt Line 200）
              postEvent(EventBus.notifyMain, true);
            },
          ),

          // 默认首页（对应原项目 XML Line 45-52）
          ListTile(
            title: const Text('默认首页'),
            subtitle: Text(_getHomePageName(AppConfig.instance.defaultHomePage)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showDefaultHomePageDialog(),
          ),

          const Divider(),

          // ==================== 其他设置（对应原项目 XML Line 56-226）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '其他设置',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 设置本地密码（对应原项目 XML Line 62-65）
          ListTile(
            title: const Text('设置本地密码'),
            subtitle: const Text('设置应用启动密码'),
            trailing: const Icon(Icons.lock),
            onTap: () => _showLocalPasswordDialog(),
          ),

          // UserAgent（对应原项目 XML Line 67-69）
          ListTile(
            title: const Text('UserAgent'),
            subtitle: Text(
              AppConfig.instance.userAgent,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showUserAgentDialog(),
          ),

          // Web服务唤醒锁（对应原项目 XML Line 71-75）
          SwitchListTile(
            title: const Text('Web服务唤醒锁'),
            subtitle: const Text('保持Web服务在后台运行'),
            value: AppConfig.instance.webServiceWakeLock,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.webServiceWakeLock = value;
              });
            },
          ),

          // 书籍存储目录（对应原项目 XML Line 77-80）
          ListTile(
            title: const Text('书籍存储目录'),
            subtitle: Text(
              AppConfig.instance.defaultBookTreeUri ?? '未设置',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.folder),
            onTap: () => _showBookTreeUriDialog(),
          ),

          // 书源编辑最大行数（对应原项目 XML Line 82-84）
          ListTile(
            title: const Text('书源编辑最大行数'),
            subtitle: Text('当前: ${AppConfig.instance.sourceEditMaxLine}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showNumberPickerDialog(
              title: '书源编辑最大行数',
              currentValue: AppConfig.instance.sourceEditMaxLine,
              minValue: 10,
              maxValue: 99999,
              onSave: (value) {
                setState(() {
                  AppConfig.instance.sourceEditMaxLine = value;
                });
              },
            ),
          ),

          // 书源校验配置（对应原项目 XML Line 86-88）
          ListTile(
            title: const Text('书源校验配置'),
            trailing: const Icon(Icons.settings),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const CheckSourceConfigDialog(),
              );
            },
          ),

          // 直链上传规则（对应原项目 XML Line 90-93）
          ListTile(
            title: const Text('直链上传规则'),
            subtitle: const Text('配置直链上传规则'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              _showDirectLinkUploadConfig();
            },
          ),

          // Cronet（对应原项目 XML Line 95-99）
          SwitchListTile(
            title: const Text('Cronet'),
            subtitle: const Text('使用Cronet网络引擎'),
            value: AppConfig.instance.isCronet,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.isCronet = value;
              });
            },
          ),

          // 抗锯齿（对应原项目 XML Line 101-105）
          SwitchListTile(
            title: const Text('抗锯齿'),
            subtitle: const Text('启用文字抗锯齿渲染'),
            value: AppConfig.instance.useAntiAlias,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.useAntiAlias = value;
              });
            },
          ),

          // 位图缓存大小（对应原项目 XML Line 107-110）
          ListTile(
            title: const Text('位图缓存大小'),
            subtitle: Text('当前: ${AppConfig.instance.bitmapCacheSize}MB'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showNumberPickerDialog(
              title: '位图缓存大小',
              currentValue: AppConfig.instance.bitmapCacheSize,
              minValue: 1,
              maxValue: 1024,
              onSave: (value) {
                setState(() {
                  AppConfig.instance.bitmapCacheSize = value;
                });
              },
            ),
          ),

          // 图片保留数量（对应原项目 XML Line 112-115）
          ListTile(
            title: const Text('图片保留数量'),
            subtitle: Text('当前: ${AppConfig.instance.imageRetainNum}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showNumberPickerDialog(
              title: '图片保留数量',
              currentValue: AppConfig.instance.imageRetainNum,
              minValue: 0,
              maxValue: 999,
              onSave: (value) {
                setState(() {
                  AppConfig.instance.imageRetainNum = value;
                });
              },
            ),
          ),

          // 预下载数量（对应原项目 XML Line 117-120）
          ListTile(
            title: const Text('预下载'),
            subtitle: Text('预下载章节数量: ${AppConfig.instance.preDownloadNum}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showNumberPickerDialog(
              title: '预下载',
              currentValue: AppConfig.instance.preDownloadNum,
              minValue: 0,
              maxValue: 9999,
              onSave: (value) {
                setState(() {
                  AppConfig.instance.preDownloadNum = value;
                });
              },
            ),
          ),

          // 替换规则默认启用（对应原项目 XML Line 122-127）
          SwitchListTile(
            title: const Text('替换规则默认启用'),
            subtitle: const Text('新建替换规则时默认启用'),
            value: AppConfig.instance.replaceEnableDefault,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.replaceEnableDefault = value;
              });
            },
          ),

          // 退出时媒体按钮（对应原项目 XML Line 129-134）
          SwitchListTile(
            title: const Text('退出时媒体按钮'),
            subtitle: const Text('退出阅读后仍响应媒体按钮'),
            value: AppConfig.instance.mediaButtonOnExit,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.mediaButtonOnExit = value;
              });
            },
          ),

          // 媒体按钮朗读（对应原项目 XML Line 136-141）
          SwitchListTile(
            title: const Text('媒体按钮朗读'),
            subtitle: const Text('通过媒体按钮触发朗读'),
            value: AppConfig.instance.readAloudByMediaButton,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.readAloudByMediaButton = value;
              });
            },
          ),

          // 忽略音频焦点（对应原项目 XML Line 143-147）
          SwitchListTile(
            title: const Text('忽略音频焦点'),
            subtitle: const Text('朗读时不暂停其他音频'),
            value: AppConfig.instance.ignoreAudioFocus,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.ignoreAudioFocus = value;
              });
            },
          ),

          // 自动清除过期（对应原项目 XML Line 149-153）
          SwitchListTile(
            title: const Text('自动清除过期'),
            subtitle: const Text('自动清除过期的缓存和数据'),
            value: AppConfig.instance.autoClearExpired,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.autoClearExpired = value;
              });
            },
          ),

          // 显示加入书架提示（对应原项目 XML Line 155-159）
          SwitchListTile(
            title: const Text('显示加入书架提示'),
            subtitle: const Text('阅读未加入书架的书籍时显示提示'),
            value: AppConfig.instance.showAddToShelfAlert,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.showAddToShelfAlert = value;
              });
            },
          ),

          // 更新目标版本（对应原项目 XML Line 161-169）
          ListTile(
            title: const Text('更新目标版本'),
            subtitle: Text(_getUpdateVariantName(AppConfig.instance.updateToVariant)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showUpdateVariantDialog(),
          ),

          // 显示漫画UI（对应原项目 XML Line 171-175）
          SwitchListTile(
            title: const Text('显示漫画UI'),
            value: AppConfig.instance.showMangaUi,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.showMangaUi = value;
              });
            },
          ),

          // Web端口（对应原项目 XML Line 177-180）
          ListTile(
            title: const Text('Web端口'),
            subtitle: Text('当前: ${AppConfig.instance.webPort}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showNumberPickerDialog(
              title: 'Web端口',
              currentValue: AppConfig.instance.webPort,
              minValue: 1024,
              maxValue: 60000,
              onSave: (value) async {
                final portChanged = value != AppConfig.instance.webPort;
                setState(() {
                  AppConfig.instance.webPort = value;
                });
                // 如果 WebService 正在运行且端口变更，重启服务（对应原项目 OtherConfigFragment.kt Line 175-179）
                if (portChanged && webService.isRunning) {
                  await webService.stop();
                  final config = WebServiceConfig(
                    httpPort: value,
                    enabled: true,
                  );
                  await webService.start(config);
                  if (mounted) {
                    setState(() {});
                  }
                }
              },
            ),
          ),

          // 清除缓存（对应原项目 XML Line 183-186）
          ListTile(
            title: const Text('清除缓存'),
            subtitle: const Text('清除应用缓存数据'),
            trailing: const Icon(Icons.cleaning_services),
            onTap: () => _showClearCacheDialog(viewModel),
          ),

          // 清除 WebView 数据（对应原项目 XML Line 188-192）
          ListTile(
            title: const Text('清除 WebView 数据'),
            subtitle: const Text('清除 WebView 缓存数据'),
            trailing: const Icon(Icons.web),
            onTap: () => _showClearWebViewDataDialog(viewModel),
          ),

          // 压缩数据库（对应原项目 XML Line 194-198）
          ListTile(
            title: const Text('压缩数据库'),
            subtitle: const Text('优化数据库存储空间'),
            trailing: const Icon(Icons.storage),
            onTap: () => _showShrinkDatabaseDialog(viewModel),
          ),

          // 线程数（对应原项目 XML Line 200-203）
          ListTile(
            title: const Text('线程数'),
            subtitle: Text('当前: ${AppConfig.instance.threadCount}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showNumberPickerDialog(
              title: '线程数',
              currentValue: AppConfig.instance.threadCount,
              minValue: 1,
              maxValue: 999,
              onSave: (value) {
                setState(() {
                  AppConfig.instance.threadCount = value;
                });
              },
            ),
          ),

          // 添加到文本上下文菜单（对应原项目 XML Line 205-210）
          SwitchListTile(
            title: const Text('添加到文本上下文菜单'),
            subtitle: const Text('在文本选择菜单中添加搜索选项'),
            value: AppConfig.instance.processText,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.processText = value;
              });
            },
          ),

          // 记录日志（对应原项目 XML Line 212-217）
          SwitchListTile(
            title: const Text('记录日志'),
            subtitle: const Text('记录调试日志'),
            value: AppConfig.instance.recordLog,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.recordLog = value;
              });
            },
          ),

          // 记录堆转储（对应原项目 XML Line 219-224）
          SwitchListTile(
            title: const Text('记录堆转储'),
            subtitle: const Text('记录内存堆转储用于调试'),
            value: AppConfig.instance.recordHeapDump,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.recordHeapDump = value;
              });
            },
          ),
        ],
      ),
    );
  }

  /// 获取语言名称
  String _getLanguageName(String code) {
    switch (code) {
      case 'auto':
        return '跟随系统';
      case 'zh':
        return '中文';
      case 'zh_rCN':
        return '简体中文';
      case 'zh_rTW':
        return '繁体中文';
      case 'en':
        return 'English';
      default:
        return code;
    }
  }

  /// 获取默认首页名称
  String _getHomePageName(String code) {
    switch (code) {
      case 'bookshelf':
        return '书架';
      case 'discovery':
        return '发现';
      case 'rss':
        return '订阅';
      default:
        return code;
    }
  }

  /// 获取更新目标版本名称
  String _getUpdateVariantName(String code) {
    switch (code) {
      case 'default_version':
        return '默认';
      case 'official_version':
        return '官方';
      case 'beta_release_version':
        return 'Beta';
      case 'beta_releaseA_version':
        return 'BetaA';
      default:
        return code;
    }
  }

  /// 显示语言选择对话框（对应原项目 XML Line 5-10）
  void _showLanguageDialog() {
    final languages = [
      ('跟随系统', 'auto'),
      ('中文', 'zh'),
      ('简体中文', 'zh_rCN'),
      ('繁体中文', 'zh_rTW'),
      ('English', 'en'),
    ];

    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('语言'),
        children: languages.map((item) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(context);
              final changed = AppConfig.instance.language != item.$2;
              if (changed) {
                // 动态切换语言，无需重启应用
                // AppConfig.language setter 会更新 localeNotifier，
                // 触发 LegadoApp 重建 MaterialApp 应用新 locale
                final languageCode = item.$2 == 'auto' ? 'zh' : item.$2;
                AppLocalizationsConfig.changeLanguage(languageCode);
                AppConfig.instance.language = item.$2;
              }
            },
            child: Row(
              children: [
                Expanded(child: Text(item.$1)),
                if (AppConfig.instance.language == item.$2)
                  const Icon(Icons.check, size: 20),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 显示默认首页选择对话框（对应原项目 XML Line 45-52）
  void _showDefaultHomePageDialog() {
    final pages = [
      ('书架', 'bookshelf'),
      ('发现', 'discovery'),
      ('订阅', 'rss'),
    ];

    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('默认首页'),
        children: pages.map((item) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                AppConfig.instance.defaultHomePage = item.$2;
              });
            },
            child: Row(
              children: [
                Expanded(child: Text(item.$1)),
                if (AppConfig.instance.defaultHomePage == item.$2)
                  const Icon(Icons.check, size: 20),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 显示更新目标版本选择对话框（对应原项目 XML Line 161-169）
  void _showUpdateVariantDialog() {
    final variants = [
      ('默认', 'default_version'),
      ('官方', 'official_version'),
      ('Beta', 'beta_release_version'),
      ('BetaA', 'beta_releaseA_version'),
    ];

    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('更新目标版本'),
        children: variants.map((item) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                AppConfig.instance.updateToVariant = item.$2;
              });
            },
            child: Row(
              children: [
                Expanded(child: Text(item.$1)),
                if (AppConfig.instance.updateToVariant == item.$2)
                  const Icon(Icons.check, size: 20),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 显示本地密码设置对话框（对应原项目 OtherConfigFragment.alertLocalPassword Line 321-334）
  void _showLocalPasswordDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('设置本地密码'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'password',
          ),
          obscureText: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final password = controller.text.trim();
              if (password.isNotEmpty) {
                AppConfig.instance.localPassword = password;
              } else {
                AppConfig.instance.prefs.remove(PreferKey.localPassword);
              }
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示 UserAgent 编辑对话框（对应原项目 OtherConfigFragment.showUserAgentDialog Line 254-271）
  void _showUserAgentDialog() {
    final controller = TextEditingController(
      text: AppConfig.instance.userAgent,
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('UserAgent'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'UserAgent',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) {
                AppConfig.instance.prefs.remove('userAgent');
              } else {
                AppConfig.instance.userAgent = value;
              }
              Navigator.pop(context);
              setState(() {});
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示书籍存储目录对话框（对应原项目 XML Line 77-80）
  void _showBookTreeUriDialog() {
    final controller = TextEditingController(
      text: AppConfig.instance.defaultBookTreeUri ?? '',
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('书籍存储目录'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入目录路径',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              AppConfig.instance.defaultBookTreeUri =
                  value.isEmpty ? null : value;
              Navigator.pop(context);
              setState(() {});
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示数字选择对话框（对应原项目 NumberPickerDialog）
  void _showNumberPickerDialog({
    required String title,
    required int currentValue,
    required int minValue,
    required int maxValue,
    required ValueChanged<int> onSave,
  }) {
    int selectedValue = currentValue;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () {
                        if (selectedValue > minValue) {
                          setDialogState(() => selectedValue--);
                        }
                      },
                    ),
                    Container(
                      width: 80,
                      alignment: Alignment.center,
                      child: Text(
                        '$selectedValue',
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        if (selectedValue < maxValue) {
                          setDialogState(() => selectedValue++);
                        }
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              onSave(selectedValue);
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示清除缓存对话框（对应原项目 Line 273-283）
  void _showClearCacheDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除缓存'),
        content: const Text('确定要清除缓存吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.clearCache();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示清除 WebView 数据对话框（对应原项目 Line 294-301）
  void _showClearWebViewDataDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除 WebView 数据'),
        content: const Text('确定要清除 WebView 数据吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.clearWebViewData();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示压缩数据库对话框（对应原项目 Line 285-292）
  void _showShrinkDatabaseDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('压缩数据库'),
        content: const Text('确定要压缩数据库吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.shrinkDatabase();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示直链上传规则配置对话框（对应原项目 DirectLinkUploadConfig.kt）
  void _showDirectLinkUploadConfig() async {
    // 获取当前配置
    final currentConfig = await DirectLinkUpload.getConfig();
    final currentRule = currentConfig != null
        ? UploadRule.fromJson(currentConfig)
        : DirectLinkUpload.defaultRules.first;

    final uploadUrlController = TextEditingController(text: currentRule.uploadUrl);
    final downloadUrlRuleController = TextEditingController(text: currentRule.downloadUrlRule);
    final summaryController = TextEditingController(text: currentRule.summary);
    bool compress = currentRule.compress;

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Text('直链上传规则'),
              const Spacer(),
              PopupMenuButton<String>(
                onSelected: (value) async {
                  switch (value) {
                    case 'import_default':
                      _importDefaultRule(
                        ctx,
                        (rule) {
                          uploadUrlController.text = rule.uploadUrl;
                          downloadUrlRuleController.text = rule.downloadUrlRule;
                          summaryController.text = rule.summary;
                          setDialogState(() => compress = rule.compress);
                        },
                      );
                      break;
                    case 'copy_rule':
                      _copyRuleToClipboard(ctx);
                      break;
                    case 'paste_rule':
                      _pasteRuleFromClipboard(
                        ctx,
                        (rule) {
                          uploadUrlController.text = rule.uploadUrl;
                          downloadUrlRuleController.text = rule.downloadUrlRule;
                          summaryController.text = rule.summary;
                          setDialogState(() => compress = rule.compress);
                        },
                      );
                      break;
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'import_default',
                    child: Text('导入默认规则'),
                  ),
                  const PopupMenuItem(
                    value: 'copy_rule',
                    child: Text('复制规则到剪贴板'),
                  ),
                  const PopupMenuItem(
                    value: 'paste_rule',
                    child: Text('从剪贴板粘贴规则'),
                  ),
                ],
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: uploadUrlController,
                  decoration: const InputDecoration(
                    labelText: '上传URL',
                    hintText: '输入上传URL',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: downloadUrlRuleController,
                  decoration: const InputDecoration(
                    labelText: '下载地址规则',
                    hintText: '输入下载地址规则',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: summaryController,
                  decoration: const InputDecoration(
                    labelText: '备注',
                    hintText: '输入备注',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  title: const Text('压缩'),
                  value: compress,
                  onChanged: (value) {
                    setDialogState(() => compress = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => _testUploadRule(ctx),
              child: const Text('测试'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () async {
                final uploadUrl = uploadUrlController.text.trim();
                final downloadUrlRule = downloadUrlRuleController.text.trim();
                final summary = summaryController.text.trim();

                if (uploadUrl.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('上传Url不能为空')),
                  );
                  return;
                }
                if (downloadUrlRule.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('下载Url规则不能为空')),
                  );
                  return;
                }
                if (summary.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('注释不能为空')),
                  );
                  return;
                }

                final rule = UploadRule(
                  uploadUrl: uploadUrl,
                  downloadUrlRule: downloadUrlRule,
                  summary: summary,
                  compress: compress,
                );
                await DirectLinkUpload.putConfig(rule);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('直链上传规则已保存')),
                );
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  /// 导入默认规则（对应原项目 DirectLinkUploadConfig.importDefault）
  void _importDefaultRule(
    BuildContext dialogContext,
    void Function(UploadRule rule) onSelected,
  ) {
    showDialog(
      context: dialogContext,
      builder: (ctx) => SimpleDialog(
        title: const Text('选择默认规则'),
        children: DirectLinkUpload.defaultRules.map((rule) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(ctx);
              onSelected(rule);
            },
            child: Text(rule.summary),
          );
        }).toList(),
      ),
    );
  }

  /// 复制规则到剪贴板（对应原项目 DirectLinkUploadConfig.menu_copy_rule）
  void _copyRuleToClipboard(BuildContext dialogContext) async {
    final currentConfig = await DirectLinkUpload.getConfig();
    if (currentConfig != null) {
      final json = jsonEncode(currentConfig);
      Clipboard.setData(ClipboardData(text: json));
      if (dialogContext.mounted) {
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          const SnackBar(content: Text('规则已复制到剪贴板')),
        );
      }
    }
  }

  /// 从剪贴板粘贴规则（对应原项目 DirectLinkUploadConfig.menu_paste_rule）
  void _pasteRuleFromClipboard(
    BuildContext dialogContext,
    void Function(UploadRule rule) onSelected,
  ) async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipboardData == null || clipboardData.text == null) {
        if (dialogContext.mounted) {
          ScaffoldMessenger.of(dialogContext).showSnackBar(
            const SnackBar(content: Text('剪贴板为空或格式不对')),
          );
        }
        return;
      }

      final json = jsonDecode(clipboardData.text!) as Map<String, dynamic>;
      final rule = UploadRule.fromJson(json);
      onSelected(rule);
    } catch (e) {
      if (dialogContext.mounted) {
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          const SnackBar(content: Text('剪贴板为空或格式不对')),
        );
      }
    }
  }

  /// 测试上传规则（对应原项目 DirectLinkUploadConfig.test）
  void _testUploadRule(BuildContext dialogContext) async {
    // 获取当前对话框中的输入值
    final currentConfig = await DirectLinkUpload.getConfig();
    final currentRule = currentConfig != null
        ? UploadRule.fromJson(currentConfig)
        : DirectLinkUpload.defaultRules.first;

    try {
      final result = await DirectLinkUpload.upload(
        'test.json',
        '{}',
        'application/json',
        rule: currentRule,
      );
      if (dialogContext.mounted) {
        _showTestResultDialog(dialogContext, result);
      }
    } catch (e) {
      if (dialogContext.mounted) {
        _showTestResultDialog(dialogContext, e.toString());
      }
    }
  }

  /// 显示测试结果对话框（对应原项目 DirectLinkUploadConfig.alertTestResult）
  void _showTestResultDialog(BuildContext dialogContext, String result) {
    showDialog(
      context: dialogContext,
      builder: (ctx) => AlertDialog(
        title: const Text('result'),
        content: SelectableText(result),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: result));
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('已复制到剪贴板')),
              );
            },
            child: const Text('复制'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}
