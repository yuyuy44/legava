/// 登录 UI v2 对话框 - 对应原项目 SourceLoginDialog + SourceLoginV2Delegate
///
/// 当 loginUi 为 {"version":2,...} 格式时，使用此对话框渲染登录表单。
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/entities/rule/row_ui.dart';
import 'package:legava/helpers/login/login_ui_v2.dart';
import 'package:legava/utils/app_i18n.dart';

import '../about/app_log_dialog.dart';

import 'source_login_view_model.dart';

/// 登录 UI v2 对话框
class SourceLoginV2Dialog extends ConsumerStatefulWidget {
  final String sourceKey;
  final String sourceType;

  const SourceLoginV2Dialog({
    super.key,
    required this.sourceKey,
    required this.sourceType,
  });

  @override
  ConsumerState<SourceLoginV2Dialog> createState() =>
      _SourceLoginV2DialogState();
}

class _SourceLoginV2DialogState extends ConsumerState<SourceLoginV2Dialog> {
  List<RowUi>? _v2Rows;
  final Map<String, TextEditingController> _v2FieldControllers = {};
  final Map<String, String> _v2ToggleValues = {};
  final Map<String, String> _v2SelectValues = {};
  final Map<String, String> _v2ButtonLabels = {};
  final Map<String, int> _v2CountdownLeft = {};
  final Map<String, Timer> _v2CountdownTimers = {};
  final Map<String, String> _v2FieldErrors = {};
  String _v2StateJson = '{}';
  bool _v2Rendering = false;
  bool _v2Loading = false;
  dynamic _source;

  @override
  void initState() {
    super.initState();
    // 初始化 ViewModel 数据（对应上游 SourceLoginActivity 的 initData(intent)）。
    // v1 对话框同样在此调用；缺失时 state.source 恒为 null，对话框整片空白
    // （HTTP TTS 的 4 个登录入口都走本对话框）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(
              sourceLoginViewModelProvider(
                widget.sourceKey,
                widget.sourceType,
              ).notifier,
            )
            .initData(),
      );
    });
  }

  @override
  void dispose() {
    for (final controller in _v2FieldControllers.values) {
      controller.dispose();
    }
    for (var t in _v2CountdownTimers.values) {
      t.cancel();
    }
    _v2CountdownTimers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType),
    );
    final source = state.source;
    _source = source;

    // 初始化错误：展示错误而不是空白对话框（对应上游 error 回调）
    if (source == null && state.error != null) {
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(title: Text(AppI18n.t('login'))),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        ),
      );
    }

    // 加载中（initData 进行时）
    if (source == null) {
      if (state.isLoading) {
        return const Dialog.fullscreen(
          child: Scaffold(body: Center(child: CircularProgressIndicator())),
        );
      }
      return const SizedBox.shrink();
    }

    // 源就绪但尚未渲染：触发首次渲染（对应上游 initData success 回调）
    if (_v2Rows == null && !_v2Rendering) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_renderV2());
      });
    }

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(I18nFmt.loginSource(source.getTag())),
          actions: [
            PopupMenuButton<String>(
              onSelected: _onMenuSelected,
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'show_header',
                  child: Text('login_header'.getString(context)),
                ),
                PopupMenuItem(
                  value: 'del_header',
                  child: Text('del_login_header'.getString(context)),
                ),
                PopupMenuItem(
                  value: 'clear_login_info',
                  child: Text('clear_login_info'.getString(context)),
                ),
                PopupMenuItem(
                  value: 'log',
                  child: Text('log'.getString(context)),
                ),
              ],
            ),
          ],
        ),
        body: _v2Loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _buildV2FormItems(),
                ),
              ),
      ),
    );
  }

  List<Widget> _buildV2FormItems() {
    if (_v2Rows == null || _v2Rows!.isEmpty) {
      return [Text('no_login_config'.getString(context))];
    }
    final widgets = <Widget>[];
    for (final row in _v2Rows!) {
      switch (row.type) {
        case RowUiType.text:
        case RowUiType.password:
          widgets.add(_buildV2Field(row));
          break;
        case RowUiType.label:
          widgets.add(_buildV2Label(row));
          break;
        case RowUiType.toggle:
          widgets.add(_buildV2Toggle(row));
          break;
        case RowUiType.select:
          widgets.add(_buildV2Select(row));
          break;
        case RowUiType.button:
          widgets.add(_buildV2Button(row));
          break;
      }
    }
    return widgets;
  }

  Widget _buildV2Field(RowUi row) {
    final key = row.key ?? '';
    final controller = _v2FieldControllers.putIfAbsent(key, () {
      final initial = LoginUiV2.resolveFieldValue(row.value, null, null);
      return TextEditingController(text: initial ?? '');
    });
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: TextField(
        controller: controller,
        obscureText: row.type == RowUiType.password,
        autofillHints: row.type == RowUiType.password
            ? const [AutofillHints.password]
            : (key.toLowerCase().contains('user') ||
                  key.toLowerCase().contains('account'))
            ? const [AutofillHints.username]
            : null,
        textInputAction: TextInputAction.done,
        onChanged: (_) {
          if (_v2FieldErrors.isNotEmpty) {
            setState(() {
              _v2FieldErrors.remove(key);
              _v2FieldErrors.remove(row.name);
              _v2FieldErrors.remove(row.displayName);
            });
          }
        },
        decoration: InputDecoration(
          labelText: row.displayName,
          hintText: row.hint,
          border: const UnderlineInputBorder(),
          errorText:
              _v2FieldErrors[key] ??
              _v2FieldErrors[row.name] ??
              _v2FieldErrors[row.displayName],
        ),
      ),
    );
  }

  Widget _buildV2Label(RowUi row) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(row.displayName),
    );
  }

  Widget _buildV2Toggle(RowUi row) {
    final key = row.key ?? '';
    final value = _v2ToggleValues.putIfAbsent(key, () {
      final initial = LoginUiV2.resolveFieldValue(row.value, null, null);
      return (initial ?? '') == 'true' ? 'true' : 'false';
    });
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: SwitchListTile(
        title: Text(row.name),
        value: value == 'true',
        onChanged: (v) async {
          setState(() => _v2ToggleValues[key] = v ? 'true' : 'false');
          if (row.action != null && row.action!.isNotEmpty) {
            await _dispatchV2Action(row.action!, null);
          }
        },
        dense: true,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }

  Widget _buildV2Select(RowUi row) {
    final key = row.key ?? '';
    final options = row.selectOptions;
    if (options.isEmpty) return const SizedBox.shrink();
    final current = _v2SelectValues[key];
    final value = (current != null && options.contains(current))
        ? current
        : options.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: row.name,
          border: const UnderlineInputBorder(),
        ),
        items: options
            .map((o) => DropdownMenuItem<String>(value: o, child: Text(o)))
            .toList(),
        onChanged: (v) {
          if (v != null) setState(() => _v2SelectValues[key] = v);
        },
      ),
    );
  }

  Widget _buildV2Button(RowUi row) {
    final action = row.action ?? '';
    final label = _v2ButtonLabels[action] ?? row.name;
    final countdown = _v2CountdownLeft[action] ?? 0;
    final enabled = countdown <= 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: ElevatedButton(
        onPressed: enabled
            ? () => _dispatchV2Action(action, row.countdown)
            : null,
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        child: Text(countdown > 0 ? '$label ($countdown)' : label),
      ),
    );
  }

  Future<void> _renderV2({
    String? candidateState,
    Map<String, String>? errors,
  }) async {
    if (_v2Rendering) return;
    setState(() {
      _v2Rendering = true;
      _v2Loading = true;
    });
    try {
      final stateJson = candidateState ?? _v2StateJson;
      if (_source == null) {
        setState(() {
          _v2Rendering = false;
          _v2Loading = false;
        });
        return;
      }
      final result = _source.evalLoginUiV2(
        stateJson,
        book: null,
        chapter: null,
      );
      if (result == null) {
        setState(() {
          _v2Rendering = false;
          _v2Loading = false;
        });
        _showV2RenderError();
        return;
      }
      final parsed = _parseV2RenderResult(result);
      if (parsed == null || parsed.$1 == null) {
        setState(() {
          _v2Rendering = false;
          _v2Loading = false;
        });
        _showV2Toast('login_ui_v2_render_error');
        return;
      }
      final rows = parsed.$1!;
      final stored = parsed.$2;
      setState(() {
        _v2Rows = rows;
        _v2StateJson = stateJson;
        _v2Rendering = false;
        _v2Loading = false;
      });
      if (errors != null && errors.isNotEmpty) {
        _showV2Errors(errors);
      } else {
        _buildV2Views(rows, stored);
      }
    } catch (e) {
      AppLog().put('登录UI v2 渲染异常: $e');
      setState(() {
        _v2Rendering = false;
        _v2Loading = false;
      });
    }
  }

  void _showV2RenderError() {
    setState(() {
      _v2Rows = null;
      _v2FieldControllers.clear();
      _v2ToggleValues.clear();
    });
  }

  void _buildV2Views(List<RowUi> rows, Map<String, String> stored) {
    for (final row in rows) {
      if ((row.type == RowUiType.text || row.type == RowUiType.password) &&
          row.key != null) {
        _v2FieldControllers.putIfAbsent(row.key!, () {
          final initial = LoginUiV2.resolveFieldValue(
            row.value,
            null,
            stored[row.key],
          );
          return TextEditingController(text: initial ?? '');
        });
      }
      if (row.type == RowUiType.toggle && row.key != null) {
        _v2ToggleValues.putIfAbsent(row.key!, () {
          final initial = LoginUiV2.resolveFieldValue(
            row.value,
            null,
            stored[row.key],
          );
          return (initial ?? '') == 'true' ? 'true' : 'false';
        });
      }
      if (row.type == RowUiType.button && row.action != null) {
        _v2ButtonLabels[row.action!] = row.name;
      }
    }
  }

  Map<String, String> _collectV2Form() {
    final form = <String, String>{};
    _v2FieldControllers.forEach((key, controller) {
      form[key] = controller.text;
    });
    _v2ToggleValues.forEach((key, value) {
      form[key] = value;
    });
    _v2SelectValues.forEach((key, value) {
      form[key] = value;
    });
    return form;
  }

  void _setV2ActionEnabled(String action, bool enabled, {int countdown = 0}) {
    if (!enabled) {
      _v2CountdownLeft[action] = countdown;
    } else {
      _v2CountdownLeft.remove(action);
    }
    setState(() {});
  }

  Future<void> _dispatchV2Action(String action, int? countdownSeconds) async {
    if (_v2Rendering) return;
    if ((_v2CountdownLeft[action] ?? 0) > 0) return;
    _setV2ActionEnabled(action, false);
    try {
      if (_source == null) {
        _setV2ActionEnabled(action, true);
        return;
      }
      final formJson = jsonEncode(_collectV2Form());
      final result = _source.evalLoginActionV2(
        action,
        _v2StateJson,
        formJson,
        book: null,
        chapter: null,
      );
      if (result == null) {
        _setV2ActionEnabled(action, true);
        return;
      }
      final parsed = parseLoginUiV2ActionResult(result);
      if (parsed.malformed) {
        _setV2ActionEnabled(action, true);
        _showV2Toast('login_ui_v2_invalid_action');
        return;
      }
      if (parsed.loginJson != null && parsed.loginJson!.isNotEmpty) {
        final saved = _invokePutLoginInfo(_source, parsed.loginJson!);
        if (!saved) {
          _setV2ActionEnabled(action, true);
          _showV2Toast('login_ui_v2_save_error');
          return;
        }
      }
      final errors = parsed.error ?? <String, String>{};
      if (parsed.close) {
        Navigator.pop(context);
        return;
      }
      final nextState = parsed.stateJson;
      if (nextState == null) {
        _setV2ActionEnabled(action, true);
      }
      if (errors.isEmpty && countdownSeconds != null && countdownSeconds > 0) {
        _v2CountdownTimers[action]?.cancel();
        _v2CountdownLeft[action] = countdownSeconds;
        setState(() {});
        _v2CountdownTimers[action] = Timer.periodic(
          const Duration(seconds: 1),
          (timer) {
            final left = ((_v2CountdownLeft[action] ?? 0) - 1);
            if (left <= 0) {
              timer.cancel();
              _v2CountdownTimers.remove(action);
              _v2CountdownLeft.remove(action);
              if (mounted) setState(() {});
            } else {
              _v2CountdownLeft[action] = left;
              if (mounted) setState(() {});
            }
          },
        );
      }
      if (nextState == null) {
        _showV2Errors(errors);
      } else {
        _v2StateJson = nextState;
        await _renderV2(candidateState: nextState, errors: errors);
      }
    } catch (e) {
      _setV2ActionEnabled(action, true);
      AppLog().put('登录UI v2 动作 $action 异常: $e');
      _showV2Toast('login_ui_v2_action_error', args: [e.toString()]);
    }
  }

  (List<RowUi>?, Map<String, String>)? _parseV2RenderResult(String jsonStr) {
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! List || decoded.length < 2) return null;
      final rowsJson = decoded[0];
      final storedJson = decoded[1];
      final rows = <RowUi>[];
      if (rowsJson is List) {
        for (final item in rowsJson) {
          if (item is Map<String, dynamic>) {
            try {
              rows.add(RowUi.fromJson(item));
            } catch (_) {}
          }
        }
      }
      final stored = <String, String>{};
      if (storedJson is Map) {
        storedJson.forEach((k, v) => stored[k.toString()] = v.toString());
      }
      return (rows, stored);
    } catch (_) {
      return null;
    }
  }

  void _showV2Toast(String key, {List<Object?>? args}) {
    final message = args != null ? AppI18n.tFormat(key, args) : AppI18n.t(key);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _showV2Errors(Map<String, String> errors) {
    if (!mounted) return;
    setState(() {
      _v2FieldErrors.clear();
      _v2FieldErrors.addAll(errors);
    });
    // 没有对应字段的错误用提示兜底，避免用户看不到
    for (final entry in errors.entries) {
      final matched =
          _v2Rows?.any(
            (r) =>
                r.key == entry.key ||
                r.name == entry.key ||
                r.displayName == entry.key,
          ) ??
          false;
      if (!matched) _showV2Toast(entry.value);
    }
  }

  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'show_header':
        await _showLoginHeader();
        break;
      case 'del_header':
        _deleteLoginHeader();
        break;
      // 清除登录信息（对应上游 SourceLoginDialog.kt:687-698）
      case 'clear_login_info':
        ref
            .read(
              sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType),
            )
            .source
            ?.removeLoginInfo();
        Navigator.of(context).pop();
        break;
      case 'log':
        // 上游 SourceLoginDialog.kt:702 打开 AppLogDialog
        unawaited(
          showDialog(context: context, builder: (_) => const AppLogDialog()),
        );
        break;
    }
  }

  Future<void> _showLoginHeader() async {
    final loginHeader = _source?.getLoginHeader();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('login_header'.getString(context)),
        content: SelectableText(loginHeader ?? AppI18n.t('none_value')),
        actions: [
          TextButton(
            onPressed: () async {
              if (loginHeader != null) {
                await Clipboard.setData(ClipboardData(text: loginHeader));
              }
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: Text('copy_text'.getString(context)),
          ),
        ],
      ),
    );
  }

  void _deleteLoginHeader() {
    _source?.removeLoginHeader();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(AppI18n.t('login_header_deleted'))));
  }

  /// 通过 dynamic 类型调用 putLoginInfo，避免静态类型检查问题
  bool _invokePutLoginInfo(Object? src, String info) {
    return (src as dynamic).putLoginInfo(info) as bool? ?? false;
  }
}
