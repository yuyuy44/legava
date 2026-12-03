import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/ui/widget/image/cover_image_view.dart';

import 'change_cover_view_model.dart';

/// 封面更换对话框 - 对应原 Android 项目的 ChangeCoverDialog
///
/// 原项目关键实现（ChangeCoverDialog.kt）:
///   - BaseDialogFragment, setLayout(1f, MATCH_PARENT) 全屏
///   - Toolbar: backgroundColor=primaryColor, title=R.string.change_cover_source("封面换源"),
///             elevation=5dp, displayHomeAsUp=false
///   - RefreshProgressBar(2dp) 在 Toolbar 下方，搜索时自动加载动画
///   - RecyclerView + GridLayoutManager(3)
///   - menu: 单个 start/stop 按钮（搜索时 ic_stop_black_24dp + "停止"，
///           非搜索时 ic_refresh_black_24dp + "刷新"）
///
/// 原项目 item 布局（item_cover.xml）:
///   - LinearLayout vertical, padding=12dp
///   - CoverImageView: match_parent x 100dp, scaleType=centerCrop
///   - TextView tvSource: marginTop=8dp, gravity=center, singleLine,
///                        textColor=primaryText, textSize=16sp
class ChangeCoverDialog extends ConsumerStatefulWidget {
  final String bookName;
  final String bookAuthor;
  final Function(String coverUrl)? onCoverSelected;

  const ChangeCoverDialog({
    super.key,
    required this.bookName,
    required this.bookAuthor,
    this.onCoverSelected,
  });

  @override
  ConsumerState<ChangeCoverDialog> createState() => _ChangeCoverDialogState();
}

class _ChangeCoverDialogState extends ConsumerState<ChangeCoverDialog> {
  @override
  void initState() {
    super.initState();
    // 初始化只在 createState 时执行一次，避免 build 中重复调用导致抖动
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(
              changeCoverViewModelProvider(
                widget.bookName,
                widget.bookAuthor,
              ).notifier,
            )
            .init(),
      );
    });
  }

  @override
  void dispose() {
    // 对齐原项目 ChangeCoverViewModel.onCleared + viewModelScope 取消:
    // 原项目 DialogFragment 销毁时 viewModelScope 自动取消所有搜索协程。
    // Flutter StateNotifierProvider 生命周期独立于 widget, 需手动停止搜索,
    // 否则退出页面后搜索任务仍在后台继续运行。
    unawaited(
      ref
          .read(
            changeCoverViewModelProvider(
              widget.bookName,
              widget.bookAuthor,
            ).notifier,
          )
          .stopSearch(),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(
      changeCoverViewModelProvider(widget.bookName, widget.bookAuthor).notifier,
    );
    final state = ref.watch(
      changeCoverViewModelProvider(widget.bookName, widget.bookAuthor),
    );
    // 对应原项目 dark 主题 Toolbar: primaryColor 背景 + 白色前景
    final primaryColor = Theme.of(context).primaryColor;
    // tvSource 文字色（对应原项目 textColor=primaryText）
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor = isDark
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF333333);

    return Dialog(
      // 对应原项目 setLayout(1f, MATCH_PARENT) 全屏
      insetPadding: EdgeInsets.zero,
      alignment: Alignment.center,
      child: Material(
        color: primaryColor,
        child: Scaffold(
          // 对应原项目 Toolbar backgroundColor=primaryColor, elevation=5dp
          appBar: AppBar(
            backgroundColor: primaryColor,
            // 前景色交给 AppBar 按 primary 亮度自动选，浅色主色下白字看不清
            elevation: 5,
            // 对应原项目 R.string.change_cover_source
            title: Text('change_cover_source'.getString(context)),
            // 对应原项目 menu_start_stop: 搜索时显示 stop 图标，非搜索时显示 refresh 图标
            actions: [
              IconButton(
                icon: Icon(state.isSearching ? Icons.stop : Icons.refresh),
                tooltip: state.isSearching
                    ? 'stop'.getString(context)
                    : 'refresh'.getString(context),
                onPressed: () => notifier.toggleSearch(),
              ),
            ],
            // 对应原项目 RefreshProgressBar(2dp) 在 Toolbar 下方
            bottom: state.isSearching
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(2),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      backgroundColor: Colors.transparent,
                    ),
                  )
                : null,
          ),
          body: state.error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(I18nFmt.errorArg(state.error)),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => notifier.startSearch(),
                        child: Text('retry'.getString(context)),
                      ),
                    ],
                  ),
                )
              // 对应原项目 RecyclerView + GridLayoutManager(3)
              : GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 4,
                    // 封面 5:7 比例 + 文字区域（约 32dp）后的近似比例
                    childAspectRatio: 0.62,
                  ),
                  // searchBooks 已含默认封面作为第一项（对应原项目 defaultCover + searchBooks）
                  itemCount: state.searchBooks.length,
                  itemBuilder: (context, index) {
                    final searchBook = state.searchBooks[index];
                    final isDefaultCover =
                        searchBook.coverUrl == 'use_default_cover';

                    // 对应原项目 item_cover.xml: LinearLayout vertical, padding=12dp
                    return GestureDetector(
                      onTap: () {
                        // 对应原项目 CoverAdapter.changeTo: callBack.changeTo(it.coverUrl ?: "")
                        // 默认封面项 coverUrl="use_default_cover"，对齐原项目直接传递该值
                        // (原项目 customCoverUrl="use_default_cover" 后 getDisplayCover 返回该值,
                        //  CoverImageView 加载失败兜底显示默认封面绘制)
                        final coverUrl = searchBook.coverUrl ?? '';
                        widget.onCoverSelected?.call(coverUrl);
                        Navigator.pop(context);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 对应原项目 CoverImageView: match_parent x 100dp, centerCrop
                            Expanded(
                              child: CoverImageView(
                                // 默认封面项传 null，触发默认封面绘制逻辑
                                // 对应原项目 load("use_default_cover") 走默认封面分支
                                imageUrl: isDefaultCover
                                    ? null
                                    : searchBook.coverUrl,
                                name: searchBook.name,
                                author: searchBook.author,
                                sourceOrigin: searchBook.origin,
                                radius: 0,
                              ),
                            ),
                            // 对应原项目 tvSource: marginTop=8dp, center, 16sp, primaryText
                            const SizedBox(height: 8),
                            Text(
                              searchBook.originName,
                              style: TextStyle(
                                fontSize: 16,
                                color: primaryTextColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
