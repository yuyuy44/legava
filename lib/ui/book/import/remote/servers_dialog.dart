import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/data/entities/server.dart';
import 'server_config_dialog.dart';
import 'servers_view_model.dart';

/// 服务器列表对话框 - 对应原 Android 项目的 ServersDialog
class ServersDialog extends ConsumerStatefulWidget {
  const ServersDialog({super.key});

  @override
  ConsumerState<ServersDialog> createState() => _ServersDialogState();
}

class _ServersDialogState extends ConsumerState<ServersDialog> {
  int? _selectedServerId;

  @override
  void initState() {
    super.initState();
    // 加载当前选中的服务器 ID（对应原项目 AppConfig.remoteServerId）
    _selectedServerId = AppConfig().remoteServerId;
    // 加载服务器列表
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(serversProvider.notifier).loadServers();
    });
  }

  @override
  Widget build(BuildContext context) {
    final servers = ref.watch(serversProvider);

    return AlertDialog(
      title: const Text('服务器配置'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 服务器列表
            Expanded(
              child: RadioGroup<int>(
                groupValue: _selectedServerId,
                onChanged: (value) {
                  setState(() {
                    _selectedServerId = value;
                  });
                },
                child: ListView.builder(
                  itemCount: servers.length,
                  itemBuilder: (context, index) {
                    final server = servers[index];
                    return _buildServerAdapter(server);
                  },
                ),
              ),
            ),

            // 底部按钮
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      // 使用默认 WebDAV（对应原项目 Line 69-70）
                      AppConfig().remoteServerId = null;
                      Navigator.of(context).pop();
                    },
                    child: const Text('默认'),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('取消'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          // 保存选中的服务器 ID（对应原项目 Line 84-85）
                          AppConfig().remoteServerId = _selectedServerId;
                          Navigator.of(context).pop();
                        },
                        child: const Text('确认'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: '添加服务器',
          onPressed: () => _showAddDialog(),
        ),
      ],
    );
  }

  /// 构建服务器列表项
  Widget _buildServerAdapter(Server server) {
    final isSelected = server.id == _selectedServerId;

    return ListTile(
      title: Text(server.name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 编辑按钮
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => _showEditDialog(server),
          ),
          // 删除按钮
          IconButton(
            icon: const Icon(Icons.delete, size: 20),
            onPressed: () => _confirmDelete(server),
          ),
        ],
      ),
      leading: null,
      selected: isSelected,
      onTap: () {
        setState(() {
          _selectedServerId = server.id;
        });
      },
    );
  }

  /// 显示添加服务器对话框
  Future<void> _showAddDialog() async {
    await showDialog(
      context: context,
      builder: (context) => const ServerConfigDialog(),
    );
  }

  /// 显示编辑服务器对话框
  Future<void> _showEditDialog(Server server) async {
    await showDialog(
      context: context,
      builder: (context) => ServerConfigDialog(serverId: server.id),
    );
  }

  /// 确认删除服务器
  // 对应原项目 ServersDialog.kt Line 130-141
  // alert { setTitle(R.string.draw); setMessage(R.string.sure_del); yesButton { ... }; noButton() }
  Future<void> _confirmDelete(Server server) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('提醒'),
        content: const Text('是否确认删除？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('是'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(serversProvider.notifier).delete(server);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('删除失败: $e')));
      }
    }
  }
}
