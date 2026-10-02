part of 'read_manga_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

/// 加入书架提示对话框（对应原项目 Line 790-801）
///
/// [_handleBackPress] 在用户不在书架内且开启了加入书架提示时调用，
/// 确认则加入书架，取消则从书架移除并退出。
Future<void> _showAddToShelfDialogImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
  required Book book,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(AppI18n.t('nb_file_add_shelf')),
      content: Text(AppI18n.tFormat('check_add_to_bookshelf', [book.name])),
      actions: [
        // noButton（对应原项目 Line 799）
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            unawaited(state._removeFromBookshelfAndExit());
          },
          child: Text(AppI18n.t('cancel')),
        ),
        // okButton（对应原项目 Line 793-798）
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            unawaited(state._addToBookshelf());
          },
          child: Text(AppI18n.t('confirm')),
        ),
      ],
    ),
  );
}

/// 长按章节名/URL 弹出打开方式选择（对应原项目 chapterViewLongClickListener Line 189-200）
Future<void> _showOpenMethodDialogImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
}) async {
  final useBrowser = AppConfig.instance.readUrlInBrowser;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppI18n.t('open_fun')),
      content: Text(AppI18n.t('use_browser_open')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(AppI18n.t('confirm')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppI18n.t('cancel')),
        ),
      ],
    ),
  );
  if (result == true) {
    AppConfig.instance.readUrlInBrowser = !useBrowser;
  }
}

/// 显示预下载数量对话框（对应原项目 menu_pre_manga_number Line 496-498）
void _showPreMangaNumberDialogImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
}) {
  final currentValue = AppConfig.instance.mangaPreDownloadNum;
  unawaited(
    showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('pre_download_count'.getString(context)),
        content: StatefulBuilder(
          builder: (context, setState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppI18n.tFormat('current_value_pages', ['$currentValue'])),
                Slider(
                  value: currentValue.toDouble(),
                  max: 30,
                  divisions: 30,
                  label: '$currentValue',
                  onChanged: (value) {
                    setState(() {});
                  },
                  onChangeEnd: (value) {
                    // 值在 onEnd 时更新
                  },
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, currentValue),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ).then((value) {
      if (value != null) {
        AppConfig.instance.mangaPreDownloadNum = value;
        state._requestRebuild();
      }
    }),
  );
}

/// 显示自动翻页速度对话框（对应原项目 menu_manga_auto_page_speed Line 527-539）
void _showMangaAutoPageSpeedDialogImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
}) {
  final currentValue = AppConfig.instance.mangaAutoPageSpeed;
  int tempValue = currentValue;
  unawaited(
    showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('setting_manga_auto_page_speed'.getString(context)),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppI18n.tFormat('speed_value', ['$tempValue'])),
                Slider(
                  value: tempValue.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  label: '$tempValue',
                  onChanged: (value) {
                    setDialogState(() {
                      tempValue = value.toInt();
                    });
                  },
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, tempValue),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ).then((value) {
      if (value != null) {
        AppConfig.instance.mangaAutoPageSpeed = value;
        if (state._enableAutoPage) {
          state._startAutoPageTimer();
        }
        // 自动滚动的速率同样由该设置决定，改速度后需重启才生效。
        // 原实现只重启了自动翻页定时器，导致滚动中调速无效。
        if (state._enableAutoScroll) {
          state._startAutoScrollTimer();
        }
        state._requestRebuild();
      }
    }),
  );
}

/// 显示颜色滤镜对话框（对应原项目 menu_manga_color_filter Line 553-556）
void _showMangaColorFilterDialogImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
}) {
  state._toggleMenu();
  final configJson = AppConfig.instance.mangaColorFilter;
  final initialConfig = configJson.isNotEmpty
      ? MangaColorFilterConfig.fromJson(configJson)
      : MangaColorFilterConfig();
  // 对齐铁律：所有设置弹窗使用 showModalBottomSheet + DraggableSheet
  unawaited(
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(),
      builder: (context) => MangaColorFilterDialog(
        initialConfig: initialConfig,
        onConfigChanged: (config) {
          // 实时更新颜色滤镜（对应原项目 Callback.updateColorFilter）
          // 同时更新窗口亮度（对应原项目 updateColorFilter 中调用 updateWindowBrightness）
          unawaited(state.updateWindowBrightness(config.l));
          state._requestRebuild();
        },
      ),
    ),
  );
}

/// 显示电子墨水设置对话框（对应原项目 menu_epaper_manga_setting Line 588-590）
void _showEpaperMangaSettingDialogImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
}) {
  state._toggleMenu();
  // 对齐铁律：所有设置弹窗使用 showModalBottomSheet + DraggableSheet
  unawaited(
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(),
      builder: (context) => MangaEpaperDialog(
        onThresholdChanged: (value) {
          // 实时更新电子墨水阈值（对应原项目 Callback.updateEepaper Line 853-855）
          // 原项目逻辑: mAdapter.updateThreshold(value)
          // Flutter 中通过更新 _mangaEInkThreshold 触发 ColorFilter.matrix 重新计算
          state._setMangaEInkThreshold(value);
        },
      ),
    ),
  );
}

/// 显示漫画设置对话框（对应原项目 Line 45-47, 540-543）
void _showMangaSettingsImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
}) {
  // 对齐铁律：所有设置弹窗使用 showModalBottomSheet + DraggableSheet
  unawaited(
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(),
      builder: (context) => const MangaFooterSettingDialog(),
    ),
  );
}

/// 换源（对应原项目 Line 53）
Future<void> _changeSourceImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
}) async {
  state._toggleMenu();
  final book = state.ref.read(readMangaProvider).book;
  if (book == null) return;

  // 显示换源对话框（对应原项目 Line 53）
  final result = await showDialog<Book>(
    context: context,
    builder: (context) => ChangeSourceDialog(currentBook: book),
  );

  if (!state.mounted) return;

  if (result != null) {
    // 检查新书源是否为漫画源（对应原项目 changeTo Line 445-452）
    // 原项目逻辑: if (book.isImage) { viewModel.changeTo(book, toc) } else { toastOnUi("所选择的源不是漫画源") }
    if (result.isImage) {
      // 用户选择了新书源，重新加载（对应原项目 changeTo Line 447-448）
      // 原项目无 SnackBar 提示，仅切换显示 flLoading 后调用 changeTo
      final notifier = state.ref.read(readMangaProvider.notifier);
      await notifier.openBook(result);
    } else {
      // 所选源不是漫画源（对应原项目 Line 450: toastOnUi("所选择的源不是漫画源")）
      if (!state.mounted) return;
      ScaffoldMessenger.of(state.context).showSnackBar(
        SnackBar(content: Text('manga_not_source'.getString(state.context))),
      );
    }
  }
}

/// 云端进度同步弹窗（对应原项目 ReadMangaActivity.sureNewProgress Line 407-416）
///
/// WebDAV 进度冲突时弹出确认对话框，用户选择是否使用服务器进度。
void _sureNewProgressImpl({
  required BuildContext context,
  required _ReadMangaActivityState state,
  required BookProgress progress,
}) {
  if (!state.mounted) return;

  unawaited(
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppI18n.t('sync_book_progress_t')),
        content: Text(
          AppI18n.tFormat('cloud_progress_ahead', [
            progress.durChapterIndex + 1,
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              unawaited(
                state.ref
                    .read(readMangaProvider.notifier)
                    .setProgress(progress),
              );
            },
            child: Text(AppI18n.t('jump')),
          ),
        ],
      ),
    ),
  );
}
