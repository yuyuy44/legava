/// 备份设置页面 - 对应原 Android 项目的 BackupConfigFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/helpers/storage/backup.dart';
import 'package:legava_flutter/helpers/storage/restore.dart';
import 'package:legava_flutter/helpers/storage/backup_config.dart';
import 'package:legava_flutter/helpers/app_webdav.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/helpers/config/local_config.dart';
import 'package:legava_flutter/helpers/storage/import_old_data.dart';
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
    // 首次 WebDav 帮助自动提示（对应原项目 BackupConfigFragment.kt Line 149-151）
    // _isLastVersion 在首次调用时如果版本低于 lastVersion 会返回 false 并自动更新版本号
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!LocalConfig.backupHelpVersionIsLast) {
        _showHelp('webDavHelp');
      }
    });
  }

  /// 显示帮助（对应原项目 showHelp）
  Future<void> _showHelp(String fileName) async {
    try {
      final mdText = await DefaultAssetBundle.of(
        context,
      ).loadString('assets/web/help/md/$fileName.md');
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('帮助'),
          content: SingleChildScrollView(child: Text(mdText)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('确认'),
            ),
          ],
        ),
      );
    } catch (e) {
      // 帮助文件不存在时忽略
    }
  }

  /// 加载配置
  Future<void> _loadConfig() async {
    setState(() {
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

  /// 手动备份（对应原项目 backup()，先本地备份再 WebDav 备份）
  Future<void> _manualBackup() async {
    if (_isLoading) return;

    // 对应原项目：如果备份路径为空，先选择路径
    if (_backupPath.isEmpty) {
      await _selectBackupPath();
      if (_backupPath.isEmpty) return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // 1. 本地备份（对应原项目 Backup.backupLocked -> copyBackup）
      final path = _backupPath.isNotEmpty
          ? _backupPath
          : await Backup.backupPath;
      await Backup.backupLocked(path: path);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('本地备份成功')));
      }

      // 2. 尝试 WebDav 备份（对应原项目 Backup.backup 中的 AppWebDav.backUpWebDav）
      try {
        await AppWebDav().backup();
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('WebDav 备份成功')));
        }
      } catch (e) {
        // WebDav 备份失败不影响本地备份（对应原项目 try-catch 包裹）
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('WebDav 备份失败: $e')));
        }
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
        // 原项目: alert { setTitle(R.string.restore); setMessage(...); okButton { restoreFromLocal() }; cancelButton() }
        // okButton 文案 = android.R.string.ok = "确认"
        showDialog(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('恢复'),
            content: Text('WebDavError\n$e\n将从本地备份恢复。'),
            actions: [
              // cancelButton（对应原项目 cancelButton()，android.R.string.cancel = "取消"）
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('取消'),
              ),
              // okButton（对应原项目 okButton()，android.R.string.ok = "确认"）
              // 点击确认后执行 restoreFromLocal()
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _restoreFromLocal();
                },
                child: const Text('确认'),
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

  /// 编辑单个 WebDav 字段（对应原项目 EditTextPreference）
  Future<void> _editWebDavField({
    required String title,
    required String currentValue,
    required String hint,
    bool obscureText = false,
    required ValueChanged<String> onSave,
  }) async {
    final controller = TextEditingController(text: currentValue);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          obscureText: obscureText,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('确认'),
          ),
        ],
      ),
    );

    if (result != null && mounted) {
      setState(() {
        onSave(result);
      });
      // 保存后重新初始化 WebDav 连接（对应原项目 BackupConfigFragment.kt Line 182-185）
      try {
        await AppWebDav().upConfig();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('WebDav 配置更新失败: $e')),
          );
        }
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
          title: const Text('恢复忽略列表'),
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
              child: const Text('确认'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
              children: [
                // ==================== WebDav 设置区域（对应原项目 XML Line 5-63）====================
                // WebDav URL（对应原项目 XML Line 12-16 EditTextPreference）
                ListTile(
                  title: const Text('WebDav 服务器地址'),
                  subtitle: Text(_webDavUrl.isEmpty ? '输入你的服务器地址' : _webDavUrl),
                  onTap: () => _editWebDavField(
                    title: 'WebDav 服务器地址',
                    currentValue: _webDavUrl,
                    hint: 'https://dav.jianguoyun.com/dav/',
                    onSave: (value) {
                      _webDavUrl = value;
                      AppConfig.instance.webDavUrl = value;
                    },
                  ),
                ),

                // WebDav 账号（对应原项目 XML Line 18-22 EditTextPreference）
                ListTile(
                  title: const Text('WebDav 账号'),
                  subtitle: Text(_webDavAccount.isEmpty ? '输入你的 WebDav 账号' : _webDavAccount),
                  onTap: () => _editWebDavField(
                    title: 'WebDav 账号',
                    currentValue: _webDavAccount,
                    hint: '请输入账号',
                    onSave: (value) {
                      _webDavAccount = value;
                      AppConfig.instance.webDavAccount = value;
                    },
                  ),
                ),

                // WebDav 密码（对应原项目 XML Line 24-28 EditTextPreference）
                ListTile(
                  title: const Text('WebDav 密码'),
                  subtitle: Text(_webDavPassword.isEmpty ? '输入你的 WebDav 授权密码' : '*' * _webDavPassword.length),
                  onTap: () => _editWebDavField(
                    title: 'WebDav 密码',
                    currentValue: _webDavPassword,
                    hint: '请输入密码',
                    obscureText: true,
                    onSave: (value) {
                      _webDavPassword = value;
                      AppConfig.instance.webDavPassword = value;
                    },
                  ),
                ),

                // WebDav 子目录（对应原项目 XML Line 30-35 EditTextPreference）
                ListTile(
                  title: const Text('子文件夹'),
                  subtitle: Text(_webDavDir.isEmpty ? 'legado' : _webDavDir),
                  onTap: () => _editWebDavField(
                    title: '子文件夹',
                    currentValue: _webDavDir,
                    hint: 'legado',
                    onSave: (value) {
                      _webDavDir = value.isEmpty ? 'legado' : value;
                      AppConfig.instance.webDavDir = _webDavDir;
                    },
                  ),
                ),

                // 设备名称（对应原项目 XML Line 37-42 EditTextPreference）
                ListTile(
                  title: const Text('设备名称'),
                  subtitle: Text(_webDavDeviceName.isEmpty ? '' : _webDavDeviceName),
                  onTap: () => _editWebDavField(
                    title: '设备名称',
                    currentValue: _webDavDeviceName,
                    hint: '用于备份文件名',
                    onSave: (value) {
                      _webDavDeviceName = value;
                      AppConfig.instance.webDavDeviceName = value;
                    },
                  ),
                ),

                // 同步阅读进度（对应原项目 XML Line 44-51）
                SwitchListTile(
                  title: const Text('同步阅读进度'),
                  subtitle: const Text('进入退出阅读界面时同步阅读进度'),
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
                  subtitle: const Text('重新进入页面（息屏、后台返回等）或者网络变为可用时同步云端进度，同步新进度会询问'),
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
                // 备份路径
                ListTile(
                  title: const Text('备份路径'),
                  subtitle: Text(_backupPath.isEmpty ? '请选择备份路径' : _backupPath),
                  trailing: const Icon(Icons.folder_open),
                  onTap: _selectBackupPath,
                ),

                // 备份（对应原项目 web_dav_backup，同时支持本地和 WebDav）
                ListTile(
                  title: const Text('备份'),
                  subtitle: const Text('本地和 WebDav 一起备份'),
                  trailing: const Icon(Icons.backup),
                  onTap: _manualBackup,
                ),

                // 恢复（对应原项目 web_dav_restore，优先 WebDav 恢复，长按本地恢复）
                ListTile(
                  title: const Text('恢复'),
                  subtitle: const Text('优先从 WebDav 恢复，长按从本地恢复'),
                  trailing: const Icon(Icons.restore),
                  onTap: _webDavRestore,
                  onLongPress: _restoreFromLocal,
                ),

                // 恢复忽略设置
                ListTile(
                  title: const Text('恢复忽略列表'),
                  subtitle: const Text('恢复时忽略一些内容不恢复，方便不同手机配置不同'),
                  trailing: const Icon(Icons.settings),
                  onTap: _showBackupIgnoreDialog,
                ),

                // 导入旧版本备份
                ListTile(
                  title: const Text('导入旧版数据'),
                  subtitle: const Text('选择旧版备份文件夹'),
                  trailing: const Icon(Icons.import_export),
                  onTap: _importOldBackup,
                ),

                const Divider(),

                // 仅保留最新备份（对应原项目 XML Line 101-106）
                SwitchListTile(
                  title: const Text('仅保留最新备份'),
                  subtitle: const Text('本地备份仅保留最新备份文件'),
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
                  subtitle: const Text('打开软件时检查是否有新备份，有新备份时提示是否更新'),
                  value: _autoCheckNewBackup,
                  onChanged: (value) {
                    setState(() {
                      _autoCheckNewBackup = value;
                      AppConfig.instance.autoCheckNewBackup = value;
                    });
                  },
                ),
              ],
    );
  }
}
