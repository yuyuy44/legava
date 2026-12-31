import 'package:share_plus/share_plus.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:file_drop/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/http_tts.dart'; // HttpTTS
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/ui/widget/history_toggle.dart';
import 'package:legava/helpers/default_data.dart'; // DefaultData
import 'package:legava/view_models/read_aloud.dart'; // ReadAloudNotifier, readAloudProvider
import 'package:legava/view_models/read_book.dart'; // readBookProvider
import 'package:legava/ui/association/import_http_tts_dialog.dart'; // ImportHttpTtsDialog
import 'package:legava/ui/login/source_login_v2_dialog.dart'; // SourceLoginV2Dialog
import 'package:legava/utils/app_i18n.dart'; // AppI18n

import 'http_tts_edit_dialog.dart'; // HttpTtsEditDialog

import 'package:legava/utils/app_toast.dart';

/// 朗读引擎摘要文案（对应原项目 speakEngineSummary）
///
/// 供朗读配置页与朗读面板共用，避免两处口径不一致。
String speakEngineSummary() {
  final ttsEngine = AppConfig.instance.ttsEngine;
  if (ttsEngine == null || ttsEngine.isEmpty || ttsEngine == 'system') {
    return AppI18n.t('sys_tts_label');
  }
  // 纯数字为 HTTP TTS 的 ID（名称需异步查询，摘要先显示 ID）
  final id = int.tryParse(ttsEngine);
  if (id != null) return 'HTTP TTS #$id';
  return ttsEngine;
}

/// 朗读引擎对话框 - 对应原 Android 项目的 SpeakEngineDialog.kt
class SpeakEngineDialog extends ConsumerStatefulWidget {
  const SpeakEngineDialog({super.key});

  @override
  ConsumerState<SpeakEngineDialog> createState() => _SpeakEngineDialogState();
}

class _SpeakEngineDialogState extends ConsumerState<SpeakEngineDialog> {
  /// 当前选中的TTS引擎（对应原项目 ttsEngine）
  /// 空字符串或null=系统默认, 数字字符串=HTTP TTS id, 其他=系统引擎名
  late String? _ttsEngine;

  /// HTTP TTS 列表（对应原项目 adapter 的数据）
  List<HttpTTS> _httpTtsList = [];
  bool _shareSelectionMode = false;
  final Set<int> _selectedTtsIds = {};

  /// 系统 TTS 引擎列表
  List<String> _sysEngines = [];

  /// flowAll 的 StreamSubscription（对应原项目 flowAll().collect）
  StreamSubscription<List<HttpTTS>>? _ttsSubscription;

  /// 网络导入URL历史缓存key（对应原项目 ttsUrlKey）
  static const String _ttsUrlKey = 'ttsUrlKey';

  @override
  void initState() {
    super.initState();
    // 对应原项目: var ttsEngine: String? = ReadAloud.ttsEngine
    // ReadAloud.ttsEngine = ReadBook.book?.getTtsEngine() ?: AppConfig.ttsEngine
    _initTtsEngine();
    unawaited(_loadSysEngines());
    _subscribeHttpTts();
  }

  /// 初始化 TTS 引擎选择（对应原项目 ReadAloud.ttsEngine getter）
  void _initTtsEngine() {
    // 对应原项目: val ttsEngine get() = ReadBook.book?.getTtsEngine() ?: AppConfig.ttsEngine
    final readBookState = ref.read(readBookProvider);
    final bookTtsEngine = readBookState.book?.getTtsEngine();
    _ttsEngine = bookTtsEngine ?? AppConfig.instance.ttsEngine;
    // 如果是 'system' 或空字符串则视为空（系统默认）
    if (_ttsEngine == 'system' || _ttsEngine == '') {
      _ttsEngine = null;
    }
  }

  /// 加载系统 TTS 引擎列表（对应原项目 viewModel.sysEngines）
  Future<void> _loadSysEngines() async {
    try {
      final flutterTts = FlutterTts();
      final engines = await flutterTts.getEngines;
      if (mounted && engines != null) {
        setState(() {
          _sysEngines = engines.cast<String>();
        });
      }
    } catch (e) {
      // 获取失败则只显示系统默认
    }
  }

  /// 订阅 HTTP TTS 数据流（对应原项目 initData: appDb.httpTTSDao.flowAll().collect）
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
    unawaited(_ttsSubscription?.cancel());
    super.dispose();
  }

  /// 更新选中的 TTS 引擎（对应原项目 upTts）
  void _upTts(String? tts) {
    setState(() {
      _ttsEngine = tts;
    });
  }

  /// 判断系统默认是否被选中
  bool get _isSystemDefaultSelected {
    if (_ttsEngine == null || _ttsEngine!.isEmpty) return true;
    // 对应原项目: ttsEngine!!.isJsonObject() && value.isNullOrEmpty()
    // 非 HTTP TTS id（非纯数字）且非系统引擎名称时，视为系统默认
    final value = int.tryParse(_ttsEngine!);
    return value == null && !_sysEngines.contains(_ttsEngine);
  }

  /// 判断某个系统引擎是否被选中
  bool _isSysEngineSelected(String engineName) {
    return _ttsEngine == engineName;
  }

  /// 判断某个 HTTP TTS 是否被选中
  bool _isHttpTtsSelected(HttpTTS httpTTS) {
    return _ttsEngine == httpTTS.id.toString();
  }

  /// 显示菜单（对应原项目 initMenu + onMenuItemClick）
  void _showMenu() {
    final RenderBox button = context.findRenderObject() as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final offset = button.localToGlobal(Offset.zero, ancestor: overlay);
    final size = button.size;
    final position = RelativeRect.fromLTRB(
      offset.dx,
      offset.dy + size.height,
      offset.dx + 1,
      offset.dy + size.height + 1,
    );

    unawaited(
      showMenu<String>(
        context: context,
        position: position,
        items: [
          PopupMenuItem(
            value: 'add',
            child: Text('add_tts'.getString(context)),
          ),
          PopupMenuItem(
            value: 'default',
            child: Text('import_default'.getString(context)),
          ),
          PopupMenuItem(
            value: 'import_local',
            child: Text('import_local'.getString(context)),
          ),
          PopupMenuItem(
            value: 'import_online',
            child: Text('import_on_line'.getString(context)),
          ),
          PopupMenuItem(
            value: 'share_selection',
            child: Text('share_selection'.getString(context)),
          ),
          PopupMenuItem(
            value: 'export',
            child: Text('export_all'.getString(context)),
          ),
        ],
      ).then((value) {
        if (value == null || !mounted) return;
        _onMenuItemClick(value);
      }),
    );
  }

  /// 菜单项点击处理（对应原项目 onMenuItemClick）
  void _onMenuItemClick(String itemId) {
    switch (itemId) {
      case 'add':
        unawaited(_showHttpTtsEditDialog());
        break;
      case 'default':
        unawaited(_importDefault());
        break;
      case 'import_local':
        unawaited(_importLocal());
        break;
      case 'import_online':
        _importOnline();
        break;
      case 'share_selection':
        setState(() {
          _shareSelectionMode = !_shareSelectionMode;
          _selectedTtsIds.clear();
        });
        break;
      case 'export':
        unawaited(_exportAll());
        break;
      case 'export_selected':
        unawaited(_exportSelected());
        break;
    }
  }

  /// 添加/编辑 HTTP TTS（对应原项目 R.id.menu_add / ivEdit.setOnClickListener）
  /// HttpTtsEditDialog 内部已处理插入保存，此处仅展示对话框
  Future<void> _showHttpTtsEditDialog({HttpTTS? httpTTS}) async {
    await showDialog<void>(
      context: context,
      builder: (context) => HttpTtsEditDialog(httpTTS: httpTTS),
    );
  }

  /// 导入默认 HTTP TTS（对应原项目 R.id.menu_default）
  Future<void> _importDefault() async {
    await DefaultData.importDefaultHttpTts();
    if (mounted) {
      AppToast.showMessage(AppI18n.t('imported_default_tts'));
    }
  }

  /// 本地导入（对应原项目 R.id.menu_import_local）
  /// 原项目使用 HandleFileContract 选择文件，Flutter 使用 file_selector
  Future<void> _importLocal() async {
    try {
      // 对应原项目: importDocResult.launch { mode = FILE; allowExtensions = arrayOf("txt", "json") }
      final xTypeGroup = XTypeGroup(
        label: AppI18n.t('tts_source_file'),
        extensions: const <String>['txt', 'json'],
      );
      final file = await openFile(acceptedTypeGroups: [xTypeGroup]);
      if (file == null) return;

      final text = await file.readAsString();
      if (text.trim().isEmpty) {
        if (mounted) {
          AppToast.showMessage(AppI18n.t('file_content_empty'));
        }
        return;
      }

      // 尝试解析为 HttpTTS 列表
      final trimmed = text.trim();
      if (trimmed.startsWith('[')) {
        final jsonList = jsonDecode(trimmed) as List<dynamic>;
        final source = jsonEncode(jsonList);
        if (mounted) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => ImportHttpTtsDialog(source: source),
            ),
          );
        }
      } else if (trimmed.startsWith('{')) {
        final jsonMap = jsonDecode(trimmed) as Map<String, dynamic>;
        final source = jsonEncode([jsonMap]);
        if (mounted) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => ImportHttpTtsDialog(source: source),
            ),
          );
        }
      } else {
        if (mounted) {
          AppToast.showMessage(AppI18n.t('invalid_json_format'));
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.importFailedArg(e));
      }
    }
  }

  /// 网络导入（对应原项目 R.id.menu_import_onLine + importAlert）
  /// 支持URL历史记录（对应原项目 ACache 缓存URL列表）
  void _importOnline() {
    final controller = TextEditingController();

    // 对应原项目: 从 ACache 读取历史URL列表
    final prefs = AppConfig.instance.prefs;
    final cachedUrls = prefs.getStringList(_ttsUrlKey) ?? <String>[];

    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text('import_on_line'.getString(context)),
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
                // 对应原项目: editView.setFilterValues(cacheUrls) 显示历史URL
                if (cachedUrls.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'history_record'.getString(context),
                          style: Theme.of(dialogContext).textTheme.bodySmall,
                        ),
                      ),
                      HistoryToggle(
                        onSettingsChanged: () => setDialogState(() {}),
                      ),
                    ],
                  ),
                  Visibility(
                    visible: AppConfig.instance.showSearchHistory,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: SizedBox(
                      height: 160,
                      child: ListView.builder(
                        itemCount: cachedUrls.length,
                        itemBuilder: (context, index) {
                          final url = cachedUrls[index];
                          return ListTile(
                            dense: true,
                            title: Text(
                              url,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () {
                                // 对应原项目: editView.delCallBack 删除历史URL
                                cachedUrls.remove(url);
                                unawaited(
                                  prefs.setStringList(_ttsUrlKey, cachedUrls),
                                );
                                // 对齐上游 delCallBack：原地刷新历史列表，
                                // 不重建弹窗，避免丢失已输入的 URL。
                                setDialogState(() {});
                              },
                            ),
                            onTap: () {
                              controller.text = url;
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text('cancel'.getString(context)),
              ),
              ElevatedButton(
                onPressed: () {
                  final url = controller.text.trim();
                  Navigator.of(dialogContext).pop();
                  if (url.isNotEmpty && Uri.tryParse(url)?.hasScheme == true) {
                    // 对应原项目: 缓存URL到 ACache
                    if (AppConfig.instance.recordSearchHistory &&
                        !cachedUrls.contains(url)) {
                      cachedUrls.insert(0, url);
                      unawaited(prefs.setStringList(_ttsUrlKey, cachedUrls));
                    }
                    if (mounted) {
                      unawaited(
                        showDialog(
                          context: context,
                          builder: (context) =>
                              ImportHttpTtsDialog(source: url),
                        ),
                      );
                    }
                  }
                },
                child: Text('sure'.getString(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 导出全部（对应原项目 R.id.menu_export）
  Future<void> _exportAll() async {
    try {
      final allTts = await appDb.httpTTSDao.all;
      final jsonStr = const JsonEncoder.withIndent('  ')
          .convert(allTts.map((e) => e.toJson()).toList());
      await Clipboard.setData(ClipboardData(text: jsonStr));
      if (mounted) {
        AppToast.showMessage(AppI18n.t('copied_to_clipboard'));
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.exportFailedArg(e));
      }
    }
  }

  /// 选择 HTTP TTS 时的处理（对应原项目 Adapter.registerListener cbName.setOnClickListener）
  Future<void> _onSelectHttpTts(HttpTTS httpTTS) async {
    final id = httpTTS.id.toString();
    _upTts(id);

    // 对应原项目: 判断是否需要登录
    if ((httpTTS.loginUrl?.isNotEmpty ?? false) &&
        (httpTTS.getLoginInfo()?.isEmpty ?? true)) {
      if (mounted) {
        // 打开登录对话框（对应原项目 startActivity<SourceLoginActivity>）
        // 传入 type 和 key 参数（对应原项目 putExtra("type", "httpTts"), putExtra("key", id)）
        unawaited(
          showDialog(
            context: context,
            builder: (context) =>
                SourceLoginV2Dialog(sourceKey: id, sourceType: 'httpTTS'),
          ),
        );
      }
    }
  }

  /// "本书"按钮点击（对应原项目 tvFooterLeft: ReadBook.book?.setTtsEngine(ttsEngine)）
  void _onBookClick() {
    // 对应原项目:
    // ReadBook.book?.setTtsEngine(ttsEngine)
    // callBack?.upSpeakEngineSummary()
    // ReadAloud.upReadAloudClass()
    final readBookState = ref.read(readBookProvider);
    readBookState.book?.setTtsEngine(_ttsEngine);
    unawaited(ref.read(readAloudProvider.notifier).upReadAloudClass());
    Navigator.of(context).pop(_ttsEngine);
  }

  /// "通用"按钮点击（对应原项目 tvOk: ReadBook.book?.setTtsEngine(null); AppConfig.ttsEngine = ttsEngine）
  void _onGeneralClick() {
    // 对应原项目:
    // ReadBook.book?.setTtsEngine(null)
    // AppConfig.ttsEngine = ttsEngine
    // callBack?.upSpeakEngineSummary()
    // ReadAloud.upReadAloudClass()
    final readBookState = ref.read(readBookProvider);
    readBookState.book?.setTtsEngine(null);
    AppConfig.instance.ttsEngine = _ttsEngine ?? 'system';
    unawaited(ref.read(readAloudProvider.notifier).upReadAloudClass());
    Navigator.of(context).pop(_ttsEngine);
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor = isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部标题栏（对应原项目 toolBar）
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                  child: Row(
                    children: [
                      Text(
                        'select_speak_engine'.getString(context),
                        style: TextStyle(
                          color: textColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      // 菜单按钮（对应原项目 toolBar.inflateMenu(R.menu.speak_engine)）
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
                // TTS 引擎列表（对应原项目 recyclerView + adapter）
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    // 0: 系统默认, 1: 分隔线, 2..2+sysEngines.length-1: 系统引擎,
                    // 之后: 在线TTS 头部(若有) + HTTP TTS 源列表
                    itemCount:
                        2 +
                        _sysEngines.length +
                        (_httpTtsList.isNotEmpty ? 1 + _httpTtsList.length : 0),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        // 系统默认（对应原项目 adapter.addHeaderView: cbName.text = "系统默认"）
                        return _buildSystemDefaultItem(primaryColor, textColor);
                      }
                      if (index == 1) {
                        return const Divider(height: 1);
                      }
                      final engineIndex = index - 2;
                      if (engineIndex < _sysEngines.length) {
                        // 系统 TTS 引擎列表（对应原项目 viewModel.sysEngines.forEach）
                        final engine = _sysEngines[engineIndex];
                        return _buildSysEngineItem(
                          engine,
                          primaryColor,
                          textColor,
                        );
                      }
                      // HTTP TTS 源列表（对应原项目 adapter.setItems(it)）
                      final httpIndex = engineIndex - _sysEngines.length;
                      if (httpIndex == 0) {
                        // "在线TTS" 分组标题
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Text(
                            'online_tts'.getString(context),
                            style: TextStyle(
                              color: textColor.withValues(alpha: 0.6),
                              fontSize: 12,
                            ),
                          ),
                        );
                      }
                      final ttsIndex = httpIndex - 1;
                      final httpTTS = _httpTtsList[ttsIndex];
                      return _buildHttpTtsItem(
                        httpTTS,
                        primaryColor,
                        textColor,
                      );
                    },
                  ),
                ),
                // 底部按钮（对应原项目 tvFooterLeft/tvOk/tvCancel）
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (_shareSelectionMode && _selectedTtsIds.isNotEmpty)
                        TextButton(
                          onPressed: () => _exportSelected(),
                          child: Text('share_selected'.getString(context)),
                        ),
                      TextButton(
                        onPressed: _onBookClick,
                        child: Text('this_book'.getString(context)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _onGeneralClick,
                        child: Text('general'.getString(context)),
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

  /// 构建系统默认选项（对应原项目 adapter.addHeaderView: "系统默认"）
  Widget _buildSystemDefaultItem(Color primaryColor, Color textColor) {
    final isSelected = _isSystemDefaultSelected;
    return ListTile(
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: isSelected ? primaryColor : null,
      ),
      title: Text('system_default'.getString(context)),
      subtitle: Text('use_sys_tts_engine'.getString(context)),
      onTap: () => _upTts(null),
    );
  }

  /// 构建系统 TTS 引擎选项（对应原项目 viewModel.sysEngines.forEach）
  Widget _buildSysEngineItem(
    String engineName,
    Color primaryColor,
    Color textColor,
  ) {
    final isSelected = _isSysEngineSelected(engineName);
    return Column(
      children: [
        ListTile(
          leading: Icon(
            isSelected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: isSelected ? primaryColor : null,
          ),
          title: Text(engineName),
          onTap: () => _upTts(engineName),
        ),
        const Divider(height: 1),
      ],
    );
  }

  /// 构建 HTTP TTS 选项（对应原项目 Adapter.convert + registerListener）
  Widget _buildHttpTtsItem(
    HttpTTS httpTTS,
    Color primaryColor,
    Color textColor,
  ) {
    final isSelected = _shareSelectionMode
        ? _selectedTtsIds.contains(httpTTS.id)
        : _isHttpTtsSelected(httpTTS);
    return Column(
      children: [
        ListTile(
          leading: InkWell(
            onTap: () {
              if (_shareSelectionMode) {
                setState(() {
                  if (!_selectedTtsIds.add(httpTTS.id)) {
                    _selectedTtsIds.remove(httpTTS.id);
                  }
                });
              } else {
                unawaited(_onSelectHttpTts(httpTTS));
              }
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _shareSelectionMode
                      ? (isSelected
                            ? Icons.check_box
                            : Icons.check_box_outline_blank)
                      : (isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked),
                  color: isSelected ? primaryColor : null,
                  size: 20,
                ),
              ],
            ),
          ),
          title: Text(httpTTS.name),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 编辑按钮（对应原项目 ivEdit）
              IconButton(
                icon: Icon(Icons.edit, color: textColor, size: 18),
                onPressed: () => _showHttpTtsEditDialog(httpTTS: httpTTS),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 4),
              // 删除按钮（对应原项目 ivMenuDelete）
              // 删除会直接落库且不可撤销，需二次确认
              IconButton(
                icon: Icon(Icons.delete_outline, color: textColor, size: 18),
                tooltip: 'delete'.getString(context),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text('draw'.getString(dialogContext)),
                      content: Text('del_msg'.getString(dialogContext)),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: Text('no'.getString(dialogContext)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: Text('yes'.getString(dialogContext)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                  await appDb.httpTTSDao.deleteHttpTTS(tts: httpTTS);
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          onTap: () => _onSelectHttpTts(httpTTS),
        ),
        const Divider(height: 1),
      ],
    );
  }

  /// 分享选中引擎（对应上游 SpeankEngineDialog 12/24）
  Future<void> _exportSelected() async {
    final selected = _httpTtsList
        .where((e) => _selectedTtsIds.contains(e.id))
        .toList();
    if (selected.isEmpty) return;
    final jsonStr = const JsonEncoder.withIndent('  ')
        .convert(selected.map((e) => e.toJson()).toList());
    await SharePlus.instance.share(ShareParams(text: jsonStr));
  }
}
