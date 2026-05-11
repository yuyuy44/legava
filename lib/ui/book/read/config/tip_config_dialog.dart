import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_tip_config.dart'; // ReadTipConfig
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 提示配置对话框 - 对应原 Android 项目的 TipConfigDialog.kt
///
/// 提供阅读器顶部/底部提示信息的配置功能
class TipConfigDialog extends StatefulWidget {
  const TipConfigDialog({super.key});

  @override
  State<TipConfigDialog> createState() => _TipConfigDialogState();
}

class _TipConfigDialogState extends State<TipConfigDialog> {
  late int _headerMode;
  late int _footerMode;
  late int _tipHeaderLeft;
  late int _tipHeaderMiddle;
  late int _tipHeaderRight;
  late int _tipFooterLeft;
  late int _tipFooterMiddle;
  late int _tipFooterRight;

  @override
  void initState() {
    super.initState();
    _headerMode = ReadTipConfig.headerMode;
    _footerMode = ReadTipConfig.footerMode;
    _tipHeaderLeft = ReadTipConfig.tipHeaderLeft;
    _tipHeaderMiddle = ReadTipConfig.tipHeaderMiddle;
    _tipHeaderRight = ReadTipConfig.tipHeaderRight;
    _tipFooterLeft = ReadTipConfig.tipFooterLeft;
    _tipFooterMiddle = ReadTipConfig.tipFooterMiddle;
    _tipFooterRight = ReadTipConfig.tipFooterRight;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('提示配置'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildSection(
                '顶部显示模式',
                _headerMode,
                ReadTipConfig.getHeaderModes(),
                (value) {
                  setState(() => _headerMode = value);
                  ReadTipConfig.headerMode = value;
                },
              ),
              const Divider(),
              _buildTipSelector('顶部左侧', _tipHeaderLeft, (value) {
                setState(() => _tipHeaderLeft = value);
                ReadTipConfig.tipHeaderLeft = value;
              }),
              _buildTipSelector('顶部中间', _tipHeaderMiddle, (value) {
                setState(() => _tipHeaderMiddle = value);
                ReadTipConfig.tipHeaderMiddle = value;
              }),
              _buildTipSelector('顶部右侧', _tipHeaderRight, (value) {
                setState(() => _tipHeaderRight = value);
                ReadTipConfig.tipHeaderRight = value;
              }),
              const Divider(),
              _buildSection(
                '底部显示模式',
                _footerMode,
                ReadTipConfig.getFooterModes(),
                (value) {
                  setState(() => _footerMode = value);
                  ReadTipConfig.footerMode = value;
                },
              ),
              const Divider(),
              _buildTipSelector('底部左侧', _tipFooterLeft, (value) {
                setState(() => _tipFooterLeft = value);
                ReadTipConfig.tipFooterLeft = value;
              }),
              _buildTipSelector('底部中间', _tipFooterMiddle, (value) {
                setState(() => _tipFooterMiddle = value);
                ReadTipConfig.tipFooterMiddle = value;
              }),
              _buildTipSelector('底部右侧', _tipFooterRight, (value) {
                setState(() => _tipFooterRight = value);
                ReadTipConfig.tipFooterRight = value;
              }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            // 保存提示配置（对应原项目 Line 251）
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

  /// 构建区域选择器
  Widget _buildSection(
    String title,
    int currentValue,
    Map<int, String> options,
    Function(int) onChanged,
  ) {
    return ListTile(
      title: Text(title),
      trailing: DropdownButton<int>(
        value: currentValue,
        items: options.entries.map((entry) {
          return DropdownMenuItem<int>(
            value: entry.key,
            child: Text(entry.value),
          );
        }).toList(),
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }

  /// 构建提示类型选择器
  Widget _buildTipSelector(
    String title,
    int currentValue,
    Function(int) onChanged,
  ) {
    return ListTile(
      title: Text(title),
      subtitle: Text(ReadTipConfig.tipNames[currentValue] ?? '无'),
      onTap: () {
        showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: Text('选择$title的提示类型'),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: ReadTipConfig.tipValues.length,
                  itemBuilder: (context, index) {
                    final value = ReadTipConfig.tipValues[index];
                    final isSelected = value == currentValue;
                    return ListTile(
                      leading: Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: isSelected
                            ? Theme.of(context).primaryColor
                            : null,
                      ),
                      title: Text(ReadTipConfig.tipNames[value] ?? '未知'),
                      onTap: () {
                        Navigator.pop(context);
                        onChanged(value);
                      },
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}
