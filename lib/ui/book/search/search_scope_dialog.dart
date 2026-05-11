import 'package:flutter/material.dart';
import 'search_scope.dart';

/// 搜索范围对话框 - 对应原 Android 项目的 SearchScopeDialog.kt
///
/// TODO: 需要实现搜索范围选择对话框
class SearchScopeDialog extends StatefulWidget {
  final SearchScopeConfig config;

  const SearchScopeDialog({super.key, required this.config});

  @override
  State<SearchScopeDialog> createState() => _SearchScopeDialogState();
}

class _SearchScopeDialogState extends State<SearchScopeDialog> {
  late SearchScope _currentScope;
  late Set<String> _selectedOrigins;

  @override
  void initState() {
    super.initState();
    _currentScope = widget.config.currentScope;
    _selectedOrigins = Set.from(widget.config.selectedOrigins);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('搜索范围'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 搜索范围选择
            RadioGroup<SearchScope>(
              onChanged: (value) {
                if (value != null) setState(() => _currentScope = value);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Radio<SearchScope>(value: SearchScope.all),
                    title: const Text('全部书源'),
                  ),
                  ListTile(
                    leading: Radio<SearchScope>(value: SearchScope.local),
                    title: const Text('本地书源'),
                  ),
                  ListTile(
                    leading: Radio<SearchScope>(value: SearchScope.network),
                    title: const Text('网络书源'),
                  ),
                  ListTile(
                    leading: Radio<SearchScope>(value: SearchScope.favorite),
                    title: const Text('收藏书源'),
                  ),
                ],
              ),
            ),
            const Divider(),
            // TODO: 实现具体书源的多选功能
            const Text('具体书源选择功能待实现'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            widget.config.updateScope(_currentScope, origins: _selectedOrigins);
            Navigator.pop(context, widget.config);
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
