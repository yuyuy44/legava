import 'package:code_forge/code_forge.dart';
import 'package:flutter/material.dart';
import 'package:legava/ui/widget/code/code_view.dart'; // CodeView
import 'package:legava/ui/widget/text/edit_entity.dart';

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

  /// 行高（对齐 CodeForge 默认 fontSize=14 + 行间距）
  static const double _lineHeight = 20.0;

  /// 最小显示行数（避免单行时过小）
  static const int _minDisplayLines = 1;

  /// 是否正在补填字段值
  ///
  /// 补填时会给 controller 赋值，这会触发 onChanged 回调，
  /// 进而修改 provider；而补填发生在 didUpdateWidget 里，
  /// 属于禁止修改 provider 的生命周期，会抛
  /// "Tried to modify a provider while the widget tree was building"。
  /// 故补填期间抑制回调。
  bool _fillingValues = false;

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

  @override
  void didUpdateWidget(covariant BookSourceEditAdapter oldWidget) {
    super.didUpdateWidget(oldWidget);
    _fillPendingValues();
  }

  /// 补填尚未填入的字段值
  ///
  /// controller 只在首次构建时创建并取当时的值，之后父级传入的新值会被忽略
  ///（因为 key 已存在）。而首次进入编辑页时数据往往还没加载完，
  /// 于是「基础」页一片空白，切换到别的 Tab 再切回来（重建）才有内容。
  ///
  /// 这里只补填**当前为空**的字段，避免覆盖用户已经输入的内容。
  void _fillPendingValues() {
    _fillingValues = true;
    try {
      for (final entity in widget.editEntities) {
        final value = entity.value;
        if (value == null || value.isEmpty) continue;

        final textController = _textControllers[entity.key];
        if (textController != null && textController.text.isEmpty) {
          textController.text = value;
        }

        final codeController = _controllers[entity.key];
        if (codeController != null && codeController.text.isEmpty) {
          codeController.text = value;
        }
      }
    } finally {
      _fillingValues = false;
    }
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
          if (_fillingValues) return;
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
              if (_fillingValues) return;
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
    }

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
              lineHeight: _lineHeight,
              verticalPadding: _verticalPadding,
              minDisplayLines: _minDisplayLines,
              onChanged: (value) {
                if (_fillingValues) return;
                widget.onValueChanged(editEntity.key, value);
                // 注意：此处**不要** setState。
                // 父级重建会连带重建整个列表项，导致 CodeView 重新创建、
                // 选区丢失，表现为「选中文字时高亮不停闪烁、无法选中」。
                // 高度重算改由 _CodeViewWithSyntaxHighlight 内部监听
                // 控制器变化后自行 setState（只重建自身，选区得以保留）。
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
///
/// 使用 LayoutBuilder + TextPainter 动态计算文本实际高度（包含换行符和自动换行），
/// 对齐原项目 EditText 的自适应行数行为。
class _CodeViewWithSyntaxHighlight extends StatefulWidget {
  final CodeForgeController controller;
  final String? hintText;
  final int maxLines;
  final double lineHeight;
  final double verticalPadding;
  final int minDisplayLines;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFocusChanged;

  const _CodeViewWithSyntaxHighlight({
    required super.key,
    required this.controller,
    this.hintText,
    required this.maxLines,
    required this.lineHeight,
    required this.verticalPadding,
    required this.minDisplayLines,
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

  /// 高度缓存：(text, width) → 计算结果
  /// 对齐 project_memory 规范：LayoutBuilder 内 TextPainter 测量需按 (text, style, maxWidth, maxLines) 键缓存
  String? _cachedText;
  double? _cachedWidth;
  double? _cachedHeight;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
    // 监听文本变化以重算高度：只重建本组件，避免父级重建导致选区丢失
    widget.controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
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
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  /// 使用 TextPainter 测量文本实际高度（包含自动换行）
  ///
  /// 算法：
  /// 1. 用 TextPainter 布局文本（给 maxWidth 约束）
  /// 2. 取其高度并除以行高得到实际行数
  /// 3. clamp 到 [minDisplayLines, maxLines]
  /// 4. 返回 最终高度 = displayLines * lineHeight + verticalPadding
  double _calculateHeight(String text, double maxWidth) {
    // 缓存命中检查
    if (_cachedText == text && _cachedWidth == maxWidth && _cachedHeight != null) {
      return _cachedHeight!;
    }

    // 空文本使用最小高度
    if (text.isEmpty) {
      final h = widget.minDisplayLines * widget.lineHeight + widget.verticalPadding;
      _cachedText = text;
      _cachedWidth = maxWidth;
      _cachedHeight = h;
      return h;
    }

    // 用 TextPainter 测量文本实际高度
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 14,
        ),
      ),
      textAlign: TextAlign.left,
      textDirection: TextDirection.ltr,
      maxLines: widget.maxLines,
    );
    painter.layout(maxWidth: maxWidth);
    final measuredHeight = painter.height;
    painter.dispose();

    // 转换为行数并 clamp
    final actualLines = (measuredHeight / widget.lineHeight).ceil();
    final displayLines = actualLines.clamp(widget.minDisplayLines, widget.maxLines);
    final h = displayLines * widget.lineHeight + widget.verticalPadding;

    // 更新缓存
    _cachedText = text;
    _cachedWidth = maxWidth;
    _cachedHeight = h;
    return h;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // LayoutBuilder 提供的 maxWidth 即编辑器可用宽度
          // 用于 TextPainter 测量换行后的实际行数
          final availableWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : double.infinity;
          final text = widget.controller.text;
          final height = _calculateHeight(text, availableWidth);

          return SizedBox(
            height: height,
            // OverflowBox 用于避免父容器裁剪长按选择菜单
            // （对应原项目 EditText 的长按菜单可超出边界）
            // maxHeight 为有限值，避免 CodeForge 拿到无限高度约束导致大文本卡死
            child: OverflowBox(
              maxHeight: height + 60,
              alignment: Alignment.topLeft,
              child: CodeView(
                controller: widget.controller,
                hintText: widget.hintText,
                enableSyntaxHighlight: true,
                onChanged: widget.onChanged,
                // 滚动条自动隐藏（仅在滚动时显示，不始终占用空间）
                scrollbarDecoration: const ScrollbarDecoration(
                  thumbVisibility: false,
                  thickness: 6,
                  showLineNumberIndicator: false,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
