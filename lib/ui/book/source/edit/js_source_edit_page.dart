/// JS 单文件书源编辑页 - 对应原项目 JsSourceEditActivity.kt + CodeEditActivity
///
/// 融合上游两个页面的流程（Flutter 单页实现）：
/// - 打开时加载已有 mainJs（编辑）或内置模板（新建）
/// - 保存（直接退出）/ 保存并调试 / 保存并登录 三个出口
/// - 保存失败（校验不通过）时停留在编辑器并提示原因
library;

import 'dart:async';

import 'package:code_forge/code_forge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/app_database.dart';
import 'package:legava/models/js_source/js_source_upsert.dart';
import 'package:legava/ui/book/source/debug/book_source_debug_activity.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/code/code_edit_page.dart';
import 'package:legava/ui/widget/code/code_view.dart';
import 'package:legava/utils/app_i18n.dart';

/// JS 单文件书源编辑页
class JsSourceEditPage extends ConsumerStatefulWidget {
  /// 打开中的书源 URL（null 表示新建）
  final String? sourceUrl;

  /// 外部导入的初始源码（剪贴板/文件导入场景，优先于模板）
  final String? initialText;

  const JsSourceEditPage({super.key, this.sourceUrl, this.initialText});

  @override
  ConsumerState<JsSourceEditPage> createState() => _JsSourceEditPageState();
}

class _JsSourceEditPageState extends ConsumerState<JsSourceEditPage> {
  final GlobalKey<CodeViewState> _codeViewKey = GlobalKey<CodeViewState>();

  final CodeForgeController _controller = CodeForgeController();

  /// 初始文本（模板或已有 mainJs）
  String _initialText = '';

  /// 是否已加载完成
  bool _loaded = false;

  /// 是否正在保存
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadInitialText());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadInitialText() async {
    final url = widget.sourceUrl;
    if (url != null && url.isNotEmpty) {
      final source = await appDb.bookSourceDao.getBookSource(url);
      _initialText = source?.mainJs ?? '';
    }
    // 外部导入的源码优先（剪贴板/文件导入场景）
    if (_initialText.isEmpty && (widget.initialText ?? '').isNotEmpty) {
      _initialText = widget.initialText!;
    }
    if (_initialText.isEmpty) {
      _initialText = await rootBundle.loadString(
        'assets/js_source_template.js',
      );
    }
    if (!mounted) return;
    setState(() => _loaded = true);
  }

  /// 全屏编辑：把当前文本交给独立页，返回后写回编辑器
  Future<void> _openFullScreenEditor() async {
    final current = _codeViewKey.currentState?.getText() ?? _initialText;
    final edited = await showCodeEditPage(
      context,
      title: AppI18n.t('js_source_edit'),
      initialText: current,
    );
    if (edited == null || !mounted) return;
    // CodeView 只在初始化读 text，改写 controller 是唯一不重建组件的回写方式
    _controller.text = edited;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppI18n.t('js_source_edit')),
        actions: [
          // 全屏编辑（对应上游 CodeEditActivity：长脚本在独立页里编辑）
          IconButton(
            icon: const Icon(Icons.open_in_full),
            tooltip: AppI18n.t('full_screen'),
            onPressed: _openFullScreenEditor,
          ),
          // 保存并退出
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: AppI18n.t('save'),
            onPressed: _saving
                ? null
                : () => unawaited(_save(finishAfter: true)),
          ),
          PopupMenuButton<String>(
            tooltip: AppI18n.t('more_options'),
            onSelected: (value) {
              switch (value) {
                case 'debug':
                  unawaited(_save(finishAfter: false, thenDebug: true));
                case 'login':
                  unawaited(_save(finishAfter: false, thenLogin: true));
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'debug',
                child: Text(AppI18n.t('debug_source')),
              ),
              PopupMenuItem(value: 'login', child: Text(AppI18n.t('login'))),
            ],
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : CodeView(
              key: _codeViewKey,
              text: _initialText,
              controller: _controller,
              enableSyntaxHighlight: true,
              enableAutoIndent: true,
            ),
    );
  }

  /// 保存（对应原项目 saveSource）
  ///
  /// [finishAfter] 保存成功后退出；[thenDebug]/[thenLogin] 保存成功后
  /// 分别打开书源调试/登录页（对应上游保存后直接进入调试/登录）。
  Future<void> _save({
    bool finishAfter = true,
    bool thenDebug = false,
    bool thenLogin = false,
  }) async {
    if (_saving) return;
    final text = _codeViewKey.currentState?.getText() ?? _initialText;
    setState(() => _saving = true);
    try {
      final source = await JsSourceUpsert.save(
        text,
        openedSourceUrl: widget.sourceUrl,
      );
      if (!mounted) return;
      _showSnack(AppI18n.t('success'));
      if (thenLogin) {
        final hasLogin =
            (source.loginUrl ?? '').trim().isNotEmpty ||
            (source.loginUi ?? '').trim().isNotEmpty;
        if (!hasLogin) {
          _showSnack(AppI18n.t('source_no_login'));
          return;
        }
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SourceLoginActivity(
              sourceKey: source.bookSourceUrl,
              sourceType: 'bookSource',
            ),
          ),
        );
        return;
      }
      if (thenDebug) {
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                BookSourceDebugScreen(bookSourceUrl: source.bookSourceUrl),
          ),
        );
        return;
      }
      if (finishAfter && mounted) {
        Navigator.of(context).pop(source.bookSourceUrl);
      }
    } catch (e) {
      if (!mounted) return;
      // 保存失败停留在编辑器（对应上游 toast + openEditor）
      _showSnack(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
