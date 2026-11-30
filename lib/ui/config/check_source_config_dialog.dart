/// 书源检测配置对话框 - 对应原 Android 项目的 CheckSourceConfig.kt
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/models/check_source.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_toast.dart';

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
  // 对应原项目 Line 62-70: 初始化时从 CheckSource 读取配置填充 UI
  bool _checkDomain = CheckSource.checkDomain;
  bool _wSourceComment = CheckSource.wSourceComment;
  bool _checkSearch = CheckSource.checkSearch;
  bool _checkDiscovery = CheckSource.checkDiscovery;
  bool _checkInfo = CheckSource.checkInfo;
  bool _checkCategory = CheckSource.checkCategory;
  bool _checkContent = CheckSource.checkContent;
  bool _infoSectionDisabled = false;

  @override
  void dispose() {
    _timeoutController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // 对应原项目 Line 63: binding.checkSourceTimeout.setText((timeout / 1000).toString())
    _timeoutController.text = (CheckSource.timeout ~/ 1000).toString();
    // 上游 CheckSourceConfig 初始化：
    // checkCategory.isEnabled = checkInfo; checkContent.isEnabled = checkCategory。
    // 若旧配置中搜索/发现全关，详情区整体禁用。
    _infoSectionDisabled = !_checkSearch && !_checkDiscovery;
    if (_infoSectionDisabled) {
      _checkInfo = false;
      _checkCategory = false;
      _checkContent = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('book_source_check_config'.getString(context)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 超时时间输入
            TextField(
              controller: _timeoutController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'timeout_seconds'.getString(context),
                hintText: 'please_input_timeout'.getString(context),
              ),
            ),
            const SizedBox(height: 16),

            // 检测选项
            // 源地址（对应原项目 CheckSource.checkDomain，默认关闭）：
            // 放在最前，与 doCheckSource 的检查顺序一致
            CheckboxListTile(
              title: Text('check_domain'.getString(context)),
              value: _checkDomain,
              onChanged: (value) {
                setState(() {
                  _checkDomain = value ?? false;
                  if (!_checkSearch && !_checkDiscovery && !_checkDomain) {
                    _checkSearch = true;
                  }
                });
              },
            ),
            CheckboxListTile(
              title: Text('check_search'.getString(context)),
              value: _checkSearch,
              onChanged: (value) {
                setState(() {
                  _checkSearch = value ?? false;
                  if (!_checkSearch && !_checkDiscovery) {
                    _disableInfoSection();
                    if (!_checkDomain) _checkDiscovery = true;
                  } else {
                    _infoSectionDisabled = false;
                  }
                });
              },
            ),
            CheckboxListTile(
              title: Text('check_discovery'.getString(context)),
              value: _checkDiscovery,
              onChanged: (value) {
                setState(() {
                  _checkDiscovery = value ?? false;
                  if (!_checkSearch && !_checkDiscovery) {
                    _disableInfoSection();
                    if (!_checkDomain) _checkSearch = true;
                  } else {
                    _infoSectionDisabled = false;
                  }
                });
              },
            ),
            CheckboxListTile(
              title: Text('check_info'.getString(context)),
              value: _checkInfo,
              enabled: !_infoSectionDisabled,
              onChanged: !_infoSectionDisabled
                  ? (value) {
                      setState(() {
                        _checkInfo = value ?? false;
                        if (!_checkInfo) {
                          _checkCategory = false;
                          _checkContent = false;
                        }
                      });
                    }
                  : null,
            ),
            CheckboxListTile(
              title: Text('check_category'.getString(context)),
              value: _checkCategory,
              enabled: !_infoSectionDisabled && _checkInfo,
              onChanged: !_infoSectionDisabled && _checkInfo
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
              title: Text('check_content'.getString(context)),
              value: _checkContent,
              enabled: !_infoSectionDisabled && _checkInfo && _checkCategory,
              onChanged: !_infoSectionDisabled && _checkInfo && _checkCategory
                  ? (value) {
                      setState(() {
                        _checkContent = value ?? false;
                      });
                    }
                  : null,
            ),
            const Divider(),
            // 写入错误注释（对应原项目 CheckSource.wSourceComment，默认开启）
            // 关闭后不再往书源注释里写 `// Error: ...`
            CheckboxListTile(
              title: Text('check_w_source_comment'.getString(context)),
              value: _wSourceComment,
              onChanged: (value) {
                setState(() {
                  _wSourceComment = value ?? true;
                });
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: _saveConfig,
          child: Text('confirm'.getString(context)),
        ),
      ],
    );
  }

  void _disableInfoSection() {
    _checkInfo = false;
    _checkCategory = false;
    _checkContent = false;
    _infoSectionDisabled = true;
  }

  /// 保存配置
  void _saveConfig() {
    final text = _timeoutController.text.trim();

    // 验证超时时间
    if (text.isEmpty) {
      AppToast.showMessage('timeout_can_not_be_empty'.getString(context));
      return;
    }

    final timeout = int.tryParse(text);
    if (timeout == null || timeout <= minTimeout) {
      AppToast.showMessage(I18nFmt.timeoutMustGreaterThanArg(minTimeout));
      return;
    }

    // 1. 更新 CheckSource.timeout（对应原项目 Line 91）
    CheckSource.timeout = timeout * 1000; // 转换为毫秒

    // 2. 更新 CheckSource 的检测选项（对应原项目 Line 93-97）
    CheckSource.checkDomain = _checkDomain;
    CheckSource.wSourceComment = _wSourceComment;
    CheckSource.checkSearch = _checkSearch;
    CheckSource.checkDiscovery = _checkDiscovery;
    CheckSource.checkInfo = _checkInfo;
    CheckSource.checkCategory = _checkCategory;
    CheckSource.checkContent = _checkContent;

    // 3. 调用 putConfig() 保存配置到缓存（对应原项目 Line 98）
    unawaited(CheckSource.putConfig());

    // 4. 保存到 SharedPreferences（对应原项目 Line 99）
    unawaited(
      AppConfig.instance.prefs.setString(
        PreferKey.checkSource,
        CheckSource.summary,
      ),
    );

    Navigator.pop(context);
  }
}
