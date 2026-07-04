/// HttpTTS 管理列表对话框 - 对应原 Android 项目 SpeakEngineDialog 中 HttpTTS 列表管理部分
///
/// 功能：
/// 1. 显示所有已配置的 HttpTTS 引擎列表
/// 2. 点击选择当前使用的引擎
/// 3. 长按/滑动删除引擎
/// 4. 添加新引擎按钮
/// 5. 编辑引擎按钮（跳转到 HttpTtsEditDialog）
library;

import 'dart:async';
import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/http_tts.dart'; // HttpTTS
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/helpers/default_data.dart'; // DefaultData
import 'package:legado_flutter/models/read_aloud.dart'; // ReadAloudNotifier, readAloudProvider
import 'package:legado_flutter/ui/association/import_http_tts_dialog.dart'; // ImportHttpTtsDialog
import 'package:legado_flutter/ui/login/source_login_dialog.dart'; // SourceLoginDialog
import 'http_tts_edit_dialog.dart'; // HttpTtsEditDialog

/// HttpTTS 管理列表对话框
class SpeakEngineListDialog extends ConsumerStatefulWidget {
  const SpeakEngineListDialog({super.key});

  @override
  ConsumerState<SpeakEngineListDialog> createState() =>
      _SpeakEngineListDialogState();
}

class _SpeakEngineListDialogState extends ConsumerState<SpeakEngineListDialog> {
  /// 当前选中的 TTS 引擎 ID 字符串
  late String? _selectedTtsId;

  /// HTTP TTS 列表
  List<HttpTTS> _httpTtsList = [];

  /// flowAll 的 StreamSubscription
  StreamSubscription<List<HttpTTS>>? _ttsSubscription;

  /// 在线导入URL历史缓存key
  static const String _ttsUrlKey = 'ttsUrlKey';

  @override
  void initState() {
    super.initState();
    _initSelectedTts();
    _subscribeHttpTts();
  }

  /// 初始化当前选中的 TTS 引擎
  void _initSelectedTts() {
    final ttsEngine = AppConfig.instance.ttsEngine;
    if (ttsEngine == null || ttsEngine == 'system' || ttsEngine.isEmpty) {
      _selectedTtsId = null;
    } else {
      final value = int.tryParse(ttsEngine);
      if (value != null) {
        _selectedTtsId = ttsEngine;
      } else {
        _selectedTtsId = null;
      }
    }
  }

  /// 订阅 HTTP TTS 数据流
  void _subscribeHttpTts() {
    _ttsSubscription = appDb.httpTTSDao.flowAll().listen((list) {
      if (mounted) {
        setState(() {
          _httpTtsList = list;
        });
      }
    });
  }

  @override
  void dispose() {
    _ttsSubscription?.cancel();
    super.dispose();
  }

  /// 更新选中的 TTS 引擎
  void _upTts(String? ttsId) {
    setState(() {
      _selectedTtsId = ttsId;
    });
  }

  /// 选择 HTTP TTS 时的处理
  Future<void> _onSelectHttpTts(HttpTTS httpTTS) async {
    final id = httpTTS.id.toString();
    _upTts(id);

    // 判断是否需要登录（对应原项目 Adapter.registerListener）
    if ((httpTTS.loginUrl?.isNotEmpty ?? false) &&
        (httpTTS.getLoginInfo()?.isEmpty ?? true)) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => SourceLoginDialog(
            sourceKey: id,
            sourceType: 'httpTTS',
          ),
        );
      }
    }
  }

  /// 显示 HttpTtsEditDialog 编辑引擎
  Future<void> _showHttpTtsEditDialog({HttpTTS? httpTTS}) async {
    final result = await showDialog<HttpTTS>(
      context: context,
      builder: (context) => HttpTtsEditDialog(httpTTS: httpTTS),
    );

    if (result != null && mounted) {
      await appDb.httpTTSDao.insertHttpTTS(tts: result);
      setState(() {
        _selectedTtsId = result.id.toString();
      });
    }
  }

  /// 删除 HttpTTS 引擎
  Future<void> _deleteHttpTts(HttpTTS httpTTS) async {
    await appDb.httpTTSDao.deleteHttpTTS(tts: httpTTS);
    if (_selectedTtsId == httpTTS.id.toString()) {
      _upTts(null);
    }
  }

  /// 显示菜单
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

    showMenu<String>(
      context: context,
      position: position,
      items: [
        const PopupMenuItem(value: 'add', child: Text('添加TTS')),
        const PopupMenuItem(value: 'default', child: Text('导入默认')),
        const PopupMenuItem(value: 'import_local', child: Text('本地导入')),
        const PopupMenuItem(value: 'import_online', child: Text('在线导入')),
        const PopupMenuItem(value: 'export', child: Text('导出全部')),
      ],
    ).then((value) {
      if (value == null || !mounted) return;
      _onMenuItemClick(value);
    });
  }

  /// 菜单项点击处理
  void _onMenuItemClick(String itemId) {
    switch (itemId) {
      case 'add':
        _showHttpTtsEditDialog();
        break;
      case 'default':
        _importDefault();
        break;
      case 'import_local':
        _importLocal();
        break;
      case 'import_online':
        _importOnline();
        break;
      case 'export':
        _exportAll();
        break;
    }
  }

  /// 导入默认 HTTP TTS
  Future<void> _importDefault() async {
    await DefaultData.importDefaultHttpTts();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已导入默认TTS源')),
      );
    }
  }

  /// 本地导入
  Future<void> _importLocal() async {
    try {
      const xTypeGroup = XTypeGroup(
        label: 'TTS源文件',
        extensions: <String>['txt', 'json'],
      );
      final file = await openFile(acceptedTypeGroups: [xTypeGroup]);
      if (file == null) return;

      final text = await file.readAsString();
      if (text.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('文件内容为空')),
          );
        }
        return;
      }

      final trimmed = text.trim();
      if (trimmed.startsWith('[')) {
        final jsonList = jsonDecode(trimmed) as List<dynamic>;
        final source = jsonEncode(jsonList);
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => ImportHttpTtsDialog(source: source),
          );
        }
      } else if (trimmed.startsWith('{')) {
        final jsonMap = jsonDecode(trimmed) as Map<String, dynamic>;
        final source = jsonEncode([jsonMap]);
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => ImportHttpTtsDialog(source: source),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('格式不对，必须是JSON对象或数组')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入失败: $e')),
        );
      }
    }
  }

  /// 在线导入
  void _importOnline() {
    final controller = TextEditingController();
    final prefs = AppConfig.instance.prefs;
    final cachedUrls = prefs.getStringList(_ttsUrlKey) ?? <String>[];

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('在线导入'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'url',
                prefixIcon: Icon(Icons.link),
              ),
            ),
            if (cachedUrls.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 4),
              Text('历史记录',
                  style: Theme.of(dialogContext).textTheme.bodySmall),
              const SizedBox(height: 4),
              ...cachedUrls.map((url) => ListTile(
                    dense: true,
                    title: Text(url,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () {
                        cachedUrls.remove(url);
                        prefs.setStringList(_ttsUrlKey, cachedUrls);
                        Navigator.of(dialogContext).pop();
                        _importOnline();
                      },
                    ),
                    onTap: () {
                      controller.text = url;
                    },
                  )),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              final url = controller.text.trim();
              Navigator.of(dialogContext).pop();
              if (url.isNotEmpty && Uri.tryParse(url)?.hasScheme == true) {
                if (!cachedUrls.contains(url)) {
                  cachedUrls.insert(0, url);
                  prefs.setStringList(_ttsUrlKey, cachedUrls);
                }
                if (mounted) {
                  showDialog(
                    context: context,
                    builder: (context) => ImportHttpTtsDialog(source: url),
                  );
                }
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 导出全部
  Future<void> _exportAll() async {
    try {
      final allTts = await appDb.httpTTSDao.all;
      final jsonStr = const JsonEncoder.withIndent('  ')
          .convert(allTts.map((e) => e.toJson()).toList());
      await Clipboard.setData(ClipboardData(text: jsonStr));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已复制到剪贴板')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出失败: $e')),
        );
      }
    }
  }

  /// 确认选择（对应原项目 tvOk: AppConfig.ttsEngine = ttsEngine）
  void _onConfirm() {
    AppConfig.instance.ttsEngine = _selectedTtsId ?? 'system';
    ref.read(readAloudProvider.notifier).upReadAloudClass();
    Navigator.of(context).pop(_selectedTtsId);
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor =
        isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;
    final primaryColor = Theme.of(context).primaryColor;

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: bgColor,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(12)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部标题栏
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Text(
                      '在线TTS管理',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    // 菜单按钮
                    IconButton(
                      icon: Icon(Icons.more_vert, color: textColor, size: 20),
                      onPressed: _showMenu,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor, size: 20),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              // HTTP TTS 列表
              Flexible(
                child: _httpTtsList.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.record_voice_over,
                                size: 48,
                                color: textColor.withValues(alpha: 0.4)),
                            const SizedBox(height: 12),
                            Text(
                              '暂无在线TTS引擎',
                              style: TextStyle(
                                  color: textColor.withValues(alpha: 0.6)),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => _showHttpTtsEditDialog(),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('添加TTS'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _httpTtsList.length,
                        itemBuilder: (context, index) {
                          final httpTTS = _httpTtsList[index];
                          return _buildHttpTtsItem(
                              httpTTS, primaryColor, textColor);
                        },
                      ),
              ),
              // 底部按钮
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _showHttpTtsEditDialog(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('添加'),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: _onConfirm,
                      child: const Text('确定'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  /// 构建 HTTP TTS 列表项（支持滑动删除）
  Widget _buildHttpTtsItem(
      HttpTTS httpTTS, Color primaryColor, Color textColor) {
    final isSelected = _selectedTtsId == httpTTS.id.toString();

    return Dismissible(
      key: ValueKey(httpTTS.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        // TODO: 原项目 SpeakEngineDialog.kt 删除 TTS 无确认对话框（直接调用 httpTTSDao.delete），需确认是否应删除
        return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('提醒'),
            content: Text('是否确认删除？\n${httpTTS.name}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('否'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('是'),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) => _deleteHttpTts(httpTTS),
      child: Column(
        children: [
          ListTile(
            leading: InkWell(
              onTap: () => _onSelectHttpTts(httpTTS),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSelected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: isSelected ? primaryColor : null,
                    size: 20,
                  ),
                ],
              ),
            ),
            title: Text(httpTTS.name),
            subtitle: httpTTS.url.isNotEmpty
                ? Text(
                    httpTTS.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        color: textColor.withValues(alpha: 0.6)),
                  )
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 编辑按钮
                IconButton(
                  icon: Icon(Icons.edit, color: textColor, size: 18),
                  onPressed: () => _showHttpTtsEditDialog(httpTTS: httpTTS),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 4),
                // 删除按钮
                IconButton(
                  icon:
                      Icon(Icons.delete_outline, color: textColor, size: 18),
                  onPressed: () async {
                    // TODO: 原项目 SpeakEngineDialog.kt 删除 TTS 无确认对话框（直接调用 httpTTSDao.delete），需确认是否应删除
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('提醒'),
                        content: Text('是否确认删除？\n${httpTTS.name}'),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(context, false),
                            child: const Text('否'),
                          ),
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(context, true),
                            child: const Text('是'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await _deleteHttpTts(httpTTS);
                    }
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            onTap: () => _onSelectHttpTts(httpTTS),
            onLongPress: () async {
              // TODO: 原项目 SpeakEngineDialog.kt 删除 TTS 无确认对话框（直接调用 httpTTSDao.delete），需确认是否应删除
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('提醒'),
                  content: Text('是否确认删除？\n${httpTTS.name}'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('否'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('是'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await _deleteHttpTts(httpTTS);
              }
            },
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}
