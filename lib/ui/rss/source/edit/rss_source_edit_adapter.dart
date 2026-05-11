/// RSS 源编辑适配器 - 对应原项目的 RssSourceEditAdapter.kt
library;

import 'package:flutter/material.dart';

/// RSS 源编辑字段类型
enum EditFieldType { text, multiline, toggle }

/// RSS 源编辑字段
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

/// RSS 源编辑适配器回调接口
abstract class RssSourceEditCallback {
  void onValueChanged(String key, String value);
}

/// RSS 源编辑适配器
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
          decoration: InputDecoration(labelText: field.label),
          onChanged: (value) =>
              widget.callback.onValueChanged(field.key, value),
        ),
      );
    } else if (field.type == EditFieldType.multiline) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: TextField(
          decoration: InputDecoration(labelText: field.label),
          maxLines: 5,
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
