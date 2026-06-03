import 'package:flutter/material.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/http_tts.dart'; // HttpTTS
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'http_tts_edit_dialog.dart'; // HttpTtsEditDialog

/// 朗读引擎对话框 - 对应原 Android 项目的 SpeakEngineDialog.kt
class SpeakEngineDialog extends StatefulWidget {
  const SpeakEngineDialog({super.key});

  @override
  State<SpeakEngineDialog> createState() => _SpeakEngineDialogState();
}

class _SpeakEngineDialogState extends State<SpeakEngineDialog> {
  late String _selectedEngine;

  @override
  void initState() {
    super.initState();
    _selectedEngine = AppConfig.instance.ttsEngine;
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor =
        isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: bgColor,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(12)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部标题栏
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Text(
                      '选择朗读引擎',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor, size: 20),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: Icon(
                          _selectedEngine == 'system'
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: _selectedEngine == 'system'
                              ? Theme.of(context).primaryColor
                              : null,
                        ),
                        title: const Text('系统默认'),
                        subtitle: const Text('使用系统 TTS 引擎'),
                        onTap: () =>
                            setState(() => _selectedEngine = 'system'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.http),
                        title: const Text('HTTP TTS'),
                        subtitle: const Text('使用在线 TTS 服务'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          // 打开 HTTP TTS 编辑对话框（底部弹窗可叠加，无需先关闭）
                          final result =
                              await showModalBottomSheet<Map<String, dynamic>>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => const HttpTtsEditDialog(),
                          );

                          if (result != null && mounted) {
                            // 保存 HTTP TTS 配置到数据库（对应原项目 Line 120-125）
                            final httpTTS = HttpTTS.fromJson(result);
                            await appDb.httpTTSDao
                                .insertHttpTTS(tts: httpTTS);

                            setState(() {
                              _selectedEngine = 'http_tts_${httpTTS.id}';
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('取消'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                // 保存引擎选择（对应原项目 Line 152）
                                AppConfig.instance.ttsEngine =
                                    _selectedEngine;
                                final navigator = Navigator.of(context);
                                // 注意：AppConfig 自动保存，无需手动调用 save()
                                if (!mounted) return;
                                navigator.pop(_selectedEngine);
                              },
                              child: const Text('确定'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
