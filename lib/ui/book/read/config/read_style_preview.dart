/// 可复用的阅读样式预览
///
/// 直接复用真实阅读页 [read_page.PageView] 渲染：用合成示例内容跑一遍真实排版引擎
/// 生成 TextPage，再交给预览模式的 PageView 显示。样式/布局设置改动后
/// 自动一致，不再复制一套渲染逻辑。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../../../data/entities/book.dart';
import '../../../../data/entities/book_chapter.dart';
import '../../../../helpers/book/book_content.dart';
import '../../../../view_models/read/page/entities/text_page.dart';
import '../../../../view_models/read/page/provider/chapter_provider.dart';
import '../page/page_view.dart' as read_page;

/// 弹出阅读样式预览对话框
Future<void> showReadStylePreview(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const ReadStylePreviewDialog(),
  );
}

/// 阅读样式预览对话框：全屏铺满，右上角悬浮关闭按钮
class ReadStylePreviewDialog extends StatefulWidget {
  const ReadStylePreviewDialog({super.key});

  @override
  State<ReadStylePreviewDialog> createState() => _ReadStylePreviewDialogState();
}

class _ReadStylePreviewDialogState extends State<ReadStylePreviewDialog> {
  final GlobalKey<read_page.PageViewState> _pageKey = GlobalKey<read_page.PageViewState>();
  TextPage? _page;
  String? _error;

  @override
  void initState() {
    super.initState();
    // getString 依赖 Localizations，须等 initState 完成后再取；
    // 先把文案取成纯字符串，异步期间不再触碰 context。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sampleTitle = 'read_style_preview_title'.getString(context);
      final sampleText = 'read_style_preview_sample'.getString(context);
      final bookName = 'example'.getString(context);
      final unavailable = 'read_style_preview_unavailable'.getString(context);
      // 再等一帧：让 PageView 内的 ContentTextView 用 LayoutBuilder 上报
      // 内容区尺寸（走与阅读页完全相同的 upViewSize 初始化路径）。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_buildPage(sampleTitle, sampleText, bookName, unavailable));
        }
      });
    });
  }

  /// 用合成示例内容跑真实排版，拿到第一页
  Future<void> _buildPage(
    String sampleTitle,
    String sampleText,
    String bookName,
    String unavailable,
  ) async {
    try {
      // 排版引擎的初始化完全交给 PageView 内的 ContentTextView：
      // 它的 LayoutBuilder 拿到内容区尺寸后走 upViewSize（与阅读页同一路径），
      // 内部会在 contentPaint 为空时自动 upStyle。这里只管排版。
      final chapter = await ChapterProvider.getTextChapter(
        book: Book(bookUrl: 'preview://style', name: bookName),
        bookChapter: BookChapter(index: 0, title: sampleTitle),
        displayTitle: sampleTitle,
        bookContent: BookContent(
          sameTitleRemoved: false,
          textList: sampleText.split('\n'),
          effectiveReplaceRules: null,
        ),
        chapterSize: 100,
      );
      if (!mounted) return;
      final page = chapter.pages.isNotEmpty ? chapter.pages.first : TextPage();
      setState(() => _page = page);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _page != null) {
          _pageKey.currentState?.setContent(_page!);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = unavailable);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: _error != null
                ? Center(
                    child: Text(_error!, style: const TextStyle(color: Colors.white)),
                  )
                : read_page.PageView(
                    key: _pageKey,
                    isMainView: false,
                    previewMode: true,
                  ),
          ),
          Positioned(
            right: 8,
            top: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'preview_mode'.getString(context),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'close'.getString(context),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 供设置页内嵌展示的预览视图
class ReadStylePreview extends StatelessWidget {
  const ReadStylePreview({super.key});

  @override
  Widget build(BuildContext context) {
    return const read_page.PageView(isMainView: false, previewMode: true);
  }
}
