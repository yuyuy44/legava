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

    // 正则模式下命中长度与关键词长度不同，必须用结果自带的命中长度
    final queryLength =
        result.matchLength > 0 ? result.matchLength : query.length;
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
    content: Text(I18nFmt.checkAddToBookshelf(book.name)),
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
      I18nFmt.cloudProgressAhead(progress.durChapterIndex + 1),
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
        Text(I18nFmt.currentChapterLabel(currentChapterTitle)),
        Text(I18nFmt.totalChaptersCount(totalChapters)),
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
          Text(I18nFmt.autoPageEverySeconds(getSpeed())),
          const SizedBox(height: 16),
          Slider(
            value: getSpeed().toDouble(),
            min: 1.0,
            max: 60.0,
            divisions: 59,
            label: I18nFmt.secondsLabel(getSpeed()),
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
// 全屏图片查看器使用的图片来源解析。

/// 根据图片地址构建 [ImageProvider]
///
/// 支持网络、base64 data URL 与本地文件三种来源，供全屏查看器使用。
ImageProvider _imageProviderFor(String src) {
  if (src.startsWith('http')) {
    return NetworkImage(src);
  } else if (src.startsWith('data:')) {
    return MemoryImage(_decodeBase64ImageBytes(src));
  } else {
    return FileImage(File(src));
  }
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
  // 原项目 ReadBookActivity.kt Line 1298 用的就是 isAbsUrl()：
  // http/https 前缀判断（大小写不敏感），不是校验完整 URL 形状的正则。
  return text.isAbsUrl();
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
  final cacheHeight = (mq.size.height * dpr).round();

  return Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      children: [
        Positioned.fill(
          // PhotoView 内置手势：双指缩放、拖拽、双击缩放，单击关闭
          // （对应上游 07/27 图片查看手势增强）
          child: PhotoView(
            imageUrl: src,
            image: ResizeImage(
              _imageProviderFor(src),
              width: cacheWidth,
              height: cacheHeight,
            ),
            minScale: 1.0,
            maxScale: 5.0,
            onTap: () => Navigator.pop(dialogContext),
          ),
        ),
        Positioned(
          top: mq.padding.top + 8,
          right: 8,
          child: IconButton(
            tooltip: 'close'.getString(dialogContext),
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () => Navigator.pop(dialogContext),
          ),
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
  // 使用全屏路由（而非 showDialog）：图片查看器需要占满整屏，
  // 单击图片/空白关闭，支持双指缩放与双击缩放。
  unawaited(
    showGeneralDialog(
      context: state.context,
      barrierDismissible: true,
      barrierLabel: 'photo_viewer',
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (ctx, _, _) =>
          _buildPhotoDialog(dialogContext: ctx, src: src),
      transitionBuilder: (ctx, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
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
      final ok = await UnifiedHttp().download(src, filePath);
      if (!ok) {
        // 图片另存失败不阻断阅读，记日志即可
        debugPrint('保存图片失败: ${UnifiedHttp().lastError}');
      }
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
          I18nFmt.saveImageSuccessWithArg(fileName),
        ),
      ),
    );
  } catch (e) {
    if (!state.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(I18nFmt.saveImageFailedWithArg(e)),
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
    _handleKeyPageImpl(
      state: state,
      direction: PageDirection.prev,
      longPress: isLongPress,
    );
    return true;
  }
  if (_isNextKeyImpl(state: state, key: event.logicalKey)) {
    _handleKeyPageImpl(
      state: state,
      direction: PageDirection.next,
      longPress: isLongPress,
    );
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
    _handleKeyPageImpl(
      state: state,
      direction: PageDirection.prev,
      longPress: isLongPress,
    );
    return true;
  }
  if (event.logicalKey == LogicalKeyboardKey.pageDown ||
      event.logicalKey == LogicalKeyboardKey.arrowRight ||
      event.logicalKey == LogicalKeyboardKey.space) {
    _handleKeyPageImpl(
      state: state,
      direction: PageDirection.next,
      longPress: isLongPress,
    );
    return true;
  }

  return false;
}

/// 鼠标滚轮翻页（对应原项目 onGenericMotionEvent + mouseWheelPage Line 1422-1433）
void _onPointerSignalImpl({
  required _ReadBookActivityState state,
  required PointerSignalEvent event,
}) {
  if (event is! PointerScrollEvent) return;
  if (state.menuLayoutIsVisible || !AppConfig.instance.mouseWheelPage) return;
  final dy = event.scrollDelta.dy;
  if (dy == 0) return;

  // 段落阅读模式：原生列表自己滚动，不用 direction 翻页
  // （对应上游 mouseWheelPage Line 1684-1688，距离符号取反、速度除以 2）
  if (AppConfig.instance.paragraphReadMode) {
    final distance = -(dy * (AppConfig.instance.mouseWheelScrollSpeed / 2));
    state._paragraphReadPageKey.currentState?.scrollByPixels(distance);
    return;
  }

  // 滚动阅读模式下按滚轮增量滚动，滚动距离受「滚轮速度」调节
  // （对应原项目: scrollDistance = distance * (mouseWheelScrollSpeed / 2f)）
  if (state.readViewState?.isScroll ?? false) {
    final distance = dy * (AppConfig.instance.mouseWheelScrollSpeed / 2);
    state.readViewState?.curPage?.scroll(distance.round());
    return;
  }

  if (dy > 0) {
    _keyPageDebounceImpl(
      state: state,
      direction: PageDirection.next,
      mouseWheel: true,
    );
  } else {
    _keyPageDebounceImpl(
      state: state,
      direction: PageDirection.prev,
      mouseWheel: true,
    );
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
    _keyPageDebounceImpl(
      state: state,
      direction: direction,
      longPress: longPress,
    );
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
  // 对应上游 keyPage Line 1745-1748：段落模式改走 scrollScreen，
  // 不再触发自绘视图的翻页动画（此时该视图已被隐藏）。
  if (AppConfig.instance.paragraphReadMode) {
    if (direction != PageDirection.none) {
      state._paragraphReadPageKey.currentState?.scrollScreen(
        direction == PageDirection.next,
      );
    }
    return;
  }
  try {
    state.readViewState?.keyTurnPage(direction);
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

  // provider 已改为 family，需按书籍地址取对应实例
  final searchNotifier = state.ref.read(
    searchContentProvider(book.bookUrl).notifier,
  );
  await searchNotifier.initBook();

  if (!state.mounted) return;

  // 捕获当前阅读位置锚点（对应上游 ReadBookActivity.openSearchActivity
  // 里的 ContentSearchAnchor.capture）：方向性搜索靠它裁剪章内命中，
  // 跳转靠它精确定位。
  final readState = state._readState;
  final curTextChapter = readState.curTextChapter;
  final anchor = curTextChapter == null
      ? null
      : ContentSearchAnchor.capture(
          chapterIndex: readState.durChapterIndex,
          text: curTextChapter.getContent(),
          titleLength: curTextChapter.layoutTitleLength,
          position: readState.durChapterPos,
        );

  final result = await Navigator.push<SearchResult>(
    state.context,
    MaterialPageRoute(
      builder: (_) => SearchContentScreen(
        bookUrl: book.bookUrl,
        anchor: anchor,
      ),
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
  // provider 已改为 family，需按书籍地址取对应实例
  final bookUrl = state._readState.book?.bookUrl ?? '';
  final searchNotifier = state.ref.read(
    searchContentProvider(bookUrl).notifier,
  );
  final searchState = state.ref.read(searchContentProvider(bookUrl));

  var list = searchState.searchResults;
  if (list.isEmpty && first.query.isNotEmpty) {
    await searchNotifier.searchContent(first.query);
    list = state.ref.read(searchContentProvider(bookUrl)).searchResults;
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
  unawaited(
    _skipToSearchImpl(state: state, result: state._searchResults[newIndex]),
  );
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

  // 方向性搜索的结果带锚点：先在当前排版文本里解析真实位置。
  // 替换净化 / 标题设置变化后，搜索时的坐标可能已经不准，锚点能纠正；
  // 解析不出来就明确提示，不跳到一个猜测的位置。
  var target = result;
  if (result.contentAnchor != null) {
    final match = resolveContentSearchMatch(
      result,
      curTextChapter.getContent(),
      curTextChapter.layoutTitleLength,
    );
    if (match == null) {
      AppLog().put('搜索结果定位失败：锚点无法解析');
      final messenger = ScaffoldMessenger.maybeOf(state.context);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('content_search_result_unavailable')),
        ),
      );
      return;
    }
    target = result.copyWith(
      queryIndexInChapter: match.start,
      matchLength: match.length,
    );
  }

  // 计算搜索结果在页面中的位置（对应原项目 viewModel.searchResultPositions）
  final positions = _searchResultPositionsOf(
    curTextChapter,
    target,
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
        state.readViewState?.curPage?.selectStartMoveIndex(
          TextPos(lineIndex: lineIndex, columnIndex: charIndex),
        );
        // 对应原项目 selectEndMoveIndex 逻辑
        if (addLine == 0) {
          // 同一行内选中
          state.readViewState?.curPage?.selectEndMoveIndex(
            TextPos(
              lineIndex: lineIndex,
              columnIndex: charIndex +
                  (target.matchLength > 0
                      ? target.matchLength
                      : state._searchContentQuery.length) -
                  1,
            ),
          );
        } else if (addLine == 1) {
          // 跨下一行选中
          state.readViewState?.curPage?.selectEndMoveIndex(
            TextPos(lineIndex: lineIndex + 1, columnIndex: charIndex2),
          );
        } else if (addLine == -1) {
          // 跨页选中
          state.readViewState?.curPage?.selectEndMoveIndex(
            TextPos(relativePagePos: 1, lineIndex: 0, columnIndex: charIndex2),
          );
        }
      } catch (e) {
        // 字符级定位在极端排版（超长行、跨页偏移）下可能越界。相关方法
        // 本身是存在的（page_view.dart / content_text_view.dart 的
        // selectStartMoveIndex / selectEndMoveIndex），这里只是防御性
        // 捕获：记录日志、保留已完成的跳页，不打断阅读。
        AppLog().put('搜索结果字符级定位失败', error: e);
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
  //
  // 原先写作 cancelSelect(true)，但 _ReadViewState.cancelSelect() 并不接受
  // 参数 —— dynamic 调用时多余实参会被静默丢弃，强类型后由编译器暴露。
  state.readViewState?.cancelSelect();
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
                  I18nFmt.charsetSwitchedReloading(charset),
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
            I18nFmt.startCachingFromTo(book.name,
              start + 1,
              end + 1,),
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
        state.readViewState?.keyTurnPage(PageDirection.next);
      } catch (_) {}
    },
  );

  apply(() {});
  ScaffoldMessenger.of(state.context).showSnackBar(
    SnackBar(
      content: Text(
        I18nFmt.simulatedReadingStarted(state._simulatedReadingSpeed,),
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

// ===================== 菜单 / 书签 / 文本选择操作 =====================
// 从 _ReadBookActivityState 抽出：showActionMenu、addBookmark、showTextActionMenu、
// _onTextAction、_openSelectedTextInBrowser、_openReplaceEditWithSelectedText。
// 前三个是 @override / 菜单回调，母文件保留委派；_onTextAction 被本文件的
// [_TextActionMenuCallback] 反向调用，也必须保留。
// 四个小方法（_dismissTextActionMenu / _showDictDialog / _shareSelectedText /
// _showEffectiveReplacesDialog）各不到 10 行，留在母文件，由 impl 直接调用。

/// 菜单显示/隐藏（对应原项目 showActionMenu Line 1108-1115）
void _showActionMenuImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  // 正在选择搜索结果时，不弹出菜单（对应原项目 isSelectingSearchResult 判断）
  if (state._isSelectingSearchResult) return;
  final aloud = state.ref.read(readAloudProvider);
  // 对应原项目: BaseReadAloudService.isRun -> showReadAloudDialog()
  if (aloud.isSpeaking) {
    state._showReadAloudDialog();
    return;
  }
  // 对应原项目: isAutoPage -> showDialogFragment<AutoReadDialog>()
  if (state._isAutoPage) {
    state._showAutoReadDialog();
    return;
  }
  // 对应原项目: isShowingSearchResult -> binding.searchMenu.runMenuIn()
  if (state._isShowingSearchResult) {
    // 搜索模式下切换搜索栏显示
    apply(() {
      state._showMenu = !state._showMenu;
      state.bottomDialog = state._showMenu ? 1 : 0;
    });
    return;
  }

  // 对应原项目: else -> binding.readMenu.runMenuIn()
  apply(() {
    state._showMenu = !state._showMenu;
    state.bottomDialog = state._showMenu ? 1 : 0;
  });
  state.upSystemUiVisibility(toolBarHide: !state._showMenu);
  if (!state._showMenu) {
    state._focusNode.requestFocus();
  }
}

/// 书签（对应原项目 addBookmark）
void _addBookmarkImpl({required _ReadBookActivityState state}) {
  final book = state._readState.book;
  final page = state._readState.curTextChapter?.getPage(
    state._readState.durPageIndex,
  );
  if (book == null || page == null) return;

  final bookmark = book.createBookMark();
  bookmark.chapterIndex = state._readState.durChapterIndex;
  bookmark.chapterPos = state._readState.durChapterPos;
  bookmark.chapterName = page.title;
  bookmark.bookText = page.text.trim();

  unawaited(
    showDialog(
      context: state.context,
      builder: (context) => BookmarkDialog(
        bookmark: bookmark,
        position: -1,
        onDelete: () => Navigator.pop(context),
        onUpdate: (updated) async {
          await appDb.bookmarkDao.insertBookmark(bookmark: updated);
          if (!context.mounted) return;
          Navigator.pop(context);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('bookmark_saved'))));
        },
      ),
    ),
  );
}

/// 文本选择操作菜单（对应原项目 showTextActionMenu）
void _showTextActionMenuImpl({
  required _ReadBookActivityState state,
  required Rect selectionRect,
}) {
  state._textActionMenu?.dismiss();
  if (!state.mounted) return;
  final selectedText = state._readViewSelectedText();
  state._textActionMenu = TextActionMenu(
    selectedText: selectedText,
    callback: _TextActionMenuCallback(state),
  );
  try {
    final overlayState = Overlay.of(state.context);
    state._textActionMenu!.show(
      overlayState,
      selectionRect,
      viewportHeight: MediaQuery.of(state.context).size.height,
    );
  } catch (e) {
    state._textActionMenu = null;
  }
}

/// TextActionMenu 回调分发
void _onTextActionImpl({
  required _ReadBookActivityState state,
  required TextAction action,
}) {
  state._dismissTextActionMenu();
  final selectedText = state._readViewSelectedText();
  switch (action) {
    case TextAction.copy:
      if (selectedText.isNotEmpty) {
        unawaited(Clipboard.setData(ClipboardData(text: selectedText)));
        ScaffoldMessenger.of(state.context).showSnackBar(
          SnackBar(
            content: Text('copied_to_clipboard'.getString(state.context)),
            duration: const Duration(seconds: 1),
          ),
        );
      }
      break;
    case TextAction.replace:
      _openReplaceEditWithSelectedTextImpl(state: state);
      break;
    case TextAction.bookmark:
      state.addBookmark();
      break;
    case TextAction.aloud:
      unawaited(state._readNotifier.readAloud());
      break;
    case TextAction.dict:
      state._showDictDialog();
      break;
    case TextAction.searchContent:
      final selectedText = state._readViewSelectedText();
      state.openSearchActivity(selectedText);
      break;
    case TextAction.browser:
      unawaited(_openSelectedTextInBrowserImpl(state: state));
      break;
    case TextAction.share:
      state._shareSelectedText();
      break;
    case TextAction.highlight:
      unawaited(_addHighlightImpl(state: state));
      break;
  }
}

/// 手动划线（对应原项目 menu_highlight）
///
/// 选区坐标在 `ContentTextView` 里换算（见其 createHighlight），这里负责落库。
/// 选区为空时 createHighlight 返回 null，此时不写入也不提示——与上游一致，
/// 空选区不构成一次标注。
/// 上次使用的标注样式（对应原项目 PreferKey.highlightLastStyle）
///
/// 读不到或解析失败时返回 null，由 [HighlightStyles.visible] 兜底成预设。
HighlightStyle? _lastHighlightStyle() {
  final raw = AppConfig.instance.prefs.getString(PreferKey.highlightLastStyle);
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return HighlightStyle.fromJson(decoded);
    }
  } catch (_) {
    // 旧数据或损坏：忽略，走预设
  }
  return null;
}

/// 记录上次使用的标注样式
Future<void> _saveLastHighlightStyle(HighlightStyle style) =>
    AppConfig.instance.prefs.setString(
      PreferKey.highlightLastStyle,
      jsonEncode(style.toJson()),
    );

/// 重新排版当前章节
///
/// 高亮区间是在**排版阶段**算进每一行的（line.highlightRanges），数据库改了
/// 不等于屏幕上变了。新建/改样式/删除之后都必须调它，否则表现为"操作没生效"。
void _reloadCurrentChapter(_ReadBookActivityState state) {
  unawaited(
    state._readNotifier.loadContentAwait(
      state._readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
      // 必须强制重排：不加 forceReload 会命中已有的排版缓存，高亮区间不会
      // 重算 —— 表现就是"改了样式/删了标注，屏幕上没变化"。
      forceReload: true,
    ),
  );
}

Future<void> _addHighlightImpl({
  required _ReadBookActivityState state,
}) async {
  // 样式必须可见：空样式会让划线画不出来，看起来像没生效
  var style = HighlightStyles.visible(_lastHighlightStyle());
  final highlight = state.readViewState?.createHighlight(style);
  if (highlight == null) return;
  await appDb.highlightDao.insertHighlight(highlight);
  await _saveLastHighlightStyle(style);
  if (!state.mounted) return;

  // 划完弹出预设面板（对应原项目 showHighlightActionMenu）：可换样式或撤销。
  // 不弹的话用户只能一直用「上次那个」样式，而没有任何入口去改。
  final result = await showHighlightPresetSheet(
    state.context,
    current: style,
  );

  if (result?.deleted == true) {
    await appDb.highlightDao.deleteHighlight(highlight);
  } else if (result?.cleared == true) {
    // 清除着色但保留该标注（笔记/定位不丢）：写空样式并保留记录。
    // 此前没有这个分支，用户只能"删除整条"，笔记一并丢失。
    highlight.applyStyle(const HighlightStyle());
    await appDb.highlightDao.updateHighlight(highlight);
  } else {
    final picked = result?.style;
    if (picked != null && picked != style) {
      style = picked;
      highlight.applyStyle(style);
      await appDb.highlightDao.updateHighlight(highlight);
      await _saveLastHighlightStyle(style);
    }
  }

  // 无论选了样式还是撤销，都要重新排版：
  // - 保留 → 让它显示出来（少了这步就是"划了没反应"）
  // - 撤销 → 清掉可能已经画上的部分
  if (state.mounted) _reloadCurrentChapter(state);
}

/// 下拉切换书签（对应原项目 ReadBookActivity.toggleBookmark Line 2708）
///
/// 语义是**切换**：当前页已有书签则删除，没有则添加。
/// 判定"当前页"用的是 durChapterIndex + durChapterPos 所在页 —— 与书签
/// 列表按章节/位置过滤的口径一致。
Future<void> _toggleBookmarkImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) async {
  final book = state._readState.book;
  if (book == null) return;

  final chapterIndex = state._readState.durChapterIndex;
  final page = state.readViewState?.getCurVisiblePage();

  final marks = await appDb.bookmarkDao.getByBook(book.name, book.author);
  final onPage = marks
      .where((m) => m.chapterIndex == chapterIndex && _posOnPage(m, page))
      .toList();

  if (onPage.isNotEmpty) {
    for (final m in onPage) {
      await appDb.bookmarkDao.deleteBookmark(bookmark: m);
    }
    _toastBookmark(state, AppI18n.t('bookmark_removed'));
  } else {
    // _addBookmarkImpl 是 void（内部自己 unawaited），不能 await
    _addBookmarkImpl(state: state);
    _toastBookmark(state, AppI18n.t('bookmark_added'));
  }
  apply(() {});
}

/// 书签是否落在当前页上
bool _posOnPage(Bookmark m, TextPage? page) {
  if (page == null) return false;
  // 页在章节中的起始下标（书签的 chapterPos 也是章节坐标，两者可比）
  final start = page.chapterPosition;
  final end = start + page.charSize;
  return m.chapterPos >= start && m.chapterPos < end;
}

void _toastBookmark(_ReadBookActivityState state, String msg) {
  if (!state.mounted) return;
  ScaffoldMessenger.of(state.context).showSnackBar(
    SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
  );
}

/// 点中正文里的**规则**高亮（对应原项目 onHighlightRuleClick）
///
/// 三个入口对齐上游 ReadBookActivity：
/// - 编辑规则：直接打开该规则的编辑对话框（规则页同款）
/// - 停用规则：把 isEnabled 置 false 后刷新规则并重新排版
/// - 规则管理：跳到高亮规则管理页
Future<void> _showHighlightRuleActionImpl({
  required _ReadBookActivityState state,
  required int ruleId,
}) async {
  final rulesAsync = state.ref.read(highlightRuleListProvider);
  // riverpod 该版本没有 AsyncValue.valueOrNull，用 as 取值（沿用 highlight_rule_page 的读法）
  final rules = rulesAsync.asData?.value;
  final rule = rules?.where((r) => r.id == ruleId).firstOrNull;
  if (rule == null) return;

  final action = await showModalBottomSheet<String>(
    context: state.context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: Text(AppI18n.tFormat('highlight_rule_edit_title', [])),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.visibility_off),
              title: Text(AppI18n.t('highlight_rule_disable')),
              onTap: () => Navigator.pop(ctx, 'disable'),
            ),
            ListTile(
              leading: const Icon(Icons.list_alt),
              title: Text(AppI18n.t('highlight_rule')),
              onTap: () => Navigator.pop(ctx, 'manage'),
            ),
          ],
        ),
      ),
    ),
  );
  if (action == null || !state.mounted) return;

  switch (action) {
    case 'edit':
      await showHighlightRuleEditDialog(state.context, rule: rule);
      break;
    case 'disable':
      await state.ref
          .read(highlightRuleListProvider.notifier)
          .setEnabled(rule, false);
      if (!state.mounted) return;
      ScaffoldMessenger.of(state.context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('highlight_rule_disabled')),
          duration: const Duration(seconds: 1),
        ),
      );
      break;
    case 'manage':
      // 跳到高亮规则管理页（对应原项目 startActivity<HighlightRuleActivity>()）
      unawaited(state.context.push('/highlightRule'));
      break;
  }
}

/// 点中正文里的手动标注（对应原项目 CallBack.onHighlightClick）
///
/// 改完要**重新排版**：高亮区间是在排版阶段算进每一行的（line.highlightRanges），
/// 不重新加载章节的话，改了样式/备注当页看不到变化。
Future<void> _onManualHighlightTapImpl({
  required _ReadBookActivityState state,
  required BookHighlight highlight,
}) async {
  var changed = false;
  var deleted = false;

  await showHighlightEditSheet(
    state.context,
    highlight: highlight,
    // 创建规则时把当前书名作为默认作用域（对应原项目
    // HighlightRuleEditDialog.create(scope = ReadBook.book?.name)）
    bookName: state._readState.book?.name,
    onSave: (h) async {
      await appDb.highlightDao.updateHighlight(h);
      changed = true;
    },
    onDelete: (h) async {
      await appDb.highlightDao.deleteHighlight(h);
      deleted = true;
    },
  );

  if (!changed && !deleted) return;
  if (!state.mounted) return;
  _reloadCurrentChapter(state);
}

/// 在浏览器中搜索选中文本 - 对应原项目 menu_browser
Future<void> _openSelectedTextInBrowserImpl({
  required _ReadBookActivityState state,
}) async {
  final text = state._readViewSelectedText().trim();
  if (text.isEmpty) return;

  // 提前捕获，避免 await 之后使用 BuildContext
  final messenger = ScaffoldMessenger.of(state.context);
  final cannotOpenMsg = AppI18n.t('cannot_open_link');

  Uri url;
  if (_isAbsUrl(text)) {
    url = Uri.parse(text);
  } else {
    url = Uri.parse(
      'https://www.google.com/search?q=${Uri.encodeComponent(text)}',
    );
  }

  try {
    // 原先此处空 catch 静默吞掉一切异常，包括 canLaunchUrl 返回 false
    // （设备上没有可处理该链接的应用）的情况，用户点「浏览器搜索」后表现为
    // 「点了没反应」。这里补上可见反馈。
    final canLaunch = await canLaunchUrl(url);
    if (!canLaunch) {
      if (!state.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(cannotOpenMsg)));
      return;
    }
    await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (e) {
    AppLog().put('打开链接失败: $url', error: e);
    if (!state.mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(cannotOpenMsg)));
  }
}

/// 打开替换规则编辑页面并预填选中文字（对应原项目 ReadBookActivity Line 866-883 menu_replace）
///
/// 原项目逻辑：
/// 1. 构建 scopes 列表（书名 + 书源URL）
/// 2. 将选中文字按行 trim 后拼接为 pattern
/// 3. 启动 ReplaceEditActivity 并传入 pattern 和 scope
void _openReplaceEditWithSelectedTextImpl({
  required _ReadBookActivityState state,
}) {
  final selectedText = state._readViewSelectedText();
  if (selectedText.isEmpty) return;

  // 对应原项目：选中文字按行 trim 后用换行拼接
  final text = selectedText.split('\n').map((line) => line.trim()).join('\n');

  // 对应原项目：构建 scopes 列表
  final scopes = <String>[];
  final bookName = state._readState.book?.name;
  if (bookName != null) {
    scopes.add(bookName);
  }
  final sourceUrl = state._readState.bookSource?.bookSourceUrl;
  if (sourceUrl != null) {
    scopes.add(sourceUrl);
  }

  Navigator.push(
    state.context,
    MaterialPageRoute(
      builder: (_) =>
          ReplaceEditActivity(pattern: text, scope: scopes.join(';')),
    ),
  );
}

// ===================== 章节付费（对应原项目 ReadMenu 章节付费选项） =====================
// 从 _ReadBookActivityState 抽出：_hasVipChapter、_chapterPay。
// 两者都由菜单/UI 引用（_hasVipChapter 决定菜单项是否显示），母文件保留委派。

/// 是否有VIP未付费章节（对应原项目 ReadMenu 章节付费判断逻辑）
bool _hasVipChapterImpl({required _ReadBookActivityState state}) {
  final bookSource = state._readState.bookSource;
  if (bookSource == null) return false;
  // 需要有 loginUrl 且当前章节为 VIP 且未付费
  if (bookSource.loginUrl == null || bookSource.loginUrl!.isEmpty) {
    return false;
  }
  final chapter = state._readState.currentChapter;
  if (chapter == null) return false;
  return chapter.isVip && !chapter.isPay;
}

/// 章节付费（对应原项目 ReadMenu 章节付费选项）
Future<void> _chapterPayImpl({required _ReadBookActivityState state}) async {
  final book = state._readState.book;
  if (book == null || book.isLocal) return;

  final chapter = state._readState.currentChapter;
  if (chapter == null) return;

  // 弹出确认对话框（对应原项目 ReadBookActivity.payAction）
  final confirmed = await showDialog<bool>(
    context: state.context,
    builder: (ctx) => _buildChapterPayConfirmDialog(
      dialogContext: ctx,
      chapterTitle: chapter.title,
    ),
  );
  if (confirmed != true || !state.mounted) return;

  try {
    final bookSource = state._readState.bookSource;
    if (bookSource == null) {
      ScaffoldMessenger.of(
        state.context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('no_source_info'))));
      return;
    }

    final payAction = bookSource.ruleContent?.payAction;
    if (payAction == null || payAction.isEmpty) {
      ScaffoldMessenger.of(
        state.context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('source_no_pay_rule'))));
      return;
    }

    // 使用 AnalyzeRule 执行付费 JS
    final analyzeRule = AnalyzeRule(source: book);
    analyzeRule.setContent(chapter, baseUrl: chapter.url);
    final result = (await analyzeRule.evalJSAsync(payAction)).toString();

    if (!state.mounted) return;

    if (result.startsWith('http://') || result.startsWith('https://')) {
      // 打开付费页面
      Navigator.push(
        state.context,
        MaterialPageRoute(
          builder: (_) => ChapterWebViewPage(
            url: result,
            title: 'chapter_pay_label'.getString(state.context),
          ),
        ),
      );
    } else if (result.toLowerCase() == 'true') {
      // 购买成功，刷新目录和内容
      unawaited(state._readNotifier.loadChapterList(book.bookUrl));
      ScaffoldMessenger.of(
        state.context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('purchase_success'))));
    } else {
      ScaffoldMessenger.of(state.context).showSnackBar(
        SnackBar(
          content: Text(
            I18nFmt.payActionReturnedWithArg(result),
          ),
        ),
      );
    }
  } catch (e) {
    if (!state.mounted) return;
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(
        content: Text(I18nFmt.payActionErrorWithArg(e)),
      ),
    );
  }
}

// ===================== 内容编辑保存 & OptionsMenu 回调 =====================
// 对应原项目 book_read.xml 菜单项：刷新当前/后续/全部、翻页动画、重新分段、
// 更新目录、繁简转换、复制章节URL，以及 replaceContent。
// 九个都是菜单回调或对外方法，母文件保留同名委派。

/// 保存编辑后的内容到缓存并重新加载当前章节（对应原项目 ReadBookActivity.replaceContent Line 1102-1106）
Future<void> _replaceContentImpl({
  required _ReadBookActivityState state,
  required String content,
}) async {
  final book = state._readState.book;
  if (book == null) return;

  // 获取当前章节
  final chapter = await appDb.bookChapterDao.getChapterByIndex(
    book.bookUrl,
    state._readState.durChapterIndex,
  );
  if (chapter == null) return;

  // 保存编辑后的内容到缓存（对应原项目 viewModel.saveContent(it, content)）
  await BookHelp.saveText(book, chapter, content);

  // 重新加载当前章节
  await state._readNotifier.loadContentAwait(
    state._readState.durChapterIndex,
    upContent: true,
    resetPageOffset: false,
  );
}

/// 刷新当前章节 - 对应原项目 menu_refresh / menu_refresh_dur Line 477-488
void _refreshCurrentChapterImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  unawaited(
    state._readNotifier.loadContentAwait(
      state._readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    ),
  );
}

/// 刷新后续章节 - 对应原项目 menu_refresh_after Line 490-500
void _refreshAfterChaptersImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  unawaited(state._readNotifier.refreshContentAfter());
}

/// 刷新全部 - 对应原项目 menu_refresh_all Line 502-511
void _refreshAllChaptersImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  unawaited(state._readNotifier.refreshContentAll());
}

/// 翻页动画配置 - 对应原项目 menu_page_anim Line 560-563
void _showPageAnimConfigImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  // 打开阅读样式对话框的翻页动画部分
  unawaited(
    showModalBottomSheet(
      context: state.context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(),
      builder: (_) => const ReadStyleDialog(),
    ),
  );
}

/// 重新分段 - 对应原项目 menu_re_segment Line 528-532
void _toggleReSegmentImpl({required _ReadBookActivityState state}) {
  final book = state._readState.book;
  if (book == null) return;
  book.setReSegment(!book.getReSegment());
  unawaited(
    state._readNotifier.loadContentAwait(
      state._readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    ),
  );
}

/// 更新目录 - 对应原项目 menu_update_toc Line 516-525
void _updateTocImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  unawaited(state._readNotifier.loadChapterList(book.bookUrl));
}

/// 繁简转换 - 对应原项目 ChineseConverter
void _chineseConvertImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final type = AppConfig.instance.chineseConverterType;
  AppConfig.instance.chineseConverterType = (type + 1) % 3;
  // 重新加载当前章节内容以应用繁简转换
  unawaited(
    state._readNotifier.loadContentAwait(
      state._readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    ),
  );
}

/// 复制章节URL - 对应原项目 ReadMenu 章节URL长按
void _copyChapterUrlImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final chapter = state._readState.currentChapter;
  if (chapter == null) return;
  final url = chapter.url;
  if (url.isEmpty) return;
  unawaited(Clipboard.setData(ClipboardData(text: url)));
  if (!state.mounted) return;
  ScaffoldMessenger.of(state.context).showSnackBar(
    SnackBar(
      content: Text('url_copied'.getString(state.context)),
      duration: const Duration(seconds: 1),
    ),
  );
}

// ===================== 尾部菜单回调（进度 / 图片样式 / WebDAV / 备份 / 日志） =====================
// 从 _ReadBookActivityState 抽出：_getProgress、_coverProgress、_sameTitleRemoved、
// _imageStyle、_checkWebDavAvailable、_openTocRegexDialog、_showAppLogDialog、
// _showReadMenuHelp、_startBackupJob。全部是菜单回调，母文件保留同名委派。

/// 获取进度 - 对应原项目 menu_get_progress
void _getProgressImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  unawaited(
    state._readNotifier.syncProgress(
      newProgressAction: (progress) {
        if (state.mounted) state.sureNewProgress(progress);
      },
    ),
  );
}

/// 覆盖进度 - 对应原项目 menu_cover_progress
void _coverProgressImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  unawaited(state._readNotifier.saveProgress());
  if (state.mounted) {
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(
        content: Text(AppI18n.t('progress_covered')),
        duration: const Duration(seconds: 1),
      ),
    );
  }
}

/// 移除重复标题 - 对应原项目 menu_same_title_removed
void _sameTitleRemovedImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  unawaited(state._readNotifier.reverseRemoveSameTitle());
}

/// 图片样式 - 对应原项目 menu_image_style
void _imageStyleImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final imgStyles = [
    Book.imgStyleDefault,
    Book.imgStyleFull,
    Book.imgStyleText,
    Book.imgStyleSingle,
  ];
  final styleNames = [
    'text_default'.getString(state.context),
    'full_screen'.getString(state.context),
    'text_wrap'.getString(state.context),
    'single_page'.getString(state.context),
  ];
  unawaited(
    showDialog(
      context: state.context,
      builder: (ctx) => _buildImageStyleDialog(
        dialogContext: ctx,
        imgStyles: imgStyles,
        styleNames: styleNames,
        onSelect: (index) {
          final book = state._readState.book;
          if (book == null) return;
          book.setImageStyle(imgStyles[index]);
          if (imgStyles[index] == Book.imgStyleSingle) {
            // 切换图片样式single后，自动切换为覆盖模式（对应原项目 setPageAnim(0)）
            book.setPageAnim(0);
            ReadBookConfig.durConfig.setCurPageAnim(0);
          }
          unawaited(
            state._readNotifier.loadContentAwait(
              state._readState.durChapterIndex,
              upContent: true,
              resetPageOffset: false,
            ),
          );
        },
      ),
    ),
  );
}

/// 检查 WebDAV 可用性（对应原项目 upMenu 中 AppWebDav.isOk 检查）
Future<void> _checkWebDavAvailableImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) async {
  try {
    final isOk = AppWebDav().isOk;
    if (state.mounted && state._canSyncProgress != isOk) {
      apply(() => state._canSyncProgress = isOk);
    }
  } catch (_) {
    if (state.mounted && state._canSyncProgress) {
      apply(() => state._canSyncProgress = false);
    }
  }
}

/// 目录正则 - 对应原项目 menu_toc_regex
void _openTocRegexDialogImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  final book = state._readState.book;
  if (book == null) return;
  unawaited(
    showDialog(
      context: state.context,
      builder: (_) => TxtTocRuleDialog(tocRegex: book.tocUrl),
    ),
  );
}

/// 日志 - 对应原项目 menu_log
void _showAppLogDialogImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  unawaited(
    showDialog(context: state.context, builder: (_) => const AppLogDialog()),
  );
}

/// 书籍备忘录 - 对应上游 ReadBookActivity.showBookMemo Line 2176-2182
void _showBookMemoDialogImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  final book = state.ref.read(readBookProvider).book;
  if (book == null) return;
  // 打开弹窗时收起菜单（上游 showDialogFragment 也会让菜单退出）
  apply(() => state._showMenu = false);
  unawaited(showBookMemoDialog(state.context, book.bookUrl));
}

/// 帮助 - 对应原项目 menu_help -> showHelp("readMenuHelp")
void _showReadMenuHelpImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  apply(() => state._showMenu = false);
  // 对应原项目 showHelp("readMenuHelp")
  unawaited(
    showDialog(
      context: state.context,
      builder: (ctx) => _buildReadMenuHelpDialog(dialogContext: ctx),
    ),
  );
}

/// 启动定时备份任务（对应原项目 ReadBookActivity.startBackupJob Line 1568-1579）
///
/// 原项目逻辑：
/// - 5分钟延迟后执行
/// - 上传书籍进度到 WebDAV
/// - 更新书籍记录
/// - 自动备份
void _startBackupJobImpl({required _ReadBookActivityState state}) {
  state._backupTimer?.cancel();
  state._backupTimer = Timer(const Duration(minutes: 5), () async {
    final book = state._readState.book;
    if (book == null) return;
    try {
      // 对应原项目 AppWebDav.uploadBookProgress(it)
      await AppWebDav.uploadBookProgress(book);
      // 对应原项目 it.update()
      await appDb.bookDao.updateBook(book: book);
      // 对应原项目 Backup.autoBack(this@ReadBookActivity)
      await Backup.autoBack();
    } catch (_) {
      // 备份失败不影响阅读
    }
  });
}

// ===================== 阅读页事件监听注册 =====================
// ===================== 段评统计加载 =====================
// 对应原项目 ReadBookActivity.loadReviewSummaryIfNeeded / applyReviewSummary
// （2026/09 上游段评统计链路）。

/// 加载当前章节的段评统计并按需刷新排版
Future<void> _loadReviewSummaryIfNeededImpl({
  required _ReadBookActivityState state,
}) async {
  final book = state._readState.book;
  final source = state._readState.bookSource;
  if (book == null || source == null) {
    ChapterProvider.clearReviewCounts();
    return;
  }
  final rule = source.ruleReview;
  final summaryUrl = rule?.configuredSummaryUrl();
  if (rule == null || summaryUrl == null) {
    state._reviewSummaryAppliedKey = null;
    state._reviewSummaryLoadingKey = null;
    ChapterProvider.clearReviewCounts();
    return;
  }
  final chapterIndex = state._readState.durChapterIndex;
  final key =
      '${source.bookSourceUrl}|${book.bookUrl}|${rule.hashCode}#$chapterIndex';
  if (state._reviewSummaryAppliedKey == key ||
      state._reviewSummaryLoadingKey == key) {
    return;
  }

  // 章节未就绪时不清旧计数（翻章过程中旧章仍有展示价值）
  var chapter = state._readState.curTextChapter?.chapter;
  if (chapter == null || chapter.index != chapterIndex) {
    chapter = await appDb.bookChapterDao.getChapterByIndex(
      book.bookUrl,
      chapterIndex,
    );
  }
  if (chapter == null || chapter.isVolume) return;

  state._reviewSummaryLoadingKey = key;
  if (state._reviewSummaryAppliedKey != key) {
    ChapterProvider.clearReviewCounts();
  }
  try {
    final result = await ReviewService().getSummary(
      book: book,
      source: source,
      chapter: chapter,
    );
    if (!state.mounted) return;
    // 陈旧检查：加载期间已翻章则丢弃
    if (state._readState.durChapterIndex != chapterIndex) return;
    if (result == null) {
      state._reviewSummaryAppliedKey = key;
      ChapterProvider.clearReviewCounts();
      return;
    }
    ChapterProvider.setReviewCounts(chapterIndex, result.counts, result.keys);
    state._reviewSummaryAppliedKey = key;
    // 重新排版以插入/移除评论列（对应上游 upContent(relativePosition = 0, resetPageOffset = false)）
    state.readViewState?.upContent(
      relativePosition: 0,
      resetPageOffset: false,
    );
  } catch (e) {
    AppLog().put('加载段评统计出错\n$e', error: e);
    if (state.mounted && state._readState.durChapterIndex == chapterIndex) {
      ChapterProvider.clearReviewCounts();
    }
  } finally {
    if (state._reviewSummaryLoadingKey == key) {
      state._reviewSummaryLoadingKey = null;
    }
  }
}

/// 显示重新导入本书书源弹窗（对应上游 showPendingSourceReimport + ImportBookSourceDialog）
void _showSourceReimportDialogImpl({
  required _ReadBookActivityState state,
  required String bookUrl,
  required String sourceUrl,
  required String sourceJson,
}) {
  if (!state.mounted) return;
  final current = state._readState.book;
  if (current == null ||
      current.bookUrl != bookUrl ||
      current.origin != sourceUrl) {
    return;
  }
  unawaited(
    showDialog(
      context: state.context,
      builder: (dialogContext) => ImportBookSourceDialog(
        source: sourceJson,
        reimportBookUrl: bookUrl,
        reimportSourceUrl: sourceUrl,
      ),
    ),
  );
}

// 从 _ReadBookActivityState.initState 整块抽出的 observeEvent 注册逻辑，
// 对应原项目 ReadBookActivity.observeLiveBus Line 1640-1699。
// 纯位移：注册顺序与条件完全一致，仅把 setState 换成传入的 apply。

/// 注册阅读页的全部 EventBus 监听
///
/// 返回的各 `_cancelXxxListener` 赋值直接写入 [state] 的私有字段（同一 library）。
void _registerEventListenersImpl({
  required _ReadBookActivityState state,
  required void Function(void Function()) apply,
}) {
  // 监听 UP_CONFIG 事件 - 对应原项目 ReadBookActivity.observeLiveBus Line 1640-1656
  state._cancelUpConfigListener = observeEvent(EventBus.upConfig, (data) {
    if (data is List) {
      // 同步 textScaleFactor（对应原项目 spToPx() 中的 fontScale 补偿）
      // 确保事件触发 upStyle() 时使用最新的系统字体缩放设置
      ChapterProvider.textScaleFactor = MediaQuery.textScalerOf(
        state.context,
      ).scale(1.0);
      var needsRebuild = false;
      for (final value in data) {
        switch (value) {
          case 0: // state.upSystemUiVisibility
            state.upSystemUiVisibility();
            break;
          case 1: // upBg
            unawaited(ReadBookConfig.upBg());
            needsRebuild = true;
            break;
          case 2: // upStyle
            ChapterProvider.upStyle();
            needsRebuild = true;
            break;
          case 5: // loadContent
            if (state._readState.isInitFinish) {
              unawaited(
                state._readNotifier.loadContentAwait(
                  state._readState.durChapterIndex,
                  upContent: true,
                  resetPageOffset: false,
                  forceReload: true,
                ),
              );
            }
            break;
          case 6: // upContent
            // 对齐原项目: readView.upContent(resetPageOffset = false)
            // 刷新当前页面显示（非重新加载内容），确保样式变更后立即重绘
            state.readViewState?.upContent(resetPageOffset: false);
            break;
          case 7: // textSelectAble
            needsRebuild = true;
            break;
          case 8: // upTextLetterSpacing/lineSpacingExtra/paragraphSpacing
            ChapterProvider.upStyle();
            break;
          case 9: // upTextBold - 对应原项目 readView.invalidateTextPage()
            // invalidateTextPage 在 optimizeRender=true 时失效 CanvasRecorder 缓存
            // 在 optimizeRender=false 时为 no-op（与原项目一致）
            state.readViewState?.invalidateTextPage();
            needsRebuild = true;
            break;
          case 10: // upPadding/upLayout
            ChapterProvider.upLayout();
            // 布局变化可能影响 doublePage，需要重新加载内容
            if (state._readState.isInitFinish) {
              unawaited(
                state._readNotifier.loadContentAwait(
                  state._readState.durChapterIndex,
                  upContent: true,
                  resetPageOffset: false,
                  forceReload: true,
                ),
              );
            }
            break;
          case 11: // upUnderline
            needsRebuild = true;
            break;
          case 12: // upPageAnim - 翻页动画变更
            state.readViewState?.upPageAnim();
            needsRebuild = true;
            break;
        }
      }
      // 合并多次 setState 为一次，避免循环内重复重建（对齐原项目 observeLiveBus 单事件刷新）
      if (needsRebuild) {
        apply(() {});
      }
      // 屏幕方向（screenOrientation）与屏幕常亮（keep_light）原本只在阅读页
      // initState 时应用一次：改完设置后不发任何事件，必须退出重进才生效
      // （keep_light 虽已监听 EventBus.keepLight，但全仓无人发送该事件）。
      // 两者都只是"读取当前设置重新应用"，属幂等操作，故每次配置刷新时重算，
      // 代价仅是一次 SystemChrome 调用与计时器重启，使设置即时生效。
      state.setOrientation();
      state._upScreenTimeOut();
    }
  });
  // 段落阅读模式三个开关变化（对应上游 MoreConfigDialog -> updateParagraphMode）
  // 切换时停止自动翻页，并重建内容区；子开关只影响视图内部的进度/控制行，
  // 由 ParagraphReadView 每次 build 直接读取 AppConfig，无需额外重排。
  // 重新显示朗读悬浮控件（对应上游 readAloudControlsReveal / readAloudControlsReset）
  state._cancelAloudControlsRevealListener = observeEvent(
    EventBus.readAloudControlsReveal,
    (data) {
      state._revealAloudControls(resetPosition: data == 1);
    },
  );
  state._cancelParagraphReadModeListener = observeEvent(
    EventBus.paragraphReadMode,
    (data) {
      state.autoPageStop();
      apply(() {});
      // 对应上游 updateParagraphMode Line 397-400：页/段落两套坐标不兼容，
      // 模式切换且朗读运行中必须重建朗读队列，否则继续用旧队列朗读。
      final aloud = state.ref.read(readAloudProvider);
      if (aloud.isRun) {
        unawaited(
          state.ref.read(readBookProvider.notifier).readAloud(),
        );
      }
    },
  );
  // 监听朗读状态事件 - 对应原项目 ReadBookActivity.observeLiveBus ALOUD_STATE Line 1657-1667
  state._cancelAloudStateListener = observeEvent(EventBus.aloudState, (data) {
    if (data is int) {
      // 朗读停止或暂停时，移除朗读高亮
      // 对齐原项目 Status.kt: STOP = 0, PLAY = 1, PAUSE = 3
      if (data == 0 || data == 3) {
        // Status.STOP=0, Status.PAUSE=3
        //
        // 对应原项目 BaseReadAloudService 在暂停/停止时调用
        // ReadBook.uploadProgress()（Line 202 / 306）：朗读位置必须在此刻
        // 落库。此前只在 TTS 进度事件里保存，暂停/退出那一刻的最新位置
        // 会丢失，表现为「朗读进度没了」。
        unawaited(state._readNotifier.saveProgress());

        final curTextChapter = state._readState.curTextChapter;
        if (curTextChapter != null) {
          final page = curTextChapter.getPageByReadPos(
            state._readState.durChapterPos,
          );
          if (page != null) {
            page.removePageAloudSpan();
            // 与施加高亮同理：必须同时失效 CanvasRecorder 缓存并递增
            // 高亮版本号，否则 removePageAloudSpan 的改动不会显示出来
            // （表现为退出朗读后高亮仍在）。
            state._repaintAloudHighlight(page);
          }
        }
      }
    }
  });
  // 监听重新导入本书书源（对应上游 ReadBookActivity pendingSourceReimport 观察者）
  state._cancelSourceReimportListener = observeEvent(EventBus.sourceReimport, (
    data,
  ) {
    if (data is List && data.length == 3) {
      final bookUrl = data[0] as String;
      final sourceUrl = data[1] as String;
      final sourceJson = data[2] as String;
      if (sourceJson.isEmpty) {
        // 未找到本书书源（对应上游 error_no_source 提示）
        ScaffoldMessenger.of(state.context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('reimport_source_no_source'))),
        );
        return;
      }
      _showSourceReimportDialogImpl(
        state: state,
        bookUrl: bookUrl,
        sourceUrl: sourceUrl,
        sourceJson: sourceJson,
      );
    }
  });
  // 监听 TTS 进度事件 - 对应原项目 ReadBookActivity.observeLiveBusSticky TTS_PROGRESS Line 1668-1681
  state._cancelTtsProgressListener = observeEvent(EventBus.ttsProgress, (data) {
    // 载荷为 {'progress': 字符偏移, 'chapterIndex': 朗读游标所在章}
    // （对应原项目 BaseReadAloudService.upTtsProgress + READ_ALOUD 章节游标）
    if (data is Map) {
      final progress = data['progress'] as int?;
      if (progress != null) {
        state._handleTtsProgress(progress);
      }
    } else if (data is int) {
      // 兼容旧载荷（纯字符偏移）
      state._handleTtsProgress(data);
    }
  });
  // 监听屏幕常亮设置变更 - 对应原项目 ReadBookActivity.observeLiveBus PreferKey.keepLight Line 1682-1684
  state._cancelKeepLightListener = observeEvent(EventBus.keepLight, (data) {
    state._upScreenTimeOut();
  });
  // 监听菜单栏更新事件 - 对应原项目 ReadBookActivity.observeLiveBus UPDATE_READ_ACTION_BAR Line 1694-1696
  state._cancelUpdateReadActionBarListener = observeEvent(
    EventBus.updateReadActionBar,
    (data) {
      if (state.mounted) apply(() {});
    },
  );
  // 监听进度条更新事件 - 对应原项目 ReadBookActivity.observeLiveBus UP_SEEK_BAR Line 1697-1699
  state._cancelUpSeekBarListener = observeEvent(EventBus.upSeekBar, (data) {
    if (state.mounted) apply(() {});
  });
  // 监听目录更新事件 - 对应原项目 ReadBook.onChapterListUpdated(book)
  // 当目录页更新目录规则后，通知阅读页刷新章节列表
  state._cancelUpBookTocListener = observeEvent(EventBus.upBookShelf, (data) {
    if (!state.mounted) return;
    // 对应原项目 ReadBook.onChapterListUpdated(book)
    // 重新加载当前书籍的章节列表
    final bookUrl = data is String ? data : null;
    final currentBook = state._readState.book;
    if (currentBook != null &&
        (bookUrl == null || bookUrl == currentBook.bookUrl)) {
      unawaited(state._readNotifier.loadChapterList(currentBook.bookUrl));
    }
  });

  // 书源脚本请求刷新目录/正文（对应上游 REFRESH_BOOK_TOC / REFRESH_CONTENT）。
  // 事件 data 是 sourceKey（postRefresh 取 jsExt.source.key），空键按当前书处理。
  bool matchesCurrentSource(dynamic data) {
    final book = state._readState.book;
    if (book == null) return false;
    final key = data is String ? data.trim() : '';
    return key.isEmpty || book.origin.isEmpty || key == book.origin;
  }

  state._cancelRefreshBookTocListener = observeEvent(
    EventBus.refreshBookToc,
    (data) {
      if (!state.mounted || !matchesCurrentSource(data)) return;
      final book = state._readState.book!;
      unawaited(state._readNotifier.loadChapterList(book.bookUrl));
    },
  );
  state._cancelRefreshContentListener = observeEvent(
    EventBus.refreshContent,
    (data) {
      if (!state.mounted || !state._readState.isInitFinish) return;
      if (!matchesCurrentSource(data)) return;
      // forceReload 跳过 in-flight 去重；与 upConfig case 5 的 loadContent 一致
      unawaited(
        state._readNotifier.loadContentAwait(
          state._readState.durChapterIndex,
          upContent: true,
          resetPageOffset: false,
          forceReload: true,
        ),
      );
    },
  );
  // 监听时间变化事件 - 对应原项目 observeEvent<String>(EventBus.TIME_CHANGED) { readView.upTime() }
  // 注意: 不调用 Activity setState，readView.upTime() 内部已通过自身 setState 重建阅读视图，
  // 对齐原项目仅刷新 readView 的精细度，避免整页重建（原项目 ReadBookActivity 无 recreate 调用）。
  state._cancelTimeChangedListener = observeEvent(EventBus.timeChanged, (data) {
    if (!state.mounted) return;
    try {
      state.readViewState?.upTime();
    } catch (_) {}
  });
  // 监听电量变化事件 - 对应原项目 observeEvent<Int>(EventBus.BATTERY_CHANGED) { readView.upBattery(it) }
  // 注意: 不调用 Activity setState，readView.upBattery() 内部已通过自身 setState 重建阅读视图，
  // 对齐原项目仅刷新 readView 的精细度，避免整页重建。
  state._cancelBatteryChangedListener = observeEvent(EventBus.batteryChanged, (
    data,
  ) {
    if (!state.mounted) return;
    if (data is int) {
      try {
        state.readViewState?.upBattery(data);
      } catch (_) {}
    }
  });
}

// ===================== 阅读页菜单构建 =====================
// 从 _ReadBookActivityState.buildReadMenu 整块抽出（对应原项目 upMenu()）。
// BuildContext 作为显式参数传入，保证与原实现用的是同一个 context。

/// 构建阅读页底部菜单（对应原项目 ReadMenu / book_read.xml 菜单项）
Widget? _buildReadMenuImpl({
  required _ReadBookActivityState state,
  required BuildContext context,
  required void Function(void Function()) apply,
}) {
  if (!state._showMenu) return null;

  // 菜单只在展开时挂载，这里显式订阅它真正渲染出来的字段，
  // 而不是订阅整个 ReadBookState（后者会让阅读页整页重建）。
  final menu = state.ref.watch(
    readBookProvider.select(
      (s) => (
        book: s.book,
        chapter: s.currentChapter,
        bookSource: s.bookSource,
        pageSize: s.curTextChapter?.pageSize ?? 1,
        pageIndex: s.durPageIndex,
        chapterSize: s.chapterList.length,
        chapterIndex: s.durChapterIndex,
        sameTitleRemoved: s.curTextChapter?.sameTitleRemoved ?? false,
      ),
    ),
  );

  final book = menu.book;
  final chapter = menu.chapter;

  return ReadMenu(
    bookName: book?.name,
    chapterName: chapter?.title ?? book?.durChapterTitle,
    chapterUrl: chapter?.url,
    isLocalBook: book?.isLocal ?? false,
    sourceName: menu.bookSource?.bookSourceName,
    onClose: () {
      Navigator.pop(context);
    },
    onDismiss: () {
      apply(() {
        state._showMenu = false;
        state.bottomDialog = 0;
      });
      state.upSystemUiVisibility();
      state._focusNode.requestFocus();
    },
    onPreviousChapter: () {
      unawaited(state._readNotifier.moveToPrevChapter(false, toLast: false));
      apply(() => state._showMenu = false);
    },
    onNextChapter: () {
      unawaited(state._readNotifier.moveToNextChapter(false));
      apply(() => state._showMenu = false);
    },
    // 按页模式跳转（对应原项目 ReadBook.skipToPage）
    onSkipToPage: (pageIndex) {
      state._readNotifier.skipToPage(pageIndex);
    },
    // 按章节模式跳转（对应原项目 callBack.skipToChapter）
    onSkipToChapter: (chapterIndex) {
      state._readNotifier.saveCurrentBookProgress();
      unawaited(
        state._readNotifier.loadContentAwait(chapterIndex, upContent: true),
      );
    },
    // 当前章节页数和页码（对应原项目 curTextChapter.pageSize / durPageIndex）
    pageSize: menu.pageSize,
    currentPageIndex: menu.pageIndex,
    // 模拟章节总数（对应原项目 ReadBook.simulatedChapterSize）
    simulatedChapterSize: menu.chapterSize,
    // 当前章节索引（对应原项目 ReadBook.durChapterIndex）
    currentChapterIndex: menu.chapterIndex,
    onCatalog: state._openChapterList,
    onReadAloud: state._showReadAloudDialog,
    onReadAloudLongPress: state._showReadAloudDialog,
    onSearchContent: () => state.openSearchActivity(null),
    onAutoPage: state._autoPage,
    isAutoPaging: state._isAutoPage,
    onNightMode: state._toggleNightMode,
    onReplaceRule: state._openReplaceRule,
    onReplaceRuleToggle: state.changeReplaceRuleState,
    isReplaceRuleEnabled: state._readState.book?.getUseReplaceRule() ?? true,
    onChapterNameTap: state._openChapterUrl,
    onBookInfo: state._openBookInfo,
    onInterfaceSettings: state._showReadStyleDialog,
    onMoreSettings: state._showMoreConfigDialog,
    onSourceLogin: state._openSourceLogin,
    onSourceEdit: state._openSourceEdit,
    onSourceDisable: state._disableSource,
    hasVipChapter: state._hasVipChapter(),
    hasLoginUrl:
        menu.bookSource?.loginUrl != null &&
        menu.bookSource!.loginUrl!.isNotEmpty,
    onChapterPay: state._chapterPay,
    // 换源回调 - 对应原项目 ReadBookActivity.onCompatOptionsItemSelected menu_change_source
    onChangeSource: state._openChangeBookSourceDialog,
    // 章节换源回调 - 对应原项目 ReadBookActivity.onCompatOptionsItemSelected menu_chapter_change_source
    onChangeChapterSource: state._openChangeChapterSourceDialog,
    // 重新导入本书书源 - 对应上游 menu_reimport_source
    onReimportSource: () {
      unawaited(state._readNotifier.prepareSourceReimport());
      apply(() => state._showMenu = false);
    },
    // OptionsMenu 回调 - 对应原项目 book_read.xml 菜单项
    onRefreshCurrent: state._refreshCurrentChapter,
    onRefreshAfter: state._refreshAfterChapters,
    onRefreshAll: state._refreshAllChapters,
    // 刷新全部数据（重取前后预加载章节的正文与图片资源）-
    // 对应原项目 showRefreshMenu 的 menu_refresh_resources
    onRefreshResources: () {
      apply(() => state._showMenu = false);
      unawaited(state._readNotifier.refreshResources());
    },
    onAddBookmark: state.addBookmark,
    onEditContent: state._showContentEditDialog,
    onPageAnim: state._showPageAnimConfig,
    onToggleReplaceRule: state.changeReplaceRuleState,
    onReSegment: state._toggleReSegment,
    onUpdateToc: state._updateToc,
    onEffectiveReplaces: state._showEffectiveReplacesDialog,
    onManualReplaceRules: state._showManualReplaceRulesDialog,
    onOpenInBrowser: state._openChapterUrl,
    onChineseConvert: state._chineseConvert,
    onCopyUrl: state._copyChapterUrl,
    // 新增菜单项回调 - 对应原项目 book_read.xml 缺失的菜单项
    onDownload: state._downloadChapters,
    onSimulatedReading: state._simulatedReading,
    onSetCharset: state._setCharset,
    onReverseContent: state._reverseContent,
    onDelRubyTag: state._delRubyTag,
    onDelHTag: state._delHTag,
    onGetProgress: state._getProgress,
    onCoverProgress: state._coverProgress,
    onSameTitleRemoved: state._sameTitleRemoved,
    onImageStyle: state._imageStyle,
    // 新增菜单项回调 - 对应原项目 book_read.xml 缺失的菜单项
    onTocRegex: state._openTocRegexDialog,
    onLog: state._showAppLogDialog,
    onHelp: state._showReadMenuHelp,
    // 对应上游 ReadMenu.llMemo → callBack.showBookMemo()
    onBookMemo: state._showBookMemoDialog,
    // 对应上游 ReadMenu.tvCustomBtn：点击 / 长按都交给书源回调
    hasCustomButton: menu.bookSource?.customButton ?? false,
    onCustomButton: () =>
        unawaited(state._onReadMenuCustomButton(false)),
    onCustomButtonLongPress: () =>
        unawaited(state._onReadMenuCustomButton(true)),
    // 菜单项可见性和勾选状态 - 对应原项目 upMenu()
    isLocalTxt: book?.isLocalTxt ?? false,
    isEpub: book?.isEpub ?? false,
    isReplaceRuleChecked: book?.getUseReplaceRule() ?? true,
    isReSegmentChecked: book?.getReSegment() ?? false,
    isDelRubyTagChecked: book?.getDelTag(Book.rubyTag) ?? false,
    isDelHTagChecked: book?.getDelTag(Book.hTag) ?? false,
    isSameTitleRemovedChecked: menu.sameTitleRemoved,
    canSyncProgress: state.widget.inBookshelf && state._canSyncProgress,
  );
}
