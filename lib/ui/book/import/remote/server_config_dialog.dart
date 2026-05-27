import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/server.dart';
import 'server_config_view_model.dart';

/// 服务器配置对话框 - 对应原 Android 项目的 ServerConfigDialog
class ServerConfigDialog extends ConsumerStatefulWidget {
  final int? serverId;

  const ServerConfigDialog({super.key, this.serverId});

  @override
  ConsumerState<ServerConfigDialog> createState() => _ServerConfigDialogState();
}

class _ServerConfigDialogState extends ConsumerState<ServerConfigDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _urlController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // 初始化时加载服务器配置
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(serverConfigProvider(widget.serverId).notifier)
          .init(widget.serverId);
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(serverConfigProvider(widget.serverId));

    return AlertDialog(
      title: const Text('服务器配置'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 服务器名称
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: '服务器名称',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '请输入服务器名称';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 服务器类型（目前只支持 WebDAV）
              DropdownButtonFormField<int>(
                initialValue: 0, // Server.TYPE.WEBDAV
                decoration: const InputDecoration(
                  labelText: '服务器类型',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 0, child: Text('WebDAV')),
                ],
                onChanged: null, // 暂时只支持 WebDAV
              ),
              const SizedBox(height: 16),

              // WebDAV URL
              TextFormField(
                controller: _urlController,
                decoration: const InputDecoration(
                  labelText: 'URL',
                  hintText: 'https://example.com/webdav',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '请输入 URL';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 用户名
              TextFormField(
                controller: _usernameController,
                decoration: const InputDecoration(
                  labelText: '用户名',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              // 密码
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: '密码',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: state.isLoading ? null : _save,
          child: state.isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('保存'),
        ),
      ],
    );
  }

  /// 保存服务器配置
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // 创建 Server 对象（对应原项目 Line 150-157）
    final webDavConfig = WebDavConfig(
      url: _urlController.text,
      username: _usernameController.text,
      password: _passwordController.text,
    );

    final server = Server(
      id: widget.serverId,
      name: _nameController.text,
      type: 0, // Server.TYPE.WEBDAV
      config: jsonEncode(webDavConfig.toJson()), // 将 Map 转换为 JSON 字符串
    );

    try {
      await ref
          .read(serverConfigProvider(widget.serverId).notifier)
          .save(server);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('保存失败: $e')));
    }
  }
}
