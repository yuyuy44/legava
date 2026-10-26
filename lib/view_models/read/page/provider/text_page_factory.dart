import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/ui/book/read/page/api/data_source.dart'; // 导入统一的 DataSource 接口
import 'package:legava/utils/app_i18n.dart';

/// 是否需要预取下一章（临近本章末尾两页）
///
/// 上游 `ReadBook.loadOrUpContent` 在打开/切章时就预取前后各一章；
/// 长章节读到末尾时那一章可能已被回收，所以在「末页前两页」再补一次。
bool shouldPreloadNextChapter(int pageIndex, int pageSize) {
  if (pageSize <= 0) return false;
  return pageIndex >= pageSize - 2;
}

/// 是否需要预取上一章（临近本章开头两页）
bool shouldPreloadPrevChapter(int pageIndex) => pageIndex <= 1;

/// 文本页工厂 - 对应原 Android 项目的 TextPageFactory.kt
class TextPageFactory {
  final DataSource dataSource;

  TextPageFactory(this.dataSource);

  /// 是否有上一页（对应原项目 Line 14-16）
  bool hasPrev() {
    return dataSource.hasPrevChapter() || dataSource.pageIndex > 0;
  }

  /// 是否有下一页（对应原项目 Line 18-20）
  bool hasNext() {
    return dataSource.hasNextChapter() ||
        (dataSource.currentChapter != null &&
            !dataSource.currentChapter!.isLastIndex(dataSource.pageIndex));
  }

  /// 是否有下两页（对应原项目 Line 22-24）
  bool hasNextPlus() {
    return dataSource.hasNextChapter() ||
        (dataSource.pageIndex < (dataSource.currentChapter?.pageSize ?? 1) - 2);
  }

  /// 移动到第一页（对应原项目 Line 26-28）
  void moveToFirst() {
    dataSource.setPageIndex(0);
  }

  /// 移动到最后一页（对应原项目 Line 30-38）
  void moveToLast() {
    final chapter = dataSource.currentChapter;
    if (chapter == null) {
      dataSource.setPageIndex(0);
    } else if (chapter.pageSize == 0) {
      dataSource.setPageIndex(0);
    } else {
      dataSource.setPageIndex(chapter.pageSize - 1);
    }
  }

  /// 移动到下一页（对应原项目 Line 40-58）
  bool moveToNext({bool upContent = false}) {
    if (!hasNext()) return false;

    final pageIndex = dataSource.pageIndex;
    final currentChapter = dataSource.currentChapter;
    final isChapterEnd =
        currentChapter == null || currentChapter.isLastIndex(pageIndex);

    if (isChapterEnd) {
      // 当前章节已结束，需要切换到下一章
      if ((currentChapter == null || dataSource.isScroll) &&
          dataSource.nextChapter == null) {
        return false;
      }
      // 跨章节：moveToNextChapter 内部会在加载完成后调用 upContent
      dataSource.moveToNextChapter(
        upContent: upContent,
        upContentInPlace: false,
      );
      // 跨章节时不在此处调用 upContent，因为章节可能还在异步加载
      // upContent 会在 moveToNextChapter 完成后的回调中调用
      return true;
    } else {
      // 当前章节内翻页
      if (pageIndex < 0 || currentChapter.isLastIndexCurrent(pageIndex)) {
        return false;
      }
      dataSource.setPageIndex(pageIndex + 1);
    }

    if (upContent) {
      dataSource.upContent(resetPageOffset: false);
    }
    return true;
  }

  /// 移动到上一页（对应原项目 Line 60-80）
  bool moveToPrev({bool upContent = false}) {
    if (!hasPrev()) return false;

    if (dataSource.pageIndex <= 0) {
      // 当前章节已开始，需要切换到上一章
      if (dataSource.currentChapter == null && dataSource.prevChapter == null) {
        return false;
      }
      if (dataSource.prevChapter != null &&
          !dataSource.prevChapter!.isCompleted) {
        return false;
      }
      // 跨章节：moveToPrevChapter 内部会在加载完成后调用 upContent
      dataSource.moveToPrevChapter(
        upContent: upContent,
        upContentInPlace: false,
      );
      // 跨章节时不在此处调用 upContent
      return true;
    } else {
      // 当前章节内翻页
      if (dataSource.currentChapter == null) {
        return false;
      }
      dataSource.setPageIndex(dataSource.pageIndex - 1);
    }

    if (upContent) {
      dataSource.upContent(resetPageOffset: false);
    }
    return true;
  }

  /// 获取当前页（对应原项目 Line 82-92）
  TextPage get curPage {
    // 如果有消息，显示消息页。
    //
    // 必须排除空字符串：`msg` 为空时仍非 null，若直接生成消息页，正文会变成
    // 一页空文本（只剩页脚标题），看起来就是“正文消失”。
    final msg = dataSource.msg;
    if (msg != null && msg.trim().isNotEmpty) {
      return TextPage(text: msg).format();
    }

    final chapter = dataSource.currentChapter;
    if (chapter != null) {
      final page = chapter.getPage(dataSource.pageIndex);
      if (page != null) {
        // 构造 TextChapter 时已经建立反向引用；这里再兜底一次，兼容外部
        // 直接构造/替换 TextPage 的调用方。
        page.textChapter = chapter;
        // 保留旧行为：空页（例如排版异常留下的空 TextPage）走消息页格式化，
        // 避免直接返回一页没有行的空白页。
        page.format();
        return page;
      }
      return TextPage(title: chapter.title)
        ..textChapter = chapter
        ..format();
    }

    return TextPage().format();
  }

  /// 获取下一页（对应原项目 Line 94-114）
  TextPage get nextPage {
    // 如果有消息，显示消息页
    final msg = dataSource.msg;
    if (msg != null && msg.trim().isNotEmpty) {
      return TextPage(text: msg).format();
    }

    final chapter = dataSource.currentChapter;
    if (chapter != null) {
      final pageIndex = dataSource.pageIndex;
      if (pageIndex < chapter.pageSize - 1) {
        return chapter.getPage(pageIndex + 1)?.removePageAloudSpan() ??
            TextPage(title: chapter.title).format();
      }
      if (!chapter.isCompleted) {
        return TextPage(title: chapter.title).format();
      }
    }

    final nextChapter = dataSource.nextChapter;
    if (nextChapter != null) {
      return nextChapter.getPage(0)?.removePageAloudSpan() ??
          TextPage(title: nextChapter.title).format();
    }

    // 下一章还没加载好（hasNextChapter 为真但内容未就绪）：
    // 上游这里显示 message（「加载数据中…」），本端原先返回空 TextPage，
    // 翻页动画里就会滑进来一张**纯背景的空白页**（章节末页附近拖动能看到）。
    return TextPage(text: AppI18n.t('data_loading')).format();
  }

  /// 获取上一页（对应原项目 Line 116-136）
  TextPage get prevPage {
    // 如果有消息，显示消息页
    final msg = dataSource.msg;
    if (msg != null && msg.trim().isNotEmpty) {
      return TextPage(text: msg).format();
    }

    final chapter = dataSource.currentChapter;
    if (chapter != null) {
      final pageIndex = dataSource.pageIndex;
      if (pageIndex > 0) {
        return chapter.getPage(pageIndex - 1)?.removePageAloudSpan() ??
            TextPage(title: chapter.title).format();
      }
      if (!chapter.isCompleted) {
        return TextPage(title: chapter.title).format();
      }
    }

    final prevChapter = dataSource.prevChapter;
    if (prevChapter != null) {
      return prevChapter.lastPage?.removePageAloudSpan() ??
          TextPage(title: prevChapter.title).format();
    }

    // 上一章还没加载好：同 nextPage，显示加载提示而不是空白页
    return TextPage(text: AppI18n.t('data_loading')).format();
  }

  /// 获取下两页（对应原项目 Line 138-159）
  TextPage get nextPlusPage {
    final msg = dataSource.msg;
    if (msg != null && msg.trim().isNotEmpty) {
      return TextPage(text: msg).format();
    }

    final chapter = dataSource.currentChapter;
    if (chapter != null) {
      final pageIndex = dataSource.pageIndex;
      if (pageIndex < chapter.pageSize - 2) {
        return chapter.getPage(pageIndex + 2)?.removePageAloudSpan() ??
            TextPage(title: chapter.title).format();
      }
      if (!chapter.isCompleted) {
        return TextPage(title: chapter.title).format();
      }

      final nextChapter = dataSource.nextChapter;
      if (nextChapter != null) {
        if (pageIndex < chapter.pageSize - 1) {
          return nextChapter.getPage(0)?.removePageAloudSpan() ??
              TextPage(title: nextChapter.title).format();
        }
        return nextChapter.getPage(1)?.removePageAloudSpan() ??
            TextPage(text: AppI18n.t('keep_swipe_tip')).format();
      }
    }

    // 相邻章节未就绪：显示加载提示，避免滑入空白页
    return TextPage(text: AppI18n.t('data_loading')).format();
  }
}
