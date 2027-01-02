part of 'main_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

// ===================== 剪贴板导入确认弹窗 =====================
// 从 _MainActivityState._checkClipboardForImport 抽出的确认对话框（检测到网址是否读取）。
Future<bool?> _confirmClipboardImportImpl(BuildContext context, String url) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('import_prompt'.getString(context)),
      content: Text(I18nFmt.clipboardImportUrlPromptArg(url)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('confirm'.getString(context)),
        ),
      ],
    ),
  );
}

// ===================== 读取网址加载弹窗 =====================
// 从 _MainActivityState._checkClipboardForImport 抽出的加载中对话框（非阻塞）。
void _showReadingLoadingDialogImpl(BuildContext context) {
  unawaited(
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Text(AppI18n.t('reading')),
            ],
          ),
        ),
      ),
    ),
  );
}

// ===================== 剪贴板导入消息框 =====================
// 从 _MainActivityState._showClipboardImportMessage 抽出的提示对话框。
void _showClipboardImportMessageImpl({
  required BuildContext context,
  required String message,
  required _MainActivityState state,
}) {
  if (!state.mounted) return;
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('dialog_title'.getString(context)),
        content: AppToast.constrainedMessage(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

// ===================== 通用导入对话框 =====================
// 从 _MainActivityState._showImportDialogByType 抽出的对话框展示（按类型构建的 dialog）。
Future<void> _showImportDialogImpl(BuildContext context, Widget dialog) =>
    showDialog<void>(context: context, builder: (context) => dialog);

// ===================== 阅读配置导入成功弹窗 =====================
// 从 _MainActivityState._importReadConfigFromClipboard 抽出的成功提示对话框。
void _showImportSuccessDialogImpl(BuildContext context) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('success'.getString(context)),
        content: Text(AppI18n.t('import_layout_success')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

// ===================== 启动公告弹窗 =====================
// 【】此处有「首次帮助」与「更新日志」两个本地资产弹窗；
// 本端按产品要求只保留这一个 Markdown 弹窗框架，内容由网络地址下发
// （见 _MainActivityState._showStartupMessageIfAny）。
Future<void> _showUpdateLogDialogImpl(BuildContext context, String logText) =>
    showDialog<void>(
      context: context,
      builder: (context) => TextDialog(
        title: 'update_log'.getString(context),
        content: logText,
        mode: TextDialogMode.md,
      ),
    );

// ===================== 设置本地密码弹窗 =====================
// 从 _MainActivityState._setLocalPassword 抽出的密码设置对话框。
// 可变控制器 passwordController 内置于本函数，dispose 由 finally 保证。
Future<void> _setLocalPasswordImpl({
  required BuildContext context,
  required _MainActivityState state,
}) async {
  if (LocalConfig.password != null) return;
  if (!state.mounted) return;

  final passwordController = TextEditingController();
  try {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text('set_local_password'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('set_local_password_summary'.getString(context)),
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'password',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                LocalConfig.password = '';
                Navigator.of(context).pop();
              },
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                LocalConfig.password = passwordController.text;
                Navigator.of(context).pop();
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  } finally {
    passwordController.dispose();
  }
}

// ===================== 隐私协议弹窗 =====================
// 从 _MainActivityState._privacyPolicy 抽出的隐私协议对话框（必须同意才继续）。
// 通过 state 访问 mounted；拒绝时退出应用（SystemNavigator.pop）。
Future<bool> _privacyPolicyImpl({
  required BuildContext context,
  required _MainActivityState state,
}) async {
  if (LocalConfig.privacyPolicyOk) return true;

  String privacyPolicyText;
  try {
    privacyPolicyText = await rootBundle.loadString(
      'assets/docs/privacyPolicy.md',
    );
  } catch (e) {
    // 如果加载失败，使用默认文本
    privacyPolicyText = AppI18n.t('privacy_policy_default');
  }

  if (!state.mounted) return false;

  final result = await showDialog<bool>(
    context: state.context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text('privacy_policy'.getString(context)),
        content: SizedBox(
          width: MediaQuery.of(context).size.width * 0.8,
          height: 400,
          child: SingleChildScrollView(
            child: MarkdownBody(
              data: privacyPolicyText,
              selectable: true,
              styleSheet: monospaceMarkdownStyleSheet(Theme.of(context)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('refuse'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('agree'.getString(context)),
          ),
        ],
      ),
    ),
  );

  if (result == true) {
    LocalConfig.privacyPolicyOk = true;
    return true;
  } else {
    // 拒绝隐私协议，退出应用（finish()）
    unawaited(SystemNavigator.pop());
    return false;
  }
}

// ===================== 崩溃日志提示弹窗 =====================
// 从 _MainActivityState._notifyAppCrash 抽出的崩溃日志提示（yes 内嵌 AppLogDialog）。
Future<void> _notifyAppCrashImpl({
  required BuildContext context,
  required _MainActivityState state,
}) async {
  // 对齐MainActivity.notifyAppCrash：debug 构建不弹
  // （`if (!LocalConfig.appCrash || BuildConfig.DEBUG) return`）。
  // 需要看崩溃文件时走「关于 → 崩溃日志」。
  if (!LocalConfig.appCrash || kDebugMode) return;
  LocalConfig.appCrash = false;
  final hasLogs = await CrashHandler.hasCrashLogs();
  if (!state.mounted || !hasLogs) return;
  final dialogContext = state.context;
  if (!dialogContext.mounted) return;
  unawaited(
    showDialog(
      context: dialogContext,
      builder: (context) => AlertDialog(
        title: Text('draw'.getString(context)),
        content: Text('crash_open_log_prompt'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('no'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              // 必须打开崩溃**文件**查看器（对应CrashLogsDialog）：
              // 之前打开的是 AppLogDialog —— 那是内存里的运行日志，
              // 重启后必然是空的，用户会看到「弹窗说有崩溃但日志为空」。
              if (state.mounted) {
                unawaited(
                  showDialog(
                    context: state.context,
                    builder: (_) => const CrashLogsDialog(),
                  ),
                );
              }
            },
            child: Text('yes'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

// ===================== WebDav 备份恢复确认弹窗 =====================
// 从 _MainActivityState._backupSync 抽出的恢复确认对话框（restore 提示）。
// onPressed 通过 state 访问 ref/mainViewModelProvider。
void _showBackupRestoreDialogImpl(
  BuildContext context,
  Map<String, dynamic> lastBackupFile,
  _MainActivityState state,
) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('restore'.getString(context)),
        content: Text('webdav_after_local_restore_confirm'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              final name = lastBackupFile['name'] as String? ?? '';
              unawaited(
                state.ref
                    .read(mainViewModelProvider.notifier)
                    .restoreWebDav(name),
              );
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}
