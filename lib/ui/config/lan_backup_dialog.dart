/// 局域网备份的发送与接收界面
///
/// 对应原项目: ui/config/BackupConfigFragment.kt Line 348-495
/// （lanBackupTransfer / confirmLanBackupSend / sendLanBackup /
///  showLanBackupQr / confirmLanBackupReceive / receiveLanBackup）
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/storage/backup.dart'; // Backup
import 'package:legava/helpers/storage/lan_backup_descriptor.dart'; // LanBackupDescriptor
import 'package:legava/helpers/storage/lan_backup_session.dart'; // LanBackupTransfer
import 'package:legava/helpers/storage/restore.dart'; // Restore
import 'package:legava/ui/qrcode/qrcode_fragment.dart'; // QrCodeFragment
import 'package:legava/ui/qrcode/scan_result_callback.dart'; // ScanResultCallback
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/utils/convert_extensions.dart'; // ConvertUtils
import 'package:legava/utils/system_utils.dart'; // SystemUtils

/// 局域网备份的操作入口
class LanBackupFlow {
  const LanBackupFlow._();

  /// 选择「发送 / 接收」（对应原项目 lanBackupTransfer Line 348-361）
  static Future<void> choose(BuildContext context) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.upload),
              title: Text(AppI18n.t('lan_backup_send')),
              onTap: () => Navigator.of(ctx).pop(0),
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: Text(AppI18n.t('lan_backup_receive')),
              onTap: () => Navigator.of(ctx).pop(1),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 0) {
      await send(context);
    } else {
      await receive(context);
    }
  }

  /// 发送备份（对应原项目 sendLanBackup Line 373-408）
  static Future<void> send(BuildContext context) async {
    final confirmed = await _confirm(
      context,
      title: AppI18n.t('lan_backup_send'),
      message: AppI18n.t('lan_backup_send_confirm'),
    );
    if (confirmed != true) return;

    LanBackupSession? session;
    try {
      final zip = await Backup.backupForLanTransfer();
      final savedName = AppConfig.instance.webDavDeviceName;
      session = await LanBackupTransfer.prepare(
        backupFilePath: zip,
        deviceName: savedName.isNotEmpty ? savedName : SystemUtils.platformName,
        freeSpaceOf: LanBackupTransfer.freeSpaceOf,
      );
    } catch (e) {
      AppLog().put('局域网备份发送失败\n$e', error: e);
      if (context.mounted) _toast(context, '$e');
      return;
    }

    // 页面已销毁时不能展示二维码，必须在这里关掉会话，否则服务与临时目录泄漏
    if (!context.mounted) {
      await session.close();
      return;
    }
    await LanBackupSendDialog.show(context, session);
  }

  /// 接收备份（对应原项目 receiveLanBackup Line 463-495）
  static Future<void> receive(BuildContext context) async {
    final qrText = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const _ScanPage()),
    );
    if (qrText == null || qrText.isEmpty || !context.mounted) return;

    LanBackupDescriptor descriptor;
    try {
      descriptor = LanBackupDescriptor.decode(qrText);
    } on FormatException catch (e) {
      _toast(context, e.message);
      return;
    }

    final device = descriptor.deviceName.isNotEmpty
        ? descriptor.deviceName
        : descriptor.hosts.first;
    final confirmed = await _confirm(
      context,
      title: AppI18n.t('lan_backup_receive'),
      message: I18nFmt.lanBackupReceiveConfirm(ConvertUtils.formatFileSize(descriptor.size),
        device,),
    );
    if (confirmed != true) return;

    Directory? receivedDir;
    try {
      final support = await getApplicationSupportDirectory();
      final received = await LanBackupTransfer.receive(
        qrText: qrText,
        cacheDirectory: support.path,
        freeSpaceOf: LanBackupTransfer.freeSpaceOf,
      );
      receivedDir = File(received.file).parent;

      // 恢复前先备份当前设备（对应原项目 backupBeforeLanRestoreLocked）
      // 上游显式 uploadWebDav=false 并从 contentKeys 剔除 cookie/源缓存：
      // 这是恢复前的本地保护性快照，不应覆盖云端备份或把登录态推上云。
      // 本端 lanTransfer 正好具备「不上传 WebDAV + 不写 Cookie/源缓存」语义。
      await Backup.backupLocked(lanTransfer: true);
      await Restore.restore(backupFile: received.file, lanTransfer: true);
      if (context.mounted) _toast(context, AppI18n.t('restore_success'));
    } catch (e) {
      AppLog().put('局域网备份接收失败\n$e', error: e);
      if (context.mounted) _toast(context, '$e');
    } finally {
      // 与上游一致：无论成败都清掉接收目录，不留解密后的 zip
      if (receivedDir != null && await receivedDir.exists()) {
        await receivedDir.delete(recursive: true);
      }
    }
  }

  static Future<bool?> _confirm(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppI18n.t('ok')),
          ),
        ],
      ),
    );
  }

  static void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

/// 发送端二维码对话框（对应原项目 showLanBackupQr Line 410-443）
///
/// 会话到期自动关闭；关闭（无论何种方式）即结束会话。
class LanBackupSendDialog extends StatefulWidget {
  const LanBackupSendDialog({super.key, required this.session});

  final LanBackupSession session;

  static Future<void> show(BuildContext context, LanBackupSession session) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => LanBackupSendDialog(session: session),
    );
  }

  @override
  State<LanBackupSendDialog> createState() => _LanBackupSendDialogState();
}

class _LanBackupSendDialogState extends State<LanBackupSendDialog> {
  Timer? _expireTimer;

  @override
  void initState() {
    super.initState();
    final remain =
        widget.session.descriptor.expiresAt -
        DateTime.now().millisecondsSinceEpoch;
    // 到期即关闭：过期会话留着也没用，且描述里的时间戳已失效
    _expireTimer = Timer(Duration(milliseconds: remain < 0 ? 0 : remain), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _expireTimer?.cancel();
    // 关闭即结束会话：停服务并删除临时目录
    unawaited(widget.session.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final descriptor = widget.session.descriptor;
    return AlertDialog(
      title: Text(AppI18n.t('lan_backup_send')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 240,
            height: 240,
            child: PrettyQrView.data(data: widget.session.qrText),
          ),
          const SizedBox(height: 12),
          Text(
            descriptor.deviceName.isNotEmpty
                ? descriptor.deviceName
                : descriptor.hosts.first,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          // 上游 lan_backup_waiting：提示会话有效期，避免用户误以为二维码常驻
          Text(
            AppI18n.t('lan_backup_waiting'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppI18n.t('cancel')),
        ),
      ],
    );
  }
}

/// 扫码页（对应原项目 lanBackupQr.launch()）
class _ScanPage extends StatelessWidget {
  const _ScanPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppI18n.t('lan_backup_receive'))),
      body: QrCodeFragment(
        callback: _ScanSink((value) {
          if (value != null && context.mounted) {
            Navigator.of(context).pop(value);
          }
        }),
      ),
    );
  }
}

/// 把扫码结果接到 Navigator.pop 上
class _ScanSink implements ScanResultCallback {
  const _ScanSink(this.onResult);

  final void Function(String?) onResult;

  @override
  void onScanResultCallback(String? result) => onResult(result);
}
