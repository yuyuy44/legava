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
