import 'dart:async';

import 'package:code_forge/code_forge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/app_config.dart'; // 编辑器字号/行高
import 'package:legava/helpers/js_syntax_checker.dart'; // 脚本语法检查
import 'package:legava/ui/widget/code/code_view.dart'; // CodeView
import 'package:legava/ui/widget/code/code_highlight_controller.dart'; // 行内高亮
import 'package:legava/ui/widget/keyboard/keyboard_shortcut_bar.dart';
import 'package:legava/ui/widget/keyboard/keyboard_tool_pop.dart';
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

  /// 每个多行字段的 CodeView key（语法检查按行标错用）
  final Map<String, GlobalKey<CodeViewState>> _codeKeys = {};

  /// 当前已知的语法问题（字段 key -> 问题）
  final Map<String, JsSyntaxIssue> _syntaxIssues = {};

  /// 语法检查防抖：连续输入时只检查最后一次。
  final Map<String, Timer> _syntaxTimers = {};

  /// 单行字段对应的 TextEditingController（轻量，无需语法高亮）
  final Map<String, TextEditingController> _textControllers = {};

  /// 最小显示行数：上游是 wrap_content 且 minHeight 至少一行；本端 iOS
  /// 收键盘后常被压成一行，这里最少保留两行，保证代码仍可读可点。
  static const int _minDisplayLines = 2;

  /// 聚焦后按内容显示**全部**行，不设上限（对齐上游 wrap_content）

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

  /// 获取指定多行字段的 CodeForgeController
  CodeForgeController? getController(String key) => _controllers[key];

  /// 获取单行/两行字段的 TextEditingController
  TextEditingController? getTextController(String key) =>
      _textControllers[key];

  /// 行内 1~2 行规则字段使用轻量正则高亮（对齐上游行内 CodeView）。
  /// 不用 CodeForge：IME、键盘避让与大文本性能都更稳。
  TextEditingController _newInlineController() => CodeHighlightController(
    applyLegadoPattern: true,
    applyJsonPattern: true,
    applyJsPattern: true,
  );

  @override
  void dispose() {
    for (final timer in _syntaxTimers.values) {
      timer.cancel();
    }
    _syntaxTimers.clear();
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
    // 单行字段：保持 1 行高（紧凑，不额外留白）
    //
    // CodeForge 每个实例 initState 都要加载字体、attach IME、起动画控制器，
    // 首屏同时创建 8 个会阻塞约 0.5s（进编辑页白屏）。实际只有 3 行以上的
    // 规则字段值得上语法高亮，2 行以内用 TextField 体验几乎无差别。
    if (editEntity.maxLines <= 1) {
      return _buildSingleLineItem(context, editEntity);
    }
    // 2 行字段：收起 2 行、聚焦展开、自动换行
    if (editEntity.maxLines <= 2) {
      return _buildCompactMultiLineItem(context, editEntity);
    }
    // 多行字段：使用 CodeForge（需要语法高亮）
    return _buildMultiLineItem(context, editEntity);
  }

  /// 构建单行字段（使用 TextField，轻量）
  Widget _buildSingleLineItem(BuildContext context, EditEntity editEntity) {
    if (!_textControllers.containsKey(editEntity.key)) {
      final controller = _newInlineController();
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
          // 单行字段固定 1 行：内容本身只有一行，撑成 2 行只会在
          // 字段之间留出空档（用户反馈的「编辑区域之间出现间隔」）。
          TextField(
            controller: _textControllers[editEntity.key],
            maxLines: 1,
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

  /// 构建 2 行字段：收起 2 行、聚焦按内容展开、始终自动换行
  ///
  /// 上游 `item_source_edit.xml` 里所有字段都是 CodeView +
  /// `textMultiLine` + `wrap_content`，一律换行。
  Widget _buildCompactMultiLineItem(
    BuildContext context,
    EditEntity editEntity,
  ) {
    if (!_textControllers.containsKey(editEntity.key)) {
      final controller = _newInlineController();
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
          _LightMultiLineField(
            controller: _textControllers[editEntity.key]!,
            minLines: _minDisplayLines,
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
  /// 全屏编辑指定字段（对应上游 menu_fullscreen_edit）
  ///
  /// 上游通过 `window.decorView.findFocus()` 取当前聚焦 EditText；
  /// 本端由 activity 维护 `_activeFieldKey`，传到这里按 key 找实体。
  Future<void> openFullScreenEditor(String key) async {
    for (final entity in widget.editEntities) {
      if (entity.key == key) {
        await _openHeavyEditor(entity);
        return;
      }
    }
  }

  Future<void> _openHeavyEditor(EditEntity editEntity) async {
    var edited = editEntity.value ?? '';
    var useCodeForge = _useCodeForge;

    final textController = CodeHighlightController(
      text: edited,
      applyLegadoPattern: true,
      applyJsonPattern: true,
      applyJsPattern: true,
    );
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
                            // CodeForge 分支只用自身 footer；TextField 分支
                            // 才挂 KeyboardToolPop，保证弹窗内只有一层。
                            enableKeyboardShortcuts: true,
                            onChanged: (value) => edited = value,
                            scrollbarDecoration: const ScrollbarDecoration(
                              thumbVisibility: false,
                              thickness: 6,
                              showLineNumberIndicator: false,
                            ),
                          )
                        : TextField(
                            controller: textController,
                            // 上游把 AppConfig.sourceEditMaxLine 设为列表内联
                            // EditText 的 maxLines。本端多行字段是「预览 + 弹窗
                            // 编辑」形态（避免 8 个 CodeForge 实例拖慢首屏），
                            // 所以这个上限落在弹窗的大文本框上：默认无限
                            // （expands），设置具体值时按配置限高。
                            maxLines: AppConfig.instance.sourceEditMaxLine <
                                    0x7FFFFFFF
                                ? AppConfig.instance.sourceEditMaxLine
                                : null,
                            expands: AppConfig.instance.sourceEditMaxLine >=
                                0x7FFFFFFF,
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
                  if (!useCodeForge)
                    KeyboardToolPop(
                      callback: _DialogKeyboardCallback(textController),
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

  /// 检查字段里的 JS 语法，并在编辑器中标红出错行
  ///
  /// 只检查 `@js:` / `<js>` 形式的字段（jsLib 整段都是 JS）。
  /// 纯选择器 / JSON 规则不检查，避免把正常规则误判成语法错误。
  void _scheduleSyntaxCheck(String key, String text) {
    _syntaxTimers[key]?.cancel();
    _syntaxTimers[key] = Timer(const Duration(milliseconds: 350), () {
      unawaited(_checkSyntax(key, text));
    });
  }

  Future<void> _checkSyntax(String key, String text) async {
    final js = JsSyntaxChecker.extractJs(text, forceJs: key == 'jsLib');
    final state = _codeKeys[key]?.currentState;
    if (js == null) {
      state?.setErrorLine(null, Theme.of(context).colorScheme.error);
      if (_syntaxIssues.remove(key) != null && mounted) setState(() {});
      return;
    }
    final issue = await JsSyntaxChecker.check(js);
    if (!mounted) return;
    // 同一行反复标记会触发装饰重绘；只有结果变化时才更新。
    final current = _syntaxIssues[key];
    final changed =
        current?.line != issue?.line || current?.message != issue?.message;
    if (!changed) return;
    state?.setErrorLine(issue?.line, Theme.of(context).colorScheme.error);
    setState(() {
      if (issue == null) {
        _syntaxIssues.remove(key);
      } else {
        _syntaxIssues[key] = issue;
      }
    });
  }

  /// 构建多行字段（使用 CodeForge，支持语法高亮）
  Widget _buildMultiLineItem(BuildContext context, EditEntity editEntity) {
    // 为每个字段创建或复用 CodeForgeController
    if (!_controllers.containsKey(editEntity.key)) {
      final controller = CodeForgeController();
      if (editEntity.value != null && editEntity.value!.isNotEmpty) {
        controller.text = editEntity.value!;
      }
      // 首次构建后检查一次已有内容：打开书源就能看到语法问题，
      // 不必先点进每个字段再失焦。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_checkSyntax(editEntity.key, controller.text));
      });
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
          // 编辑器容器：高度完全交给 _CodeViewWithSyntaxHighlight。
          //
          // 这里不能再套 maxHeight —— CodeForge 的行高是
          // `fontSize × textStyle.height`（默认 1.2），与列表里的
          // `_lineHeight = 20` 并不相等；外层给多了就是「底下留空」，
          // 给少了又会被裁掉。
          Container(
            width: double.infinity,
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
              minDisplayLines: _minDisplayLines,
              codeKey: _codeKeys.putIfAbsent(
                editEntity.key,
                () => GlobalKey<CodeViewState>(),
              ),
              onChanged: (value) {
                if (_fillingValues) return;
                widget.onValueChanged(editEntity.key, value);
                _scheduleSyntaxCheck(editEntity.key, value);
                // 注意：此处**不要** setState。
                // 父级重建会连带重建整个列表项，导致 CodeView 重新创建、
                // 选区丢失，表现为「选中文字时高亮不停闪烁、无法选中」。
                // 高度重算改由 _CodeViewWithSyntaxHighlight 内部监听
                // 控制器变化后自行 setState（只重建自身，选区得以保留）。
              },
              onFocusChanged: () {
                widget.onFocusChanged?.call(editEntity.key);
                // 聚焦时顺手复查一次：用户可能刚从别处粘贴进来
                _scheduleSyntaxCheck(
                  editEntity.key,
                  _controllers[editEntity.key]?.text ?? '',
                );
              },
            ),
          ),
          // 语法错误提示（行号 + 原因），同时编辑器里该行已标红
          if (_syntaxIssues[editEntity.key] case final issue?)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 14,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '第 ${issue.line} 行：${issue.friendlyMessage}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 轻量多行输入框（无语法高亮）
///
/// 行为对齐上游 `item_source_edit.xml`：一律 `textMultiLine` + 自动换行。
/// 收起态固定 [minLines] 行，聚焦后按实际内容撑开到 [maxLines] 行，
/// 超出部分由 TextField 自身滚动。
class _LightMultiLineField extends StatefulWidget {
  const _LightMultiLineField({
    required this.controller,
    required this.minLines,
    required this.onChanged,
    this.onTap,
  });

  final TextEditingController controller;
  final int minLines;
  final ValueChanged<String> onChanged;
  final VoidCallback? onTap;

  @override
  State<_LightMultiLineField> createState() => _LightMultiLineFieldState();
}

class _LightMultiLineFieldState extends State<_LightMultiLineField> {
  static const TextStyle _style = TextStyle(
    fontFamily: 'monospace',
    fontSize: 13,
    height: 1.45,
  );

  /// 单行文本的实际占位高度（与 [_style] 一致）
  ///
  /// 必须按 TextField 自己的字号/行高算。之前复用列表里的
  /// `_lineHeight = 20` 与 `_verticalPadding = 28`：2 行算成 68px，
  /// 而 TextField 文本区只有 68 - 16(padding) = 52px，
  /// 52 / 18.85 ≈ 2.76 行 —— 于是「收起 2 行」的框里露出第 3 行。
  static const double _lineHeight = 13 * 1.45; // 18.85

  /// TextField contentPadding 的上下之和
  static const double _contentVertical = 8 * 2;

  /// 下划线宽度按聚焦态的 2px 预留，避免聚焦时高度跳动
  static const double _borderWidth = 2;

  /// n 行时的精确外框高度（文本区 + 内边距 + 下划线）
  static double _heightForLines(int lines) =>
      lines * _lineHeight + _contentVertical + _borderWidth;

  final FocusNode _focusNode = FocusNode();

  /// iOS 上收起键盘后焦点会先消失；若内容已展开过就保持展开，
  /// 否则用户会看到编辑器突然缩成一行（上游 wrap_content 语义）。
  bool _hasBeenFocused = false;

  String? _cachedText;
  double? _cachedWidth;
  bool? _cachedFocused;
  double? _cachedHeight;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    widget.controller.addListener(_onTextChanged);
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus) _hasBeenFocused = true;
    if (mounted) setState(() {});
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  double _resolveHeight(String text, double maxWidth) {
    final focused = _focusNode.hasFocus;
    if (_cachedText == text &&
        _cachedWidth == maxWidth &&
        _cachedFocused == focused &&
        _cachedHeight != null) {
      return _cachedHeight!;
    }

    double height;
    if (text.isEmpty || (!focused && !_hasBeenFocused)) {
      // 未编辑过才收起；编辑过就保持按内容高度，避免 iOS 收键盘后缩成一行
      height = _heightForLines(widget.minLines);
    } else {
      // 聚焦后按内容显示**全部**行（对齐上游 wrap_content），不设上限
      final painter = TextPainter(
        text: TextSpan(text: text, style: _style),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);
      final actualLines = (painter.height / _lineHeight).ceil();
      painter.dispose();
      final lines = actualLines < widget.minLines
          ? widget.minLines
          : actualLines;
      height = _heightForLines(lines);
    }

    _cachedText = text;
    _cachedWidth = maxWidth;
    _cachedFocused = focused;
    _cachedHeight = height;
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outlineVariant;
    final primary = Theme.of(context).colorScheme.primary;
    return LayoutBuilder(
      builder: (context, constraints) {
        // TextPainter 不能拿 double.infinity 测量，否则永不换行、实际行数恒为 1
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        return SizedBox(
          height: _resolveHeight(widget.controller.text, width),
          child: TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            // null 才会自动换行；高度由外层 SizedBox 限制，超出后内部滚动
            maxLines: null,
            minLines: null,
            style: _style,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 8,
              ),
              border: UnderlineInputBorder(
                borderSide: BorderSide(color: outline),
              ),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: outline),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: primary, width: 2),
              ),
            ),
            onChanged: widget.onChanged,
            onTap: widget.onTap,
          ),
        );
      },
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
  final int minDisplayLines;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFocusChanged;

  /// 暴露给外层的 CodeView key：语法检查需要按行标错
  final GlobalKey<CodeViewState>? codeKey;

  const _CodeViewWithSyntaxHighlight({
    required super.key,
    required this.controller,
    this.hintText,
    required this.minDisplayLines,
    required this.onChanged,
    this.onFocusChanged,
    this.codeKey,
  });

  @override
  State<_CodeViewWithSyntaxHighlight> createState() =>
      _CodeViewWithSyntaxHighlightState();
}

class _CodeViewWithSyntaxHighlightState
    extends State<_CodeViewWithSyntaxHighlight> {
  late FocusNode _focusNode;

  /// iOS 收起键盘后焦点先消失：编辑过的字段保持展开高度
  bool _hasBeenFocused = false;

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
      _hasBeenFocused = true;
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

  /// CodeForge 的行高与内边距
  ///
  /// CodeForge 内部用 `fontSize × textStyle.height` 作为行高
  /// （见 code_area.dart 的 `_lineHeight = fontSize * lineHeightMultiplier`），
  /// 我们用同一套值算外层高度，才能既不裁字也不留空。
  static const double _lineHeightFactor = 1.45;

  /// 与 code_view.dart 传给 CodeForge 的 innerPadding 保持一致
  static const double _contentVertical = 8 * 2;

  double get _lineHeight =>
      AppConfig.instance.editFontScale.toDouble() * _lineHeightFactor;

  double _heightForLines(int lines) => lines * _lineHeight + _contentVertical;

  /// 使用 TextPainter 测量文本实际高度（包含自动换行）
  ///
  /// 收起态按 [minDisplayLines]；聚焦后按内容显示**全部**行（对齐上游
  /// wrap_content），不设上限。
  double _calculateHeight(String text, double maxWidth) {
    final focused = _focusNode.hasFocus;

    // 缓存命中检查（聚焦状态会影响行数，必须参与比较）
    if (_cachedText == text &&
        _cachedWidth == maxWidth &&
        _cachedFocused == focused &&
        _cachedHeight != null) {
      return _cachedHeight!;
    }

    double h;
    if (text.isEmpty || (!focused && !_hasBeenFocused)) {
      h = _heightForLines(widget.minDisplayLines);
    } else {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: AppConfig.instance.editFontScale.toDouble(),
            height: _lineHeightFactor,
          ),
        ),
        textAlign: TextAlign.left,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);
      final actualLines = (painter.height / _lineHeight).ceil();
      painter.dispose();
      final lines = actualLines < widget.minDisplayLines
          ? widget.minDisplayLines
          : actualLines;
      h = _heightForLines(lines);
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
          // TextPainter 不能拿 double.infinity 测量，否则永不换行、行数恒为 1
          final availableWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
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
                  key: widget.codeKey,
                  controller: widget.controller,
                  hintText: widget.hintText,
                  // 源编辑页已有页面级 KeyboardToolPop，CodeView 不再重复显示。
                  enableKeyboardShortcuts: false,
                  // 补全只在**聚焦（编辑模式）**下开启。
                  //
                  // code_forge 的候选列表画在编辑器自身 Stack 里（Positioned +
                  // Card），Stack 默认硬裁剪：收起态只有 2 行高，弹层会被裁成
                  // 一条深蓝空白条。聚焦后高度按内容展开（上限 14 行），
                  // 弹层有足够空间正常显示，于是两者可以兼得。
                  autoComplete: _focusNode.hasFocus,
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

/// 大字段弹窗里的普通输入框快捷栏回调
class _DialogKeyboardCallback implements KeyboardToolCallback {
  const _DialogKeyboardCallback(this.controller);

  final TextEditingController controller;

  @override
  List<KeyboardHelpAction> helpActions() => const [];

  @override
  void sendText(String text) {
    if (text.isEmpty) return;
    KeyboardShortcutBar.insertIntoTextField(controller, text);
  }

  @override
  void onHelpActionSelect(String action) {}
}
