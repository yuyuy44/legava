import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/http_tts.dart'; // HttpTTS

/// HTTP TTS 编辑对话框 - 对应原 Android 项目的 HttpTtsEditDialog.kt
class HttpTtsEditDialog extends StatefulWidget {
  final HttpTTS? httpTTS;

  const HttpTtsEditDialog({super.key, this.httpTTS});

  @override
  State<HttpTtsEditDialog> createState() => _HttpTtsEditDialogState();
}

class _HttpTtsEditDialogState extends State<HttpTtsEditDialog> {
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.httpTTS == null ? '添加 HTTP TTS' : '编辑 HTTP TTS'),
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
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            final name = _nameController.text.trim();
            final url = _urlController.text.trim();

            if (name.isEmpty || url.isEmpty) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('名称和URL不能为空')));
              return;
            }

            final httpTTS = HttpTTS(
              id: widget.httpTTS?.id ?? DateTime.now().millisecondsSinceEpoch,
              name: name,
              url: url,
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

            Navigator.pop(context, httpTTS);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
