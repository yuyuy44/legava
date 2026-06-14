import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/http_tts.dart'; // HttpTTS
import 'package:legado_flutter/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legado_flutter/ui/login/source_login_dialog.dart'; // SourceLoginDialog

/// HTTP TTS 编辑对话框 - 对应原 Android 项目的 HttpTtsEditDialog.kt
class HttpTtsEditDialog extends ConsumerStatefulWidget {
  final HttpTTS? httpTTS;

  const HttpTtsEditDialog({super.key, this.httpTTS});

  @override
  ConsumerState<HttpTtsEditDialog> createState() => _HttpTtsEditDialogState();
}

class _HttpTtsEditDialogState extends ConsumerState<HttpTtsEditDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _contentTypeController = TextEditingController();
  final TextEditingController _concurrentRateController =
      TextEditingController();
  final TextEditingController _loginUrlController = TextEditingController();
  final TextEditingController _loginUiController = TextEditingController();
  final TextEditingController _loginCheckJsController = TextEditingController();
  final TextEditingController _headerController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.httpTTS != null) {
      _nameController.text = widget.httpTTS!.name;
      _urlController.text = widget.httpTTS!.url;
      _contentTypeController.text = widget.httpTTS!.contentType ?? '';
      _concurrentRateController.text = widget.httpTTS!.concurrentRate ?? '';
      _loginUrlController.text = widget.httpTTS!.loginUrl ?? '';
      _loginUiController.text = widget.httpTTS!.loginUi ?? '';
      _loginCheckJsController.text = widget.httpTTS!.loginCheckJs ?? '';
      _headerController.text = widget.httpTTS!.header ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _contentTypeController.dispose();
    _concurrentRateController.dispose();
    _loginUrlController.dispose();
    _loginUiController.dispose();
    _loginCheckJsController.dispose();
    _headerController.dispose();
    super.dispose();
  }

  /// 从视图构建 HttpTTS 对象（对应原项目 dataFromView）
  HttpTTS _dataFromView() {
    return HttpTTS(
      id: widget.httpTTS?.id ?? DateTime.now().millisecondsSinceEpoch,
      name: _nameController.text.trim(),
      url: _urlController.text.trim(),
      contentType: _contentTypeController.text.trim().isEmpty
          ? null
          : _contentTypeController.text.trim(),
      concurrentRate: _concurrentRateController.text.trim().isEmpty
          ? null
          : _concurrentRateController.text.trim(),
      loginUrl: _loginUrlController.text.trim().isEmpty
          ? null
          : _loginUrlController.text.trim(),
      loginUi: _loginUiController.text.trim().isEmpty
          ? null
          : _loginUiController.text.trim(),
      loginCheckJs: _loginCheckJsController.text.trim().isEmpty
          ? null
          : _loginCheckJsController.text.trim(),
      header: _headerController.text.trim().isEmpty
          ? null
          : _headerController.text.trim(),
    );
  }

  /// 保存 HTTP TTS（对应原项目 R.id.menu_save）
  Future<void> _save() async {
    final name = _nameController.text.trim();
    final url = _urlController.text.trim();

    if (name.isEmpty || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('名称和URL不能为空')),
      );
      return;
    }

    final httpTTS = _dataFromView();
    await appDb.httpTTSDao.insertHttpTTS(tts: httpTTS);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('保存成功')),
      );
      Navigator.pop(context, httpTTS);
    }
  }

  /// 登录（对应原项目 R.id.menu_login）
  /// 对应原项目: viewModel.save(httpTts) then startActivity SourceLoginActivity with type="httpTts" key=httpTts.id
  Future<void> _login() async {
    final httpTts = _dataFromView();
    if (httpTts.loginUrl?.isEmpty ?? true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('登录url不能为空')),
      );
      return;
    }

    // 先保存，再打开登录对话框（对应原项目 viewModel.save(httpTts) { startActivity<SourceLoginActivity> }）
    await appDb.httpTTSDao.insertHttpTTS(tts: httpTts);

    if (mounted) {
      // 对应原项目: startActivity<SourceLoginActivity> { putExtra("type", "httpTts"); putExtra("key", httpTts.id.toString()) }
      showDialog(
        context: context,
        builder: (context) => SourceLoginDialog(
          sourceKey: httpTts.id.toString(),
          sourceType: 'httpTTS',
        ),
      );
    }
  }

  /// 显示登录Header（对应原项目 R.id.menu_show_login_header）
  void _showLoginHeader() {
    final httpTts = _dataFromView();
    final loginHeader = httpTts.getLoginHeader();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('登录Header'),
        content: Text(loginHeader ?? '无'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 删除登录Header（对应原项目 R.id.menu_del_login_header）
  /// 对应原项目: dataFromView().removeLoginHeader()
  /// 注意: removeLoginHeader 操作的是缓存，不需要额外保存到数据库
  void _deleteLoginHeader() {
    final httpTts = _dataFromView();
    httpTts.removeLoginHeader();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已删除登录Header')),
    );
  }

  /// 复制规则（对应原项目 R.id.menu_copy_source）
  Future<void> _copySource() async {
    final httpTts = _dataFromView();
    final jsonStr = const JsonEncoder.withIndent('  ')
        .convert(httpTts.toJson());
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已复制到剪贴板')),
      );
    }
  }

  /// 粘贴规则（对应原项目 R.id.menu_paste_source）
  Future<void> _pasteSource() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;

      if (text == null || text.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('剪贴板为空')),
          );
        }
        return;
      }

      final trimmed = text.trim();
      HttpTTS httpTTS;

      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final jsonMap = jsonDecode(trimmed) as Map<String, dynamic>;
          httpTTS = HttpTTS.fromJson(jsonMap);
        } catch (e) {
          throw Exception('JSON 对象解析失败: $e');
        }
      } else if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
        try {
          final jsonList = jsonDecode(trimmed) as List<dynamic>;
          if (jsonList.isEmpty) {
            throw Exception('JSON 数组为空');
          }
          final firstItem = jsonList.first as Map<String, dynamic>;
          httpTTS = HttpTTS.fromJson(firstItem);
        } catch (e) {
          throw Exception('JSON 数组解析失败: $e');
        }
      } else {
        throw Exception('格式不对，必须是 JSON 对象或数组');
      }

      // 填充表单（对应原项目 initView(it)）
      if (mounted) {
        setState(() {
          _nameController.text = httpTTS.name;
          _urlController.text = httpTTS.url;
          _contentTypeController.text = httpTTS.contentType ?? '';
          _concurrentRateController.text = httpTTS.concurrentRate ?? '';
          _loginUrlController.text = httpTTS.loginUrl ?? '';
          _loginUiController.text = httpTTS.loginUi ?? '';
          _loginCheckJsController.text = httpTTS.loginCheckJs ?? '';
          _headerController.text = httpTTS.header ?? '';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已粘贴规则')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('粘贴失败: $e')),
        );
      }
    }
  }

  /// 显示日志（对应原项目 R.id.menu_log -> `showDialogFragment<AppLogDialog>()`）
  void _showLog() {
    showDialog(
      context: context,
      builder: (context) => const AppLogDialog(),
    );
  }

  /// 显示帮助（对应原项目 R.id.menu_help -> showHelp("httpTTSHelp")）
  void _showHelp() {
    try {
      rootBundle
          .loadString('assets/web/help/md/httpTTSHelp.md')
          .then((mdText) {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('帮助'),
            content: SingleChildScrollView(
              child: Text(mdText, style: const TextStyle(fontSize: 14)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('确定'),
              ),
            ],
          ),
        );
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('无法加载帮助文件: $e')),
        );
      }
    }
  }

  /// 显示菜单（对应原项目 initMenu + onMenuItemClick）
  void _showMenu() {
    final RenderBox button = context.findRenderObject() as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final offset = button.localToGlobal(Offset.zero, ancestor: overlay);
    final size = button.size;
    final position = RelativeRect.fromLTRB(
      offset.dx,
      offset.dy + size.height,
      offset.dx + 1,
      offset.dy + size.height + 1,
    );

    final hasLoginUrl = _loginUrlController.text.trim().isNotEmpty;

    showMenu<String>(
      context: context,
      position: position,
      items: [
        // 保存（对应原项目 R.id.menu_save）
        const PopupMenuItem(value: 'save', child: Text('保存')),
        // 登录（仅 loginUrl 非空时显示，对应原项目 R.id.menu_login）
        if (hasLoginUrl)
          const PopupMenuItem(value: 'login', child: Text('登录')),
        // 显示登录Header（对应原项目 R.id.menu_show_login_header）
        const PopupMenuItem(value: 'show_login_header', child: Text('登录Header')),
        // 删除登录Header（对应原项目 R.id.menu_del_login_header）
        const PopupMenuItem(value: 'del_login_header', child: Text('删除登录Header')),
        // 复制规则（对应原项目 R.id.menu_copy_source）
        const PopupMenuItem(value: 'copy_source', child: Text('复制规则')),
        // 粘贴规则（对应原项目 R.id.menu_paste_source）
        const PopupMenuItem(value: 'paste_source', child: Text('粘贴规则')),
        // 日志（对应原项目 R.id.menu_log -> AppLogDialog）
        const PopupMenuItem(value: 'log', child: Text('日志')),
        // 帮助（对应原项目 R.id.menu_help -> showHelp("httpTTSHelp")）
        const PopupMenuItem(value: 'help', child: Text('帮助')),
      ],
    ).then((value) {
      if (value == null || !mounted) return;
      switch (value) {
        case 'save':
          _save();
          break;
        case 'login':
          _login();
          break;
        case 'show_login_header':
          _showLoginHeader();
          break;
        case 'del_login_header':
          _deleteLoginHeader();
          break;
        case 'copy_source':
          _copySource();
          break;
        case 'paste_source':
          _pasteSource();
          break;
        case 'log':
          _showLog();
          break;
        case 'help':
          _showHelp();
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasLoginUrl = _loginUrlController.text.trim().isNotEmpty;

    return AlertDialog(
      title: Row(
        children: [
          Text(widget.httpTTS == null ? '添加 HTTP TTS' : '编辑 HTTP TTS'),
          const Spacer(),
          // 菜单按钮（对应原项目 toolBar.inflateMenu(R.menu.speak_engine_edit)）
          IconButton(
            icon: const Icon(Icons.more_vert, size: 20),
            onPressed: _showMenu,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: '名称 *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _urlController,
                decoration: const InputDecoration(labelText: 'URL *'),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _contentTypeController,
                decoration: const InputDecoration(labelText: 'Content-Type'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _concurrentRateController,
                decoration: const InputDecoration(labelText: '并发速率'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _loginUrlController,
                decoration: const InputDecoration(labelText: '登录URL'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _loginUiController,
                decoration: const InputDecoration(labelText: '登录UI配置(JSON)'),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _loginCheckJsController,
                decoration: const InputDecoration(labelText: '登录检查JS'),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _headerController,
                decoration: const InputDecoration(labelText: '请求头(JSON)'),
                maxLines: 3,
              ),
            ],
          ),
        ),
      ),
      actions: [
        // 登录按钮（仅 loginUrl 非空时显示，对应原项目 R.id.menu_login）
        if (hasLoginUrl)
          TextButton(
            onPressed: _login,
            child: const Text('登录'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('保存'),
        ),
      ],
    );
  }
}
