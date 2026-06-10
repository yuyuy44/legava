import 'package:code_forge/code_forge.dart';
import 'package:flutter/material.dart';
import 'package:legado_flutter/ui/widget/text/edit_entity.dart';
import 'package:legado_flutter/ui/widget/code/code_view.dart'; // CodeView

/// 书源编辑规则列表适配器 - 对应原 Android 项目的 BookSourceEditAdapter.kt
class BookSourceEditAdapter extends StatefulWidget {
  final List<EditEntity> editEntities;
  final Function(String key, String? value) onValueChanged;
  final Function(String key)? onFocusChanged;
  final EdgeInsetsGeometry padding;

  const BookSourceEditAdapter({
    super.key,
    required this.editEntities,
    required this.onValueChanged,
    this.onFocusChanged,
    this.padding = EdgeInsets.zero,
  });

  @override
  State<BookSourceEditAdapter> createState() => BookSourceEditAdapterState();
}

class BookSourceEditAdapterState extends State<BookSourceEditAdapter> {
  /// 每个字段对应的 CodeForgeController
  final Map<String, CodeForgeController> _controllers = {};

  /// 获取指定字段的 CodeForgeController
  CodeForgeController? getController(String key) => _controllers[key];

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
      padding: widget.padding,
      itemCount: widget.editEntities.length,
      itemBuilder: (context, index) {
        final editEntity = widget.editEntities[index];
        return _buildEditItem(context, editEntity);
      },
    );
  }

  /// 构建编辑项（对应原项目 onBindViewHolder Line 38-40）
  Widget _buildEditItem(BuildContext context, EditEntity editEntity) {
    // 根据 viewType 渲染不同类型的控件
    if (editEntity.viewType == ViewType.checkBox) {
      return _buildCheckBoxItem(context, editEntity);
    } else {
      return _buildTextFieldItem(context, editEntity);
    }
  }

  /// 构建复选框项（对应原项目 ViewType.checkBox）
  Widget _buildCheckBoxItem(BuildContext context, EditEntity editEntity) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SwitchListTile(
        title: Text(editEntity.hint),
        value: editEntity.value == 'true',
        onChanged: (value) {
          widget.onValueChanged(editEntity.key, value.toString());
        },
      ),
    );
  }

  /// 构建文本输入项（对应原项目 Line 29-95）
  Widget _buildTextFieldItem(BuildContext context, EditEntity editEntity) {
    // 为每个字段创建或复用 CodeForgeController
    if (!_controllers.containsKey(editEntity.key)) {
      final controller = CodeForgeController();
      if (editEntity.value != null && editEntity.value!.isNotEmpty) {
        controller.text = editEntity.value!;
      }
      _controllers[editEntity.key] = controller;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题（对应原项目 textInputLayout.hint）
            Text(
              editEntity.hint,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            // 代码编辑器（对应原项目 editText + addLegadoPattern/addJsonPattern/addJsPattern）
            SizedBox(
              height: editEntity.maxLines * 24.0, // 估算高度
              child: _CodeViewWithSyntaxHighlight(
                key: ValueKey(editEntity.key), // 使用 key 确保重建
                controller: _controllers[editEntity.key]!,
                hintText: editEntity.hint,
                maxLines: editEntity.maxLines,
                onChanged: (value) {
                  widget.onValueChanged(editEntity.key, value);
                },
                onFocusChanged: () {
                  widget.onFocusChanged?.call(editEntity.key);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// CodeView 包装器 - 自动添加语法高亮模式
class _CodeViewWithSyntaxHighlight extends StatefulWidget {
  final CodeForgeController controller;
  final String? hintText;
  final int maxLines;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFocusChanged;

  const _CodeViewWithSyntaxHighlight({
    required super.key,
    required this.controller,
    this.hintText,
    required this.maxLines,
    required this.onChanged,
    this.onFocusChanged,
  });

  @override
  State<_CodeViewWithSyntaxHighlight> createState() =>
      _CodeViewWithSyntaxHighlightState();
}

class _CodeViewWithSyntaxHighlightState
    extends State<_CodeViewWithSyntaxHighlight> {
  final GlobalKey<State> _codeViewKey = GlobalKey<State>();
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
    // 在下一帧添加语法高亮模式（对应原项目 Line 32-34）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = _codeViewKey.currentState;
      if (state != null) {
        // 使用 dynamic 调用私有 State 的方法
        final dynamic codeViewState = state;
        try {
          codeViewState.addLegadoPattern();
          codeViewState.addJsonPattern();
          codeViewState.addJsPattern();
        } catch (e) {
          // 如果方法不存在，忽略错误（静默处理）
        }
      }
    });
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      widget.onFocusChanged?.call();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      child: CodeView(
        key: _codeViewKey,
        controller: widget.controller,
        hintText: widget.hintText,
        enableSyntaxHighlight: true,
        onChanged: widget.onChanged,
      ),
    );
  }
}
