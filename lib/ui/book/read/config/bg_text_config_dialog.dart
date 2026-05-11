import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 背景文本配置对话框 - 对应原 Android 项目的 BgTextConfigDialog.kt
class BgTextConfigDialog extends StatefulWidget {
  const BgTextConfigDialog({super.key});

  @override
  State<BgTextConfigDialog> createState() => _BgTextConfigDialogState();
}

class _BgTextConfigDialogState extends State<BgTextConfigDialog> {
  late int _bgColorInt;
  late int _textColorInt;

  @override
  void initState() {
    super.initState();
    _bgColorInt = ReadBookConfig.instance.backgroundColor;
    _textColorInt = ReadBookConfig.instance.textColor;
  }

  Color get _bgColor => Color(_bgColorInt);
  Color get _textColor => Color(_textColorInt);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('背景与文本配置'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 背景颜色选择
          ListTile(
            leading: Container(width: 40, height: 40, color: _bgColor),
            title: const Text('背景颜色'),
            trailing: IconButton(
              icon: const Icon(Icons.color_lens),
              onPressed: () async {
                final color = await _showColorPicker('选择背景颜色', _bgColor);
                if (color != null && mounted) {
                  setState(() => _bgColorInt = color.toARGB32());
                }
              },
            ),
          ),
          // 文本颜色选择
          ListTile(
            leading: Container(width: 40, height: 40, color: _textColor),
            title: const Text('文本颜色'),
            trailing: IconButton(
              icon: const Icon(Icons.color_lens),
              onPressed: () async {
                final color = await _showColorPicker('选择文本颜色', _textColor);
                if (color != null && mounted) {
                  setState(() => _textColorInt = color.toARGB32());
                }
              },
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            // 保存配置（对应原项目 Line 125）
            ReadBookConfig.instance.backgroundColor = _bgColorInt;
            ReadBookConfig.instance.textColor = _textColorInt;
            final navigator = Navigator.of(context);
            ReadBookConfig.instance.save().then((_) {
              if (!mounted) return;
              navigator.pop();
            });
          },
          child: const Text('确定'),
        ),
      ],
    );
  }

  /// 显示颜色选择器
  Future<Color?> _showColorPicker(String title, Color initialColor) async {
    return showDialog<Color>(
      context: context,
      builder: (context) {
        Color selectedColor = initialColor;
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 预设颜色网格
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    [
                      Colors.white,
                      Colors.black,
                      const Color(0xFFF5F5DC), // 米黄色
                      const Color(0xFFE8DCC4), // 浅棕色
                      const Color(0xFFC7EDCC), // 绿色
                      const Color(0xFFD4E6F1), // 蓝色
                      const Color(0xFFFFF9C4), // 黄色
                      const Color(0xFFFCE4EC), // 粉色
                    ].map((color) {
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(context, color);
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: color,
                            border: Border.all(
                              color: selectedColor == color
                                  ? Theme.of(context).primaryColor
                                  : Colors.grey,
                              width: selectedColor == color ? 3 : 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 16),
              // 自定义颜色预览
              Row(
                children: [
                  const Text('当前颜色: '),
                  Container(width: 40, height: 40, color: selectedColor),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, selectedColor),
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }
}
