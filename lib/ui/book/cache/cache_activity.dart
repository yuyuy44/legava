import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/constants/event_bus.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart';
import 'package:legava_flutter/helpers/book/book_extensions.dart'; // tryParesExportFileName, getExportFileName
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/models/cache_book.dart';
import 'package:legava_flutter/services/export_book_service.dart';
import 'package:legava_flutter/ui/about/app_log_dialog.dart';
import 'package:legava_flutter/ui/widget/popup_action.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/color_utils.dart';
import 'package:legava_flutter/utils/custom_export_utils.dart'; // enableCustomExport, verificationField

import '../../file/file_picker_dialog.dart';
import '../../file/handle_file_contract.dart';
import 'cache_view_model.dart';

/// 缓存管理界面 - 对应原 Android 项目的 CacheActivity
class CacheActivity extends ConsumerStatefulWidget {
  final int? groupId; // 可选的分组 ID

  const CacheActivity({super.key, this.groupId});

  @override
  ConsumerState<CacheActivity> createState() => _CacheActivityState();
}

class _CacheActivityState extends ConsumerState<CacheActivity> {
  /// EventBus 取消订阅函数列表
  final List<void Function()> _eventUnsubscribes = [];

  /// 缓存启停操作进行中标志（防重复点击）
  bool _isCacheActionBusy = false;

  @override
  void initState() {
    super.initState();

    // 如果传入了分组 ID，设置分组筛选
    if (widget.groupId != null && widget.groupId! > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(cacheViewModelProvider.notifier)
            .setGroupFilter(widget.groupId!);
      });
    }

    // 注册 EventBus 事件监听（对应原项目 observeLiveBus）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _registerEventListeners();
    });
  }

  @override
  void dispose() {
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _eventUnsubscribes.clear();
    super.dispose();
  }

  /// 注册 EventBus 事件监听（对应原项目 observeLiveBus）
  void _registerEventListeners() {
    final notifier = ref.read(cacheViewModelProvider.notifier);

    // 监听 UP_DOWNLOAD 事件（对应原项目 observeEvent(EventBus.UP_DOWNLOAD)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.upDownload, (data) {
        if (!mounted) return;
        if (data is String) {
          notifier.onUpDownload(data);
        }
      }),
    );

    // 监听 UP_DOWNLOAD_STATE 事件（对应原项目 observeEvent(EventBus.UP_DOWNLOAD_STATE)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.upDownloadState, (_) {
        if (!mounted) return;
        notifier.onUpDownloadState();
      }),
    );

    // 监听 SAVE_CONTENT 事件（对应原项目 observeEvent(EventBus.SAVE_CONTENT)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.saveContent, (data) {
        if (!mounted) return;
        if (data is List && data.length == 2) {
          final book = data[0];
          final chapter = data[1];
          if (book is Book && chapter is BookChapter) {
            notifier.onSaveContent(book, chapter);
          }
        }
      }),
    );

    // 监听 EXPORT_BOOK 事件（对应原项目 observeEvent(EventBus.EXPORT_BOOK)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.exportBook, (data) {
        if (!mounted) return;
        // 导出进度更新时刷新 UI
        if (data is String) {
          notifier.onUpDownload(data);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cacheViewModelProvider);
    final notifier = ref.read(cacheViewModelProvider.notifier);
    // 仅订阅 isAnyRunning，避免 cacheBookMap 频繁变化（下载进度）触发整个 Scaffold 重建
    final isCacheBookRunning = ref.watch(
      cacheBookProvider.select((s) => s.isAnyRunning),
    );

    return Scaffold(
      appBar: AppBar(
        // 对应原项目 binding.titleBar.title + subtitle
        // subtitle 显示当前分组名称（对应原项目 onActivityCreated 中的 subtitle 赋值）
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('cache_manage'.getString(context)),
            Text(
              state.selectedGroupId > 0
                  ? (state.groupList
                            .where((g) => g.groupId == state.selectedGroupId)
                            .firstOrNull
                            ?.groupName ??
                        'no_group_label'.getString(context))
                  : 'all'.getString(context),
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          // 缓存下载/停止按钮（对应原项目 menu_download）
          IconButton(
            icon: Icon(isCacheBookRunning ? Icons.stop : Icons.play_arrow),
            tooltip: isCacheBookRunning
                ? 'stop_cache'.getString(context)
                : 'start_cache'.getString(context),
            onPressed: state.bookList.isEmpty
                ? null
                : () => _onDownloadPressed(notifier, isCacheBookRunning),
          ),
          // 导出菜单（对应原项目 book_cache.xml）
          PopupMenuButton<String>(
            icon: const Icon(Icons.file_download),
            tooltip: 'export'.getString(context),
            onSelected: (value) => _handleExportAction(value, notifier),
            // itemBuilder 每次菜单打开时调用，读取最新配置值同步到菜单项选中状态
            // 对应原项目 onMenuOpened: 菜单打开时读取配置状态更新菜单勾选
            itemBuilder: (context) => [
              // menu_export_all - 导出全部
              PopupMenuItem<String>(
                value: 'export_all',
                child: Text('export_all'.getString(context)),
              ),
              // menu_enable_replace - 使用替换规则 (checkable)
              AccentCheckedPopupMenuItem<String>(
                value: 'enable_replace',
                checked: AppConfig.instance.exportUseReplace,
                label: 'use_replace_rule'.getString(context),
              ),
              // menu_enable_custom_export - 自定义导出章节 (checkable)
              AccentCheckedPopupMenuItem<String>(
                value: 'enable_custom_export',
                checked: AppConfig.instance.enableCustomExport,
                label: 'custom_export_chapter'.getString(context),
              ),
              // menu_export_web_dav - 导出到WebDAV (checkable)
              AccentCheckedPopupMenuItem<String>(
                value: 'export_web_dav',
                checked: AppConfig.instance.exportToWebDav,
                label: 'export_to_webdav'.getString(context),
              ),
              // menu_export_no_chapter_name - 不包含章节名 (checkable)
              AccentCheckedPopupMenuItem<String>(
                value: 'export_no_chapter_name',
                checked: AppConfig.instance.exportNoChapterName,
                label: 'exclude_chapter_name'.getString(context),
              ),
              // menu_export_pics_file - 导出图片文件 (checkable)
              AccentCheckedPopupMenuItem<String>(
                value: 'export_pics_file',
                checked: AppConfig.instance.exportPictureFile,
                label: 'export_pics_file'.getString(context),
              ),
              // menu_parallel_export - 并行导出 (checkable)
              AccentCheckedPopupMenuItem<String>(
                value: 'parallel_export',
                checked: AppConfig.instance.parallelExportBook,
                label: 'parallel_export'.getString(context),
              ),
              // menu_export_folder - 选择导出目录
              PopupMenuItem<String>(
                value: 'export_folder',
                child: Text('select_export_dir'.getString(context)),
              ),
              // menu_export_file_name - 导出文件名配置
              PopupMenuItem<String>(
                value: 'export_file_name',
                child: Text('export_filename_config'.getString(context)),
              ),
              // menu_export_type - 导出类型选择
              PopupMenuItem<String>(
                value: 'export_type',
                child: Text(
                  AppI18n.tFormat('export_type_arg', [_getTypeName()]),
                ),
              ),
              // menu_export_charset - 字符集选择
              PopupMenuItem<String>(
                value: 'export_charset',
                child: Text(
                  AppI18n.tFormat('charset_arg', [
                    AppConfig.instance.exportCharset,
                  ]),
                ),
              ),
              // menu_log - 日志
              PopupMenuItem<String>(
                value: 'log',
                child: Text('log'.getString(context)),
              ),
            ],
          ),
          // 删除所有缓存按钮
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            tooltip: 'delete_all_cache'.getString(context),
            onPressed: state.bookList.isEmpty
                ? null
                : () async {
                    // 提前捕获 ScaffoldMessenger 与文案，避免 await 之后使用 BuildContext
                    final messenger = ScaffoldMessenger.of(context);
                    final deletedAllCacheMsg = 'deleted_all_cache'.getString(
                      context,
                    );

                    // 清空所有缓存是不可逆操作，需二次确认。
                    // 此前这里是「一次点击即清空」，与删除书源/删除书籍的确认流程不一致。
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text('draw'.getString(dialogContext)),
                        content: Text('del_msg'.getString(dialogContext)),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: Text('no'.getString(dialogContext)),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: Text('yes'.getString(dialogContext)),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !mounted) return;

                    try {
                      await notifier.deleteAllCache();
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(content: Text(deletedAllCacheMsg)),
                      );
                    } catch (e) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('delete_failed_arg', [e]),
                          ),
                        ),
                      );
                    }
                  },
          ),
          // 分组筛选菜单（对应原项目 menu_book_group 子菜单 + upMenu 动态构建分组项）
          PopupMenuButton<int>(
            icon: const Icon(Icons.filter_list),
            tooltip: 'group_filter'.getString(context),
            onSelected: (groupId) {
              // 对应原项目 onCompatOptionsItemSelected else 分支:
              // groupId = appDb.bookGroupDao.getByName(item.title.toString())?.groupId ?: 0
              // initBookData()
              notifier.setGroupFilter(groupId);
            },
            itemBuilder: (context) {
              // 对应原项目 upMenu: 动态添加分组到子菜单
              final items = <PopupMenuEntry<int>>[
                // 全部选项（清除分组筛选，对应原项目 groupId = -1）
                PopupMenuItem<int>(
                  value: -1,
                  child: Row(
                    children: [
                      if (state.selectedGroupId == -1) ...[
                        const Icon(Icons.check, size: 18),
                        const SizedBox(width: 8),
                      ],
                      Text('all'.getString(context)),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
              ];
              // 动态构建分组列表（对应原项目 groupList.forEach { subMenu.add(...) }）
              for (final group in state.groupList) {
                items.add(
                  PopupMenuItem<int>(
                    value: group.groupId,
                    child: Row(
                      children: [
                        if (state.selectedGroupId == group.groupId) ...[
                          const Icon(Icons.check, size: 18),
                          const SizedBox(width: 8),
                        ],
                        Text(group.groupName),
                      ],
                    ),
                  ),
                );
              }
              return items;
            },
          ),
        ],
      ),
      body: state.isLoading && state.bookList.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(AppI18n.tFormat('error_arg', [state.error])),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.loadBooks(),
                    child: Text('retry'.getString(context)),
                  ),
                ],
              ),
            )
          : state.bookList.isEmpty
          ? Center(child: Text('no_cache_book'.getString(context)))
          : Consumer(
              builder: (context, ref, _) {
                // 仅订阅 cacheBookMap，下载进度变化时仅重建此 Consumer，不影响 AppBar
                final cacheBookMap = ref.watch(
                  cacheBookProvider.select((s) => s.cacheBookMap),
                );
                return RefreshIndicator(
                  onRefresh: () => notifier.loadBooks(),
                  child: ListView.separated(
                    itemCount: state.bookList.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, thickness: 1),
                    itemBuilder: (context, index) {
                      final book = state.bookList[index];
                      final cachedCount = notifier.getCachedChapterCount(book);
                      final totalCount = notifier.getTotalChapterCount(book);
                      final progress = notifier.getCacheProgress(book);

                      // 获取缓存下载进度
                      final cacheTask = cacheBookMap[book.bookUrl];
                      final isCaching = cacheTask != null && cacheTask.isRun;
                      final downloadProgress = cacheTask != null
                          ? AppI18n.tFormat('download_wait_arg', [
                              cacheTask.onDownloadCount,
                              cacheTask.waitCount,
                            ])
                          : null;

                      // 获取导出进度（对应原项目 exportProgress / exportMsg）
                      final exportTask = ExportBookService().currentTask;
                      final isExporting =
                          exportTask != null &&
                          exportTask.book.bookUrl == book.bookUrl &&
                          exportTask.status == ExportStatus.exporting;
                      final exportMsg = isExporting
                          ? AppI18n.tFormat('exporting_progress_arg', [
                              exportTask.currentChapterIndex,
                              exportTask.totalChapters,
                            ])
                          : null;

                      return _buildCacheItem(
                        context: context,
                        book: book,
                        cachedCount: cachedCount,
                        totalCount: totalCount,
                        progress: progress,
                        isCaching: isCaching,
                        downloadProgress: downloadProgress,
                        isExporting: isExporting,
                        exportMsg: exportMsg,
                        exportTask: isExporting ? exportTask : null,
                        notifier: notifier,
                      );
                    },
                  ),
                );
              },
            ),
    );
  }

  /// 构建缓存列表项（对应原项目 item_download.xml ConstraintLayout）
  Widget _buildCacheItem({
    required BuildContext context,
    required Book book,
    required int cachedCount,
    required int totalCount,
    required double progress,
    required bool isCaching,
    required String? downloadProgress,
    required bool isExporting,
    required String? exportMsg,
    required ExportTask? exportTask,
    required CacheViewModel notifier,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 上半部分：书名 + 下载图标 + 导出按钮（对应原项目 ConstraintLayout 行）
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 左侧文字信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 书名（对应原项目 tv_name）
                    Text(
                      book.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    // 作者（对应原项目 tv_author）
                    Text(
                      AppI18n.tFormat('author_arg', [book.author]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    // 缓存进度（对应原项目 tv_download）
                    Text(
                      AppI18n.tFormat('cache_progress_arg', [
                        cachedCount,
                        totalCount,
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                    if (downloadProgress != null)
                      Text(
                        downloadProgress,
                        style: TextStyle(
                          color: isCaching
                              ? ColorUtils.getSecondaryTextColor(
                                  Theme.of(context).brightness ==
                                      Brightness.light,
                                )
                              : null,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              // 下载按钮（对应原项目 iv_download 36x36 图标）
              if (!book.isLocal)
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    icon: Icon(
                      isCaching ? Icons.stop : Icons.play_arrow,
                      size: 24,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: isCaching
                        ? 'stop_cache'.getString(context)
                        : 'start_cache'.getString(context),
                    onPressed: () {
                      if (isCaching) {
                        // 停止该书籍的缓存
                        final cacheBookNotifier = ref.read(
                          cacheBookProvider.notifier,
                        );
                        cacheBookNotifier.stop(book.bookUrl);
                      } else {
                        _startCacheForBook(book, notifier);
                      }
                    },
                  ),
                ),
              // 导出按钮（对应原项目 tv_export）
              GestureDetector(
                onTap: () => _showExportDialog(context, book, _getExportType()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Text(
                    'export'.getString(context),
                    style: TextStyle(
                      color: ColorUtils.getPrimaryTextColor(
                        Theme.of(context).brightness == Brightness.light,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // 导出进度显示（对应原项目 tv_msg + progress_export）
          if (isExporting && exportTask != null) ...[
            const SizedBox(height: 4),
            if (exportMsg != null)
              Text(
                exportMsg,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).hintColor,
                ),
              ),
            if (exportTask.totalChapters > 0)
              LinearProgressIndicator(
                value:
                    exportTask.currentChapterIndex / exportTask.totalChapters,
                minHeight: 4,
              ),
          ] else if (progress > 0 && progress < 1.0) ...[
            const SizedBox(height: 4),
            LinearProgressIndicator(value: progress, minHeight: 4),
          ],
        ],
      ),
    );
  }

  /// 缓存下载按钮点击（对应原项目 menu_download / menu_download_all）
  Future<void> _onDownloadPressed(
    CacheViewModel notifier,
    bool isCacheBookRunning,
  ) async {
    // 防重复点击：启动分支会弹出确认对话框，连点会在已有对话框之上
    // 再叠一层，用户需要关闭多次才能返回。
    if (_isCacheActionBusy) return;
    _isCacheActionBusy = true;

    try {
      if (isCacheBookRunning) {
        // 停止缓存
        notifier.stopCacheDownload();
        return;
      }

      // 显示确认对话框（对应原项目 sureCacheBook）
      final result = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('cache_download'.getString(dialogContext)),
          content: Text('select_cache_method_tip'.getString(dialogContext)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'cancel'),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'after'),
              child: Text('cache_unread'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'all'),
              child: Text('cache_all'.getString(dialogContext)),
            ),
          ],
        ),
      );

      if (result == 'after') {
        notifier.startCacheDownload(cacheAll: false);
      } else if (result == 'all') {
        notifier.startCacheDownload(cacheAll: true);
      }
    } finally {
      _isCacheActionBusy = false;
    }
  }

  /// 缓存单本书籍（对应原项目 CacheBook.start）
  Future<void> _startCacheForBook(Book book, CacheViewModel notifier) async {
    final cacheBookNotifier = ref.read(cacheBookProvider.notifier);
    final task = await cacheBookNotifier.getOrCreateByBookUrl(book.bookUrl);
    if (task != null) {
      await cacheBookNotifier.addDownload(
        book.bookUrl,
        book.durChapterIndex,
        book.lastChapterIndex,
      );
      await cacheBookNotifier.startProcessJob();
    }
  }

  /// 处理导出菜单操作（对应原项目 onCompatOptionsItemSelected）
  Future<void> _handleExportAction(
    String action,
    CacheViewModel notifier,
  ) async {
    switch (action) {
      case 'export_all':
        _showExportAllDialog(context, _getExportType());
        break;
      case 'enable_replace':
        AppConfig.instance.exportUseReplace =
            !AppConfig.instance.exportUseReplace;
        setState(() {});
        break;
      case 'enable_custom_export':
        AppConfig.instance.enableCustomExport =
            !AppConfig.instance.enableCustomExport;
        setState(() {});
        break;
      case 'export_web_dav':
        AppConfig.instance.exportToWebDav = !AppConfig.instance.exportToWebDav;
        setState(() {});
        break;
      case 'export_no_chapter_name':
        AppConfig.instance.exportNoChapterName =
            !AppConfig.instance.exportNoChapterName;
        setState(() {});
        break;
      case 'export_pics_file':
        AppConfig.instance.exportPictureFile =
            !AppConfig.instance.exportPictureFile;
        setState(() {});
        break;
      case 'parallel_export':
        AppConfig.instance.parallelExportBook =
            !AppConfig.instance.parallelExportBook;
        setState(() {});
        break;
      case 'export_folder':
        _selectExportFolder(context);
        break;
      case 'export_file_name':
        _showExportFileNameDialog(context);
        break;
      case 'export_type':
        _showExportTypeDialog(context);
        break;
      case 'export_charset':
        _showCharsetConfigDialog(context);
        break;
      case 'log':
        showDialog(
          context: context,
          builder: (context) => const AppLogDialog(),
        );
        break;
    }
  }

  /// 获取导出类型名称（对应原项目 getTypeName）
  String _getTypeName() {
    const exportTypes = ['txt', 'epub'];
    final type = AppConfig.instance.exportType;
    if (type >= 0 && type < exportTypes.length) {
      return exportTypes[type];
    }
    return exportTypes[0];
  }

  /// 获取导出类型字符串（对应原项目 startExport 中的 exportType 逻辑）
  String _getExportType() {
    const exportTypes = ['txt', 'epub'];
    final type = AppConfig.instance.exportType;
    if (type >= 0 && type < exportTypes.length) {
      return exportTypes[type];
    }
    return 'txt';
  }

  /// 显示导出类型选择对话框（对应原项目 showExportTypeConfig）
  void _showExportTypeDialog(BuildContext context) {
    const exportTypes = ['txt', 'epub'];
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('export_type'.getString(context)),
        children: exportTypes.asMap().entries.map((entry) {
          return SimpleDialogOption(
            onPressed: () {
              AppConfig.instance.exportType = entry.key;
              Navigator.pop(context);
              setState(() {});
            },
            child: Row(
              children: [
                if (AppConfig.instance.exportType == entry.key)
                  const Icon(Icons.check, size: 18),
                if (AppConfig.instance.exportType == entry.key)
                  const SizedBox(width: 8),
                Text(entry.value.toUpperCase()),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 显示字符集配置对话框（对应原项目 showCharsetConfig）
  Future<void> _showCharsetConfigDialog(BuildContext context) async {
    const charsets = ['UTF-8', 'GBK', 'GB2312', 'BIG5'];
    final controller = TextEditingController(
      text: AppConfig.instance.exportCharset,
    );
    try {
      await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('set_charset'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: 'charset_name'.getString(context),
                  labelText: 'charset'.getString(context),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: charsets.map((cs) {
                  return ActionChip(
                    label: Text(cs),
                    onPressed: () {
                      controller.text = cs;
                    },
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isNotEmpty) {
                  AppConfig.instance.exportCharset = value;
                }
                Navigator.pop(dialogContext);
                setState(() {});
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示导出文件名配置对话框（对应原项目 alertExportFileName）
  Future<void> _showExportFileNameDialog(BuildContext context) async {
    final controller = TextEditingController(
      text: AppConfig.instance.bookExportFileName ?? '',
    );
    try {
      await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('export_filename'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('available_vars_name_author'.getString(context)),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: 'filename_js_script'.getString(context),
                  labelText: 'filename_config'.getString(context),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                AppConfig.instance.bookExportFileName = controller.text;
                Navigator.pop(dialogContext);
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示导出全部对话框（对应原项目 CacheActivity.exportAll）
  ///
  /// 增强导出选项：字符集选择、替换规则、不包含章节名
  void _showExportAllDialog(BuildContext context, String exportType) {
    // 提前捕获 ScaffoldMessenger，避免 async 后使用 BuildContext
    final messenger = ScaffoldMessenger.of(context);

    // 导出配置状态（对应原项目 CacheActivity 菜单选项）
    String charset = AppConfig.instance.exportCharset;
    bool useReplace = AppConfig.instance.exportUseReplace;
    bool noChapterName = AppConfig.instance.exportNoChapterName;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            AppI18n.tFormat('export_all_as_arg', [exportType.toUpperCase()]),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 字符集选择（对应原项目 menu_export_charset）
                ListTile(
                  dense: true,
                  title: Text(AppI18n.tFormat('charset_arg', [charset])),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  contentPadding: EdgeInsets.zero,
                  onTap: () async {
                    final selected = await showDialog<String>(
                      context: context,
                      builder: (context) => SimpleDialog(
                        title: Text('select_charset'.getString(context)),
                        children: ['UTF-8', 'GBK', 'GB2312', 'BIG5']
                            .map(
                              (cs) => SimpleDialogOption(
                                onPressed: () => Navigator.pop(context, cs),
                                child: Text(cs),
                              ),
                            )
                            .toList(),
                      ),
                    );
                    if (selected != null) {
                      AppConfig.instance.exportCharset = selected;
                      setDialogState(() => charset = selected);
                    }
                  },
                ),
                // 使用替换规则（对应原项目 menu_enable_replace）
                SwitchListTile(
                  dense: true,
                  title: Text('use_replace_rule'.getString(context)),
                  value: useReplace,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) {
                    AppConfig.instance.exportUseReplace = value;
                    setDialogState(() => useReplace = value);
                  },
                ),
                // 不包含章节名（对应原项目 menu_export_no_chapter_name）
                SwitchListTile(
                  dense: true,
                  title: Text('exclude_chapter_name'.getString(context)),
                  value: noChapterName,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) {
                    AppConfig.instance.exportNoChapterName = value;
                    setDialogState(() => noChapterName = value);
                  },
                ),
                const Divider(),
                // 选择文件夹
                ListTile(
                  leading: const Icon(Icons.folder),
                  title: Text('select_folder'.getString(context)),
                  onTap: () async {
                    Navigator.pop(dialogContext);
                    final result = await showDialog<String>(
                      context: context,
                      builder: (context) => FilePickerDialog(
                        mode: HandleFileContract.dir,
                        title: 'select_export_dir'.getString(context),
                        callback: _ExportFilePickerCallback((path) {
                          Navigator.pop(context, path);
                        }),
                      ),
                    );

                    if (result != null && mounted) {
                      final notifier = ref.read(
                        cacheViewModelProvider.notifier,
                      );
                      // 提前捕获本地化字符串，避免 async 后使用 BuildContext
                      final exportCompleteMsg = 'export_complete'.getString(
                        this.context,
                      );
                      try {
                        await notifier.exportAll(result, exportType);
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(content: Text(exportCompleteMsg)),
                        );
                      } catch (e) {
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              AppI18n.tFormat('export_failed_arg', [e]),
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 选择导出目录
  Future<void> _selectExportFolder(BuildContext context) async {
    // 提前捕获 ScaffoldMessenger，避免 async 后使用 BuildContext
    final messenger = ScaffoldMessenger.of(context);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        title: 'select_export_dir'.getString(context),
        callback: _ExportFilePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result != null && mounted) {
      // 保存导出路径（对应原项目 ACache.get().put(exportBookPathKey, path)）
      AppConfig.instance.exportBookPath = result;
      messenger.showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('export_dir_set_arg', [result])),
        ),
      );
    }
  }

  /// 显示导出对话框（对应原项目 CacheActivity.export）
  ///
  /// 增强导出选项：字符集选择、替换规则、不包含章节名
  void _showExportDialog(BuildContext context, Book book, String exportType) {
    // 提前捕获 ScaffoldMessenger，避免 async 后使用 BuildContext
    final messenger = ScaffoldMessenger.of(context);

    // 导出配置状态（对应原项目 CacheActivity 菜单选项）
    String charset = AppConfig.instance.exportCharset;
    bool useReplace = AppConfig.instance.exportUseReplace;
    bool noChapterName = AppConfig.instance.exportNoChapterName;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            AppI18n.tFormat('export_book_as_arg', [
              book.name,
              exportType.toUpperCase(),
            ]),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 字符集选择（对应原项目 menu_export_charset）
                ListTile(
                  dense: true,
                  title: Text(AppI18n.tFormat('charset_arg', [charset])),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  contentPadding: EdgeInsets.zero,
                  onTap: () async {
                    final selected = await showDialog<String>(
                      context: context,
                      builder: (context) => SimpleDialog(
                        title: Text('select_charset'.getString(context)),
                        children: ['UTF-8', 'GBK', 'GB2312', 'BIG5']
                            .map(
                              (cs) => SimpleDialogOption(
                                onPressed: () => Navigator.pop(context, cs),
                                child: Text(cs),
                              ),
                            )
                            .toList(),
                      ),
                    );
                    if (selected != null) {
                      AppConfig.instance.exportCharset = selected;
                      setDialogState(() => charset = selected);
                    }
                  },
                ),
                // 使用替换规则（对应原项目 menu_enable_replace）
                SwitchListTile(
                  dense: true,
                  title: Text('use_replace_rule'.getString(context)),
                  value: useReplace,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) {
                    AppConfig.instance.exportUseReplace = value;
                    setDialogState(() => useReplace = value);
                  },
                ),
                // 不包含章节名（对应原项目 menu_export_no_chapter_name）
                SwitchListTile(
                  dense: true,
                  title: Text('exclude_chapter_name'.getString(context)),
                  value: noChapterName,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) {
                    AppConfig.instance.exportNoChapterName = value;
                    setDialogState(() => noChapterName = value);
                  },
                ),
                const Divider(),
                // 选择文件夹
                ListTile(
                  leading: const Icon(Icons.folder),
                  title: Text('select_export_dir'.getString(context)),
                  contentPadding: EdgeInsets.zero,
                  onTap: () async {
                    Navigator.pop(dialogContext);
                    // 显示文件选择器
                    final result = await showDialog<String>(
                      context: context,
                      builder: (context) => FilePickerDialog(
                        mode: HandleFileContract.dir,
                        title: 'select_export_dir'.getString(context),
                        callback: _ExportFilePickerCallback((path) {
                          Navigator.pop(context, path);
                        }),
                      ),
                    );

                    if (result != null && mounted) {
                      // 保存导出路径（对应原项目 ACache.get().put(exportBookPathKey, path)）
                      AppConfig.instance.exportBookPath = result;

                      // 检查是否启用自定义导出（对应原项目 enableCustomExport()）
                      if (enableCustomExport()) {
                        // 启用自定义导出，显示章节范围配置对话框（对应原项目 configExportSection）
                        // 使用 State.context（mounted 检查后安全），避免使用方法参数 context
                        _showConfigExportSectionDialog(
                          this.context,
                          book,
                          result,
                        );
                      } else {
                        // 直接导出书籍
                        final notifier = ref.read(
                          cacheViewModelProvider.notifier,
                        );
                        // 提前捕获本地化字符串，避免 async 后使用 BuildContext
                        final exportFailedMsg = 'export_failed'.getString(
                          this.context,
                        );
                        final outputPath = await notifier.exportBook(
                          book,
                          result,
                          exportType,
                        );

                        if (!mounted) return;
                        if (outputPath != null) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                AppI18n.tFormat('export_success_arg', [
                                  outputPath,
                                ]),
                              ),
                            ),
                          );
                        } else {
                          messenger.showSnackBar(
                            SnackBar(content: Text(exportFailedMsg)),
                          );
                        }
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示自定义导出章节范围配置对话框（对应原项目 configExportSection）
  ///
  /// 当启用自定义导出（enableCustomExport）且导出类型为 EPUB 时显示
  /// 允许用户选择全部导出或按章节范围导出，并配置分割大小和文件名规则
  Future<void> _showConfigExportSectionDialog(
    BuildContext context,
    Book book,
    String exportPath,
  ) async {
    // 提前捕获 ScaffoldMessenger，避免 async 后使用 BuildContext
    final messenger = ScaffoldMessenger.of(context);

    // 对话框状态（对应原项目 DialogSelectSectionExportBinding）
    bool isAllExport = false; // cbAllExport: 全部导出
    final epubSizeController = TextEditingController(text: '1'); // etEpubSize
    final scopeController = TextEditingController(); // etInputScope
    final fileNameController = TextEditingController(
      text: AppConfig.instance.episodeExportFileName ?? '',
    ); // etEpubFilename
    String? scopeError; // etInputScope.error
    String? fileNameHelper; // lyEtEpubFilename.helperText

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text('select_chapter_export'.getString(context)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 全部导出 / 选择导出选项（对应原项目 cbAllExport / tvAllExport / cbSelectExport / tvSelectExport）
                  RadioGroup<bool>(
                    groupValue: isAllExport,
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          isAllExport = value;
                          if (value) {
                            scopeError = null;
                          }
                        });
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RadioListTile<bool>(
                          dense: true,
                          title: Text('export_all'.getString(context)),
                          value: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        RadioListTile<bool>(
                          dense: true,
                          title: Text('select_export'.getString(context)),
                          value: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // EPUB 分割大小（对应原项目 etEpubSize）
                  TextField(
                    controller: epubSizeController,
                    enabled: !isAllExport,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'epub_chapter_count'.getString(context),
                      hintText: '1',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 章节范围输入（对应原项目 etInputScope）
                  TextField(
                    controller: scopeController,
                    enabled: !isAllExport,
                    decoration: InputDecoration(
                      labelText: 'chapter_scope'.getString(context),
                      hintText: isAllExport ? '' : '1-5,8,10-18',
                      errorText: scopeError,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 分割文件名 JS 脚本（对应原项目 etEpubFilename）
                  TextField(
                    controller: fileNameController,
                    enabled: !isAllExport,
                    decoration: InputDecoration(
                      labelText: 'filename_rule'.getString(context),
                      helperText: fileNameHelper,
                      helperMaxLines: 2,
                      isDense: true,
                      suffixIcon: !isAllExport
                          ? IconButton(
                              icon: const Icon(Icons.preview, size: 20),
                              tooltip: 'preview_filename'.getString(context),
                              onPressed: () {
                                // 验证文件名 JS 脚本（对应原项目 verifyExportFileNameJsStr）
                                final jsStr = fileNameController.text;
                                if (tryParesExportFileName(jsStr) &&
                                    jsStr.isNotEmpty) {
                                  // 显示解析后的文件名预览（对应原项目 getExportFileName）
                                  final preview = book.getExportFileName(
                                    'epub',
                                    1,
                                    jsStr,
                                  );
                                  setDialogState(() {
                                    fileNameHelper = AppI18n.tFormat(
                                      'parse_result_arg',
                                      [preview],
                                    );
                                  });
                                } else {
                                  setDialogState(() {
                                    fileNameHelper = 'Error';
                                  });
                                }
                              },
                            )
                          : null,
                    ),
                    onChanged: (value) {
                      // 焦点变化时保存脚本（对应原项目 setOnFocusChangeListener）
                      // 此处不立即保存，等确定按钮时统一保存
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'available_vars_name_author_epub_index'.getString(context),
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('cancel'.getString(context)),
              ),
              TextButton(
                onPressed: () async {
                  if (isAllExport) {
                    // 全部导出：直接开始导出（对应原项目 startExport(path, position)）
                    Navigator.pop(dialogContext);
                    final notifier = ref.read(cacheViewModelProvider.notifier);
                    // 提前捕获本地化字符串，避免 async 后使用 BuildContext
                    final exportFailedMsg = 'export_failed'.getString(context);
                    try {
                      final outputPath = await notifier.exportBook(
                        book,
                        exportPath,
                        'epub',
                      );
                      if (!mounted) return;
                      if (outputPath != null) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              AppI18n.tFormat('export_success_arg', [
                                outputPath,
                              ]),
                            ),
                          ),
                        );
                      } else {
                        messenger.showSnackBar(
                          SnackBar(content: Text(exportFailedMsg)),
                        );
                      }
                    } catch (e) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('export_failed_arg', [e]),
                          ),
                        ),
                      );
                    }
                    return;
                  }

                  // 选择导出：验证范围输入（对应原项目 verificationField）
                  final epubScope = scopeController.text.trim();
                  if (!verificationField(epubScope)) {
                    setDialogState(() {
                      scopeError = 'input_correct_scope'.getString(context);
                    });
                    return;
                  }

                  // 保存文件名脚本（对应原项目 AppConfig.episodeExportFileName = toString()）
                  final jsStr = fileNameController.text;
                  if (jsStr.isNotEmpty && tryParesExportFileName(jsStr)) {
                    AppConfig.instance.episodeExportFileName = jsStr;
                  }

                  // 解析分割大小（对应原项目 etEpubSize.text.toString().toIntOrNull() ?: 1）
                  final epubSize =
                      int.tryParse(epubSizeController.text.trim()) ?? 1;

                  Navigator.pop(dialogContext);

                  // 开始自定义导出（对应原项目 startService<ExportBookService>）
                  final notifier = ref.read(cacheViewModelProvider.notifier);
                  // 提前捕获本地化字符串，避免 async 后使用 BuildContext
                  final exportFailedMsg = 'export_failed'.getString(context);
                  try {
                    final outputPath = await notifier.exportBook(
                      book,
                      exportPath,
                      'epub',
                      epubSize: epubSize,
                      epubScope: epubScope,
                    );
                    if (!mounted) return;
                    if (outputPath != null) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('export_success_arg', [outputPath]),
                          ),
                        ),
                      );
                    } else {
                      messenger.showSnackBar(
                        SnackBar(content: Text(exportFailedMsg)),
                      );
                    }
                  } catch (e) {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          AppI18n.tFormat('export_failed_arg', [e]),
                        ),
                      ),
                    );
                  }
                },
                child: Text('confirm'.getString(context)),
              ),
            ],
          ),
        ),
      );
    } finally {
      epubSizeController.dispose();
      scopeController.dispose();
      fileNameController.dispose();
    }
  }
}

/// 文件选择器回调实现
class _ExportFilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _ExportFilePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
