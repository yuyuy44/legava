import 'package:code_forge/code_forge.dart';
import 'package:flutter/material.dart';
import 'package:legado_flutter/ui/widget/code/code_view.dart'; // CodeView
import 'package:legado_flutter/ui/widget/text/edit_entity.dart';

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
  /// 多行字段对应的 CodeForgeController（需要语法高亮）
  final Map<String, CodeForgeController> _controllers = {};

  /// 单行字段对应的 TextEditingController（轻量，无需语法高亮）
  final Map<String, TextEditingController> _textControllers = {};

  /// 每个字段的当前行数（用于动态高度计算）
  final Map<String, int> _lineCounts = {};

  /// 行高（对齐 CodeForge 默认 fontSize=14 + 行间距）
  static const double _lineHeight = 20.0;

  /// 最小显示行数（避免单行时过小）
  static const int _minDisplayLines = 1;

  /// 内边距（顶部 label + 底部间距）
  static const double _verticalPadding = 28.0;

  /// 获取指定多行字段的 CodeForgeController
  CodeForgeController? getController(String key) => _controllers[key];

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    _textControllers.clear();
    super.dispose();
  }

  /// 计算文本的行数（对齐原项目 EditText 的自适应行数行为）
  int _calculateLineCount(String text) {
    if (text.isEmpty) return _minDisplayLines;
    final lines = text.split('\n');
    return lines.length;
  }

  /// 计算编辑框的动态高度
  ///
  /// 高度 = min(实际行数, maxLines) * 行高 + 内边距
  /// 当内容行数少于 maxLines 时，编辑框自动缩小到实际行数
  /// 当内容行数超过 maxLines 时，编辑框固定为 maxLines 行高并出现滚动条
  double _calculateHeight(String key, int maxLines) {
    final lineCount = _lineCounts[key] ?? _minDisplayLines;
    final displayLines = lineCount.clamp(_minDisplayLines, maxLines);
    return displayLines * _lineHeight + _verticalPadding;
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
  /// 原项目使用 TextInputLayout（下划线边框风格），此处对齐使用下划线风格
  ///
  /// 性能优化：
  /// - maxLines == 1 的字段使用轻量 TextField（无需语法高亮）
  /// - maxLines > 1 的字段使用 CodeForge（支持语法高亮）
  /// 原项目 CodeView 基于 EditText，性能良好，可对所有字段统一使用；
  /// 但 Flutter CodeForge 基于 Rust FFI，每个实例 initState 较重
  /// （AnimationController 永久循环 + IME attach + 字体加载 microtask），
  /// 13 个实例同步构建会阻塞主线程导致卡死。
  /// 根据 project_memory "Flutter 优化" 原则，单行字段降级为 TextField。
  Widget _buildTextFieldItem(BuildContext context, EditEntity editEntity) {
    // 单行字段：使用轻量 TextField
    if (editEntity.maxLines <= 1) {
      return _buildSingleLineItem(context, editEntity);
    }
    // 多行字段：使用 CodeForge（需要语法高亮）
    return _buildMultiLineItem(context, editEntity);
  }

  /// 构建单行字段（使用 TextField，轻量）
  Widget _buildSingleLineItem(BuildContext context, EditEntity editEntity) {
    if (!_textControllers.containsKey(editEntity.key)) {
      final controller = TextEditingController();
      if (editEntity.value != null && editEntity.value!.isNotEmpty) {
        controller.text = editEntity.value!;
      }
      _textControllers[editEntity.key] = controller;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text(
              editEntity.hint,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          TextField(
            controller: _textControllers[editEntity.key],
            maxLines: 1,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 8,
              ),
              border: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                ),
              ),
            ),
            onChanged: (value) {
              widget.onValueChanged(editEntity.key, value);
            },
            onTap: () {
              widget.onFocusChanged?.call(editEntity.key);
            },
          ),
        ],
      ),
    );
  }

  /// 构建多行字段（使用 CodeForge，支持语法高亮）
  Widget _buildMultiLineItem(BuildContext context, EditEntity editEntity) {
    // 为每个字段创建或复用 CodeForgeController
    if (!_controllers.containsKey(editEntity.key)) {
      final controller = CodeForgeController();
      if (editEntity.value != null && editEntity.value!.isNotEmpty) {
        controller.text = editEntity.value!;
      }
      _controllers[editEntity.key] = controller;
      // 初始化行数计数
      _lineCounts[editEntity.key] = _calculateLineCount(editEntity.value ?? '');
    }

    final height = _calculateHeight(editEntity.key, editEntity.maxLines);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标签文本（对应原项目 TextInputLayout 的 hint）
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text(
              editEntity.hint,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          // 编辑器容器（动态高度 + 下划线边框）
          Container(
            width: double.infinity,
            constraints: BoxConstraints(
              minHeight: _lineHeight + _verticalPadding,
              maxHeight: editEntity.maxLines * _lineHeight + _verticalPadding,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
            ),
            child: _CodeViewWithSyntaxHighlight(
              key: ValueKey(editEntity.key), // 使用 key 确保重建
              controller: _controllers[editEntity.key]!,
              hintText: editEntity.hint,
              maxLines: editEntity.maxLines,
              height: height,
              onChanged: (value) {
                widget.onValueChanged(editEntity.key, value);
                // 更新行数计数并重建以调整高度
                final newLineCount = _calculateLineCount(value);
                if (newLineCount != _lineCounts[editEntity.key]) {
                  _lineCounts[editEntity.key] = newLineCount;
                  setState(() {});
                }
              },
              onFocusChanged: () {
                widget.onFocusChanged?.call(editEntity.key);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// CodeView 包装器 - 自动添加语法高亮模式
class _CodeViewWithSyntaxHighlight extends StatefulWidget {
  final CodeForgeController controller;
  final String? hintText;
  final int maxLines;
  final double height;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFocusChanged;

  const _CodeViewWithSyntaxHighlight({
    required super.key,
    required this.controller,
    this.hintText,
    required this.maxLines,
    required this.height,
    required this.onChanged,
    this.onFocusChanged,
  });

  @override
  State<_CodeViewWithSyntaxHighlight> createState() =>
      _CodeViewWithSyntaxHighlightState();
}

class _CodeViewWithSyntaxHighlightState
    extends State<_CodeViewWithSyntaxHighlight> {
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
    // 注：原 _CodeViewState.initState() 已经调用 _addLegadoPatterns()，
    // 此处无需再次通过 dynamic 调用 addLegadoPattern/addJsonPattern/addJsPattern
    // （这些方法在 _CodeViewState 中并不存在，之前的调用会抛出 NoSuchMethodError
    // 被 catch 静默吞掉，白白增加主线程负担，65 个实例 = 195 次异常构造与捕获）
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
      child: SizedBox(
        height: widget.height,
        // OverflowBox 用于避免父容器裁剪长按选择菜单（对应原项目 EditText 的长按菜单可超出边界）
        // 修正：maxHeight 不能为 double.infinity，否则 CodeForge 拿到无限高度约束，
        // 需要为整段文本布局所有行（无法走滚动裁剪路径），大文本场景会卡死。
        // 改为有限值（widget.height + 60）给长按菜单预留余量即可。
        child: OverflowBox(
          maxHeight: widget.height + 60,
          alignment: Alignment.topLeft,
          child: CodeView(
            controller: widget.controller,
            hintText: widget.hintText,
            enableSyntaxHighlight: true,
            onChanged: widget.onChanged,
            // 滚动条自动隐藏（仅在滚动时显示，不始终占用空间）
            scrollbarDecoration: ScrollbarDecoration(
              thumbVisibility: false,
              thickness: 6,
              showLineNumberIndicator: false,
            ),
          ),
        ),
      ),
    );
  }
}
