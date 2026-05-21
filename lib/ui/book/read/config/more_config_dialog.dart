import 'package:flutter/material.dart';
import 'read_style_dialog.dart'; // ReadStyleDialog
import 'padding_config_dialog.dart'; // PaddingConfigDialog
import 'tip_config_dialog.dart'; // TipConfigDialog
import 'bg_text_config_dialog.dart'; // BgTextConfigDialog
import 'click_action_config_dialog.dart'; // ClickActionConfigDialog
import 'page_key_dialog.dart'; // PageKeyDialog
import 'auto_read_dialog.dart'; // AutoReadDialog
import 'read_aloud_dialog.dart'; // ReadAloudDialog
import 'speak_engine_dialog.dart'; // SpeakEngineDialog

/// 更多配置对话框 - 对应原 Android 项目的 MoreConfigDialog.kt
class MoreConfigDialog extends StatelessWidget {
  final ReadAloudDialogCallBack? readAloudCallBack;
  final AutoReadDialogCallBack? autoReadCallBack;
  final VoidCallback? onAutoPageStart;

  const MoreConfigDialog({
    super.key,
    this.readAloudCallBack,
    this.autoReadCallBack,
    this.onAutoPageStart,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('更多配置'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.text_fields),
              title: const Text('阅读样式'),
              subtitle: const Text('字体、字号、行距、段落间距'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const ReadStyleDialog(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.padding),
              title: const Text('边距配置'),
              subtitle: const Text('上下左右页边距'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const PaddingConfigDialog(),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('提示信息'),
              subtitle: const Text('显示章节名、时间等'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const TipConfigDialog(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.palette),
              title: const Text('背景与文本'),
              subtitle: const Text('背景颜色、文本颜色'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const BgTextConfigDialog(),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.touch_app),
              title: const Text('点击区域'),
              subtitle: const Text('9宫格点击动作配置'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const ClickActionConfigDialog(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.keyboard),
              title: const Text('翻页按键'),
              subtitle: const Text('音量键、返回键配置'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const PageKeyDialog(),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text('自动滚动'),
              subtitle: const Text('定时自动翻页'),
              onTap: () {
                Navigator.pop(context);
                onAutoPageStart?.call();
                showDialog(
                  context: context,
                  builder: (context) => AutoReadDialog(callBack: autoReadCallBack),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.volume_up),
              title: const Text('朗读控制'),
              subtitle: const Text('开始/暂停朗读'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => ReadAloudDialog(
                    callBack: readAloudCallBack,
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_voice),
              title: const Text('朗读引擎'),
              subtitle: const Text('TTS引擎选择与配置'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const SpeakEngineDialog(),
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
