/// 辅助按键配置对话框 - 对应原项目的 KeyboardAssistsConfig.kt (181行)
///
/// 功能：
/// - 显示辅助按键列表
/// - 支持添加/编辑/删除按键
/// - 支持拖拽排序
/// - 数据持久化到数据库
library;

import 'package:flutter/material.dart';
// TODO: 导入 Riverpod 和数据库
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:legado_flutter/data/app_db.dart';
// import 'package:legado_flutter/data/entities/keyboard_assist.dart';

/// 辅助按键实体（对齐原项目 KeyboardAssist）
class KeyboardAssist {
  /// 键名
  final String key;

  /// 键值
  final String value;

  /// 序号（用于排序）
  int serialNo;

  KeyboardAssist({required this.key, required this.value, this.serialNo = 0});
}

/// 辅助按键配置对话框
class KeyboardAssistsConfig extends StatefulWidget {
  const KeyboardAssistsConfig({super.key});

  @override
  State<KeyboardAssistsConfig> createState() => _KeyboardAssistsConfigState();
}

class _KeyboardAssistsConfigState extends State<KeyboardAssistsConfig> {
  List<KeyboardAssist> _assists = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  /// 加载数据（对齐原项目 Line 77-85）
  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    // TODO: 从数据库加载
    // lifecycleScope.launch {
    //   appDb.keyboardAssistsDao.flowAll.catch {
    //     AppLog.put("辅助按键配置获取数据失败\n${it.localizedMessage}", it)
    //   }.flowOn(IO).collect {
    //     adapter.setItems(it)
    //   }
    // }

    // 临时模拟数据
    await Future.delayed(const Duration(milliseconds: 500));
    setState(() {
      _assists = [
        KeyboardAssist(key: '@js:', value: '@js:'),
        KeyboardAssist(key: '@css:', value: '@css:'),
        KeyboardAssist(key: '@json:', value: '@json:'),
      ];
      _isLoading = false;
    });
  }

  /// 编辑按键（对齐原项目 Line 94-123）
  void _editKey(KeyboardAssist? assist) {
    final keyController = TextEditingController(text: assist?.key ?? '');
    final valueController = TextEditingController(text: assist?.value ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('辅助按键'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: keyController,
              decoration: const InputDecoration(labelText: 'key'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: valueController,
              decoration: const InputDecoration(labelText: 'value'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              final newAssist = KeyboardAssist(
                key: keyController.text,
                value: valueController.text,
              );

              if (assist == null) {
                // 新增（对齐原项目 Line 112-114）
                newAssist.serialNo = _assists.length + 1;
                // TODO: appDb.keyboardAssistsDao.insert(newAssist)
              } else {
                // 更新（对齐原项目 Line 115-119）
                newAssist.serialNo = assist.serialNo;
                // TODO: appDb.keyboardAssistsDao.delete(assist)
                // TODO: appDb.keyboardAssistsDao.insert(newAssist)
              }

              if (!mounted) return;
              Navigator.of(context).pop();
              _loadData();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 删除按键（对齐原项目 Line 154-160）
  Future<void> _deleteKey(KeyboardAssist assist) async {
    // TODO: appDb.keyboardAssistsDao.delete(assist)
    await _loadData();
  }

  /// 拖拽排序（对齐原项目 Line 163-179）
  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final item = _assists.removeAt(oldIndex);
      _assists.insert(newIndex, item);

      // 更新序号（对齐原项目 Line 171-176）
      for (var i = 0; i < _assists.length; i++) {
        _assists[i].serialNo = i + 1;
      }
    });

    // TODO: 保存到数据库
    // lifecycleScope.launch(IO) {
    //   appDb.keyboardAssistsDao.update(*getItems().toTypedArray())
    // }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.9,
        child: Column(
          children: [
            // Toolbar（对齐原项目 Line 54-58）
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '辅助按键配置',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, color: Colors.white),
                    onPressed: () => _editKey(null),
                    tooltip: '添加',
                  ),
                ],
              ),
            ),

            // 列表（对齐原项目 Line 61-68）
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ReorderableListView.builder(
                      itemCount: _assists.length,
                      onReorder: _onReorder,
                      itemBuilder: (context, index) {
                        final assist = _assists[index];
                        return ListTile(
                          key: ValueKey(assist.serialNo),
                          title: Text(assist.key),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => _deleteKey(assist),
                          ),
                          onTap: () => _editKey(assist),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
