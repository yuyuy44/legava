part of 'backup_config_fragment.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 BackupConfigFragment 中的内联 showDialog/AlertDialog/StatefulBuilder 块，
// 抽成同一 library 的顶层私有函数 (part of)，减少母文件行数。
// 约定：统一命名参数；跨 await 的 context 改用 state.context / state.mounted 以规避
// use_build_context_synchronously；setState 经 state._requestRebuild() 调用；
// TextEditingController 在 finally 中 dispose；StatefulBuilder 的局部状态内置。

/// 显示帮助（对应原项目 showHelp）
Future<void> _showHelpImpl({
  required _BackupConfigFragmentState state,
  required String fileName,
}) async {
  try {
    final mdText = await DefaultAssetBundle.of(
      state.context,
    ).loadString('assets/web/help/md/$fileName.md');
    if (!state.mounted) return;
    unawaited(showDialog(
      context: state.context,
      builder: (context) => AlertDialog(
        title: Text('help'.getString(context)),
        content: SingleChildScrollView(child: Text(mdText)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ));
  } catch (e) {
    // 帮助文件不存在时忽略
  }
}

/// WebDav 恢复失败时弹出对话框，提供本地恢复选项
/// （对应原项目 BackupConfigFragment.kt Line 330-341 的 catch 块 alert）
void _showWebDavRestoreErrorDialogImpl({
  required BuildContext context,
  required _BackupConfigFragmentState state,
  required Object error,
}) {
  unawaited(showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('restore'.getString(context)),
      content: Text(
        AppI18n.tFormat('webdav_error_restore_from_local_arg', [error]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(dialogContext);
            unawaited(state._restoreFromLocal());
          },
          child: Text('confirm'.getString(context)),
        ),
      ],
    ),
  ));
}

/// 编辑单个 WebDav 字段（对应原项目 EditTextPreference）
Future<void> _editWebDavFieldImpl({
  required _BackupConfigFragmentState state,
  required String title,
  required String currentValue,
  required String hint,
  bool obscureText = false,
  required ValueChanged<String> onSave,
}) async {
  final controller = TextEditingController(text: currentValue);
  String? result;
  try {
    result = await showDialog<String>(
      context: state.context,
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
            child: Text('cancel'.getString(state.context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text('confirm'.getString(state.context)),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }

  final value = result;
  if (value != null && state.mounted) {
    onSave(value);
    state._requestRebuild();
    // 保存后重新初始化 WebDav 连接（对应原项目 BackupConfigFragment.kt Line 182-185）
    try {
      await AppWebDav().upConfig();
    } catch (e) {
      if (state.mounted) {
        ScaffoldMessenger.of(state.context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('webdav_config_update_failed_arg', [e]),
            ),
          ),
        );
      }
    }
  }
}

/// 备份忽略设置（对应原项目 Line 246-258）
Future<void> _showBackupIgnoreDialogImpl({required BuildContext context}) async {
  const ignoreKeys = BackupConfig.ignoreKeys;
  final ignoreTitles = BackupConfig.ignoreTitle;
  final checkedItems = List<bool>.generate(
    ignoreKeys.length,
    (index) => BackupConfig.ignoreConfig[ignoreKeys[index]] ?? false,
  );

  await showDialog<List<bool>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('restore_ignore'.getString(context)),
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
                    BackupConfig.ignoreConfig[ignoreKeys[index]] = value ?? false;
                  });
                },
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              // 保存配置（对应原项目 Line 254-256）
              unawaited(BackupConfig.saveIgnoreConfig());
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示本地密码设置对话框（对应原项目 OtherConfigFragment.alertLocalPassword）
Future<void> _showLocalPasswordDialogImpl({
  required BuildContext context,
}) async {
  final controller = TextEditingController();
  try {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('set_local_password'.getString(context)),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'password'),
          obscureText: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              final password = controller.text.trim();
              // 写 LocalConfig.password——备份加密（BackupAES）读的就是这个存储。
              // 曾误写 AppConfig.localPassword（prefs），导致在此设置的密码
              // 对备份加解密毫无影响，且系统里存在两套互不同步的本地密码。
              LocalConfig.password = password.isEmpty ? null : password;
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 备份内容多选（对应上游 BackupConfigFragment.backupContent）
///
/// 与「恢复忽略」共用 BackupConfig.ignoreConfig，但只操作 contentKeys，
/// 两组键互不重叠。用本地副本保存勾选状态：点取消不写配置，
/// 只有确认才落盘（恢复忽略对话框没有这个保护）。
Future<void> _showBackupContentDialogImpl({
  required BuildContext context,
}) async {
  const keys = BackupConfig.contentKeys;
  final titles = BackupConfig.contentTitle;
  final checked = List<bool>.generate(
    keys.length,
    (index) => BackupConfig.contentIsEnabled(keys[index]),
  );

  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('backup_content'.getString(context)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              keys.length,
              (index) => CheckboxListTile(
                title: Text(titles[index]),
                value: checked[index],
                onChanged: (value) => setState(() {
                  checked[index] = value ?? true;
                }),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              for (var i = 0; i < keys.length; i++) {
                BackupConfig.ignoreConfig[keys[i]] = checked[i];
              }
              unawaited(BackupConfig.saveIgnoreConfig());
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}
