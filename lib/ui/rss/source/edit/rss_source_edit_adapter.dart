/// 订阅源编辑适配器 - 对应原项目的 RssSourceEditAdapter.kt
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/code/code_highlight_controller.dart';
import 'package:legava/ui/widget/code/code_fullscreen_button.dart';

/// 订阅源编辑字段类型
enum EditFieldType { text, multiline, toggle }

/// 订阅源编辑字段
class EditField {
  final String label;
  final String key;
  final EditFieldType type;
  final String? value;

  const EditField({
    required this.label,
    required this.key,
    required this.type,
    this.value,
  });
}

/// 订阅源编辑适配器回调接口
abstract class RssSourceEditCallback {
  void onValueChanged(String key, String value);
}

/// 订阅源编辑适配器
class RssSourceEditAdapter extends StatefulWidget {
  final List<EditField> fields;
  final RssSourceEditCallback callback;

  const RssSourceEditAdapter({
    super.key,
    required this.fields,
    required this.callback,
  });

  @override
  State<RssSourceEditAdapter> createState() => _RssSourceEditAdapterState();
}

class _RssSourceEditAdapterState extends State<RssSourceEditAdapter> {
  /// 上游所有规则字段都是 CodeView（正则着色）；这里用轻量高亮控制器，
  /// 保留 TextField 的 IME/键盘行为。
  final Map<String, TextEditingController> _controllers = {};

  TextEditingController _controllerFor(EditField field) =>
      _controllers.putIfAbsent(
        field.key,
        () => CodeHighlightController(
          text: field.value ?? '',
          applyLegadoPattern: true,
          applyJsonPattern: true,
          applyJsPattern: true,
        ),
      );

  InputDecoration _decoration(EditField field) => InputDecoration(
    labelText: field.label,
    suffixIcon: CodeFullscreenButton(
      controller: _controllerFor(field),
      title: field.label,
      onChanged: (value) => widget.callback.onValueChanged(field.key, value),
    ),
  );

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: widget.fields.length,
      itemBuilder: (context, index) {
        return _buildField(widget.fields[index]);
      },
    );
  }

  Widget _buildField(EditField field) {
    if (field.type == EditFieldType.text) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: TextField(
          controller: _controllerFor(field),
          decoration: _decoration(field),
          onChanged: (value) =>
              widget.callback.onValueChanged(field.key, value),
        ),
      );
    } else if (field.type == EditFieldType.multiline) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: TextField(
          controller: _controllerFor(field),
          decoration: _decoration(field),
          maxLines: 5,
          minLines: 2,
          onChanged: (value) =>
              widget.callback.onValueChanged(field.key, value),
        ),
      );
    } else {
      // EditFieldType.toggle
      return SwitchListTile(
        title: Text(field.label),
        value: field.value == 'true',
        onChanged: (value) =>
            widget.callback.onValueChanged(field.key, value.toString()),
      );
    }
  }
}
