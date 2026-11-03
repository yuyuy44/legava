library;

import 'dart:async';

import 'package:code_forge/code_forge.dart';
import 'package:flutter/material.dart';
import 'package:legava/ui/widget/code/code_view.dart'; // CodeView
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import 'package:legava/ui/qrcode/qrcode_result.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'book_source_debug_view_model.dart';

part 'book_source_debug_activity_parts.dart';

/// 书源调试页面 - 对应原 Android 项目的 BookSourceDebugActivity.kt
class BookSourceDebugScreen extends ConsumerStatefulWidget {
  final String bookSourceUrl;

  const BookSourceDebugScreen({super.key, required this.bookSourceUrl});

  @override
  ConsumerState<BookSourceDebugScreen> createState() =>
      _BookSourceDebugScreenState();
}

class _BookSourceDebugScreenState extends ConsumerState<BookSourceDebugScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();

  /// 是否显示帮助视图（对应原项目 openOrCloseHelp）
  bool _showHelp = true;

  /// 长按面板按钮弹出分类选择期间，抑制「失焦收起面板」
  ///
  /// 原项目 Android 里长按 textFx 不会让 SearchView 失焦，所以面板能留住；
  /// Flutter 里长按面板按钮（非输入框）必然让输入框失焦，若不抑制，
  /// 200ms 后整个面板被移除，表现为「长按就收起、分类选择弹不出来」。
  bool _suppressHelpCollapse = false;

  /// 分类选择弹窗是否正在显示（松手复位时据此决定是否还能收起面板）
  bool _exploreKindSheetOpen = false;

  /// 点击输入框**之前**帮助面板是否已显示
  ///
  /// 面板显示时输入框本身没有焦点，点击只会触发「获焦 → 面板显示」，
  /// 单看 _showHelp 无法区分「这次点击该显示还是该收起」。
  /// 用指针按下的瞬间记录一次，就能实现「再点一次收起」的切换。
  bool _helpShownBeforeTap = false;

  /// 点击输入框：面板已显示则收起，否则交给焦点监听去显示
  void _onSearchFieldTap() {
    if (!_helpShownBeforeTap) return;
    _searchFocusNode.unfocus();
    setState(() => _showHelp = false);
  }

  /// checkKeyWord 文本（对应原项目 textMy）
  String _checkKeyWord = AppI18n.t('my');

  @override
  void initState() {
    super.initState();
    // 初始化调试（对应原项目 onActivityCreated Line 47-61）
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final bookSource = await ref
          .read(bookSourceDebugProvider(widget.bookSourceUrl).notifier)
          .init();
      if (bookSource != null && mounted) {
        await _initHelpView(bookSource);
      }
    });

    // 监听搜索框焦点变化（对应原项目 setOnQueryTextFocusChangeListener Line 86-88）
    //
    // 注意失焦的处理不能直接 setState 收起：点击帮助面板里的按钮时，
    // 输入框会先失焦 —— 若立刻把 _showHelp 置 false，面板会在按钮的
    // onTap 生效前消失，表现为「面板弹出来但按钮点不动」。
    // 原项目 Android 的 View.onClick 先于焦点变化处理，所以没这个问题；
    // Flutter 里让收起延后一拍，点击就能先落地（按钮自身也会关面板）。
    _searchFocusNode.addListener(() {
      if (!mounted) return;
      if (_searchFocusNode.hasFocus) {
        setState(() => _showHelp = true);
        return;
      }
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        if (mounted && !_searchFocusNode.hasFocus && !_suppressHelpCollapse) {
          setState(() => _showHelp = false);
        }
      });
    });
  }

  /// 初始化帮助视图（对应原项目 initHelpView Line 93-122）
  Future<void> _initHelpView(dynamic bookSource) async {
    // 设置 checkKeyWord（对应原项目 Line 94-98）
    final checkKeyWord = bookSource.ruleSearch?.checkKeyWord;
    if (checkKeyWord != null && checkKeyWord.trim().isNotEmpty) {
      _checkKeyWord = checkKeyWord;
    }

    // 加载发现分类（对应原项目 initExploreKinds Line 121）
    final hasError = await ref
        .read(bookSourceDebugProvider(widget.bookSourceUrl).notifier)
        .loadExploreKinds();
    if (hasError && mounted) {
      // 关闭帮助视图并清除搜索框焦点
      // 对应原项目: openOrCloseHelp(false); searchView.clearFocus();
      setState(() => _showHelp = false);
      _searchFocusNode.unfocus();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 开始搜索（对应原项目 startSearch Line 182-189）
  void _startSearch(String key) {
    if (key.isEmpty) {
      key = 'my'.getString(context);
    }
    ref
        .read(bookSourceDebugProvider(widget.bookSourceUrl).notifier)
        .clearLogs();
    unawaited(
      ref
          .read(bookSourceDebugProvider(widget.bookSourceUrl).notifier)
          .startDebug(
            key,
            // start 回调：显示加载状态（对应原项目 binding.rotateLoading.visible()）
            start: () {
              ref
                  .read(bookSourceDebugProvider(widget.bookSourceUrl).notifier)
                  .setLoading(true);
            },
            // error 回调：显示错误提示（对应原项目 toastOnUi("未获取到书源")）
            error: () {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('no_book_source_loaded'.getString(context)),
                  ),
                );
              }
            },
          ),
    );
  }

  /// 前缀自动补全（对应原项目 prefixAutoComplete Line 158-169）
  void _prefixAutoComplete(String prefix) {
    final query = _searchController.text;
    if (query.isEmpty || query.length <= 2) {
      _searchController.text = prefix;
      _searchController.selection = TextSelection.fromPosition(
        TextPosition(offset: prefix.length),
      );
    } else {
      if (!query.startsWith(prefix)) {
        _searchController.text = '$prefix$query';
        _searchController.selection = TextSelection.fromPosition(
          TextPosition(offset: '$prefix$query'.length),
        );
      }
      // 提交搜索
      _startSearch(_searchController.text);
    }
  }

  /// 显示源码对话框（对应原项目 showDialogFragment(TextDialog("html", src))）
  void _showSourceDialog(String title, String content) =>
      _showSourceDialogImpl(state: this, title: title, content: content);

  /// 显示帮助对话框（对应原项目 showHelp("debugHelp")）
  void _showHelpDialog() => _showHelpDialogImpl(state: this);

  /// 显示发现分类选择器（对应原项目 textFx.onLongClick selector）
  void _showExploreKindSelector() {
    final notifier = ref.read(
      bookSourceDebugProvider(widget.bookSourceUrl).notifier,
    );
    final state = ref.read(bookSourceDebugProvider(widget.bookSourceUrl));
    final titles = notifier.getExploreKindTitles();

    if (titles.isEmpty) return;

    // 从面板长按进入时输入框必然失焦：先抑制面板自动收起，
    // 等分类弹窗关闭再放开，否则「长按 → 面板消失」。
    _suppressHelpCollapse = true;
    _exploreKindSheetOpen = true;
    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'select_explore'.getString(context),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const Divider(height: 1),
              // 分类可能几十上百个（按类型/字母铺满），必须可滚动：
              // 平铺进 Column 会超出 bottom sheet 的高度限制，
              // 报 BOTTOM OVERFLOWED BY n PIXELS。
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: titles.length,
                  itemBuilder: (context, index) => ListTile(
                    title: Text(titles[index]),
                    selected: index == state.selectedExploreIndex,
                    onTap: () {
                      notifier.selectExploreKind(index);
                      if (!mounted) return;
                      Navigator.of(context).pop();
                      // 选择后自动搜索（对应原项目 searchView.setQuery）
                      final exploreText = notifier.getExploreKindText();
                      if (exploreText != null) {
                        _searchController.text = exploreText;
                        _startSearch(exploreText);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ).whenComplete(() {
        _exploreKindSheetOpen = false;
        _suppressHelpCollapse = false;
      }),
    );
  }

  /// JS 控制台：在书源 runtime 里执行任意语句
  ///
  /// 书源出现「规则返回 null / 缺某个方法」时，只看日志很难定位到具体
  /// 表达式。这里复用书源自己的 jsLib 与 bindings（java/source/baseUrl），
  /// 输入即可求值并显示返回结果。
  ///
  /// 支持多行：整段作为一个脚本执行，返回**最后一个表达式**的完成值；
  /// 需要多个结果时让脚本返回数组（如 `[a, b, c]`）。
  Future<void> _openJsConsole() async {
    final source = ref
        .read(bookSourceDebugProvider(widget.bookSourceUrl))
        .bookSource;
    if (source == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_book_source_loaded'.getString(context))),
      );
      return;
    }

    // 输入框留空，示例走 hintText，避免用户要先删掉默认文本
    final input = TextEditingController();
    CodeForgeController? codeController;
    var useCodeForge = await _jsConsoleUseCodeForge();
    if (!mounted) return;
    var edited = '';
    var resultText = '';
    var running = false;

    await showDialog<void>(
      context: context,
      // 与书源编辑页一致：控制台里通常已经敲了一半的语句，误点外部就全丢
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('JS 控制台'),
          content: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.sizeOf(ctx).height * 0.55,
            child: Column(
              children: [
                // 与书源编辑页的大字段编辑器保持一致的开关：
                // 默认 TextField（换行/滚动都正常），打开后换 CodeForge。
                Row(
                  children: [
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
                          // 切换前取出当前内容，避免丢失已输入的语句
                          edited = useCodeForge
                              ? (codeController?.text ?? edited)
                              : input.text;
                          if (value) {
                            codeController ??= CodeForgeController();
                            codeController!.text = edited;
                          } else {
                            input.text = edited;
                          }
                          unawaited(_setJsConsoleUseCodeForge(value));
                          setDialogState(() => useCodeForge = value);
                        },
                      ),
                    ),
                  ],
                ),
                Expanded(
                  flex: 2,
                  child: useCodeForge
                      ? CodeView(
                          controller: codeController ??= CodeForgeController()
                            ..text = edited,
                          hintText: _jsConsoleHint,
                          onChanged: (value) => edited = value,
                        )
                      : TextField(
                          controller: input,
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            isDense: true,
                            hintText: _jsConsoleHint,
                          ),
                          onChanged: (value) => edited = value,
                        ),
                ),
                // 清除按钮放在编辑框与输出框之间，靠右
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: running
                        ? null
                        : () {
                            edited = '';
                            input.clear();
                            if (codeController != null) {
                              codeController!.text = '';
                            }
                            setDialogState(() => resultText = '');
                          },
                    child: const Text('清除'),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Theme.of(ctx).dividerColor),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        resultText.isEmpty
                            ? (running ? '执行中…' : '（首次执行需要加载 jsLib，可能稍慢）')
                            : resultText,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('close'.getString(context)),
            ),
            FilledButton(
              onPressed: running
                  ? null
                  : () async {
                      final code = useCodeForge
                          ? (codeController?.text ?? edited)
                          : input.text;
                      // 先清掉上一次结果，避免执行失败时新旧混在一起
                      setDialogState(() {
                        resultText = '';
                        running = true;
                      });
                      // 让「执行中…」这一帧真正画出来：
                      // evalJSAsync 内部是同步求值，会一直占住 UI 线程，
                      // 仅让出微任务（Duration.zero）不足以触发一次绘制，
                      // 必须等当前帧结束。
                      await WidgetsBinding.instance.endOfFrame;
                      // 按顶层语句切分（不是按行）：IIFE、跨行对象字面量
                      // 必须整体求值，否则语法错误
                      final statements = _splitStatements(code);
                      final results = <String>[];
                      for (final stmt in statements) {
                        try {
                          final rule = AnalyzeRule(source: source);
                          final ret = await rule.evalJSAsync(stmt);
                          results.add('$stmt  →  ${ret?.toString() ?? 'null'}');
                        } catch (e) {
                          results.add('$stmt  →  Error: $e');
                        }
                      }
                      if (ctx.mounted) {
                        setDialogState(() {
                          resultText = results.isEmpty
                              ? '（没有可执行的语句）'
                              : results.join('\n');
                          running = false;
                        });
                      }
                    },
              child: const Text('执行'),
            ),
          ],
        ),
      ),
    );
    input.dispose();
    codeController?.dispose();
  }

  /// JS 控制台输入框的提示文本
  static const String _jsConsoleHint =
      '// 每行一个表达式，逐行执行、逐行输出\n'
      '// 例：FQ_pickBooks(java, source, "0", "101", 1).length';

  /// JS 控制台是否使用 CodeForge 编辑器（持久化）
  static const String _jsConsoleCodeForgeKey = 'js_console_use_codeforge';

  Future<bool> _jsConsoleUseCodeForge() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_jsConsoleCodeForgeKey) ?? false;
  }

  Future<void> _setJsConsoleUseCodeForge(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_jsConsoleCodeForgeKey, value);
  }

  /// 把脚本按「顶层语句」切分
  ///
  /// 直接按行切会把 `(function(){ ... })()` 和跨行的对象字面量拆散，
  /// 每段单独求值必然语法错误。这里按括号深度切：只有深度为 0 时的
  /// `;` 或换行才是分隔点，字符串与注释内部不切。
  static List<String> _splitStatements(String code) {
    final out = <String>[];
    final buf = StringBuffer();
    var depth = 0;
    var i = 0;
    final n = code.length;
    var quote = '';
    var inLineComment = false;
    var inBlockComment = false;

    void flush() {
      final stmt = buf.toString().trim();
      if (stmt.isNotEmpty && stmt != ';') out.add(stmt);
      buf.clear();
    }

    while (i < n) {
      final c = code[i];
      final next = i + 1 < n ? code[i + 1] : '';
      if (inLineComment) {
        buf.write(c);
        if (c == '\n') {
          inLineComment = false;
          if (depth == 0) flush();
        }
        i++;
        continue;
      }
      if (inBlockComment) {
        buf.write(c);
        if (c == '*' && next == '/') {
          buf.write('/');
          i += 2;
          inBlockComment = false;
          continue;
        }
        i++;
        continue;
      }
      if (quote.isNotEmpty) {
        buf.write(c);
        if (c == '\\' && next.isNotEmpty) {
          buf.write(next);
          i += 2;
          continue;
        }
        if (c == quote) quote = '';
        i++;
        continue;
      }
      if (c == '/' && next == '/') {
        buf.write('//');
        i += 2;
        inLineComment = true;
        continue;
      }
      if (c == '/' && next == '*') {
        buf.write('/*');
        i += 2;
        inBlockComment = true;
        continue;
      }
      if (c == "'" || c == '"' || c == '`') {
        quote = c;
        buf.write(c);
        i++;
        continue;
      }
      if (c == '{' || c == '(' || c == '[') {
        depth++;
        buf.write(c);
        i++;
        continue;
      }
      if (c == '}' || c == ')' || c == ']') {
        if (depth > 0) depth--;
        buf.write(c);
        i++;
        continue;
      }
      if (depth == 0 && (c == ';' || c == '\n')) {
        buf.write(c);
        flush();
        i++;
        continue;
      }
      buf.write(c);
      i++;
    }
    flush();
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookSourceDebugProvider(widget.bookSourceUrl));
    final notifier = ref.read(
      bookSourceDebugProvider(widget.bookSourceUrl).notifier,
    );
    // AppBar 内的 TextField 不继承前景色，需显式取，否则对比度不对
    final theme = Theme.of(context);
    final appBarForeground =
        theme.appBarTheme.foregroundColor ?? theme.colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(
        // 搜索框嵌入 AppBar（对应原项目 TitleBar + SearchView）
        title: Listener(
          // 只旁听指针按下，不抢输入框的手势
          onPointerDown: (_) => _helpShownBeforeTap = _showHelp,
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onTap: _onSearchFieldTap,
            decoration: InputDecoration(
              hintText: 'search_book_key'.getString(context),
              border: InputBorder.none,
              hintStyle: TextStyle(
                // AppBar 背景是主题色，提示文本要用 AppBar 前景色
                color: appBarForeground.withValues(alpha: 0.7),
              ),
              // 更换发现标签：输入框右侧的图标，弹出分类列表，
              // 选中后立即用它开始调试（对应原项目 textFx 长按的 selector）。
              // 只有多分类时才显示；没有分类的书源不占位。
              //
              // 尺寸必须收紧：IconButton 默认 48x48，塞进 AppBar 的
              // 56 高 title 里会把 TextField 撑高，导致整行
              // 「BOTTOM OVERFLOWED BY n PIXELS」。这里给 32 的约束 + 20 的图标。
              suffixIconConstraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              suffixIcon: notifier.getExploreKindTitles().length > 1
                  ? IconButton(
                      icon: Icon(Icons.list_alt, color: appBarForeground),
                      tooltip: 'change_explore_kind'.getString(context),
                      onPressed: _showExploreKindSelector,
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                    )
                  : null,
            ),
            style: TextStyle(
              // 同上：TextField 不继承 AppBar 的 foregroundColor，
              // 用 onSurface 在主题色背景上对比度不对
              color: appBarForeground,
              fontSize: 16,
            ),
            onSubmitted: (value) {
              _searchFocusNode.unfocus();
              setState(() => _showHelp = false);
              _startSearch(
                value.trim().isEmpty ? 'my'.getString(context) : value.trim(),
              );
            },
          ),
        ),
        actions: [
          // 扫描二维码（对应原项目 menu_scan + qrCodeResult）
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              final result = await QrCodeResult.launch(context);
              if (!mounted) return;
              if (result != null && result.isNotEmpty) {
                // 扫描结果作为搜索关键词进行调试（对应原项目 startSearch(it)）
                _searchController.text = result;
                _searchFocusNode.unfocus();
                setState(() => _showHelp = false);
                _startSearch(result);
              }
            },
            tooltip: 'scan_qr_code'.getString(context),
          ),
          // JS 控制台：直接对书源 runtime 求值，便于定位「规则返回 null」
          IconButton(
            icon: const Icon(Icons.terminal),
            onPressed: _openJsConsole,
            tooltip: 'JS 控制台',
          ),
          // 更多菜单（对应原项目 onCompatCreateOptionsMenu）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) => _onMenuItemSelected(value, state, notifier),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'menu_search_src',
                child: Text('search_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_book_src',
                child: Text('boo_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_toc_src',
                child: Text('toc_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_content_src',
                child: Text('content_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_refresh_explore',
                child: Text('refresh_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_help',
                child: Text('help'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 帮助视图（对应原项目 help 布局 Line 39-205）
          // 仅在搜索框有焦点时显示
          if (_showHelp) _buildHelpView(state, notifier),

          // 加载状态
          // 对齐原项目 BookSourceDebugActivity.kt:67:
          //   binding.rotateLoading.loadingColor = accentColor
          if (state.isLoading)
            LinearProgressIndicator(color: Color(ThemeConfig.getAccentColor()))
          else if (state.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  state.error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            ),

          // 调试日志列表（对应原项目 RecyclerView + Adapter）
          Expanded(
            child: state.logs.isEmpty
                ? EmptyView(text: 'waiting_debug'.getString(context))
                : ListView.builder(
                    controller: _scrollController,
                    itemCount: state.logs.length,
                    itemBuilder: (context, index) {
                      final log = state.logs[index];
                      return _DebugLogItem(log: log);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// 构建帮助视图（对应原项目 activity_source_debug.xml 中的 help 布局）
  Widget _buildHelpView(
    BookSourceDebugState state,
    BookSourceDebugNotifier notifier,
  ) {
    // 获取发现分类文本
    final exploreText =
        notifier.getExploreKindText() ?? 'system_demo_url'.getString(context);
    final hasExploreError = exploreText.startsWith('ERROR:');
    final theme = Theme.of(context);

    // Listener 只旁听指针事件、不参与手势竞技场，所以面板里按钮的
    // 点击/长按都不受影响。
    //
    // 为什么要「按下即抑制」：指针一落下输入框就失焦，若等长按（500ms）
    // 触发时才抑制，200ms 的收起定时器早已把面板移除，长按回调根本轮不到。
    return Listener(
      onPointerDown: (_) => _suppressHelpCollapse = true,
      onPointerUp: (_) {
        // 松手时若没有弹分类列表就放开抑制；面板本身由按钮的 onPressed 关闭。
        // 代价：点面板空白处不再自动收起（Flutter 侧无法在不抢手势的前提下
        // 区分「点面板内」和「点面板外」，这里优先保证长按可用）。
        if (!_exploreKindSheetOpen) {
          _suppressHelpCollapse = false;
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        color: theme.colorScheme.surfaceContainerHighest,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 调试搜索说明
            Text(
              'debug_search_hint'.getString(context),
              style: TextStyle(color: theme.hintColor, fontSize: 13),
            ),
            const SizedBox(height: 4),
            // 搜索快捷按钮行
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                // 我的按钮（对应原项目 textMy）
                _HelpButton(
                  text: _checkKeyWord,
                  onPressed: () {
                    _searchController.text = _checkKeyWord;
                    _searchFocusNode.unfocus();
                    setState(() => _showHelp = false);
                    _startSearch(_checkKeyWord);
                  },
                ),
                // 系统按钮（对应原项目 textXt）
                _HelpButton(
                  text: 'system_label'.getString(context),
                  onPressed: () {
                    _searchController.text = 'system_label'.getString(context);
                    _searchFocusNode.unfocus();
                    setState(() => _showHelp = false);
                    _startSearch('system_label'.getString(context));
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 调试发现说明
            Text(
              'debug_explore_hint'.getString(context),
              style: TextStyle(color: theme.hintColor, fontSize: 13),
            ),
            const SizedBox(height: 4),
            // 发现按钮（对应原项目 textFx）
            _HelpButton(
              text: exploreText,
              onPressed: hasExploreError
                  ? null
                  : () {
                      _searchController.text = exploreText;
                      _searchFocusNode.unfocus();
                      setState(() => _showHelp = false);
                      _startSearch(exploreText);
                    },
              onLongPress: () => _showExploreKindSelector(),
            ),
            const SizedBox(height: 8),

            // 调试详情页说明
            Text(
              'debug_detail_hint'.getString(context),
              style: TextStyle(color: theme.hintColor, fontSize: 13),
            ),
            const SizedBox(height: 4),
            // 详情按钮（对应原项目 textInfo）
            _HelpButton(
              text: 'https://m.qidian.com/book/1015609210',
              onPressed: () {
                final query = _searchController.text.trim();
                if (query.isNotEmpty) {
                  _searchController.text = query;
                  _searchFocusNode.unfocus();
                  setState(() => _showHelp = false);
                  _startSearch(query);
                }
              },
            ),
            const SizedBox(height: 8),

            // 调试目录页说明
            Text(
              'debug_toc_hint'.getString(context),
              style: TextStyle(color: theme.hintColor, fontSize: 13),
            ),
            const SizedBox(height: 4),
            // 目录按钮（对应原项目 textToc）
            _HelpButton(
              text: '++https://www.zhaishuyuan.com/read/30394',
              onPressed: () => _prefixAutoComplete('++'),
            ),
            const SizedBox(height: 8),

            // 调试正文页说明
            Text(
              'debug_content_hint'.getString(context),
              style: TextStyle(color: theme.hintColor, fontSize: 13),
            ),
            const SizedBox(height: 4),
            // 正文按钮（对应原项目 textContent）
            _HelpButton(
              text: '--https://www.zhaishuyuan.com/chapter/30394/20940996',
              onPressed: () => _prefixAutoComplete('--'),
            ),
          ],
        ),
      ),
    );
  }

  /// 菜单项选择处理（对应原项目 onCompatOptionsItemSelected Line 196-212）
  void _onMenuItemSelected(
    String value,
    BookSourceDebugState state,
    BookSourceDebugNotifier notifier,
  ) {
    switch (value) {
      case 'menu_search_src':
        _showSourceDialog('search_src'.getString(context), state.searchSrc);
        break;
      case 'menu_book_src':
        _showSourceDialog('boo_src'.getString(context), state.bookSrc);
        break;
      case 'menu_toc_src':
        _showSourceDialog('toc_src'.getString(context), state.tocSrc);
        break;
      case 'menu_content_src':
        _showSourceDialog('content_src'.getString(context), state.contentSrc);
        break;
      case 'menu_refresh_explore':
        // 对应原项目: openOrCloseHelp(true); initExploreKinds()
        unawaited(_refreshExploreKinds(notifier));
        break;
      case 'menu_help':
        _showHelpDialog();
        break;
    }
  }

  /// 刷新发现分类（对应原项目 menu_refresh_explore Line 203-208）
  ///
  /// 对应原项目: adapter.clearItems(); openOrCloseHelp(true); initExploreKinds()
  Future<void> _refreshExploreKinds(BookSourceDebugNotifier notifier) async {
    // 打开帮助视图（对应原项目 openOrCloseHelp(true)）
    setState(() => _showHelp = true);
    final hasError = await notifier.refreshExploreKinds();
    if (hasError && mounted) {
      // 关闭帮助视图并清除搜索框焦点
      // 对应原项目 initExploreKinds 错误时: openOrCloseHelp(false); searchView.clearFocus()
      setState(() => _showHelp = false);
      _searchFocusNode.unfocus();
    }
  }
}

/// 帮助按钮 Widget（对应原项目 activity_source_debug.xml 中的 TextView 按钮）
class _HelpButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  const _HelpButton({required this.text, this.onPressed, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: onPressed != null
              ? Theme.of(context).colorScheme.secondaryContainer
              : Theme.of(context).disabledColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: onPressed != null
                ? Theme.of(context).colorScheme.onSecondaryContainer
                : Theme.of(context).disabledColor,
          ),
        ),
      ),
    );
  }
}

/// 调试日志项 Widget
class _DebugLogItem extends StatelessWidget {
  final DebugLogItem log;

  const _DebugLogItem({required this.log});

  @override
  Widget build(BuildContext context) {
    // 根据状态设置颜色
    Color textColor;
    IconData? icon;

    switch (log.state) {
      case -1: // 错误
        textColor = Colors.red;
        icon = Icons.error;
        break;
      case 1000: // 完成
        textColor = Colors.green;
        icon = Icons.check_circle;
        break;
      default: // 正常
        textColor =
            Theme.of(context).textTheme.bodyMedium?.color ?? Colors.black;
        icon = Icons.info;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 4),
          Expanded(
            // 对应上游 item_log.xml：android:textIsSelectable="true"
            // （每行都可选择/复制；颜色与图标是本端的增强）
            child: SelectableText(
              log.message,
              style: TextStyle(color: textColor, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
