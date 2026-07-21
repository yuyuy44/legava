/// 自动完成文本视图 - 对应原项目的 AutoCompleteTextView.kt
///
/// 功能（对齐原项目 Line 23-79）：
/// - 提供自动完成建议（enoughToFilter 恒为 true，空文本也显示全部选项）
/// - 下拉项支持删除按钮（delCallBack 不为 null 时显示，对应 ivDelete.visible/gone）
/// - 使用主题强调色着色（对应 init { applyTint(context.accentColor) }）
/// - setFilterValues 通过 options 参数对应
library;

import 'package:flutter/material.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';

/// 自动完成文本视图（对齐原项目 AutoCompleteTextView.kt Line 23-79）
class AppAutoCompleteTextView extends StatefulWidget {
  /// 选项列表（对应原项目 setFilterValues 设置的 adapter 数据）
  final List<String> options;

  /// 选择回调（对应原项目 OnItemClickListener）
  final ValueChanged<String>? onSelected;

  /// 提示文本
  final String? hintText;

  /// 删除单条记录回调（对应原项目 delCallBack）
  ///
  /// 设置后下拉项右侧显示删除按钮，点击删除该项并触发回调。
  /// 不设置（null）时不显示删除按钮（对应原项目 ivDelete.gone()）。
  final ValueChanged<String>? delCallBack;

  const AppAutoCompleteTextView({
    super.key,
    required this.options,
    this.onSelected,
    this.hintText,
    this.delCallBack,
  });

  @override
  State<AppAutoCompleteTextView> createState() =>
      _AppAutoCompleteTextViewState();
}

class _AppAutoCompleteTextViewState extends State<AppAutoCompleteTextView> {
  /// 内部可变选项列表（对应原项目 ArrayAdapter 的可变数据集）
  ///
  /// 删除按钮点击时从此列表移除（对应原项目 remove(it)），
  /// 同时通过 delCallBack 通知调用方更新数据源。
  late List<String> _options;

  /// 文本控制器
  late final TextEditingController _controller;

  /// 焦点节点
  late final FocusNode _focusNode;

  /// 下拉浮层（对应原项目 popup dropdown）
  OverlayEntry? _overlayEntry;

  /// 用于定位下拉浮层
  final LayerLink _layerLink = LayerLink();

  /// 文本框 key（用于获取宽度以对齐下拉浮层）
  final GlobalKey _textFieldKey = GlobalKey();

  /// 当前过滤后的选项
  List<String> _filteredOptions = [];

  @override
  void initState() {
    super.initState();
    _options = List<String>.from(widget.options);
    _controller = TextEditingController();
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChanged);
    _controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant AppAutoCompleteTextView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.options != oldWidget.options) {
      _options = List<String>.from(widget.options);
      _filterOptions();
      _overlayEntry?.markNeedsBuild();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _controller.removeListener(_onTextChanged);
    _hideOverlay();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 焦点变化（对应原项目 onTouchEvent: showDropDown / dismissDropDown）
  void _onFocusChanged() {
    if (_focusNode.hasFocus) {
      _filterOptions();
      _showOverlay();
    } else {
      _hideOverlay();
    }
  }

  /// 文本变化（对应原项目 ArrayAdapter.getFilter 过滤）
  void _onTextChanged() {
    _filterOptions();
    if (!_focusNode.hasFocus) return;
    if (_filteredOptions.isEmpty) {
      _hideOverlay();
    } else if (_overlayEntry != null) {
      _overlayEntry!.markNeedsBuild();
    } else {
      _showOverlay();
    }
  }

  /// 过滤选项
  void _filterOptions() {
    final text = _controller.text.toLowerCase();
    // 对齐原项目 enoughToFilter() = true：文本为空时也显示全部选项
    if (text.isEmpty) {
      _filteredOptions = List<String>.from(_options);
    } else {
      _filteredOptions = _options
          .where((option) => option.toLowerCase().contains(text))
          .toList();
    }
  }

  /// 显示下拉浮层（对应原项目 showDropDown()）
  void _showOverlay() {
    _hideOverlay();
    if (_filteredOptions.isEmpty) return;
    _overlayEntry = OverlayEntry(builder: _buildOverlay);
    Overlay.of(context).insert(_overlayEntry!);
  }

  /// 隐藏下拉浮层
  void _hideOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  /// 删除单条记录（对应原项目 Line 69-75: ivDelete.setOnClickListener）
  void _onDelete(String value) {
    setState(() {
      // 对齐原项目 remove(it)：从适配器数据集移除
      _options.remove(value);
    });
    _filterOptions();
    // 对齐原项目 delCallBack?.invoke(it)
    widget.delCallBack?.call(value);
    // 对齐原项目 showDropDown()：刷新下拉列表
    if (_filteredOptions.isEmpty) {
      _hideOverlay();
    } else {
      _overlayEntry?.markNeedsBuild();
    }
  }

  /// 构建下拉浮层
  Widget _buildOverlay(BuildContext context) {
    final accentColor = Color(ThemeConfig.getAccentColor());
    // 获取文本框宽度以对齐下拉浮层
    final renderBox =
        _textFieldKey.currentContext?.findRenderObject() as RenderBox?;
    final width = renderBox?.size.width ?? 200.0;
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _layerLink,
        targetAnchor: Alignment.bottomLeft,
        followerAnchor: Alignment.topLeft,
        offset: const Offset(0, 4),
        child: Material(
          elevation: 4.0,
          child: SizedBox(
            width: width,
            height: 200.0,
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: _filteredOptions.length,
              itemBuilder: (context, index) {
                final option = _filteredOptions[index];
                return _buildOptionItem(option, accentColor);
              },
            ),
          ),
        ),
      ),
    );
  }

  /// 构建下拉项（对齐原项目 MyAdapter.getView + item_1line_text_and_del.xml）
  Widget _buildOptionItem(String option, Color accentColor) {
    return InkWell(
      onTap: () {
        // 对齐原项目 OnItemClickListener：选中后填入文本框
        _controller.text = option;
        _controller.selection = TextSelection.fromPosition(
          TextPosition(offset: option.length),
        );
        widget.onSelected?.call(option);
        _hideOverlay();
      },
      child: Padding(
        // 对齐原项目 item_1line_text_and_del.xml: padding 6dp
        padding: const EdgeInsets.all(6.0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                option,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // 对齐原项目 Line 68:
            // if (delCallBack != null) ivDelete.visible() else ivDelete.gone()
            if (widget.delCallBack != null)
              // 对齐原项目 iv_delete: 24x24dp, ic_clear_all(垃圾桶图标), tint accentColor
              GestureDetector(
                onTap: () => _onDelete(option),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 24.0,
                  height: 24.0,
                  child: Icon(
                    Icons.delete,
                    size: 24.0,
                    color: accentColor,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 Line 31: applyTint(context.accentColor)
    final accentColor = Color(ThemeConfig.getAccentColor());
    return CompositedTransformTarget(
      link: _layerLink,
      child: TextField(
        key: _textFieldKey,
        controller: _controller,
        focusNode: _focusNode,
        // 对齐原项目 applyTint(accentColor)：光标使用强调色
        cursorColor: accentColor,
        onTap: () {
          // 对齐原项目 onTouchEvent ACTION_DOWN: showDropDown()
          // 已聚焦但浮层已隐藏时重新显示；未聚焦时由 _onFocusChanged 处理
          if (_focusNode.hasFocus && _overlayEntry == null) {
            _filterOptions();
            _showOverlay();
          }
        },
        decoration: InputDecoration(
          hintText: widget.hintText,
          // 对齐原项目 applyTint(accentColor)：聚焦下划线使用强调色
          focusedBorder: UnderlineInputBorder(
            borderSide: BorderSide(color: accentColor),
          ),
        ),
      ),
    );
  }
}
