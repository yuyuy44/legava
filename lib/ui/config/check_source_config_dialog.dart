/// 书源检测配置对话框 - 对应原 Android 项目的 CheckSourceConfig.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 书源检测配置对话框
class CheckSourceConfigDialog extends ConsumerStatefulWidget {
  const CheckSourceConfigDialog({super.key});

  @override
  ConsumerState<CheckSourceConfigDialog> createState() =>
      _CheckSourceConfigDialogState();
}

class _CheckSourceConfigDialogState
    extends ConsumerState<CheckSourceConfigDialog> {
  // 允许的最小超时时间（秒）
  static const int minTimeout = 0;

  // 表单控制器
  final _timeoutController = TextEditingController();
  bool _checkSearch = true;
  bool _checkDiscovery = true;
  bool _checkInfo = true;
  bool _checkCategory = false;
  bool _checkContent = false;

  @override
  void dispose() {
    _timeoutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('书源检测配置'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 超时时间输入
            TextField(
              controller: _timeoutController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '超时时间（秒）',
                hintText: '请输入超时时间',
              ),
            ),
            const SizedBox(height: 16),

            // 检测选项
            CheckboxListTile(
              title: const Text('检测搜索'),
              value: _checkSearch,
              onChanged: (value) {
                setState(() {
                  _checkSearch = value ?? false;
                  // 至少选择一个
                  if (!_checkSearch && !_checkDiscovery) {
                    _checkDiscovery = true;
                  }
                });
              },
            ),
            CheckboxListTile(
              title: const Text('检测发现'),
              value: _checkDiscovery,
              onChanged: (value) {
                setState(() {
                  _checkDiscovery = value ?? false;
                  // 至少选择一个
                  if (!_checkSearch && !_checkDiscovery) {
                    _checkSearch = true;
                  }
                });
              },
            ),
            CheckboxListTile(
              title: const Text('检测详情'),
              value: _checkInfo,
              onChanged: (value) {
                setState(() {
                  _checkInfo = value ?? false;
                  if (!_checkInfo) {
                    _checkCategory = false;
                    _checkContent = false;
                  }
                });
              },
            ),
            CheckboxListTile(
              title: const Text('检测分类'),
              value: _checkCategory,
              enabled: _checkInfo,
              onChanged: _checkInfo
                  ? (value) {
                      setState(() {
                        _checkCategory = value ?? false;
                        if (!_checkCategory) {
                          _checkContent = false;
                        }
                      });
                    }
                  : null,
            ),
            CheckboxListTile(
              title: const Text('检测内容'),
              value: _checkContent,
              enabled: _checkCategory,
              onChanged: _checkCategory
                  ? (value) {
                      setState(() {
                        _checkContent = value ?? false;
                      });
                    }
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(onPressed: _saveConfig, child: const Text('确定')),
      ],
    );
  }

  /// 保存配置
  void _saveConfig() {
    final text = _timeoutController.text.trim();

    // 验证超时时间
    if (text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('超时时间不能为空')));
      return;
    }

    final timeout = int.tryParse(text);
    if (timeout == null || timeout <= minTimeout) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('超时时间必须大于 $minTimeout 秒')));
      return;
    }

    // TODO: 实现保存配置的逻辑
    // 1. 更新 CheckSource.timeout
    // 2. 更新 CheckSource.checkSearch/checkDiscovery/checkInfo/checkCategory/checkContent
    // 3. 调用 putConfig() 保存配置
    // 4. 保存到 SharedPreferences: putPrefString(PreferKey.checkSource, summary)

    print('TODO: 保存书源检测配置');
    print('超时时间: ${timeout * 1000}ms');
    print('检测搜索: $_checkSearch');
    print('检测发现: $_checkDiscovery');
    print('检测详情: $_checkInfo');
    print('检测分类: $_checkCategory');
    print('检测内容: $_checkContent');

    Navigator.pop(context);
  }
}
