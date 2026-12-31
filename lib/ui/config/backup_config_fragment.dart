/// 备份设置页面 - 对应原 Android 项目的 BackupConfigFragment.kt
library;

import '../../helpers/storage/backup_json.dart';
import 'restore_content_dialog.dart';

import 'package:legava/generated/i18n_keys.dart';

import 'config_tag.dart';
import 'settings_anchor_list.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/storage/backup.dart';
import 'package:legava/helpers/storage/restore.dart';
import 'package:legava/helpers/storage/backup_config.dart';
import 'package:legava/helpers/app_webdav.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/local_config.dart';
import 'package:legava/helpers/storage/import_old_data.dart';
import 'package:legava/ui/config/lan_backup_dialog.dart'; // LanBackupFlow
import 'package:legava/utils/app_i18n.dart';
import 'package:file_drop/file_selector.dart';
import 'package:legava/ui/file/internal_directory_picker.dart';

import 'dart:io';

import 'package:legava/utils/app_toast.dart';

part 'backup_config_fragment_parts.dart';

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
  String _webDavDir = 'legava';
  String _webDavDeviceName = '';

  /// WebDav 备份保留份数（对应上游 webDavBackupKeepCount）
  int _backupKeepCount = 3;

  /// 导入书籍后自动上传（对应上游 webDavBookAutoUpload）
  bool _bookAutoUpload = false;

  /// 恢复缺失的本地书（对应上游 webDavBookAutoRestore，默认关闭）
  bool _bookAutoRestore = false;

  // 同步设置
  bool _syncBookProgress = true;
  bool _syncBookProgressPlus = false;

  // 备份设置
  bool _onlyLatestBackup = true;
  bool _autoCheckNewBackup = true;

  /// 自动备份（对应上游 AppConfig.autoBackup，默认关）
  bool _autoBackup = false;

  /// 自动备份间隔天数（对应上游 AppConfig.autoBackupIntervalDays）
  int _autoBackupIntervalDays = 1;

  /// 自动备份同时上传 WebDAV（对应上游 AppConfig.autoBackupWebDav）
  bool _autoBackupWebDav = true;

  /// 备份范围：'local' 仅本地，'local_webdav' 本地+WebDav
  String _backupScope = 'local_webdav';

  /// 本地密码（对应原项目 AppConfig.localPassword，用于备份加密）
  String _localPassword = '';

  @override
  void initState() {
    super.initState();
    unawaited(_loadConfig());
    // 【有意偏离上游】原项目 BackupConfigFragment.kt Line 149-151 会在首次
    // 进入时自动弹 webDavHelp；本端按产品要求**删除所有界面的首次进入弹窗**，
    // 改为下方 WebDav 分组末尾的「帮助」项手动打开。审查对齐时勿当作遗漏。
  }

  /// 显示帮助（对应原项目 showHelp）
  Future<void> _showHelp(String fileName) =>
      _showHelpImpl(state: this, fileName: fileName);

  /// 加载配置
  Future<void> _loadConfig() async {
    setState(() {
      _backupPath = AppConfig.instance.backupPath ?? '';

      // WebDav 配置
      _webDavUrl = AppConfig.instance.webDavUrl ?? '';
      _webDavAccount = AppConfig.instance.webDavAccount ?? '';
      _webDavPassword = AppConfig.instance.webDavPassword ?? '';
      _webDavDir = AppConfig.instance.webDavDir ?? 'legava';
      _webDavDeviceName = AppConfig.instance.webDavDeviceName;
      _backupKeepCount = AppConfig.instance.webDavBackupKeepCount;
      _bookAutoUpload = AppConfig.instance.webDavBookAutoUpload;
      _bookAutoRestore = AppConfig.instance.webDavBookAutoRestore;

      // 同步设置
      _syncBookProgress = AppConfig.instance.syncBookProgress;
      _syncBookProgressPlus = AppConfig.instance.syncBookProgressPlus;

      // 备份设置
      _onlyLatestBackup = AppConfig.instance.onlyLatestBackup;
      _autoCheckNewBackup = AppConfig.instance.autoCheckNewBackup;

      // 自动备份（对应上游 BackupConfigFragment 的 autoBackup 项）
      _autoBackup = AppConfig.instance.autoBackup;
      _autoBackupIntervalDays = AppConfig.instance.autoBackupIntervalDays;
      _autoBackupWebDav = AppConfig.instance.autoBackupWebDav;
      _backupScope = AppConfig.instance.backupScope;
      // 本地密码读 LocalConfig.password（备份加密 BackupAES 同一存储；
      // 曾误读 AppConfig.localPassword，导致副标题与实际密码不符）
      _localPassword = LocalConfig.password ?? '';
    });
  }

  /// 调整自动备份间隔天数（1..30）
  void _changeAutoBackupInterval(int days) {
    setState(() {
      _autoBackupIntervalDays = days.clamp(1, 30);
      AppConfig.instance.autoBackupIntervalDays = _autoBackupIntervalDays;
    });
  }

  /// 选择备份路径
  Future<void> _selectBackupPath() async {
    final result = await pickDirectory(context);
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
        AppToast.showMessage(AppI18n.t('local_backup_success'));
      }

      // 2. 尝试 WebDav 备份（对应原项目 Backup.backup 中的 AppWebDav.backUpWebDav）
      //
      // 备份范围（对应上游 AppConfig.backupScope）：'local' 仅本地，
      // 不上传 WebDAV；'local_webdav' 本地 + WebDAV。
      if (AppConfig.instance.backupScope == 'local') {
        if (mounted) {
          AppToast.showMessage(AppI18n.t('local_backup_only_scope'));
        }
      } else {
        try {
          await AppWebDav().backup();
          if (mounted) {
            AppToast.showMessage(AppI18n.t('webdav_backup_success'));
          }
        } catch (e) {
          // WebDav 备份失败不影响本地备份（对应原项目 try-catch 包裹）
          if (mounted) {
            AppToast.showMessage(I18nFmt.webdavBackupFailedArg(e));
          }
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.backupFailedArg(e));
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
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('no_webdav_backup'))));
        return;
      }

      // 坚果云文件数量限制提示（对应原项目 BackupConfigFragment.kt Line 349-351）
      if (AppWebDav().isJianGuoYun && names.length > 700) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppI18n.t('jianguoyun_limit_tip')),
            duration: const Duration(seconds: 5),
          ),
        );
      }

      // 显示选择对话框
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('select_restore_file'.getString(context)),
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
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('restore_success'))));
        }
      }
    } catch (e) {
      if (mounted) {
        // WebDav 恢复失败时弹出对话框提示，提供本地恢复选项（对应原项目 BackupConfigFragment.kt Line 330-341）
        // 原项目: alert { setTitle(R.string.restore); setMessage(...); okButton { restoreFromLocal() }; cancelButton() }
        // okButton 文案 = android.R.string.ok = "确认"
        _showWebDavRestoreErrorDialogImpl(
          context: context,
          state: this,
          error: e,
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

  /// 从本地恢复（支持 zip 备份包与单份备份文件）
  Future<void> _restoreFromLocal() async {
    const typeGroup = XTypeGroup(
      label: 'Backup files',
      extensions: ['zip', 'json', 'xml'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null || !mounted) return;
    final isZip = file.path.toLowerCase().endsWith('.zip');
    final name = file.path.split(RegExp(r'[\\/]')).last;
    if (!isZip && !isBackupFileName(name)) {
      AppToast.showMessage(AppI18n.t('wrong_format'));
      return;
    }
    final selected = isZip
        ? await showRestoreContentSelectionDialog(context)
        : null;
    if (!mounted || (isZip && selected == null)) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await Restore.restore(
        backupFile: file.path,
        selectedContentKeys: selected,
      );

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('restore_success'))));
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.restoreFailedArg(e));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 导入旧版本备份（对应原项目 Line 103-107）
  Future<void> _importOldBackup() async {
    const typeGroup = XTypeGroup(label: 'JSON files', extensions: ['json']);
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
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('import_success'))));
        }
      } catch (e) {
        if (mounted) {
          AppToast.showMessage(I18nFmt.importFailedArg(e));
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
  }) => _editWebDavFieldImpl(
    state: this,
    title: title,
    currentValue: currentValue,
    hint: hint,
    obscureText: obscureText,
    onSave: onSave,
  );

  /// 备份忽略设置（对应原项目 Line 246-258）
  Future<void> _showBackupIgnoreDialog() =>
      _showBackupIgnoreDialogImpl(context: context);

  /// 备份内容（对应上游 backupContent 多选）
  Future<void> _showBackupContentDialog() =>
      _showBackupContentDialogImpl(context: context);

  /// 供分片文件在回调中触发重建（避免在 part 中直接调用受保护的 setState）
  void _requestRebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : SettingsAnchorList(
            configTag: ConfigTag.backupConfig,
            children: [
              // ==================== WebDav 设置区域（对应原项目 XML Line 5-63）====================
              // WebDav URL（对应原项目 XML Line 12-16 EditTextPreference）
              ListTile(
                title: Text('web_dav_url'.getString(context)),
                subtitle: Text(
                  _webDavUrl.isEmpty
                      ? 'web_dav_url_s'.getString(context)
                      : _webDavUrl,
                ),
                onTap: () => _editWebDavField(
                  title: 'web_dav_url'.getString(context),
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
                title: Text('web_dav_account'.getString(context)),
                subtitle: Text(
                  _webDavAccount.isEmpty
                      ? 'web_dav_account_s'.getString(context)
                      : _webDavAccount,
                ),
                onTap: () => _editWebDavField(
                  title: 'web_dav_account'.getString(context),
                  currentValue: _webDavAccount,
                  hint: 'please_input_account'.getString(context),
                  onSave: (value) {
                    _webDavAccount = value;
                    AppConfig.instance.webDavAccount = value;
                  },
                ),
              ),

              // WebDav 密码（对应原项目 XML Line 24-28 EditTextPreference）
              ListTile(
                title: Text('web_dav_pw'.getString(context)),
                subtitle: Text(
                  _webDavPassword.isEmpty
                      ? 'web_dav_pw_s'.getString(context)
                      : '*' * _webDavPassword.length,
                ),
                onTap: () => _editWebDavField(
                  title: 'web_dav_pw'.getString(context),
                  currentValue: _webDavPassword,
                  hint: 'please_input_password'.getString(context),
                  obscureText: true,
                  onSave: (value) {
                    _webDavPassword = value;
                    AppConfig.instance.webDavPassword = value;
                  },
                ),
              ),

              // WebDav 子目录（对应原项目 XML Line 30-35 EditTextPreference）
              ListTile(
                title: Text('sub_dir'.getString(context)),
                subtitle: Text(_webDavDir.isEmpty ? 'legava' : _webDavDir),
                onTap: () => _editWebDavField(
                  title: 'sub_dir'.getString(context),
                  currentValue: _webDavDir,
                  hint: 'legava',
                  onSave: (value) {
                    _webDavDir = value.isEmpty ? 'legava' : value;
                    AppConfig.instance.webDavDir = _webDavDir;
                  },
                ),
              ),

              // 设备名称（对应原项目 XML Line 37-42 EditTextPreference）
              ListTile(
                title: Text('webdav_device_name'.getString(context)),
                subtitle: Text(
                  _webDavDeviceName.isEmpty ? '' : _webDavDeviceName,
                ),
                onTap: () => _editWebDavField(
                  title: 'webdav_device_name'.getString(context),
                  currentValue: _webDavDeviceName,
                  hint: 'for_backup_file_name'.getString(context),
                  onSave: (value) {
                    _webDavDeviceName = value;
                    AppConfig.instance.webDavDeviceName = value;
                  },
                ),
              ),

              // 备份保留数量（对应上游 webDavBackupKeepCount）
              //
              // 备份文件名带日期，每天自动备份会不断累积；上传成功后按这个份数
              // 清理服务器上的旧备份。上游语义：0 表示不清理（默认），1 只留最新。
              // 之前没有把这条写进界面，用户填 0 会被静默改成 1，必须显式说明。
              ListTile(
                title: Text('backup_keep_count'.getString(context)),
                subtitle: Text(
                  '$_backupKeepCount\n'
                  '${'backup_keep_count_summary'.getString(context)}',
                ),
                isThreeLine: true,
                onTap: () => _editWebDavField(
                  title: 'backup_keep_count'.getString(context),
                  currentValue: '$_backupKeepCount',
                  hint: '0',
                  onSave: (value) {
                    final count = int.tryParse(value.trim());
                    if (count == null) return;
                    AppConfig.instance.webDavBackupKeepCount = count;
                    setState(() {
                      _backupKeepCount =
                          AppConfig.instance.webDavBackupKeepCount;
                    });
                  },
                ),
              ),

              // 【有意偏离上游】帮助不再首次自动弹，改为手动入口（见 initState 注释）
              ListTile(
                leading: const Icon(Icons.help_outline),
                title: Text('help'.getString(context)),
                onTap: () => unawaited(_showHelp('webDavHelp')),
              ),

              // 导入后自动上传书籍（对应上游 webDavBookAutoUpload，默认关闭）
              SwitchListTile(
                title: Text('webdav_book_auto_upload'.getString(context)),
                value: _bookAutoUpload,
                onChanged: (value) {
                  setState(() {
                    _bookAutoUpload = value;
                    AppConfig.instance.webDavBookAutoUpload = value;
                  });
                },
              ),

              // 恢复缺失的本地书（对应上游 pref_config_backup.xml Line 62-69）
              SwitchListTile(
                title: Text('webdav_book_auto_restore_t'.getString(context)),
                subtitle: Text('webdav_book_auto_restore_s'.getString(context)),
                value: _bookAutoRestore,
                onChanged: (value) {
                  setState(() {
                    _bookAutoRestore = value;
                    AppConfig.instance.webDavBookAutoRestore = value;
                  });
                },
              ),

              // 同步阅读进度（对应原项目 XML Line 44-51）
              SwitchListTile(
                title: Text('sync_book_progress_t'.getString(context)),
                subtitle: Text('sync_book_progress_s'.getString(context)),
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
                title: Text('sync_book_progress_plus_t'.getString(context)),
                subtitle: Text('sync_book_progress_plus_s'.getString(context)),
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
                title: Text('backup_path'.getString(context)),
                subtitle: Text(
                  _backupPath.isEmpty
                      ? 'select_backup_path'.getString(context)
                      : _backupPath,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.folder_open),
                    IconButton(
                      icon: const Icon(Icons.restore),
                      tooltip: 'restore_default_path'.getString(context),
                      onPressed: _backupPath.isNotEmpty
                          ? () {
                              setState(() {
                                _backupPath = '';
                                AppConfig.instance.backupPath = null;
                              });
                            }
                          : null,
                    ),
                  ],
                ),
                onTap: _selectBackupPath,
              ),

              // 备份（对应原项目 web_dav_backup，同时支持本地和 WebDav）
              ListTile(
                title: Text('backup'.getString(context)),
                subtitle: Text('backup_summary'.getString(context)),
                trailing: const Icon(Icons.backup),
                onTap: _manualBackup,
              ),

              // 恢复（对应原项目 web_dav_restore，优先 WebDav 恢复，长按本地恢复）
              ListTile(
                title: Text('restore'.getString(context)),
                subtitle: Text('restore_summary'.getString(context)),
                trailing: const Icon(Icons.restore),
                onTap: _webDavRestore,
                onLongPress: _restoreFromLocal,
              ),

              // 备份内容（对应上游 pref_config_backup.xml backupContent）
              ListTile(
                key: const ValueKey('backup_content'),
                title: Text('backup_content'.getString(context)),
                subtitle: Text('backup_content_summary'.getString(context)),
                trailing: const Icon(Icons.checklist),
                onTap: _showBackupContentDialog,
              ),

              // 恢复忽略设置
              ListTile(
                title: Text('restore_ignore'.getString(context)),
                subtitle: Text('restore_ignore_summary'.getString(context)),
                trailing: const Icon(Icons.settings),
                onTap: _showBackupIgnoreDialog,
              ),

              // 导入旧版本备份
              ListTile(
                title: Text('menu_import_old_version'.getString(context)),
                subtitle: Text('import_old_summary'.getString(context)),
                trailing: const Icon(Icons.import_export),
                onTap: _importOldBackup,
              ),

              // 局域网传输（对应原项目 lan_backup_transfer，BackupConfigFragment Line 278）
              ListTile(
                title: Text('lan_backup_transfer'.getString(context)),
                trailing: const Icon(Icons.wifi),
                onTap: () => LanBackupFlow.choose(context),
              ),

              const Divider(),

              // 仅保留最新备份（对应原项目 XML Line 101-106）
              SwitchListTile(
                title: Text('only_latest_backup_t'.getString(context)),
                subtitle: Text('only_latest_backup_s'.getString(context)),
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
                title: Text('auto_check_new_backup_t'.getString(context)),
                subtitle: Text('auto_check_new_backup_s'.getString(context)),
                value: _autoCheckNewBackup,
                onChanged: (value) {
                  setState(() {
                    _autoCheckNewBackup = value;
                    AppConfig.instance.autoCheckNewBackup = value;
                  });
                },
              ),

              const Divider(),

              // 自动备份（对应上游 AppConfig.autoBackup）
              SwitchListTile(
                title: Text('auto_backup_t'.getString(context)),
                subtitle: Text('auto_backup_s'.getString(context)),
                value: _autoBackup,
                onChanged: (value) {
                  setState(() {
                    _autoBackup = value;
                    AppConfig.instance.autoBackup = value;
                  });
                },
              ),

              // 自动备份间隔天数（对应上游 AppConfig.autoBackupIntervalDays）
              ListTile(
                title: Text('auto_backup_interval_t'.getString(context)),
                subtitle: Text('auto_backup_interval_s'.getString(context)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: _autoBackupIntervalDays > 1
                          ? () => _changeAutoBackupInterval(
                              _autoBackupIntervalDays - 1,
                            )
                          : null,
                    ),
                    Text('$_autoBackupIntervalDays'),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: _autoBackupIntervalDays < 30
                          ? () => _changeAutoBackupInterval(
                              _autoBackupIntervalDays + 1,
                            )
                          : null,
                    ),
                  ],
                ),
              ),

              // 自动备份同时上传 WebDAV（对应上游 AppConfig.autoBackupWebDav）
              SwitchListTile(
                title: Text('auto_backup_webdav_t'.getString(context)),
                subtitle: Text('auto_backup_webdav_s'.getString(context)),
                value: _autoBackupWebDav,
                onChanged: (value) {
                  setState(() {
                    _autoBackupWebDav = value;
                    AppConfig.instance.autoBackupWebDav = value;
                  });
                },
              ),
              // 本地密码（对应原项目 OtherConfigFragment.alertLocalPassword，
              // 存储为 LocalConfig.password——备份加密 BackupAES 读同一存储）
              ListTile(
                title: Text('set_local_password'.getString(context)),
                subtitle: Text(
                  _localPassword.isEmpty
                      ? 'set_local_password_summary'.getString(context)
                      : 'local_password_set'.getString(context),
                ),
                trailing: const Icon(Icons.lock),
                onTap: () => _showLocalPasswordDialog(),
              ),
              // 备份范围：仅本地 / 本地+WebDav（对应上游 AppConfig.backupScope）
              ListTile(
                title: Text('backup_scope'.getString(context)),
                subtitle: Text(
                  _backupScope == 'local_webdav'
                      ? 'backup_scope_local_webdav'.getString(context)
                      : 'backup_scope_local'.getString(context),
                ),
                trailing: const Icon(Icons.trip_origin),
                onTap: () {
                  setState(() {
                    _backupScope = _backupScope == 'local_webdav'
                        ? 'local'
                        : 'local_webdav';
                    AppConfig.instance.backupScope = _backupScope;
                  });
                },
              ),
            ],
          );
  }

  /// 显示本地密码设置对话框（对应原项目 OtherConfigFragment.alertLocalPassword）
  ///
  /// 关闭后重新读取 [LocalConfig.password] 刷新副标题
  /// （此前只写 prefs 不刷新，"已设置"状态不更新）。
  Future<void> _showLocalPasswordDialog() async {
    await _showLocalPasswordDialogImpl(context: context);
    if (!mounted) return;
    setState(() {
      _localPassword = LocalConfig.password ?? '';
    });
  }
}
