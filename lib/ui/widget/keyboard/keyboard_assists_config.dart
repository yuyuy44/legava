/// 辅助按键配置对话框 - 对应原项目的 KeyboardAssistsConfig.kt (181行)
///
/// 功能：
/// - 显示辅助按键列表
/// - 支持添加/编辑/删除按键
/// - 支持拖拽排序
/// - 数据持久化到数据库
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/keyboard_assist.dart'; // KeyboardAssist
// AppLog

/// 辅助按键实体（对齐原项目 KeyboardAssist）
/// 注意：这里使用简化的实体，实际应使用 data/entities/keyboard_assist.dart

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

    try {
      // 从数据库加载（对应原项目 Line 78-84）
      // lifecycleScope.launch {
      //   appDb.keyboardAssistsDao.flowAll.catch {
      //     AppLog.put("辅助按键配置获取数据失败\n${it.localizedMessage}", it)
      //   }.flowOn(IO).collect {
      //     adapter.setItems(it)
      //   }
      // }
      final assists = await appDb.keyboardAssistsDao.all;
      if (!mounted) return;
      setState(() {
        _assists = assists;
        _isLoading = false;
      });
    } catch (e) {
      // 记录错误日志（对齐原项目 Line 80）
      print('辅助按键配置获取数据失败\n$e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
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
              // 提前捕获 Navigator，避免 BuildContext 跨 await 使用
              final navigator = Navigator.of(context);

              final newAssist = KeyboardAssist(
                type: 0, // 默认类型
                key: keyController.text,
                value: valueController.text,
              );

              if (assist == null) {
                // 新增（对齐原项目 Line 112-114）
                // newKeyboardAssist.serialNo = appDb.keyboardAssistsDao.maxSerialNo + 1
                final maxSerialNo = await appDb.keyboardAssistsDao.maxSerialNo;
                newAssist.serialNo = maxSerialNo + 1;
                await appDb.keyboardAssistsDao.insertKeyboardAssist(
                  assist: newAssist,
                );
              } else {
                // 更新（对齐原项目 Line 115-119）
                newAssist.serialNo = assist.serialNo;
                // appDb.keyboardAssistsDao.delete(keyboardAssist)
                // appDb.keyboardAssistsDao.insert(newKeyboardAssist)
                appDb.keyboardAssistsDao.deleteKeyboardAssist(assist: assist);
                await appDb.keyboardAssistsDao.insertKeyboardAssist(
                  assist: newAssist,
                );
              }

              if (!mounted) return;
              navigator.pop();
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
    // appDb.keyboardAssistsDao.delete(keyboardAssist)
    appDb.keyboardAssistsDao.deleteKeyboardAssist(assist: assist);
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

    // 保存到数据库（对应原项目 Line 174-176）
    // lifecycleScope.launch(IO) {
    //   appDb.keyboardAssistsDao.update(*getItems().toTypedArray())
    // }
    _saveReorderedData();
  }

  /// 保存重排序后的数据（对齐原项目 Line 174-176）
  Future<void> _saveReorderedData() async {
    // appDb.keyboardAssistsDao.update(*getItems().toTypedArray())
    await appDb.keyboardAssistsDao.updateKeyboardAssist(assistList: _assists);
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
