library;

import 'package:flutter/foundation.dart';
import 'package:keyboard_actions/keyboard_actions.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/config/app_config.dart';
import '../../../helpers/ui/display_safety.dart';
import '../../../utils/app_i18n.dart';
import '../keyboard/keyboard_shortcut_bar.dart';

/// 共用浏览器底栏。
///
/// 供浏览器页、单 URL 订阅源页、RSS 正文页和半屏书源 WebView 使用。
/// 目标是提供接近真实浏览器的地址栏与导航能力，同时只依赖回调，不绑定
/// 具体页面状态。
class BrowserChromeBar extends StatefulWidget {
  const BrowserChromeBar({
    super.key,
    required this.url,
    this.canGoBack = false,
    this.canGoForward = false,
    this.isLoading = false,
    this.progress,
    this.onBack,
    this.onForward,
    this.onReload,
    this.onStop,
    this.onHistory,
    this.onCopy,
    this.onShare,
    this.onOpenExternal,
    this.onUrlSubmitted,
    this.onUserAgentModeChanged,
  });

  final String url;
  final bool canGoBack;
  final bool canGoForward;
  final bool isLoading;

  /// 0.0 - 1.0。为空且 [isLoading] 为 true 时显示不确定进度。
  final ValueListenable<double>? progress;

  final VoidCallback? onBack;
  final VoidCallback? onForward;
  final VoidCallback? onReload;
  final VoidCallback? onStop;
  final VoidCallback? onHistory;
  final VoidCallback? onCopy;
  final VoidCallback? onShare;
  final VoidCallback? onOpenExternal;
  final ValueChanged<String>? onUrlSubmitted;
  final ValueChanged<bool>? onUserAgentModeChanged;

  @override
  State<BrowserChromeBar> createState() => _BrowserChromeBarState();
}

class _BrowserChromeBarState extends State<BrowserChromeBar> {
  late final TextEditingController _controller;
  final FocusNode _urlFocusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.url);
  }

  @override
  void didUpdateWidget(covariant BrowserChromeBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.url != oldWidget.url && !_focused) {
      _controller.text = widget.url;
    }
  }

  @override
  void dispose() {
    _urlFocusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    _focused = false;
    FocusScope.of(context).unfocus();
    widget.onUrlSubmitted?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = widget.progress;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.isLoading)
          SizedBox(
            height: 2,
            child: progress == null
                ? const LinearProgressIndicator(minHeight: 2)
                : ValueListenableBuilder<double>(
                    valueListenable: progress,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value > 0 && value < 1 ? value : null,
                      minHeight: 2,
                    ),
                  ),
          ),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(top: BorderSide(color: theme.dividerColor)),
          ),
          // 背景铺到屏幕底，内容整体抬到 Home Indicator 以上；
          // 固定 52 高度再套 SafeArea 会把按钮压缩到十几像素。
          child: Padding(
            padding: EdgeInsets.only(
              bottom: DisplaySafety.bottomContentInsetOf(context),
            ),
            child: SizedBox(
              height: 52,
              child: Row(
                children: [
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    tooltip: AppI18n.t('prev_page'),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 40,
                    ),
                    onPressed: widget.canGoBack ? widget.onBack : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.arrow_forward),
                    tooltip: AppI18n.t('next_page'),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 40,
                    ),
                    onPressed: widget.canGoForward ? widget.onForward : null,
                  ),
                  Expanded(
                    child: KeyboardField(
                      focusNode: _urlFocusNode,
                      footer: KeyboardShortcutBar.browserFooter(
                        _controller,
                        _urlFocusNode,
                      ),
                      showBar: false,
                      child: TextField(
                        focusNode: _urlFocusNode,
                        controller: _controller,
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.go,
                        onSubmitted: (_) => _submit(),
                        onTap: () {
                          _focused = true;
                          _controller.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: _controller.text.length,
                          );
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: theme.colorScheme.surfaceContainerHighest,
                          hintText: AppI18n.t('search_or_enter_url'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 40,
                    ),
                    icon: Icon(widget.isLoading ? Icons.close : Icons.refresh),
                    tooltip: widget.isLoading
                        ? AppI18n.t('stop')
                        : AppI18n.t('refresh'),
                    onPressed: widget.isLoading
                        ? widget.onStop
                        : widget.onReload,
                  ),
                  if (widget.onHistory != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 40,
                      ),
                      icon: const Icon(Icons.history),
                      tooltip: AppI18n.t('history'),
                      onPressed: widget.onHistory,
                    ),
                  PopupMenuButton<String>(
                    iconColor: theme.colorScheme.onSurfaceVariant,
                    tooltip: AppI18n.t('menu'),
                    onSelected: (value) {
                      switch (value) {
                        case 'copy':
                          widget.onCopy?.call();
                        case 'share':
                          widget.onShare?.call();
                        case 'external':
                          widget.onOpenExternal?.call();
                        case 'siteMode':
                          final mobile = !AppConfig.instance.browserMobileSite;
                          AppConfig.instance.browserMobileSite = mobile;
                          widget.onUserAgentModeChanged?.call(mobile);
                      }
                    },
                    itemBuilder: (_) => [
                      if (widget.onCopy != null)
                        PopupMenuItem(
                          value: 'copy',
                          child: Text(AppI18n.t('copy_url')),
                        ),
                      if (widget.onShare != null)
                        PopupMenuItem(
                          value: 'share',
                          child: Text(AppI18n.t('share')),
                        ),
                      if (widget.onOpenExternal != null)
                        PopupMenuItem(
                          value: 'external',
                          child: Text(AppI18n.t('open_in_external_browser')),
                        ),
                      PopupMenuItem(
                        value: 'siteMode',
                        child: Text(
                          AppI18n.t(
                            AppConfig.instance.browserMobileSite
                                ? 'desktop_site'
                                : 'mobile_site',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
