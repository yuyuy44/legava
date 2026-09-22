part of 'read_book_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

// ===================== 文本选择操作菜单回调 =====================
// 原项目 TextActionMenu.CallBack 实现，内聚在阅读页状态中。
// 作为顶层类抽出到 part 文件，仍属同一 library，可访问状态的私有成员。

class _TextActionMenuCallback implements TextActionMenuCallback {
  final _ReadBookActivityState _activity;

  _TextActionMenuCallback(this._activity);

  @override
  String get selectedText => _activity._readViewSelectedText();

  @override
  bool onMenuItemSelected(TextAction action) {
    _activity._onTextAction(action);
    return true;
  }

  @override
  void onMenuActionFinally() {}
}

// ===================== 本地文件错误界面 =====================
// 从 _ReadBookActivityState._buildLocalFileErrorView 抽出的错误界面构建函数。

Widget _buildLocalFileErrorView({
  required BuildContext context,
  required Book? book,
  required String? msg,
  required VoidCallback onClose,
}) {
  return SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 80,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 24),
          Text(
            'book_file_not_exists'.getString(context),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            msg ?? 'book_file_inaccessible'.getString(context),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
          if (book != null) ...[
            const SizedBox(height: 8),
            Text(
              book.bookUrl,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: onClose,
            icon: const Icon(Icons.close),
            label: Text('close'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

// ===================== 搜索结果位置计算 =====================
// 从 _ReadBookActivityState._searchResultPositions 抽出的纯计算函数。
// 调用方需以 query 传入 _searchContentQuery；返回
// [pageIndex, lineIndex, charIndex, addLine, charIndex2]。

List<int> _searchResultPositionsOf(
  dynamic curTextChapter,
  SearchResult result,
  String query,
) {
  try {
    final pageIndex = curTextChapter.getPageIndexByCharIndex(
      result.queryIndexInChapter,
    );
    // 获取页面中的行和字符位置
    final page = curTextChapter.getPage(pageIndex);
    if (page == null) return [pageIndex, 0, 0, 0, 0];

    final queryLength = query.length;
    // 在页面文本中查找搜索关键词的位置
    int charIndex = result.queryIndexInChapter;
    int lineIndex = 0;

    // 遍历页面行找到搜索结果所在的行
    final lines = page.lines;
    int accumulatedChars = 0;
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lineLength = (line.charSize as num).toInt();
      if (accumulatedChars + lineLength > charIndex) {
        lineIndex = i;
        charIndex = charIndex - accumulatedChars;
        break;
      }
      accumulatedChars += lineLength;
    }

    // 判断搜索结果是否跨行
    final currentLine = lineIndex < lines.length ? lines[lineIndex] : null;
    final remainingCharsInLine = currentLine != null
        ? (currentLine.charSize as num).toInt() - charIndex
        : 0;

    if (remainingCharsInLine >= queryLength) {
      // 同一行内
      return [pageIndex, lineIndex, charIndex, 0, 0];
    } else if (lineIndex + 1 < lines.length) {
      // 跨下一行
      return [
        pageIndex,
        lineIndex,
        charIndex,
        1,
        queryLength - remainingCharsInLine,
      ];
    } else {
      // 跨页
      return [
        pageIndex,
        lineIndex,
        charIndex,
        -1,
        queryLength - remainingCharsInLine,
      ];
    }
  } catch (_) {
    // 降级：仅使用页面索引
    final pageIndex = curTextChapter.getPageIndexByCharIndex(
      result.queryIndexInChapter,
    );
    return [pageIndex, 0, 0, 0, 0];
  }
}

// ===================== 加入书架对话框 =====================
// 从 _ReadBookActivityState._showAddToShelfDialog 抽出的内联对话框构建体。
// 抽成同一 library 的顶层私有函数 (part of)，避免污染公共 API；
// 原方法仍保留在状态类中，仅负责取 book、拼回调，并委托此函数构建 AlertDialog。

Widget _buildAddToShelfDialog({
  required BuildContext dialogContext,
  required Book book,
  required VoidCallback onDoNotAdd,
  required VoidCallback onAdd,
}) {
  return AlertDialog(
    title: Text('nb_file_add_shelf'.getString(dialogContext)),
    content: Text(AppI18n.tFormat('check_add_to_bookshelf', [book.name])),
    actions: [
      TextButton(
        onPressed: () {
          // 先关闭对话框本身 (dialogContext)，再由回调处理退出书架/退出页面
          Navigator.of(dialogContext).pop();
          onDoNotAdd();
        },
        child: Text('do_not_add'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () {
          Navigator.of(dialogContext).pop();
          onAdd();
        },
        child: Text('add_short'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 章节付费确认对话框 =====================
// 从 _ReadBookActivityState._chapterPay 抽出的付费确认弹窗构建体。

Widget _buildChapterPayConfirmDialog({
  required BuildContext dialogContext,
  required String chapterTitle,
}) {
  return AlertDialog(
    title: Text('chapter_pay_label'.getString(dialogContext)),
    content: Text(chapterTitle),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, false),
        child: Text('cancel'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, true),
        child: Text('confirm'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 同步进度确认对话框 =====================
// 从 _ReadBookActivityState.sureNewProgress 抽出的云端进度领先提示弹窗构建体。

Widget _buildSyncBookProgressDialog({
  required BuildContext dialogContext,
  required BookProgress progress,
  required VoidCallback onJump,
}) {
  return AlertDialog(
    title: Text('sync_book_progress_t'.getString(dialogContext)),
    content: Text(
      AppI18n.tFormat('cloud_progress_ahead', [
        progress.durChapterIndex + 1,
      ]),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: Text('cancel'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () {
          Navigator.pop(dialogContext);
          onJump();
        },
        child: Text('jump'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 恢复阅读进度确认对话框 =====================
// 从 _ReadBookActivityState.restoreLastBookProcess 抽出的恢复位置确认弹窗构建体。

Widget _buildRestoreBookProgressDialog({
  required BuildContext dialogContext,
  required VoidCallback onDoNotRestore,
  required VoidCallback onRestore,
}) {
  return AlertDialog(
    title: Text('dialog_title'.getString(dialogContext)),
    content: Text('restore_search_position'.getString(dialogContext)),
    actions: [
      TextButton(
        onPressed: () {
          Navigator.pop(dialogContext);
          onDoNotRestore();
        },
        child: Text('do_not_restore'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () {
          Navigator.pop(dialogContext);
          onRestore();
        },
        child: Text('restore'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 下载范围选择对话框 =====================
// 从 _ReadBookActivityState._downloadChapters 抽出的下载范围选择弹窗构建体。

Widget _buildDownloadRangeDialog({
  required BuildContext dialogContext,
  required String currentChapterTitle,
  required int totalChapters,
  required VoidCallback onDownloadAfter,
  required VoidCallback onDownloadAll,
}) {
  return AlertDialog(
    title: Text('download_chapter'.getString(dialogContext)),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppI18n.tFormat('current_chapter_label', [currentChapterTitle])),
        Text(AppI18n.tFormat('total_chapters_count', [totalChapters])),
        const SizedBox(height: 16),
        Text('select_download_range'.getString(dialogContext)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () {
          Navigator.pop(dialogContext);
          onDownloadAfter();
        },
        child: Text('download_after_chapter'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () {
          Navigator.pop(dialogContext);
          onDownloadAll();
        },
        child: Text('menu_download_all'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: Text('cancel'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 阅读帮助对话框 =====================
// 从 _ReadBookActivityState._showReadMenuHelp 抽出的帮助弹窗构建体。

Widget _buildReadMenuHelpDialog({required BuildContext dialogContext}) {
  return AlertDialog(
    title: Text('read_help'.getString(dialogContext)),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('read_help_tap_middle'.getString(dialogContext)),
          Text('read_help_swipe_page'.getString(dialogContext)),
          Text('read_help_long_press_text'.getString(dialogContext)),
          Text('read_help_volume_keys'.getString(dialogContext)),
          Text('read_help_top_title'.getString(dialogContext)),
          Text('read_help_source_button'.getString(dialogContext)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: Text('confirm'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 模拟阅读配置对话框 =====================
// 从 _ReadBookActivityState._simulatedReading 抽出的模拟阅读配置弹窗构建体。
// 速度值由外部 getSpeed/onSpeedChanged 读写（对话框内部用 StatefulBuilder 刷新滑块）。

Widget _buildSimulatedReadingDialog({
  required BuildContext dialogContext,
  required int Function() getSpeed,
  required ValueChanged<int> onSpeedChanged,
  required VoidCallback onStart,
}) {
  return StatefulBuilder(
    builder: (ctx, setDialogState) => AlertDialog(
      title: Text('simulated_reading_label'.getString(dialogContext)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(AppI18n.tFormat('auto_page_every_seconds', [getSpeed()])),
          const SizedBox(height: 16),
          Slider(
            value: getSpeed().toDouble(),
            min: 1.0,
            max: 60.0,
            divisions: 59,
            label: AppI18n.tFormat('seconds_label', [getSpeed()]),
            onChanged: (value) {
              onSpeedChanged(value.toInt());
              setDialogState(() {});
            },
          ),
          const SizedBox(height: 8),
          Text(
            'auto_page_tip'.getString(dialogContext),
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text('cancel'.getString(dialogContext)),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(dialogContext);
            onStart();
          },
          child: Text('start'.getString(dialogContext)),
        ),
      ],
    ),
  );
}

// ===================== Base64 图片解码 =====================
// 从 _ReadBookActivityState._decodeBase64Image 抽出的纯函数。

Uint8List _decodeBase64ImageBytes(String dataUrl) {
  try {
    final base64Data = dataUrl.split(',').last;
    return base64Decode(base64Data);
  } catch (e) {
    return Uint8List(0);
  }
}

// ===================== 图片查看器中的图片构建 =====================
// 从 _ReadBookActivityState._buildPreviewImage 抽出的图片构建函数
// （统一处理加载态/失败态；context 用于弹出主题与本地化文案）。

Widget _buildPreviewImage(
  BuildContext context,
  String src,
  int cacheWidth,
  int cacheHeight,
) {
  ImageProvider provider;
  if (src.startsWith('http')) {
    provider = NetworkImage(src);
  } else if (src.startsWith('data:')) {
    provider = MemoryImage(_decodeBase64ImageBytes(src));
  } else {
    provider = FileImage(File(src));
  }

  return Image(
    // ResizeImage 限制解码尺寸，避免全分辨率解码浪费内存
    image: ResizeImage(provider, width: cacheWidth, height: cacheHeight),
    fit: BoxFit.contain,
    // 解码完成前显示进度，避免大图加载时长时间空白
    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
      if (wasSynchronouslyLoaded || frame != null) return child;
      return const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator()),
      );
    },
    errorBuilder: (context, error, stackTrace) {
      final theme = Theme.of(context);
      return SizedBox(
        height: 120,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.broken_image_outlined,
                size: 40,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 8),
              Text(
                'manga_image_load_failed'.getString(context),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

// ===================== 编码选择对话框 =====================
// 从 _ReadBookActivityState（menu_charset）抽出的编码选择 SimpleDialog 构建体。

Widget _buildCharsetSelectDialog({
  required BuildContext dialogContext,
  required List<String> charsetOptions,
  required String currentCharset,
  required ValueChanged<String> onSelect,
}) {
  return SimpleDialog(
    title: Text('select_charset'.getString(dialogContext)),
    children: charsetOptions.map((charset) {
      final isSelected = charset == currentCharset;
      return SimpleDialogOption(
        onPressed: () {
          Navigator.of(dialogContext).pop();
          onSelect(charset);
        },
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              charset,
              style: isSelected
                  ? const TextStyle(fontWeight: FontWeight.bold)
                  : null,
            ),
          ],
        ),
      );
    }).toList(),
  );
}

// ===================== 图片样式选择对话框 =====================
// 从 _ReadBookActivityState._imageStyle 抽出的图片样式 SimpleDialog 构建体。

Widget _buildImageStyleDialog({
  required BuildContext dialogContext,
  required List<String> imgStyles,
  required List<String> styleNames,
  required ValueChanged<int> onSelect,
}) {
  return SimpleDialog(
    title: Text('image_style'.getString(dialogContext)),
    children: List.generate(imgStyles.length, (index) {
      return SimpleDialogOption(
        onPressed: () {
          Navigator.of(dialogContext).pop();
          onSelect(index);
        },
        child: Text(styleNames[index]),
      );
    }),
  );
}

// ===================== 绝对 URL 判断 =====================
// 从 _ReadBookActivityState._isAbsUrl 抽出的纯函数。

bool _isAbsUrl(String text) {
  final urlPattern = RegExp(
    r'^(https?|ftp)://[^\s/$.?#].[^\s]*$',
    caseSensitive: false,
  );
  return urlPattern.hasMatch(text);
}

// ===================== 图片查看对话框 =====================
// 从 _ReadBookActivityState._showPhotoDialog 抽出的照片查看 Dialog 构建体
// （含显示区域物理像素尺寸计算，对应原项目 Glide 降采样到 View 尺寸）。

Widget _buildPhotoDialog({
  required BuildContext dialogContext,
  required String src,
}) {
  // 计算显示区域物理像素尺寸，用于限制解码尺寸避免全分辨率解码浪费内存
  final mq = MediaQuery.of(dialogContext);
  final dpr = mq.devicePixelRatio;
  final cacheWidth = (mq.size.width * dpr).round();
  final cacheHeight = (mq.size.height * 0.7 * dpr).round();
  return Dialog(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 图片显示
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: mq.size.height * 0.7),
          // 三种来源共用加载态与失败态：
          // 此前均无 errorBuilder，坏链图片会永远停在空白，
          // 用户无法区分「还在加载」和「加载失败」。
          child: _buildPreviewImage(dialogContext, src, cacheWidth, cacheHeight),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text('close'.getString(dialogContext)),
        ),
      ],
    ),
  );
}

// ===================== 图片长按操作（对应原项目 onImageLongPress / popupAction） =====================
// 从 _ReadBookActivityState 抽出：onImageLongPress、_handleImageAction、
// _saveImageWithCachedPath、_selectImageDir、_showPhotoDialog、_saveImage。
// 仍属同一 library，可直接访问状态的私有成员（_popupAction / _readNotifier）。
// 约定：跨 await 的 context 统一用 state.context / state.mounted，规避
// use_build_context_synchronously。

/// 图片长按弹出操作菜单（对应原项目 ReadBookActivity.onImageLongPress Line 1386-1424）
///
/// 原项目使用 PopupAction 显示菜单项：查看、刷新、保存、菜单、选择文件夹
/// 布局对齐 popup_action.xml: LinearLayout(padding=5dp) + RecyclerView(FlexboxLayoutManager)
void _onImageLongPressImpl({
  required _ReadBookActivityState state,
  required double x,
  required double y,
  required String src,
}) {
  // 对应原项目: popupAction.dismiss() 后重新创建（避免 OverlayEntry 复用问题）
  state._popupAction?.dismiss();
  state._popupAction = PopupAction(
    context: state.context,
    // 对应原项目 PopupAction.setItems
    items: [
      SelectItem(title: 'see'.getString(state.context), value: 'show'),
      SelectItem(title: 'refresh'.getString(state.context), value: 'refresh'),
      SelectItem(title: 'action_save'.getString(state.context), value: 'save'),
      SelectItem(title: 'menu'.getString(state.context), value: 'menu'),
      SelectItem(
        title: 'select_folder'.getString(state.context),
        value: 'selectFolder',
      ),
    ],
    // 对应原项目 popupAction.onActionClick
    onActionClick: (value) =>
        _handleImageActionImpl(state: state, action: value, src: src),
  );
  // 对齐原项目 showAtLocation(readView, Gravity.BOTTOM | LEFT, x, rootHeight + navBarHeight - y)
  // Flutter 中通过 screenHeight - y 计算弹窗顶部位置（BOTTOM gravity 的 y 是从底部算起）
  final screenHeight = MediaQuery.of(state.context).size.height;
  state._popupAction!.show(position: Offset(x, screenHeight - y));
}

/// 处理图片操作（对应原项目 popupAction.onActionClick Line 1397-1415）
void _handleImageActionImpl({
  required _ReadBookActivityState state,
  required String action,
  required String src,
}) {
  switch (action) {
    case 'show':
      // 对应原项目: showDialogFragment(PhotoDialog(src))
      _showPhotoDialogImpl(state: state, src: src);
      break;
    case 'refresh':
      // 对应原项目: viewModel.refreshImage(src)
      unawaited(state._readNotifier.refreshImage(src));
      break;
    case 'save':
      // 对应原项目 Line 1401-1410: 读 ACache 缓存路径
      // 路径为空则启动 selectImageDir 选择文件夹，有值则直接保存
      unawaited(_saveImageWithCachedPathImpl(state: state, src: src));
      break;
    case 'menu':
      // 对应原项目: showActionMenu()
      state.showActionMenu();
      break;
    case 'selectFolder':
      // 对应原项目: selectImageDir.launch()
      unawaited(_selectImageDirImpl(state: state));
      break;
  }
}

/// 保存图片（读缓存路径，对齐原项目 Line 1401-1410 save 分支）
///
/// 缓存路径为空则先选目录再保存，有值则直接保存到该路径
Future<void> _saveImageWithCachedPathImpl({
  required _ReadBookActivityState state,
  required String src,
}) async {
  final cache = await ACache.get();
  final path = await cache.getAsString(AppConst.imagePathKey);
  if (path == null || path.isEmpty) {
    // 对应原项目: selectImageDir.launch { value = src }
    await _selectImageDirImpl(state: state, src: src);
  } else {
    // 对应原项目: viewModel.saveImage(src, Uri.parse(path))
    await _saveImageImpl(state: state, src: src, dirPath: path);
  }
}

/// 选择图片保存文件夹（对应原项目 selectImageDir Line 207-212）
///
/// 选择后保存路径到 ACache(imagePathKey)，若传入 [src] 则同时保存图片
Future<void> _selectImageDirImpl({
  required _ReadBookActivityState state,
  String? src,
}) async {
  // 对应原项目 HandleFileContract: 使用 file_selector 选目录
  final String? selectedPath = await getDirectoryPath();
  if (selectedPath == null) return;
  // 对应原项目: ACache.get().put(AppConst.imagePathKey, uri.toString())
  final cache = await ACache.get();
  await cache.put(AppConst.imagePathKey, selectedPath);
  // 对应原项目: viewModel.saveImage(it.value, uri)
  if (src != null) {
    await _saveImageImpl(state: state, src: src, dirPath: selectedPath);
  }
}

/// 显示图片查看对话框（对应原项目 PhotoDialog）
void _showPhotoDialogImpl({
  required _ReadBookActivityState state,
  required String src,
}) {
  unawaited(
    showDialog(
      context: state.context,
      builder: (ctx) => _buildPhotoDialog(dialogContext: ctx, src: src),
    ),
  );
}

/// 保存图片（对应原项目 viewModel.saveImage）
///
/// [dirPath] 指定保存目录，为空时使用系统下载目录（对应原项目未指定 uri 的默认行为）
Future<void> _saveImageImpl({
  required _ReadBookActivityState state,
  required String src,
  String? dirPath,
}) async {
  // 先取 messenger，避免跨 await 后再用 context（use_build_context_synchronously）
  final messenger = ScaffoldMessenger.of(state.context);
  try {
    String? saveDir = dirPath;
    if (saveDir == null || saveDir.isEmpty) {
      saveDir = (await DownloadPathHelper.getDownloadDir()).path;
    }

    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final filePath = '$saveDir${Platform.pathSeparator}$fileName';

    if (src.startsWith('http')) {
      await HttpHelper().dio.download(src, filePath);
    } else if (src.startsWith('data:')) {
      final bytes = _decodeBase64ImageBytes(src);
      final file = File(filePath);
      await file.writeAsBytes(bytes);
    } else {
      if (!state.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(AppI18n.t('unsupported_image_format'))),
      );
      return;
    }

    if (!state.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          AppI18n.tFormat('save_image_success_with_arg', [fileName]),
        ),
      ),
    );
  } catch (e) {
    if (!state.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(AppI18n.tFormat('save_image_failed_with_arg', [e])),
      ),
    );
  }
}

// ===================== 按键/鼠标滚轮/音量键翻页 =====================
// 从 _ReadBookActivityState 抽出：_handleKeyEvent、_onPointerSignal、_volumeKeyPage、
// _handleKeyPage、_keyPageDebounce、_keyPage、_isPrevKey、_isNextKey。
// 对应原项目 ReadBookActivity.onKeyDown/onKeyUp/onGenericMotionEvent。
// 该组内聚且自洽：只有 _handleKeyEvent / _onPointerSignal 被外部（build / initState）引用，
// 其余 6 个仅组内互调，故母文件只保留这两个的委派。

/// 全局按键处理（对应原项目 onKeyDown/onKeyUp）
bool _handleKeyEventImpl({
  required _ReadBookActivityState state,
  required KeyEvent event,
}) {
  if (event is KeyUpEvent) {
    if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp ||
        event.logicalKey == LogicalKeyboardKey.audioVolumeDown) {
      if (AppConfig.instance.volumeKeyPage) {
        return true;
      }
    }
    return false;
  }

  if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;

  final isLongPress = event is KeyRepeatEvent;

  if (state.menuLayoutIsVisible) return false;

  if (_isPrevKeyImpl(state: state, key: event.logicalKey)) {
    _handleKeyPageImpl(state: state, direction: PageDirection.prev, longPress: isLongPress);
    return true;
  }
  if (_isNextKeyImpl(state: state, key: event.logicalKey)) {
    _handleKeyPageImpl(state: state, direction: PageDirection.next, longPress: isLongPress);
    return true;
  }

  if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp) {
    if (_volumeKeyPageImpl(
      state: state,
      direction: PageDirection.prev,
      longPress: isLongPress,
    )) {
      return true;
    }
  }
  if (event.logicalKey == LogicalKeyboardKey.audioVolumeDown) {
    if (_volumeKeyPageImpl(
      state: state,
      direction: PageDirection.next,
      longPress: isLongPress,
    )) {
      return true;
    }
  }

  if (event.logicalKey == LogicalKeyboardKey.pageUp ||
      event.logicalKey == LogicalKeyboardKey.arrowLeft) {
    _handleKeyPageImpl(state: state, direction: PageDirection.prev, longPress: isLongPress);
    return true;
  }
  if (event.logicalKey == LogicalKeyboardKey.pageDown ||
      event.logicalKey == LogicalKeyboardKey.arrowRight ||
      event.logicalKey == LogicalKeyboardKey.space) {
    _handleKeyPageImpl(state: state, direction: PageDirection.next, longPress: isLongPress);
    return true;
  }

  return false;
}

/// 鼠标滚轮翻页（对应原项目 onGenericMotionEvent）
void _onPointerSignalImpl({
  required _ReadBookActivityState state,
  required PointerSignalEvent event,
}) {
  if (event is! PointerScrollEvent) return;
  if (state.menuLayoutIsVisible || !AppConfig.instance.mouseWheelPage) return;

  if (event.scrollDelta.dy > 0) {
    _keyPageDebounceImpl(state: state, direction: PageDirection.next, mouseWheel: true);
  } else if (event.scrollDelta.dy < 0) {
    _keyPageDebounceImpl(state: state, direction: PageDirection.prev, mouseWheel: true);
  }
}

/// 音量键翻页
bool _volumeKeyPageImpl({
  required _ReadBookActivityState state,
  required PageDirection direction,
  required bool longPress,
}) {
  if (!AppConfig.instance.volumeKeyPage) return false;
  if (!AppConfig.instance.volumeKeyPageOnPlay &&
      state.ref.read(readAloudProvider).isSpeaking) {
    return false;
  }
  if (direction == PageDirection.none) return true;
  _handleKeyPageImpl(state: state, direction: direction, longPress: longPress);
  return true;
}

/// 按配置决定「长按连翻」还是「防抖翻页」
void _handleKeyPageImpl({
  required _ReadBookActivityState state,
  required PageDirection direction,
  required bool longPress,
}) {
  if (AppConfig.instance.keyPageOnLongPress) {
    _keyPageImpl(state: state, direction: direction);
  } else {
    _keyPageDebounceImpl(state: state, direction: direction, longPress: longPress);
  }
}

/// 翻页防抖（鼠标滚轮用 trailing 节流，键鼠按键用 leading 节流）
void _keyPageDebounceImpl({
  required _ReadBookActivityState state,
  required PageDirection direction,
  bool mouseWheel = false,
  bool longPress = false,
}) {
  if (longPress) return;

  final wait = mouseWheel ? 200 : 600;
  final leading = !mouseWheel;
  final trailing = mouseWheel;

  state._nextPageDebounce.wait = wait;
  state._nextPageDebounce.leading = leading;
  state._nextPageDebounce.trailing = trailing;
  state._prevPageDebounce.wait = wait;
  state._prevPageDebounce.leading = leading;
  state._prevPageDebounce.trailing = trailing;

  switch (direction) {
    case PageDirection.next:
      state._nextPageDebounce.call(
        () => _keyPageImpl(state: state, direction: PageDirection.next),
      );
    case PageDirection.prev:
      state._prevPageDebounce.call(
        () => _keyPageImpl(state: state, direction: PageDirection.prev),
      );
    default:
      break;
  }
}

/// 真正执行翻页
void _keyPageImpl({
  required _ReadBookActivityState state,
  required PageDirection direction,
}) {
  try {
    (state._readViewKey.currentState as dynamic).keyTurnPage(direction);
  } catch (e) {
    // 原先为空 catch：键盘翻页一旦失败用户完全无感知，只会觉得「按键没用」。
    // 翻页是高频操作，不宜弹 Toast，改为记录日志便于排查。
    AppLog().put('键盘翻页失败: direction=$direction', error: e);
  }
}

/// 是否为用户自定义的「上一页」按键
bool _isPrevKeyImpl({
  required _ReadBookActivityState state,
  required LogicalKeyboardKey key,
}) {
  final prevKeysStr = AppConfig.instance.prevKeys;
  if (prevKeysStr == null || prevKeysStr.isEmpty) return false;
  return prevKeysStr.split(',').contains(key.keyId.toString());
}

/// 是否为用户自定义的「下一页」按键
bool _isNextKeyImpl({
  required _ReadBookActivityState state,
  required LogicalKeyboardKey key,
}) {
  final nextKeysStr = AppConfig.instance.nextKeys;
  if (nextKeysStr == null || nextKeysStr.isEmpty) return false;
  return nextKeysStr.split(',').contains(key.keyId.toString());
}

// ===================== 内容搜索（对应原项目 openSearchActivity / searchContentActivity） =====================
// 从 _ReadBookActivityState 抽出：_openSearchActivity、_enterSearchMode、_navigateSearch、
// _skipToSearch、_jumpToPosition、_exitSearchMode。
// 外部（build / 菜单回调）只引用 openSearchActivity、_navigateSearch、_exitSearchMode，
// 母文件保留这三个的委派，其余仅组内互调的方法已移除。

/// 打开搜索页并把结果带回阅读页
Future<void> _openSearchActivityImpl({
  required _ReadBookActivityState state,
  required String? keyword,
  required void Function(void Function()) apply,
}) async {
  final book = state._readState.book;
  if (book == null) return;

  final searchNotifier = state.ref.read(searchContentProvider.notifier);
  await searchNotifier.initBook(book.bookUrl);

  if (!state.mounted) return;
  final result = await Navigator.push<SearchResult>(
    state.context,
    MaterialPageRoute(
      builder: (_) => SearchContentScreen(bookUrl: book.bookUrl),
    ),
  );

  if (!state.mounted || result == null) return;
  await _enterSearchModeImpl(state: state, first: result, apply: apply);
}

/// 进入搜索结果模式：填充结果列表并跳到首条
Future<void> _enterSearchModeImpl({
  required _ReadBookActivityState state,
  required SearchResult first,
  /// [State.setState] 是受保护成员，不能在类外调用，
  /// 故由母文件把引用传进来（在 State 类内取 tear-off 是合法的）。
  required void Function(void Function()) apply,
}) async {
  final searchNotifier = state.ref.read(searchContentProvider.notifier);
  final searchState = state.ref.read(searchContentProvider);

  var list = searchState.searchResults;
  if (list.isEmpty && first.query.isNotEmpty) {
    await searchNotifier.searchContent(first.query);
    list = state.ref.read(searchContentProvider).searchResults;
  }
  if (list.isEmpty) {
    list = [first];
  }

  var index = list.indexWhere(
    (r) =>
        r.chapterIndex == first.chapterIndex &&
        r.queryIndexInChapter == first.queryIndexInChapter,
  );
  if (index < 0) index = 0;

  apply(() {
    state._searchResults = list;
    state._searchResultIndex = index;
    state._searchContentQuery = first.query;
    state._isShowingSearchResult = true;
    state._showMenu = false;
    state.bottomDialog = 0;
  });

  await _skipToSearchImpl(state: state, result: list[index]);
}

/// 在搜索结果间前后导航
void _navigateSearchImpl({
  required _ReadBookActivityState state,
  required int delta,
  required void Function(void Function()) apply,
}) {
  final newIndex = state._searchResultIndex + delta;
  if (newIndex < 0 || newIndex >= state._searchResults.length) return;
  apply(() => state._searchResultIndex = newIndex);
  unawaited(_skipToSearchImpl(state: state, result: state._searchResults[newIndex]));
}

/// 跳到指定搜索结果（可能跨章，跨章时先打开章节）
Future<void> _skipToSearchImpl({
  required _ReadBookActivityState state,
  required SearchResult result,
}) async {
  state._readNotifier.saveCurrentBookProgress();
  if (result.chapterIndex != state._readState.durChapterIndex) {
    await state._readNotifier.openChapter(
      result.chapterIndex,
      success: () {
        _jumpToPositionImpl(state: state, result: result);
      },
    );
  } else {
    _jumpToPositionImpl(state: state, result: result);
  }
}

/// 跳转到搜索结果的精确字符位置（对应原项目 ReadBookActivity.jumpToPosition Line 1519-1543）
///
/// 原项目逻辑：
/// 1. 获取搜索结果在文本章节中的位置（pageIndex, lineIndex, charIndex）
/// 2. 跳转到对应页面
/// 3. 使用 selectStartMoveIndex/selectEndMoveIndex 进行字符级选中高亮
void _jumpToPositionImpl({
  required _ReadBookActivityState state,
  required SearchResult result,
}) {
  final curTextChapter = state._readState.curTextChapter;
  if (curTextChapter == null) return;

  // 计算搜索结果在页面中的位置（对应原项目 viewModel.searchResultPositions）
  final positions = _searchResultPositionsOf(
    curTextChapter,
    result,
    state._searchContentQuery,
  );
  final pageIndex = positions[0];
  final lineIndex = positions[1];
  final charIndex = positions[2];
  final addLine = positions[3];
  final charIndex2 = positions[4];

  state._readNotifier.skipToPage(
    pageIndex,
    success: () {
      state._isSelectingSearchResult = true;
      try {
        // 对应原项目 binding.readView.curPage.selectStartMoveIndex(0, lineIndex, charIndex)
        (state._readViewKey.currentState as dynamic)?.curPage?.selectStartMoveIndex(
          TextPos(
            relativePagePos: 0,
            lineIndex: lineIndex,
            columnIndex: charIndex,
          ),
        );
        // 对应原项目 selectEndMoveIndex 逻辑
        if (addLine == 0) {
          // 同一行内选中
          (state._readViewKey.currentState as dynamic)?.curPage?.selectEndMoveIndex(
            TextPos(
              relativePagePos: 0,
              lineIndex: lineIndex,
              columnIndex: charIndex + state._searchContentQuery.length - 1,
            ),
          );
        } else if (addLine == 1) {
          // 跨下一行选中
          (state._readViewKey.currentState as dynamic)?.curPage?.selectEndMoveIndex(
            TextPos(
              relativePagePos: 0,
              lineIndex: lineIndex + 1,
              columnIndex: charIndex2,
            ),
          );
        } else if (addLine == -1) {
          // 跨页选中
          (state._readViewKey.currentState as dynamic)?.curPage?.selectEndMoveIndex(
            TextPos(
              relativePagePos: 1,
              lineIndex: 0,
              columnIndex: charIndex2,
            ),
          );
        }
      } catch (_) {
        // 平台限制：[ContentTextView] selectStartMoveIndex/selectEndMoveIndex 字符级定位需要底层支持
      }
      state._isSelectingSearchResult = false;
    },
  );
}

/// 退出搜索结果模式并取消文本选择
void _exitSearchModeImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() {
    state._isShowingSearchResult = false;
    state._searchResults = [];
    state._searchResultIndex = 0;
    state._searchContentQuery = '';
  });
  state._readNotifier.clearSearchResult();
  // 对应原项目 exitSearchMenu Line 1232-1240: 取消文本选择
  try {
    (state._readViewKey.currentState as dynamic)?.cancelSelect(true);
  } catch (_) {}
}

// ===================== 文本处理菜单回调（对应原项目 menu_set_charset / menu_reverse_content / menu_del_ruby_tag / menu_del_h_tag） =====================
// 从 _ReadBookActivityState 抽出：_setCharset、_reverseContent、_delRubyTag、_delHTag。
// 四个都是菜单回调，母文件仍保留同名委派。

/// 编码设置 - 对应原项目 menu_set_charset（本地书籍）
void _setCharsetImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  if (!book.isLocalTxt) {
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(content: Text(AppI18n.t('only_local_txt_support_charset'))),
    );
    return;
  }

  // 编码选项列表（对应原项目 CharsetDialog）
  final charsetOptions = [
    'UTF-8',
    'GBK',
    'GB18030',
    'GB2312',
    'Big5',
    'ISO-8859-1',
    'Windows-1252',
  ];
  final currentCharset = book.charset ?? 'UTF-8';

  unawaited(
    showDialog(
      context: state.context,
      builder: (ctx) => _buildCharsetSelectDialog(
        dialogContext: ctx,
        charsetOptions: charsetOptions,
        currentCharset: currentCharset,
        onSelect: (charset) async {
          if (charset != currentCharset) {
            book.charset = charset;
            await appDb.bookDao.updateBook(book: book);
            // 重新加载当前章节内容以应用新编码
            unawaited(
              state._readNotifier.loadContentAwait(
                state._readState.durChapterIndex,
                upContent: true,
                resetPageOffset: false,
              ),
            );
            if (!state.mounted) return;
            ScaffoldMessenger.of(state.context).showSnackBar(
              SnackBar(
                content: Text(
                  AppI18n.tFormat('charset_switched_reloading', [charset]),
                ),
                duration: const Duration(seconds: 1),
              ),
            );
          }
        },
      ),
    ),
  );
}

/// 倒序内容 - 对应原项目 menu_reverse_content
void _reverseContentImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  unawaited(state._readNotifier.reverseContent(book));
}

/// 删除 ruby 标签 - 对应原项目 menu_del_ruby_tag
void _delRubyTagImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  if (book.getDelTag(Book.rubyTag)) {
    book.removeDelTag(Book.rubyTag);
  } else {
    book.addDelTag(Book.rubyTag);
  }
  unawaited(state._readNotifier.refreshContentAll());
}

/// 删除 h 标签 - 对应原项目 menu_del_h_tag
void _delHTagImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  if (book.getDelTag(Book.hTag)) {
    book.removeDelTag(Book.hTag);
  } else {
    book.addDelTag(Book.hTag);
  }
  unawaited(state._readNotifier.refreshContentAll());
}

// ===================== 缓存下载 & 模拟阅读 =====================
// 从 _ReadBookActivityState 抽出：_downloadChapters、_startCache、
// _simulatedReading、_startSimulatedReading、_stopSimulatedReading。
// _downloadChapters / _simulatedReading 是菜单回调，其余仅组内互调。
// 注意：模拟阅读的三个字段（_simulatedReadingTimer / _isSimulatedReading /
// _simulatedReadingSpeed）仍定义在母文件的 State 上，这里通过 state 读写。

/// 下载 - 对应原项目 menu_download（对应原项目 CacheBook.start）
void _downloadChaptersImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
  required Future<void> Function(Book book, int start, int end) startCache,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  if (book.isLocal) {
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(content: Text(AppI18n.t('local_book_no_need_download'))),
    );
    return;
  }

  final chapterList = state._readState.chapterList;
  if (chapterList.isEmpty) {
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(content: Text(AppI18n.t('chapter_list_empty_manga'))),
    );
    return;
  }

  // 显示下载范围选择对话框（对应原项目 DownloadDialog）
  final durIndex = state._readState.durChapterIndex;
  final lastIndex = book.lastChapterIndex;

  unawaited(
    showDialog(
      context: state.context,
      builder: (ctx) => _buildDownloadRangeDialog(
        dialogContext: ctx,
        currentChapterTitle: chapterList[durIndex].title,
        totalChapters: chapterList.length,
        onDownloadAfter: () => startCache(book, durIndex, lastIndex),
        onDownloadAll: () => startCache(book, 0, lastIndex),
      ),
    ),
  );
}

/// 启动缓存下载（对应原项目 CacheBook.start）
Future<void> _startCacheImpl({
  required _ReadBookActivityState state,
  required Book book,
  required int start,
  required int end,
}) async {
  final cacheBookNotifier = state.ref.read(cacheBookProvider.notifier);
  final task = await cacheBookNotifier.getOrCreateByBookUrl(book.bookUrl);
  if (task != null) {
    await cacheBookNotifier.addDownload(book.bookUrl, start, end);
    await cacheBookNotifier.startProcessJob();
    if (state.mounted) {
      ScaffoldMessenger.of(state.context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('start_caching_from_to', [
              book.name,
              start + 1,
              end + 1,
            ]),
          ),
        ),
      );
    }
  } else {
    if (state.mounted) {
      ScaffoldMessenger.of(state.context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('cannot_create_cache_task_check_source')),
        ),
      );
    }
  }
}

/// 模拟阅读 - 对应原项目 menu_simulated_reading（自动翻页+计时）
void _simulatedReadingImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);

  if (state._isSimulatedReading) {
    _stopSimulatedReadingImpl(state: state, apply: apply);
    return;
  }

  // 显示模拟阅读配置对话框
  unawaited(
    showDialog(
      context: state.context,
      builder: (ctx) => _buildSimulatedReadingDialog(
        dialogContext: ctx,
        getSpeed: () => state._simulatedReadingSpeed,
        onSpeedChanged: (value) => state._simulatedReadingSpeed = value,
        onStart: () => _startSimulatedReadingImpl(state: state, apply: apply),
      ),
    ),
  );
}

/// 开始模拟阅读（对应原项目 Timer 定时翻页）
void _startSimulatedReadingImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  state._isSimulatedReading = true;
  // 保持屏幕常亮
  state._screenTimeOut = -1;
  state.screenOffTimerStart();

  state._simulatedReadingTimer?.cancel();
  state._simulatedReadingTimer = Timer.periodic(
    Duration(seconds: state._simulatedReadingSpeed),
    (_) {
      if (!state.mounted) {
        _stopSimulatedReadingImpl(state: state, apply: apply);
        return;
      }
      // 自动翻到下一页（对应原项目 ReadBook.moveToNextPage）
      try {
        (state._readViewKey.currentState as dynamic).keyTurnPage(
          PageDirection.next,
        );
      } catch (_) {}
    },
  );

  apply(() {});
  ScaffoldMessenger.of(state.context).showSnackBar(
    SnackBar(
      content: Text(
        AppI18n.tFormat('simulated_reading_started', [
          state._simulatedReadingSpeed,
        ]),
      ),
      duration: const Duration(seconds: 2),
    ),
  );
}

/// 停止模拟阅读
void _stopSimulatedReadingImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  state._simulatedReadingTimer?.cancel();
  state._simulatedReadingTimer = null;
  state._isSimulatedReading = false;
  // 恢复屏幕超时设置
  state._upScreenTimeOut();
  if (state.mounted) {
    apply(() {});
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(
        content: Text(AppI18n.t('auto_page_stopped')),
        duration: const Duration(seconds: 1),
      ),
    );
  }
}
