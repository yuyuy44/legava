/// 辅助按键配置对话框 - 对应原项目的 KeyboardAssistsConfig.kt (181行)
///
/// 功能：
/// - 显示辅助按键列表
/// - 支持添加/编辑/删除按键
/// - 支持拖拽排序
/// - 数据持久化到数据库
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/data/repository/keyboard_assists_repository.dart';
import 'package:legava/data/entities/keyboard_assist.dart'; // KeyboardAssist
import 'package:legava/constants/app_log.dart';
import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/number/number_picker_dialog.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 辅助按键配置对话框
class KeyboardAssistsConfig extends StatefulWidget {
  const KeyboardAssistsConfig({super.key});

  @override
  State<KeyboardAssistsConfig> createState() => _KeyboardAssistsConfigState();
}

class _KeyboardAssistsConfigState extends State<KeyboardAssistsConfig> {
  List<KeyboardAssist> _assists = [];
  bool _isLoading = true;

  /// 键盘辅助仓储
  final KeyboardAssistsRepository _assistsRepository =
      KeyboardAssistsRepository();

  StreamSubscription<List<KeyboardAssist>>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscribeToData();
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  /// 订阅数据流（对齐原项目 Line 77-85）
  ///
  /// 对应原项目:
  /// lifecycleScope.launch {
  ///   appDb.keyboardAssistsDao.flowAll.catch {
  ///     AppLog.put("辅助按键配置获取数据失败\n${it.localizedMessage}", it)
  ///   }.flowOn(IO).collect {
  ///     adapter.setItems(it)
  ///   }
  /// }
  void _subscribeToData() {
    _subscription = _assistsRepository.watchAll().listen(
      (assists) {
        if (!mounted) return;
        setState(() {
          _assists = assists;
          _isLoading = false;
        });
      },
      onError: (e) {
        // 记录错误日志（对齐原项目 Line 80）
        AppLog().put('辅助按键配置获取数据失败', error: e);
        if (!mounted) return;
        setState(() {
          _isLoading = false;
        });
      },
    );
  }

  /// 编辑按键（对齐原项目 Line 94-123）
  void _editKey(KeyboardAssist? assist) {
    final keyController = TextEditingController(text: assist?.key ?? '');
    final valueController = TextEditingController(text: assist?.value ?? '');

    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('assist_keys'.getString(context)),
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
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () async {
                // 提前捕获 Navigator，避免 BuildContext 跨 await 使用
                final navigator = Navigator.of(context);

                final newAssist = KeyboardAssist(
                  key: keyController.text,
                  value: valueController.text,
                );

                if (assist == null) {
                  // 新增（对齐原项目 Line 112-114）
                  // newKeyboardAssist.serialNo = appDb.keyboardAssistsDao.maxSerialNo + 1
                  final maxSerialNo = await _assistsRepository.maxSerialNo;
                  newAssist.serialNo = maxSerialNo + 1;
                  await _assistsRepository.insert(assist: newAssist);
                } else {
                  // 更新（对齐原项目 Line 115-119）
                  newAssist.serialNo = assist.serialNo;
                  // 对应原项目：先 delete 再 insert，需 await 确保原子性
                  await _assistsRepository.remove(assist: assist);
                  await _assistsRepository.insert(assist: newAssist);
                }

                if (!mounted) return;
                navigator.pop();
                // 数据变化由 flowAll 流式监听自动更新 UI，无需手动刷新
              },
              child: Text('sure'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 删除按键（对齐原项目 Line 154-160）
  Future<void> _deleteKey(KeyboardAssist assist) async {
    // 对应原项目 appDb.keyboardAssistsDao.delete(keyboardAssist)
    await _assistsRepository.remove(assist: assist);
    // 数据变化由 flowAll 流式监听自动更新 UI，无需手动刷新
  }

  /// 拖拽排序（对齐原项目 Line 163-179）
  void _onReorderItem(int oldIndex, int newIndex) {
    setState(() {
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
    unawaited(_saveReorderedData());
  }

  /// 保存重排序后的数据（对齐原项目 Line 174-176）
  Future<void> _saveReorderedData() async {
    // appDb.keyboardAssistsDao.update(*getItems().toTypedArray())
    await _assistsRepository.update(assistList: _assists);
  }

  /// 设置快捷栏显示行数（对齐原项目 KeyboardAssistsConfig.kt Line 66-80）
  void _showRowsDialog() {
    NumberPickerDialog(context)
        .setTitle(AppI18n.t('setting_show_line_number'))
        .setMinValue(1)
        .setMaxValue(5)
        .setValue(AppConfig.instance.keyboardRows)
        .show((value) {
          if (!mounted) return;
          setState(() => AppConfig.instance.keyboardRows = value);
        });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.zero,
      child: SizedBox(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height * 0.9,
        child: Column(
          children: [
            // Toolbar（对齐原项目 Line 54-58）
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'assists_key_config'.getString(context),
                      style: TextStyle(
                        color: Theme.of(context).appBarTheme.foregroundColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _showRowsDialog,
                    child: Text(
                      I18nFmt.showLineNumber(AppConfig.instance.keyboardRows),
                      style: TextStyle(
                        color: Theme.of(context).appBarTheme.foregroundColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.add,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                    onPressed: () => _editKey(null),
                    tooltip: 'add'.getString(context),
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
                      onReorderItem: _onReorderItem,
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
