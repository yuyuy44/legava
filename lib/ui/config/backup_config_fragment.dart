/// 备份设置页面 - 对应原 Android 项目的 BackupConfigFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/helpers/storage/backup.dart';
import 'package:legado_flutter/helpers/storage/restore.dart';
import 'package:legado_flutter/helpers/storage/backup_config.dart';
import 'package:legado_flutter/helpers/app_webdav.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/about/app_log_dialog.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:legado_flutter/helpers/storage/import_old_data.dart';
import 'package:file_selector/file_selector.dart';
import 'dart:io';

/// 备份设置页面
class BackupConfigFragment extends ConsumerStatefulWidget {
  const BackupConfigFragment({super.key});

  @override
  ConsumerState<BackupConfigFragment> createState() =>
      _BackupConfigFragmentState();
}

class _BackupConfigFragmentState extends ConsumerState<BackupConfigFragment> {
  bool _autoBackup = false;
  String _backupPath = '';
  bool _isLoading = false;

  // WebDav 配置
  String _webDavUrl = '';
  String _webDavAccount = '';
  String _webDavPassword = '';
  String _webDavDir = 'legado';
  String _webDavDeviceName = '';

  // 同步设置
  bool _syncBookProgress = true;
  bool _syncBookProgressPlus = false;

  // 备份设置
  bool _onlyLatestBackup = true;
  bool _autoCheckNewBackup = true;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  /// 加载配置
  Future<void> _loadConfig() async {
    setState(() {
      _autoBackup = AppConfig.instance.autoBackup;
      _backupPath = AppConfig.instance.backupPath ?? '';

      // WebDav 配置
      _webDavUrl = AppConfig.instance.webDavUrl ?? '';
      _webDavAccount = AppConfig.instance.webDavAccount ?? '';
      _webDavPassword = AppConfig.instance.webDavPassword ?? '';
      _webDavDir = AppConfig.instance.webDavDir ?? 'legado';
      _webDavDeviceName = AppConfig.instance.webDavDeviceName;

      // 同步设置
      _syncBookProgress = AppConfig.instance.syncBookProgress;
      _syncBookProgressPlus = AppConfig.instance.syncBookProgressPlus;

      // 备份设置
      _onlyLatestBackup = AppConfig.instance.onlyLatestBackup;
      _autoCheckNewBackup = AppConfig.instance.autoCheckNewBackup;
    });
  }

  /// 选择备份路径
  Future<void> _selectBackupPath() async {
    final result = await getDirectoryPath();
    if (result != null && mounted) {
      setState(() {
        _backupPath = result;
        AppConfig.instance.backupPath = result;
      });
    }
  }

  /// 手动备份
  Future<void> _manualBackup() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final path = _backupPath.isNotEmpty
          ? _backupPath
          : await Backup.backupPath;
      await Backup.backupLocked(path: path);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('备份成功')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('备份失败: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// WebDav 备份
  Future<void> _webDavBackup() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await AppWebDav().backup();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('WebDav 备份成功')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('WebDav 备份失败: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// WebDav 恢复
  Future<void> _webDavRestore() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final names = await AppWebDav().getBackupNames();

      if (!mounted) return;

      if (names.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('WebDav 上没有备份文件')));
        return;
      }

      // 坚果云文件数量限制提示（对应原项目 BackupConfigFragment.kt Line 349-351）
      if (AppWebDav().isJianGuoYun && names.length > 700) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('由于坚果云限制列出文件数量，部分备份可能未显示，请及时清理旧备份'),
            duration: Duration(seconds: 5),
          ),
        );
      }

      // 显示选择对话框
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('选择恢复文件'),
          children: names.map((name) {
            return SimpleDialogOption(
              onPressed: () => Navigator.pop(context, name),
              child: Text(name),
            );
          }).toList(),
        ),
      );

      if (selected != null && mounted) {
        await AppWebDav().restore(selected);

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('恢复成功')));
        }
      }
    } catch (e) {
      if (mounted) {
        // WebDav 恢复失败时弹出对话框提示，提供本地恢复选项（对应原项目 BackupConfigFragment.kt Line 330-341）
        showDialog(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('恢复'),
            content: Text('WebDavError\n$e\n将从本地备份恢复。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _restoreFromLocal();
                },
                child: const Text('本地恢复'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 从本地恢复
  Future<void> _restoreFromLocal() async {
    final typeGroup = XTypeGroup(label: 'ZIP files', extensions: ['zip']);
    final file = await openFile(acceptedTypeGroups: [typeGroup]);

    if (file != null && mounted) {
      setState(() {
        _isLoading = true;
      });

      try {
        await Restore.restore(backupFile: file.path);

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('恢复成功')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('恢复失败: $e')));
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  /// 导入旧版本备份（对应原项目 Line 103-107）
  Future<void> _importOldBackup() async {
    final typeGroup = XTypeGroup(label: 'JSON files', extensions: ['json']);
    final file = await openFile(acceptedTypeGroups: [typeGroup]);

    if (file != null && mounted) {
      setState(() {
        _isLoading = true;
      });

      try {
        // 读取 JSON 文件
        final content = await File(file.path).readAsString();

        // 调用 ImportOldData 导入
        await ImportOldData.importOldSource(content);

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('导入成功')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('导入失败: $e')));
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  /// 显示 WebDav 配置对话框（对应原项目 XML Line 12-42）
  Future<void> _showWebDavConfigDialog() async {
    final urlController = TextEditingController(text: _webDavUrl);
    final accountController = TextEditingController(text: _webDavAccount);
    final passwordController = TextEditingController(text: _webDavPassword);
    final dirController = TextEditingController(text: _webDavDir);
    final deviceNameController = TextEditingController(text: _webDavDeviceName);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('WebDav 设置'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlController,
                decoration: const InputDecoration(
                  labelText: 'WebDav URL',
                  hintText: 'https://dav.jianguoyun.com/dav/',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: accountController,
                decoration: const InputDecoration(labelText: '账号'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: '密码'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: dirController,
                decoration: const InputDecoration(
                  labelText: '子目录',
                  hintText: 'legado',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: deviceNameController,
                decoration: const InputDecoration(
                  labelText: '设备名称',
                  hintText: '用于备份文件名',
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
            onPressed: () async {
              setState(() {
                _webDavUrl = urlController.text;
                _webDavAccount = accountController.text;
                _webDavPassword = passwordController.text;
                _webDavDir = dirController.text.isEmpty
                    ? 'legado'
                    : dirController.text;
                _webDavDeviceName = deviceNameController.text;

                // 保存配置
                AppConfig.instance.webDavUrl = _webDavUrl;
                AppConfig.instance.webDavAccount = _webDavAccount;
                AppConfig.instance.webDavPassword = _webDavPassword;
                AppConfig.instance.webDavDir = _webDavDir;
                AppConfig.instance.webDavDeviceName = _webDavDeviceName;
              });
              // 保存后重新初始化 WebDav 连接（对应原项目 BackupConfigFragment.kt Line 182-185）
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              Navigator.pop(context);
              try {
                await AppWebDav().upConfig();
              } catch (e) {
                scaffoldMessenger.showSnackBar(
                  SnackBar(content: Text('WebDav 配置更新失败: $e')),
                );
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示帮助文档（对应原项目 Line 162）
  Future<void> _showHelp() async {
    try {
      // 从 assets 加载 Markdown 文件（对应原项目 FragmentExtensions.kt Line 109）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/webDavHelp.md',
      );

      if (!mounted) return;

      // 使用 TextDialog 显示（对应原项目 Line 110）
      showDialog(
        context: context,
        builder: (context) =>
            TextDialog(title: '帮助', content: mdText, mode: TextDialogMode.md),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('加载帮助文档失败: $e')));
      }
    }
  }

  /// 备份忽略设置（对应原项目 Line 246-258）
  Future<void> _showBackupIgnoreDialog() async {
    final ignoreKeys = BackupConfig.ignoreKeys;
    final ignoreTitles = BackupConfig.ignoreTitle;
    final checkedItems = List<bool>.generate(
      ignoreKeys.length,
      (index) => BackupConfig.ignoreConfig[ignoreKeys[index]] ?? false,
    );

    await showDialog<List<bool>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('恢复忽略设置'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                ignoreKeys.length,
                (index) => CheckboxListTile(
                  title: Text(ignoreTitles[index]),
                  value: checkedItems[index],
                  onChanged: (value) {
                    // 直接修改配置（对应原项目 Line 252）
                    setState(() {
                      checkedItems[index] = value ?? false;
                      BackupConfig.ignoreConfig[ignoreKeys[index]] =
                          value ?? false;
                    });
                  },
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                // 保存配置（对应原项目 Line 254-256）
                BackupConfig.saveIgnoreConfig();
                Navigator.pop(context);
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('备份与恢复'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () {
              // 显示帮助文档（对应原项目 Line 162）
              _showHelp();
            },
          ),
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: () {
              // 显示日志（对应原项目 Line 166）
              showDialog(
                context: context,
                builder: (context) => const AppLogDialog(),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                // ==================== WebDav 设置区域（对应原项目 XML Line 5-63）====================
                ListTile(
                  title: const Text('WebDav 设置'),
                  subtitle: const Text('配置 WebDav 服务器信息'),
                  trailing: const Icon(Icons.cloud),
                  onTap: _showWebDavConfigDialog,
                ),

                // 同步阅读进度（对应原项目 XML Line 44-51）
                SwitchListTile(
                  title: const Text('同步阅读进度'),
                  subtitle: const Text('自动同步书籍阅读进度到 WebDav'),
                  value: _syncBookProgress,
                  onChanged: (value) {
                    setState(() {
                      _syncBookProgress = value;
                      AppConfig.instance.syncBookProgress = value;
                    });
                  },
                ),

                // 增强同步（对应原项目 XML Line 53-61）
                SwitchListTile(
                  title: const Text('增强同步'),
                  subtitle: const Text('同步更多数据（需要开启同步阅读进度）'),
                  value: _syncBookProgressPlus,
                  onChanged: _syncBookProgress
                      ? (value) {
                          setState(() {
                            _syncBookProgressPlus = value;
                            AppConfig.instance.syncBookProgressPlus = value;
                          });
                        }
                      : null,
                ),

                const Divider(),

                // ==================== 备份与恢复区域（对应原项目 XML Line 65-117）====================
                // 自动备份
                SwitchListTile(
                  title: const Text('自动备份'),
                  subtitle: const Text('每次退出应用时自动备份'),
                  value: _autoBackup,
                  onChanged: (value) {
                    setState(() {
                      _autoBackup = value;
                      AppConfig.instance.autoBackup = value;
                    });
                  },
                ),

                // 备份路径
                ListTile(
                  title: const Text('备份路径'),
                  subtitle: Text(_backupPath.isEmpty ? '未设置' : _backupPath),
                  trailing: const Icon(Icons.folder_open),
                  onTap: _selectBackupPath,
                ),

                const Divider(),

                // 备份忽略设置
                ListTile(
                  title: const Text('恢复忽略设置'),
                  subtitle: const Text('选择恢复时忽略的数据项'),
                  trailing: const Icon(Icons.settings),
                  onTap: _showBackupIgnoreDialog,
                ),

                const Divider(),

                // 本地备份
                ListTile(
                  title: const Text('本地备份'),
                  subtitle: const Text('将数据备份到本地'),
                  trailing: const Icon(Icons.backup),
                  onTap: _manualBackup,
                ),

                // 本地恢复
                ListTile(
                  title: const Text('本地恢复'),
                  subtitle: const Text('从本地备份文件恢复'),
                  trailing: const Icon(Icons.restore),
                  onTap: _restoreFromLocal,
                ),

                const Divider(),

                // WebDav 备份
                ListTile(
                  title: const Text('WebDav 备份'),
                  subtitle: const Text('将数据备份到 WebDav'),
                  trailing: const Icon(Icons.cloud_upload),
                  onTap: _webDavBackup,
                ),

                // WebDav 恢复（长按直接从本地恢复，对应原项目 BackupConfigFragment.kt Line 136-140）
                ListTile(
                  title: const Text('WebDav 恢复'),
                  subtitle: const Text('从 WebDav 恢复数据'),
                  trailing: const Icon(Icons.cloud_download),
                  onTap: _webDavRestore,
                  onLongPress: _restoreFromLocal,
                ),

                const Divider(),

                // 导入旧版本备份
                ListTile(
                  title: const Text('导入旧版本备份'),
                  subtitle: const Text('从旧版本阅读备份导入'),
                  trailing: const Icon(Icons.import_export),
                  onTap: _importOldBackup,
                ),

                const Divider(),

                // 仅保留最新备份（对应原项目 XML Line 101-106）
                SwitchListTile(
                  title: const Text('仅保留最新备份'),
                  subtitle: const Text('自动删除旧备份，只保留最新的备份文件'),
                  value: _onlyLatestBackup,
                  onChanged: (value) {
                    setState(() {
                      _onlyLatestBackup = value;
                      AppConfig.instance.onlyLatestBackup = value;
                    });
                  },
                ),

                // 自动检查新备份（对应原项目 XML Line 108-115）
                SwitchListTile(
                  title: const Text('自动检查新备份'),
                  subtitle: const Text('启动时自动检查 WebDav 上的新备份'),
                  value: _autoCheckNewBackup,
                  onChanged: (value) {
                    setState(() {
                      _autoCheckNewBackup = value;
                      AppConfig.instance.autoCheckNewBackup = value;
                    });
                  },
                ),
              ],
            ),
    );
  }
}
