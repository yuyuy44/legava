import 'dart:async';

import 'package:code_forge/code_forge.dart';
import 'package:flutter/material.dart';
import 'package:legava/ui/widget/code/code_view.dart'; // CodeView
import 'package:legava/ui/widget/text/edit_entity.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  /// 收起态固定显示行数（对齐原项目：多行编辑框未聚焦时 2 行）
  static const int _minDisplayLines = 2;

  /// 聚焦编辑时最多撑开的行数
  ///
  /// 上游 EditText 是「2 行外框，聚焦后随内容长高」；完全放开会让一条
  /// 几千字的 jsLib 把整个页面顶穿，故给一个上限，超出后编辑器内部滚动。
  static const int _expandedMaxLines = 14;

  /// 是否正在补填字段值
  ///
  /// 补填时会给 controller 赋值，这会触发 onChanged 回调，
  /// 进而修改 provider；而补填发生在 didUpdateWidget 里，
  /// 属于禁止修改 provider 的生命周期，会抛
  /// "Tried to modify a provider while the widget tree was building"。
  /// 故补填期间抑制回调。
  bool _fillingValues = false;

  /// 大字段（jsLib）编辑器是否使用 CodeForge
  ///
  /// 默认 false：用 TextField（换行与滚动都正确，但没有语法高亮）。
  /// CodeForge 在 1MB+ 文本上会卡，且 lineWrap 时滚动区高度有偏差，
  /// 仅作为可选增强。
  static const String _useCodeForgePrefKey = 'source_edit_heavy_use_codeforge';
  bool _useCodeForge = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        if (!mounted) return;
        final value = prefs.getBool(_useCodeForgePrefKey) ?? false;
        if (value != _useCodeForge) {
          setState(() => _useCodeForge = value);
        }
      }),
    );
  }

  Future<void> _setUseCodeForge(bool value) async {
    setState(() => _useCodeForge = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_useCodeForgePrefKey, value);
  }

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
    // 超大字段（如 jsLib，可达数 MB）：首屏只显示摘要，点开再编辑
    if (editEntity.deferLoad) {
      return _buildDeferredItem(context, editEntity);
    }
    // 单行/双行字段：使用轻量 TextField
    //
    // CodeForge 每个实例 initState 都要加载字体、attach IME、起动画控制器，
    // 首屏同时创建 8 个会阻塞约 0.5s（进编辑页白屏）。实际只有 3 行以上的
    // 规则字段值得上语法高亮，2 行以内用 TextField 体验几乎无差别。
    if (editEntity.maxLines <= 2) {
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
          // 单行字段（URL / 名称等）保持一行，快且符合预期；
          // 多行字段（规则）放开换行，高度随内容增长。
          //
          // Flutter 的 TextField 无法「自适应高度 + 上限 5 行 + 输入不限」：
          // maxLines 设数字会同时限制输入，maxLines: null 才会随内容长高。
          // 这里按字段声明区分，避免所有字段都做全文排版。
          TextField(
            controller: _textControllers[editEntity.key],
            maxLines: editEntity.maxLines <= 1 ? 1 : null,
            minLines: 1,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.45,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 8,
              ),
              border: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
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

  /// 超大字段的占位行：显示字符数与摘要，点击进编辑器
  Widget _buildDeferredItem(BuildContext context, EditEntity editEntity) {
    final text = editEntity.value ?? '';
    final preview = text.isEmpty
        ? '（空）'
        : (text.length > 120 ? '${text.substring(0, 120)}…' : text);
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
          InkWell(
            onTap: () => _openHeavyEditor(editEntity),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${text.length} 字符 · $preview',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.edit,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 打开大字段编辑器
  ///
  /// 创建时机挪到对话框里：首屏不建，避免 1.4MB 的 jsLib 卡住入口。
  ///
  /// 对话框内、编辑框外有「CodeForge 高亮」开关：
  /// - 关（默认）→ TextField：换行与滚动都正确，无高亮
  /// - 开 → CodeView（CodeForge）：有高亮，但 1MB+ 会卡、lineWrap 时能滚到空白
  ///
  /// 切换时先把当前编辑内容取出再换控件，保证不丢改动。
  Future<void> _openHeavyEditor(EditEntity editEntity) async {
    var edited = editEntity.value ?? '';
    var useCodeForge = _useCodeForge;

    final textController = TextEditingController(text: edited);
    CodeForgeController? codeController;

    try {
      final result = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text(editEntity.hint),
            content: SizedBox(
              width: double.maxFinite,
              height: MediaQuery.sizeOf(ctx).height * 0.6,
              child: Column(
                children: [
                  // 开关放在编辑框外：切换后立即重建编辑器本体
                  Row(
                    children: [
                      // 不写「语法高亮」：超过 10 万字符 CodeView 会自动降级
                      // 为纯文本，1.4MB 的 jsLib 实际没有高亮。这里切的是
                      // 编辑器实现本身。
                      Text(
                        'CodeForge 编辑器',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      Transform.scale(
                        scale: 0.8,
                        child: Switch(
                          value: useCodeForge,
                          onChanged: (value) {
                            // 先把当前控件里的内容取出来，避免切换时丢改动
                            edited = useCodeForge
                                ? (codeController?.text ?? edited)
                                : textController.text;
                            if (value) {
                              codeController ??= CodeForgeController();
                              codeController!.text = edited;
                            } else {
                              textController.text = edited;
                            }
                            unawaited(_setUseCodeForge(value));
                            setDialogState(() => useCodeForge = value);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: useCodeForge
                        ? CodeView(
                            controller: codeController ??=
                                CodeForgeController(),
                            hintText: editEntity.hint,
                            onChanged: (value) => edited = value,
                            scrollbarDecoration: const ScrollbarDecoration(
                              thumbVisibility: false,
                              thickness: 6,
                              showLineNumberIndicator: false,
                            ),
                          )
                        : TextField(
                            controller: textController,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              height: 1.45,
                            ),
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              isDense: true,
                              contentPadding: EdgeInsets.all(8),
                            ),
                            onChanged: (value) => edited = value,
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, edited),
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      );
      if (result != null) {
        widget.onValueChanged(editEntity.key, result);
      }
    } finally {
      textController.dispose();
      codeController?.dispose();
    }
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
            constraints: const BoxConstraints(
              // 收起态 2 行；聚焦后由编辑器内部按内容撑开（上限 14 行）
              minHeight: _minDisplayLines * _lineHeight + _verticalPadding,
              maxHeight: _expandedMaxLines * _lineHeight + _verticalPadding,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: _CodeViewWithSyntaxHighlight(
              key: ValueKey(editEntity.key), // 使用 key 确保重建
              controller: _controllers[editEntity.key]!,
              hintText: editEntity.hint,
              // 展开上限与字段定义行数无关：收起 2 行，聚焦按内容撑开
              maxLines: _expandedMaxLines,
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

  /// 测量时的聚焦状态（收起/展开的显示行数不同，必须纳入缓存键）
  bool? _cachedFocused;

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
    // 收起/展开的显示行数不同，焦点变化必须重算高度
    if (mounted) setState(() {});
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
    final focused = _focusNode.hasFocus;
    // 收起态固定 minDisplayLines 行；展开态按内容撑开，上限 maxLines
    final capLines = focused ? widget.maxLines : widget.minDisplayLines;

    // 缓存命中检查（聚焦状态会影响行数，必须参与比较）
    if (_cachedText == text &&
        _cachedWidth == maxWidth &&
        _cachedFocused == focused &&
        _cachedHeight != null) {
      return _cachedHeight!;
    }

    double h;
    if (text.isEmpty || !focused) {
      // 空文本 / 收起态：固定 minDisplayLines 行（对齐原项目 2 行外框），
      // 内容更长时由编辑器内部滚动
      h = widget.minDisplayLines * widget.lineHeight + widget.verticalPadding;
    } else {
      // 用 TextPainter 测量文本实际高度
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
        ),
        textAlign: TextAlign.left,
        textDirection: TextDirection.ltr,
        maxLines: capLines,
      );
      painter.layout(maxWidth: maxWidth);
      final measuredHeight = painter.height;
      painter.dispose();

      // 转换为行数并 clamp（展开态随内容长高，超出上限内部滚动）
      final actualLines = (measuredHeight / widget.lineHeight).ceil();
      final displayLines = actualLines.clamp(
        widget.minDisplayLines,
        capLines,
      );
      h = displayLines * widget.lineHeight + widget.verticalPadding;
    }

    // 更新缓存
    _cachedText = text;
    _cachedWidth = maxWidth;
    _cachedFocused = focused;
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
            // 高度必须与测量值一致：
            // 之前 OverflowBox 给了 `height + 60`，容器只占 height，
            // 编辑器却按 maxHeight 撑满后多画 60px —— 正好压住下一行
            // （搜索 URL 遮住「校验关键字」、发现 URL 遮住「书籍列表规则」）。
            // 外层再包 ClipRect 兜底：任何残留外溢只被裁掉，不会盖住邻居。
            // 长按选择菜单走 Overlay，不受这里裁剪影响。
            child: ClipRect(
              child: OverflowBox(
                maxHeight: height,
                alignment: Alignment.topLeft,
                child: CodeView(
                  controller: widget.controller,
                  hintText: widget.hintText,
                  // 关闭自动补全弹层。
                  //
                  // code_forge 的候选列表是画在编辑器**自身 Stack** 里的
                  // （Positioned + Card），Stack 默认硬裁剪；这里的规则框只有
                  // maxLines 行高（3 行 ≈ 88px），弹层一出现就被裁掉，
                  // 只露出选中行的深蓝底色 —— 表现就是「一点就闪一条蓝色空白条」。
                  // 上游 Sora 的补全是独立浮窗，不受编辑器高度限制，本端做不到，
                  // 故在小尺寸内联编辑器里关掉，避免干扰输入。
                  autoComplete: false,
                  onChanged: widget.onChanged,
                  // 滚动条自动隐藏（仅在滚动时显示，不始终占用空间）
                  scrollbarDecoration: const ScrollbarDecoration(
                    thumbVisibility: false,
                    thickness: 6,
                    showLineNumberIndicator: false,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
