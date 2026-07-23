import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/constants/book_type.dart';
import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_source.dart';
import 'package:legava_flutter/helpers/app_webdav.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/helpers/config/local_config.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';
import 'package:legava_flutter/models/book_cover.dart';
import 'package:legava_flutter/res/values/app_colors.dart';
import 'package:legava_flutter/ui/about/app_log_dialog.dart';
import 'package:legava_flutter/ui/book/changecover/change_cover_dialog.dart';
import 'package:legava_flutter/ui/book/read/open_read_book.dart';
import 'package:legava_flutter/ui/book/search/book_search_activity.dart';
import 'package:legava_flutter/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava_flutter/ui/book/toc/toc_activity.dart';
import 'package:legava_flutter/ui/book/toc/toc_activity_result.dart';
import 'package:legava_flutter/ui/login/source_login_activity.dart';
import 'package:legava_flutter/ui/widget/dialog/photo_dialog.dart';
import 'package:legava_flutter/ui/widget/dialog/variable_dialog.dart';
import 'package:legava_flutter/ui/widget/image/arc_view.dart';
import 'package:legava_flutter/ui/widget/image/cover_image_view.dart';
import 'package:legava_flutter/ui/widget/labels_bar.dart';
import 'package:legava_flutter/ui/widget/popup_action.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/color_utils.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';

import '../changesource/change_book_source_dialog.dart';
import '../group/group_select_dialog.dart';
import 'book_info_view_model.dart';
import 'edit/book_info_edit_activity.dart'; // BookInfoEditActivity

/// 书籍详情界面 - 对应原 Android 项目的 BookInfoActivity
class BookInfoActivity extends ConsumerStatefulWidget {
  final String? bookUrl;
  final String? name;
  final String? author;

  const BookInfoActivity({super.key, this.bookUrl, this.name, this.author});

  @override
  ConsumerState<BookInfoActivity> createState() => _BookInfoActivityState();
}

class _BookInfoActivityState extends ConsumerState<BookInfoActivity> {
  /// 简介 FocusNode（对应原项目 binding.tvIntro）
  /// 用于 dispatchTouchEvent 中清除焦点逻辑
  final FocusNode _introFocusNode = FocusNode();

  /// 简介是否有选中文本（对应原项目 binding.tvIntro.hasSelection()）
  bool _introHasSelection = false;

  /// 封面 GlobalKey（功能增强：用于调用 CoverImageView.reload() 刷新封面）
  final GlobalKey<CoverImageViewState> _coverKey = GlobalKey();

  /// 模糊背景 GlobalKey（功能增强：用于调用 BlurCoverViewState.reload() 刷新模糊大背景）
  /// 刷新按钮和编辑返回时同时刷新封面与模糊背景，对应原项目 showCover 回调
  final GlobalKey<BlurCoverViewState> _blurKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(bookInfoProvider.notifier)
          .initData(
            bookUrl: widget.bookUrl,
            name: widget.name,
            author: widget.author,
          );
    });
    // 监听书籍加载完成后加载分组名称
    ref.listenManual(bookInfoProvider, (previous, next) {
      if (next.book != null && previous?.book != next.book) {
        ref.read(bookInfoProvider.notifier).loadGroup(next.book!.group);
      }
    });
  }

  @override
  void dispose() {
    _introFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookInfoProvider);
    final notifier = ref.read(bookInfoProvider.notifier);

    if (state.isLoading && state.book == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (state.error != null && state.book == null) {
      return Scaffold(
        appBar: AppBar(title: Text('book_detail'.getString(context))),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(state.error!),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  notifier.initData(
                    bookUrl: widget.bookUrl,
                    name: widget.name,
                    author: widget.author,
                  );
                },
                child: Text('retry'.getString(context)),
              ),
            ],
          ),
        ),
      );
    }

    final book = state.book;
    if (book == null) {
      return Scaffold(
        appBar: AppBar(title: Text('book_detail'.getString(context))),
        body: Center(child: Text('book_not_exist'.getString(context))),
      );
    }

    final blurWidget = AppConfig.instance.isEInkMode
        ? Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          )
        : BlurCoverView(
            key: _blurKey,
            url: book.getDisplayCover(),
            loadOnlyWifi: false,
            sourceOrigin: book.origin,
          );
    // 对应原项目 BookInfoActivity.kt:160-162
    // arcView.setBgColor(backgroundColor); llInfo.setBackgroundColor(backgroundColor)
    final backgroundColor = Color(AppConfig.instance.colorBackground);
    final bottomBackground = Color(AppConfig.instance.colorBottomBackground);
    final accentColor = Color(ThemeConfig.getAccentColor());
    final onAccentColor = ColorUtils.getSecondaryTextColor(
      ColorUtils.isColorLight(accentColor),
    );
    // 对应原项目: tv_text_summary tint 用于信息行图标色
    // 原项目颜色资源在 values/values-night 中分别定义，Flutter 端需根据主题动态选择
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final summaryColor = isDark
        ? const Color(0xFFB3B3B3) // values-night: tv_text_summary
        : AppColors.tvTextSummary; // values: tv_text_summary
    // 对应原项目: primaryText/secondaryText 用于书名/简介
    final primaryTextColor = isDark
        ? const Color(0xFFFFFFFF) // values-night: primaryText
        : AppColors.primaryText; // values: primaryText
    final secondaryTextColor = isDark
        ? const Color(0xB3FFFFFF) // values-night: secondaryText
        : AppColors.secondaryText; // values: secondaryText
    // 对应原项目: tvShelf 文字色 = getPrimaryTextColor(isColorLight(bottomBackground))
    final shelfTextColor = ColorUtils.getPrimaryTextColor(
      ColorUtils.isColorLight(bottomBackground),
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 背景模糊图（占满整个屏幕，对应原项目 bg_book + BookCover.loadBlur Line 372）
          // 原项目 bg_book 为 match_parent x match_parent，固定不随滚动变化
          blurWidget,
          // vw_bg: #50000000 半透明遮罩（占满整个屏幕，对应原项目 LinearLayout android:background="#50000000"）
          Container(color: const Color(0x50000000)),
          // 内容层
          Listener(
            // 对应原项目 dispatchTouchEvent Line 295-304
            // 当用户点击屏幕时，如果简介有焦点且有选中文本，清除焦点
            onPointerDown: (_) {
              if (_introFocusNode.hasFocus && _introHasSelection) {
                _introFocusNode.unfocus();
              }
            },
            child: RefreshIndicator(
              onRefresh: () =>
                  ref.read(bookInfoProvider.notifier).refreshBook(book),
              // 对应原项目 BookInfoActivity.kt:159
              // refreshLayout.setColorSchemeColors(accentColor)
              color: accentColor,
              child: CustomScrollView(
                slivers: [
                  // 对应原项目 TitleBar (固定, themeMode=dark, 标题=book_info)
                  // 原项目 TitleBar 在 vw_bg 内部，背景透明，覆盖在模糊背景+遮罩之上
                  SliverAppBar(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    pinned: true,
                    title: Text(AppI18n.t('book_info')),
                    actions: [
                      // 编辑按钮（对应原项目 menu_edit，仅书架内可见）
                      if (state.inBookshelf)
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => _editBookInfo(),
                        ),
                      // 分享按钮（对应原项目 menu_share_it）
                      IconButton(
                        icon: const Icon(Icons.share),
                        onPressed: () => _shareBook(book),
                      ),
                      // 更多选项
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert),
                        tooltip: 'more_options'.getString(context),
                        iconColor: Colors.white,
                        onSelected: (value) => _handleMenuAction(value, book),
                        itemBuilder: (context) => [
                          // 上传到远程（对应原项目 menu_upload，仅本地书籍可见）
                          if (book.isLocal)
                            PopupMenuItem(
                              value: 'upload',
                              child: Text('upload_to_remote'.getString(context)),
                            ),
                          PopupMenuItem(
                            value: 'refresh',
                            child: Text('refresh'.getString(context)),
                          ),
                          if (state.bookSource?.loginUrl != null &&
                              state.bookSource!.loginUrl!.isNotEmpty)
                            PopupMenuItem(
                              value: 'login',
                              child: Text('login'.getString(context)),
                            ),
                          PopupMenuItem(
                            value: 'top',
                            child: Text('to_top'.getString(context)),
                          ),
                          if (state.bookSource != null)
                            PopupMenuItem(
                              value: 'set_source_variable',
                              child: Text(
                                'set_source_variable'.getString(context),
                              ),
                            ),
                          if (state.bookSource != null)
                            PopupMenuItem(
                              value: 'set_book_variable',
                              child: Text(
                                'set_book_variable'.getString(context),
                              ),
                            ),
                          PopupMenuItem(
                            value: 'copy_book_url',
                            child: Text('copy_book_url'.getString(context)),
                          ),
                          PopupMenuItem(
                            value: 'copy_toc_url',
                            child: Text('copy_toc_url'.getString(context)),
                          ),
                          if (state.bookSource != null)
                            AccentCheckedPopupMenuItem<String>(
                              value: 'can_update',
                              checked: book.canUpdate,
                              label: 'allow_update'.getString(context),
                            ),
                          // 分割长章节（对应原项目 menu_split_long_chapter，仅本地TXT显示）
                          if (book.isLocalTxt)
                            AccentCheckedPopupMenuItem<String>(
                              value: 'split_long_chapter',
                              checked: book.getSplitLongChapter(),
                              label: 'split_long_chapter'.getString(context),
                            ),
                          // 删除提醒（对应原项目 menu_delete_alert，checkable）
                          AccentCheckedPopupMenuItem<String>(
                            value: 'delete_alert',
                            checked: LocalConfig.bookInfoDeleteAlert,
                            label: 'delete_alert'.getString(context),
                          ),
                          PopupMenuItem(
                            value: 'clear_cache',
                            child: Text('clear_cache'.getString(context)),
                          ),
                          // 日志（对应原项目 menu_log）
                          PopupMenuItem(
                            value: 'log',
                            child: Text('log'.getString(context)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  // ArcView + 居中封面（对应原项目 RelativeLayout）
                  // 原项目 RelativeLayout 在 ScrollView 内部，随滚动平移（非视差）
                  // ArcView: 78dp height, marginTop 90dp, arcDirectionTop=true, arcHeight=36dp
                  // CardView: 居中, 110x160dp, cardCornerRadius=5dp, cardElevation=8dp
                  SliverToBoxAdapter(
                    child: _buildArcHeader(book, backgroundColor),
                  ),

                  // 书籍详细信息（对应原项目 ll_info，背景色 = backgroundColor, padding 8dp bottom）
                  SliverToBoxAdapter(
                    child: Container(
                      color: backgroundColor,
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 书名（对应原项目 tv_name，居中, 18sp, primaryText）
                          // HorizontalScrollView + center gravity 实现居中可滚动
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 3),
                            child: Center(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: GestureDetector(
                                  onTap: () {
                                    // 点击书名搜索（对应原项目 tvName.setOnClickListener）
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) => SearchScreen(
                                          searchScope: book.name,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    book.name,
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: primaryTextColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // kind 标签（对应原项目 lb_kind LabelsBar，居中, 可水平滚动）
                          // 原项目: HorizontalScrollView(layout_gravity=center) > LabelsBar
                          // 调用 upKinds(book) 获取 kindList（字数+类型，本地书籍含文件大小）
                          if (state.kinds.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                              child: Center(
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: LabelsBar(labels: state.kinds),
                                ),
                              ),
                            ),
                          // 信息行列表（对应原项目 LinearLayout padding 8/8/8）
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              children: [
                                // 作者行（对应原项目 tv_author，图标 ic_author 18sp，格式"作者：xxx"）
                                _buildInfoRow(
                                  AppI18n.tFormat('author_show', [book.author]),
                                  Icons.person_outline,
                                  summaryColor,
                                ),
                                const SizedBox(height: 3),
                                // 书源名称 + 换源按钮（对应原项目 tvOrigin + tvChangeSource）
                                // 原项目 origin_show = "来源：%s"，图标 ic_web_outline
                                InkWell(
                                  onTap: () =>
                                      _editSource(book, state.bookSource),
                                  child: _buildInfoRowWithAction(
                                    AppI18n.tFormat('origin_show', [
                                      book.originName,
                                    ]),
                                    'change_origin'.getString(context),
                                    onTap: () => _changeSource(book),
                                    icon: Icons.language,
                                    summaryColor: summaryColor,
                                    accentColor: accentColor,
                                    onAccentColor: onAccentColor,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                // 最新章节（对应原项目 tvLasted，格式"最新：xxx"，图标 ic_book_last）
                                _buildInfoRow(
                                  AppI18n.tFormat('lasted_show', [
                                    book.latestChapterTitle ?? '',
                                  ]),
                                  Icons.bookmark,
                                  summaryColor,
                                ),
                                const SizedBox(height: 3),
                                // 分组 + 换组按钮（对应原项目 tvGroup + tvChangeGroup，图标 ic_groups）
                                _buildInfoRowWithAction(
                                  AppI18n.tFormat('group_s', [
                                    _getGroupLabel(state),
                                  ]),
                                  'change_group'.getString(context),
                                  onTap: () => _changeGroup(book),
                                  icon: Icons.group,
                                  summaryColor: summaryColor,
                                  accentColor: accentColor,
                                  onAccentColor: onAccentColor,
                                ),
                                const SizedBox(height: 3),
                                // 目录 + 查看目录按钮（对应原项目 tvToc + tvTocView，图标 ic_folder_open）
                                // 原项目 toc_s = "目录：%s"，显示当前阅读章节标题（非总章节数）
                                // llToc?.visible(!book.isWebFile) - webFile 时隐藏目录行
                                // 对齐原项目 upLoading 三态逻辑:
                                //   isTocLoading -> "加载中..."
                                //   chapterList 空 -> "目录加载失败"
                                //   chapterList 非空 -> durChapterTitle (可能为空)
                                if (!book.isWebFile)
                                  _buildInfoRowWithAction(
                                    AppI18n.tFormat('toc_s', [
                                      state.isTocLoading
                                          ? 'loading'.getString(context)
                                          : state.chapterList.isEmpty
                                              ? 'error_load_toc'.getString(
                                                  context)
                                              : (book.durChapterTitle
                                                          ?.isNotEmpty ??
                                                      false)
                                                  ? book.durChapterTitle!
                                                  : '',
                                    ]),
                                    'view_toc'.getString(context),
                                    onTap: () => _viewToc(),
                                    icon: Icons.folder_open,
                                    summaryColor: summaryColor,
                                    accentColor: accentColor,
                                    onAccentColor: onAccentColor,
                                  ),
                              ],
                            ),
                          ),
                          // 简介（对应原项目 tv_intro ScrollTextView）
                          // 原项目: marginTop 8dp, paddingLeft 8dp, paddingBottom 8dp, 14sp, secondaryText, textIsSelectable
                          // 无"简介"标题，直接显示简介内容
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                            child: SelectableText(
                              book.getDisplayIntro() ?? '',
                              focusNode: _introFocusNode,
                              // 对应原项目 binding.tvIntro.hasSelection()
                              // 用于 dispatchTouchEvent 中判断是否有选中文本
                              onSelectionChanged: (selection, cause) {
                                _introHasSelection = !selection.isCollapsed;
                              },
                              style: TextStyle(
                                fontSize: 14,
                                color: secondaryTextColor,
                                height: 1.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      // 底部操作栏（对应原项目 fl_action，包含 tvShelf + tvRead）
      bottomNavigationBar: BottomAppBar(
        padding: EdgeInsets.zero,
        color: bottomBackground,
        child: Row(
          children: [
            // 加入/移出书架按钮（对应原项目 tvShelf）
            Expanded(
              child: SizedBox(
                height: 50,
                child: InkWell(
                  onTap: () => _toggleBookshelf(book, state.inBookshelf),
                  child: Center(
                    child: Text(
                      state.inBookshelf
                          ? 'remove_from_bookshelf_short'.getString(context)
                          : 'nb_file_add_shelf'.getString(context),
                      style: TextStyle(
                        fontSize: 15,
                        // 对应原项目 BookInfoActivity.kt:164
                        // tvShelf.setTextColor(getPrimaryTextColor(isColorLight(bottomBackground)))
                        color: shelfTextColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 阅读按钮（对应原项目 tvRead，AccentBgTextView 强调色背景）
            Expanded(
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  // 对应原项目 AccentBgTextView 背景色 = accentColor（规范铁律）
                  color: accentColor,
                  borderRadius: BorderRadius.zero,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _openReader(),
                    child: Center(
                      child: Text(
                        'reading'.getString(context),
                        style: TextStyle(
                          fontSize: 15,
                          // 对应 AccentBgTextView 文字色: 根据 accentColor 亮度计算
                          color: onAccentColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建 ArcView + 居中封面头部（对应原项目 activity_book_info.xml RelativeLayout）
  ///
  /// 原项目布局:
  /// - RelativeLayout: marginTop=8dp, wrap_content
  ///   - ArcView: match_parent x 78dp, marginTop=90dp, arcDirectionTop=true,
  ///     arcHeight=36dp, bgColor=background
  ///   - CardView: centerHorizontal, margin=3dp, wrap_content,
  ///     cardCornerRadius=5dp, cardElevation=8dp
  ///     - CoverImageView: 110x160dp(XML), onMeasure 强制 110x154dp
  ///
  /// RelativeLayout 高度 = max(ArcView 底部 90+78=168, CardView 底部 3+154=157) = 168dp
  Widget _buildArcHeader(Book book, Color backgroundColor) {
    // 对应原项目 RelativeLayout marginTop=8dp
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      // SizedBox 高度 = ArcView 底部 = 90 + 78 = 168dp
      child: SizedBox(
        height: 168,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ArcView（对应原项目 activity_book_info.xml Line 60-67）
            // marginTop 90dp, height 78dp, arcHeight 36dp, direction=top
            Positioned(
              left: 0,
              right: 0,
              top: 90,
              height: 78,
              child: ArcView(
                arcHeight: 36,
                bgColor: backgroundColor,
                direction: ArcDirection.top,
              ),
            ),
            // 封面 CardView（对应原项目 activity_book_info.xml Line 69-85）
            // centerHorizontal, margin=3dp, 110x154dp(CoverImageView onMeasure 强制)
            // cardCornerRadius=5dp, cardElevation=8dp
            //   - CoverImageView ivCover: 110x154dp, scaleType=centerCrop
            // 原项目 CardView 在 RelativeLayout 中默认顶部对齐, margin=3dp
            Positioned(
              top: 3,
              left: 0,
              right: 0,
              height: 154,
              child: Center(
                child: SizedBox(
                  width: 110,
                  height: 154,
                  // 功能增强: 刷新按钮叠加在封面右上角(clipBehavior: Clip.none 允许溢出)
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // 封面
                      GestureDetector(
                        onTap: () => _changeCover(book),
                        onLongPress: () {
                          // 长按封面查看大图（对应原项目 ivCover.setOnLongClickListener → PhotoDialog）
                          final coverUrl = book.getDisplayCover();
                          if (coverUrl != null && coverUrl.isNotEmpty) {
                            showDialog(
                              context: context,
                              builder: (context) => PhotoDialog(
                                src: coverUrl,
                                sourceOrigin: book.origin,
                              ),
                            );
                          }
                        },
                        child: Container(
                          width: 110,
                          height: 154,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            boxShadow: [
                              // 对应原项目 cardElevation=8dp
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 8,
                                spreadRadius: 1,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: CoverImageView(
                              key: _coverKey,
                              imageUrl: book.getDisplayCover(),
                              name: book.name,
                              author: book.author,
                              sourceOrigin: book.origin,
                              // 显式指定封面尺寸 110x154（对应原项目 iv_cover 110x160dp +
                              // CoverImageView.onMeasure 强制 height=width*7/5=154dp）
                              width: 110,
                              height: 154,
                              radius: 5,
                            ),
                          ),
                        ),
                      ),
                      // 功能增强：刷新封面按钮（叠加在封面右上角）
                      // 使用半透明黑色圆形背景 + 白色图标，确保在任何背景上都可见
                      // 点击逻辑与【更多选项 - 刷新】一致：调用 notifier.refreshBook(book)，
                      // 通过 state.book 更新触发 CoverImageView.didUpdateWidget 重新加载封面、
                      // BlurCoverView 重建重新加载模糊背景（对应原项目 showCover 回调）。
                      Positioned(
                        right: -8,
                        top: -8,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.refresh),
                            tooltip: 'refresh'.getString(context),
                            onPressed: () => ref
                                .read(bookInfoProvider.notifier)
                                .refreshBook(book),
                            iconSize: 18,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建带内联操作按钮的信息行（对应原项目 AccentBgTextView 样式）
  ///
  /// 原项目 item 布局:
  /// - ImageView 18sp x 18sp (tint=tv_text_summary) paddingRight 2dp
  /// - TextView (textSize=13sp, textColor=tv_text_summary, ellipsize=end, singleLine, weight=1)
  /// - AccentBgTextView (textSize=13sp, paddingLeft/Right 5dp, radius=2dp, marginStart 8dp)
  Widget _buildInfoRowWithAction(
    String text,
    String actionText, {
    required VoidCallback onTap,
    IconData? icon,
    required Color summaryColor,
    required Color accentColor,
    required Color onAccentColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          // 前导图标（对应原项目 ic_web_outline/ic_groups/ic_folder_open, 18sp, tint=tv_text_summary）
          if (icon != null) ...[
            Icon(icon, size: 18, color: summaryColor),
            const SizedBox(width: 2),
          ],
          // 文本（对应原项目 tvOrigin/tvGroup/tvToc, 13sp, tv_text_summary, ellipsize=end, weight=1）
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: summaryColor),
              ),
            ),
          ),
          // 内联操作按钮（对应原项目 AccentBgTextView, 13sp, paddingLeft/Right 5dp, radius=2dp, marginStart 8dp）
          Container(
            margin: const EdgeInsets.only(left: 8),
            child: Material(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(2),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  child: Text(
                    actionText,
                    style: TextStyle(fontSize: 13, color: onAccentColor),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建信息行（对应原项目 LinearLayout padding 3dp, ImageView 18sp + TextView 13sp）
  ///
  /// 原项目 item 布局:
  /// - ImageView 18sp x 18sp (tint=tv_text_summary) paddingRight 2dp
  /// - TextView (textSize=13sp, textColor=tv_text_summary, ellipsize=end, singleLine, weight=1)
  Widget _buildInfoRow(String text, IconData? icon, Color summaryColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          // 前导图标（对应原项目 ic_author/ic_book_last, 18sp, tint=tv_text_summary）
          if (icon != null) ...[
            Icon(icon, size: 18, color: summaryColor),
            const SizedBox(width: 2),
          ],
          // 文本（对应原项目 tvAuthor/tvLasted, 13sp, tv_text_summary, ellipsize=end, weight=1）
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: summaryColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 获取分组按钮标签（对应原项目 BookInfoActivity.upGroup Line 409-421）
  ///
  /// 原项目逻辑：
  /// - 有分组名：显示 group_s 格式 "分组：%s"（Flutter 中 label "分组" 已在 _buildInfoRowWithAction 中显示）
  /// - 无分组名 + 本地书籍：显示 local_no_group "本地未分组"
  /// - 无分组名 + 其他：显示 no_group "未分组"
  String _getGroupLabel(BookInfoState state) {
    final book = state.book;
    if (book == null) return 'group'.getString(context);

    final groupName = state.groupName;
    if (groupName == null || groupName.isEmpty) {
      // 没有分组名称时，本地书籍显示"本地未分组"，其他显示"未分组"
      return book.isLocal
          ? 'local_no_group'.getString(context)
          : 'no_group'.getString(context);
    }
    return groupName;
  }

  /// 处理菜单操作（对应原项目 onCompatOptionsItemSelected）
  void _handleMenuAction(String action, Book book) {
    final notifier = ref.read(bookInfoProvider.notifier);
    switch (action) {
      case 'upload':
        // 对应原项目 BookInfoActivity menu_upload
        if (book.origin.startsWith(BookType.webDavTag)) {
          // 已有远程URL，弹出确认对话框
          showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text('dialog_title'.getString(context)),
              content: Text('confirm_upload'.getString(context)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text('cancel'.getString(context)),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text('confirm'.getString(context)),
                ),
              ],
            ),
          ).then((confirmed) {
            if (confirmed == true) {
              _uploadBook(book);
            }
          });
        } else {
          // 没有远程URL，直接上传
          _uploadBook(book);
        }
        break;
      case 'refresh':
        notifier.refreshBook(book);
        break;
      case 'login':
        final bookSource = ref.read(bookInfoProvider).bookSource;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SourceLoginActivity(
              sourceKey: bookSource?.bookSourceUrl ?? '',
              sourceType: 'bookSource',
            ),
          ),
        );
        break;
      case 'top':
        notifier.topBook();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('set_to_topped'.getString(context))));
        break;
      case 'set_source_variable':
        _setSourceVariable();
        break;
      case 'set_book_variable':
        _setBookVariable(book);
        break;
      case 'copy_book_url':
        Clipboard.setData(ClipboardData(text: book.bookUrl));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('book_url_copied'.getString(context))));
        break;
      case 'copy_toc_url':
        Clipboard.setData(ClipboardData(text: book.tocUrl));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('toc_url_copied'.getString(context))));
        break;
      case 'can_update':
        book.canUpdate = !book.canUpdate;
        if (ref.read(bookInfoProvider).inBookshelf) {
          if (!book.canUpdate) {
            book.removeType([BookType.updateError]);
          }
          notifier.saveBook(book);
        }
        setState(() {});
        break;
      case 'split_long_chapter':
        // 对应原项目 menu_split_long_chapter Line 253-260
        final newSplit = !book.getSplitLongChapter();
        book.setSplitLongChapter(newSplit);
        notifier.loadBookInfo(book, canReName: false);
        if (!newSplit) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            SnackBar(
              content: Text('close_split_long_chapter_tip'.getString(context)),
            ),
          );
        }
        setState(() {});
        break;
      case 'clear_cache':
        notifier.clearCache();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('cache_cleared'.getString(context))));
        break;
      case 'delete_alert':
        // 对应原项目 menu_delete_alert Line 268
        LocalConfig.bookInfoDeleteAlert = !LocalConfig.bookInfoDeleteAlert;
        setState(() {});
        break;
      case 'log':
        // 对应原项目 menu_log Line 257
        showDialog(
          context: context,
          builder: (context) => const AppLogDialog(),
        );
        break;
    }
  }

  /// 上传书籍到WebDav（对应原项目 BookInfoActivity.upLoadBook）
  Future<void> _uploadBook(Book book) async {
    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    AppI18n.t('uploading'),
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    try {
      final bookWebDav = AppWebDav().defaultBookWebDav;
      if (bookWebDav == null) {
        if (!mounted) return;
        Navigator.of(context).pop(); // 关闭加载对话框
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('webdav_not_configured'))));
        return;
      }
      await bookWebDav.upload(book);
      book.lastCheckTime = DateTime.now().millisecondsSinceEpoch;
      await ref.read(bookInfoProvider.notifier).saveBook(book);
      if (!mounted) return;
      Navigator.of(context).pop(); // 关闭加载对话框
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('upload_book_success'))));
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(); // 关闭加载对话框
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  /// 换封面（对应原项目 ivCover.setOnClickListener Line 423-428 + coverChangeTo Line 735-743）
  ///
  /// 原项目逻辑:
  ///   ivCover.setOnClickListener -> showDialogFragment(ChangeCoverDialog(name, author))
  ///   coverChangeTo(coverUrl) -> book.customCoverUrl = coverUrl; showCover(book);
  ///                             if (inBookshelf) saveBook(book)
  ///   showCover(book) -> ivCover.load(getDisplayCover()) + bgBook.loadBlur(getDisplayCover())
  ///
  /// Flutter 端在选中封面后:
  ///   1. updateCover 设置 customCoverUrl + 触发 state 刷新 + 条件落库
  ///   2. 调用 CoverImageView.reload() 和 BlurCoverViewState.reload()
  ///      清除图片缓存并强制重新加载，对应原项目 showCover(book) 重新加载封面与模糊大背景
  void _changeCover(Book book) {
    showDialog(
      context: context,
      builder: (context) => ChangeCoverDialog(
        bookName: book.name,
        bookAuthor: book.author,
        onCoverSelected: (coverUrl) async {
          // 对应原项目 coverChangeTo: customCoverUrl + showCover + saveBook
          if (!mounted) return;
          await ref.read(bookInfoProvider.notifier).updateCover(coverUrl);
          if (!mounted) return;
          // 对应原项目 showCover(book): 重新加载封面图片和模糊大背景
          await Future.wait([
            _coverKey.currentState?.reload() ?? Future<void>.value(),
            _blurKey.currentState?.reload() ?? Future<void>.value(),
          ]);
        },
      ),
    );
  }

  /// 分享书籍（对应原项目 menu_share_it）
  ///
  /// 原项目逻辑:
  ///   val bookJson = GSON.toJson(it)
  ///   val shareStr = "${it.bookUrl}#$bookJson"
  ///   shareWithQr(shareStr, it.name)
  /// shareWithQr 同时分享文本和由 shareStr 生成的二维码图片
  void _shareBook(Book book) {
    final bookJson = jsonEncode(book.toJson());
    final shareStr = '${book.bookUrl}#$bookJson';
    _showShareQrDialog(shareStr, book.name);
  }

  /// 显示分享二维码对话框（对应原项目 ContextExtensions.shareWithQr）
  ///
  /// 原项目逻辑:
  ///   使用 QRCodeUtils.createQRCode 生成二维码 bitmap
  ///   保存为 qr.png 到 externalCacheDir
  ///   通过 FileProvider 分享图片, 弹出 chooser
  /// Flutter 实现:
  ///   使用 PrettyQrView.data 渲染二维码
  ///   通过 RenderRepaintBoundary 转换为 PNG 图片
  ///   保存到临时目录后通过 share_plus 分享
  void _showShareQrDialog(String data, String title) {
    final qrKey = GlobalKey();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('share'.getString(dialogContext)),
        content: SizedBox(
          width: 200,
          height: 200,
          child: RepaintBoundary(
            key: qrKey,
            child: PrettyQrView.data(
              data: data,
              decoration: const PrettyQrDecoration(
                shape: PrettyQrSmoothSymbol(roundFactor: 0),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('close'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(dialogContext);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await SharePlus.instance.share(
                  ShareParams(text: data, title: title),
                );
                if (!mounted) return;
                navigator.pop();
              } catch (e) {
                if (!mounted) return;
                messenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.tFormat('share_failed_with_arg', [e]))),
                );
              }
            },
            child: Text('share_text'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(dialogContext);
              final messenger = ScaffoldMessenger.of(context);
              try {
                final boundary =
                    qrKey.currentContext?.findRenderObject()
                        as RenderRepaintBoundary?;
                if (boundary == null) {
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(content: Text(AppI18n.t('cannot_generate_qr'))),
                  );
                  return;
                }
                final image = await boundary.toImage(pixelRatio: 3.0);
                final byteData = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final pngBytes = byteData?.buffer.asUint8List();
                if (pngBytes == null || pngBytes.isEmpty) {
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(content: Text(AppI18n.t('text_too_long_for_qr'))),
                  );
                  return;
                }
                final tempDir = await getTemporaryDirectory();
                final file = File('${tempDir.path}/qr.png');
                await file.writeAsBytes(pngBytes);
                await SharePlus.instance.share(
                  ShareParams(
                    files: [XFile(file.path)],
                    text: data,
                    subject: title,
                  ),
                );
                if (!mounted) return;
                navigator.pop();
              } catch (e) {
                if (!mounted) return;
                messenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.tFormat('share_failed_with_arg', [e]))),
                );
              }
            },
            child: Text('share_qr'.getString(dialogContext)),
          ),
        ],
      ),
    );
  }

  /// 设置源变量（对应原项目 menu_set_source_variable）
  void _setSourceVariable() {
    final source = ref.read(bookInfoProvider).bookSource;
    if (source == null) return;

    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: 'set_source_variable'.getString(context),
        variableKey: source.bookSourceUrl,
        variable: source.getVariable(),
        comment: source.getDisplayVariableComment(
          'source_variable_js_hint'.getString(context),
        ),
        callback: _SourceVariableCallback(ref),
      ),
    );
  }

  /// 设置书籍变量（对应原项目 menu_set_book_variable）
  ///
  /// 原项目使用语义化 API: book.getCustomVariable() / book.putCustomVariable(variable)
  void _setBookVariable(Book book) {
    final source = ref.read(bookInfoProvider).bookSource;
    if (source == null) return;

    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: 'set_book_variable'.getString(context),
        variableKey: book.bookUrl,
        variable: book.getCustomVariable(),
        comment: source.getDisplayVariableComment(
          'book_variable_js_hint'.getString(context),
        ),
        callback: _BookVariableCallback(ref, book),
      ),
    );
  }

  /// 加入/移出书架（对应原项目 BookInfoActivity.kt:448-462 tvShelf.setOnClickListener）
  ///
  /// 原项目逻辑：
  /// - 在书架时: deleteBook()
  /// - 不在书架 + isWebFile: showWebFileDownloadAlert()（无回调，仅下载导入）
  /// - 不在书架 + 非 WebFile: addToBookshelf { upTvBookshelf() }
  Future<void> _toggleBookshelf(Book book, bool inBookshelf) async {
    if (inBookshelf) {
      // 移出书架
      _confirmDelete(book);
    } else if (book.isWebFile) {
      // WebFile 类型：弹出下载选择弹窗（对应原项目 if (book.isWebFile) { showWebFileDownloadAlert() }）
      _showWebFileDownloadAlert();
    } else {
      // 加入书架
      await ref.read(bookInfoProvider.notifier).addToBookshelf();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('added_to_bookshelf'))));
      }
    }
  }

  /// WebFile 下载选择弹窗（对应原项目 showWebFileDownloadAlert Line 626-671）
  ///
  /// 展示可下载的 WebFile 列表，由用户选择后按文件类型分支处理：
  /// - 受支持文件（txt/epub/umd/pdf 等）：直接导入为本地书籍
  /// - 压缩包（zip/rar/7z）：解压后选择条目导入
  /// - 其他：弹窗提示并允许通过"打开方式"调用系统打开
  ///
  /// [onClick] 导入成功后的回调（对应原项目 onClick: ((Book) -> Unit)?）
  void _showWebFileDownloadAlert({void Function(Book)? onClick}) {
    final state = ref.read(bookInfoProvider);
    final webFiles = state.webFiles;
    if (webFiles.isEmpty) {
      // 对应原项目: toastOnUi("Unexpected webFileData")
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unexpected webFileData')));
      return;
    }

    // 对应原项目: selector(R.string.download_and_import_file, webFiles) { ... }
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'download_and_import_file_action'.getString(context),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const Divider(height: 1),
            ...webFiles.map(
              (webFile) => ListTile(
                title: Text(webFile.name),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _handleWebFileSelect(webFile, onClick: onClick);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 处理 WebFile 选择（对应原项目 showWebFileDownloadAlert 内 if/else if/else 分支）
  ///
  /// 根据 [webFile] 类型分流：受支持直接导入；压缩包解压后选择；其他弹窗提示。
  Future<void> _handleWebFileSelect(
    WebFile webFile, {
    void Function(Book)? onClick,
  }) async {
    if (webFile.isSupported) {
      // 受支持文件：直接导入（对应原项目 importOrDownloadWebFile<Book>(webFile) { onClick?.invoke(it) }）
      await ref
          .read(bookInfoProvider.notifier)
          .importOrDownloadWebFile<Book>(
            webFile,
            success: (book) {
              onClick?.call(book);
            },
          );
    } else if (webFile.isSupportDecompress) {
      // 压缩文件：先下载再解压选择（对应原项目 importOrDownloadWebFile<Uri>(webFile) { ... }）
      await ref
          .read(bookInfoProvider.notifier)
          .importOrDownloadWebFile<String>(
            webFile,
            success: (archivePath) async {
              // 获取压缩包内文件名列表（对应原项目 viewModel.getArchiveFilesName(uri) { fileNames -> ... }）
              final fileNames = await ref
                  .read(bookInfoProvider.notifier)
                  .getArchiveFilesName(archivePath);
              if (!mounted) return;
              if (fileNames.length == 1) {
                // 仅一个条目：直接导入（对应原项目 viewModel.importArchiveBook(uri, fileNames[0]) { onClick?.invoke(it) }）
                await ref
                    .read(bookInfoProvider.notifier)
                    .importArchiveBook(
                      archivePath,
                      fileNames[0],
                      success: (book) => onClick?.call(book),
                    );
              } else {
                // 多个条目：弹出选择对话框（对应原项目 showDecompressFileImportAlert(uri, fileNames, onClick)）
                _showDecompressFileImportAlert(archivePath, fileNames, onClick);
              }
            },
          );
    } else {
      // 不支持的文件类型（对应原项目 alert(title=draw, message=file_not_supported) { neutralButton(open_fun) ... noButton() }）
      await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Text(
            AppI18n.tFormat('unsupported_file_type_with_name', [webFile.name]),
          ),
          actions: [
            // 对应原项目 noButton()
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text('no'.getString(context)),
            ),
            // 对应原项目 neutralButton(R.string.open_fun) { importOrDownloadWebFile<Uri>(webFile) { openFileUri(it, "*/*") } }
            TextButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await ref
                    .read(bookInfoProvider.notifier)
                    .importOrDownloadWebFile<String>(
                      webFile,
                      success: (filePath) async {
                        // 对应原项目 openFileUri(it, "*/*")
                        final result = await OpenFile.open(filePath);
                        if (!mounted) return;
                        if (result.type != ResultType.done) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                AppI18n.tFormat('open_failed_with_arg', [
                                  result.message,
                                ]),
                              ),
                            ),
                          );
                        }
                      },
                    );
              },
              child: Text('open_fun'.getString(context)),
            ),
          ],
        ),
      );
    }
  }

  /// 解压后选择书籍弹窗（对应原项目 showDecompressFileImportAlert Line 673-690）
  ///
  /// [archiveFilePath] 已下载到本地的压缩包路径
  /// [fileNames] 压缩包内受支持的书籍文件名列表
  /// [onSuccess] 选择并导入成功后的回调
  void _showDecompressFileImportAlert(
    String archiveFilePath,
    List<String> fileNames,
    void Function(Book)? onSuccess,
  ) {
    if (fileNames.isEmpty) {
      // 对应原项目: toastOnUi(R.string.unsupport_archivefile_entry)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('no_archive_entries'.getString(context))));
      return;
    }

    // 对应原项目: selector(R.string.import_select_book, fileNames) { ... }
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'import_select_book'.getString(context),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const Divider(height: 1),
            ...fileNames.map(
              (name) => ListTile(
                title: Text(name),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  // 对应原项目: viewModel.importArchiveBook(archiveFileUri, name) { success?.invoke(it) }
                  await ref
                      .read(bookInfoProvider.notifier)
                      .importArchiveBook(
                        archiveFilePath,
                        name,
                        success: (book) => onSuccess?.call(book),
                      );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 分组选择（对应原项目 tvChangeGroup.setOnClickListener）
  Future<void> _changeGroup(Book book) async {
    final result = await showDialog<int>(
      context: context,
      builder: (context) => GroupSelectDialog(groupId: book.group),
    );

    if (result != null && mounted) {
      book.group = result;

      // 如果不在书架且 groupId > 0，自动加入书架（对应原项目 BookInfoActivity 分组选择后自动加入书架逻辑）
      if (!ref.read(bookInfoProvider).inBookshelf && result > 0) {
        await ref.read(bookInfoProvider.notifier).addToBookshelf();
        if (!mounted) return;
        // 加入书架后再设置分组
        book.group = result;
        await ref.read(bookInfoProvider.notifier).saveBook(book);
        if (!mounted) return;
        // 重新加载分组名称
        await ref.read(bookInfoProvider.notifier).loadGroup(result);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
          SnackBar(content: Text(AppI18n.t('added_to_bookshelf_with_group'))),
        );
        setState(() {});
      } else {
        await ref.read(bookInfoProvider.notifier).saveBook(book);
        // 重新加载分组名称
        await ref.read(bookInfoProvider.notifier).loadGroup(result);
        if (mounted) {
          setState(() {});
        }
      }
    }
  }

  /// 点击书源名称跳转编辑（对应原项目 tvOrigin.setOnClickListener）
  void _editSource(Book book, BookSource? bookSource) {
    if (book.isLocal) return;
    if (bookSource == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('source_not_exists'.getString(context))));
      return;
    }
    // 跳转到书源编辑页（对应原项目 editSourceResult.launch）
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) =>
            BookSourceEditActivity(bookSourceUrl: book.origin),
      ),
    );
  }

  Future<void> _confirmDelete(Book book) async {
    // 对应原项目 BookInfoActivity.deleteBook Line 580-618
    if (LocalConfig.bookInfoDeleteAlert) {
      // 显示确认对话框（带删除原文件选项）
      bool deleteOriginal = LocalConfig.deleteBookOriginal;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text('draw'.getString(context)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('sure_del'.getString(context)),
                // 对于本地书籍显示"同时删除原文件"选项（对应原项目 Line 586-596）
                if (book.isLocal)
                  CheckboxListTile(
                    value: deleteOriginal,
                    title: Text('delete_original_file'.getString(context)),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (value) {
                      setDialogState(() {
                        deleteOriginal = value ?? false;
                      });
                    },
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('no'.getString(context)),
              ),
              TextButton(
                onPressed: () {
                  // 保存删除原文件选项（对应原项目 Line 606-608）
                  if (book.isLocal) {
                    LocalConfig.deleteBookOriginal = deleteOriginal;
                  }
                  Navigator.pop(context, true);
                },
                child: Text('yes'.getString(context)),
              ),
            ],
          ),
        ),
      );

      if (confirmed == true && mounted) {
        await ref
            .read(bookInfoProvider.notifier)
            .deleteBook(
              deleteOriginal: book.isLocal
                  ? LocalConfig.deleteBookOriginal
                  : false,
            );
        if (mounted) {
          // 对应原项目 BookInfoActivity.kt:611-612
          // setResult(RESULT_OK); finish()
          // 传递 true 让调用方（书架）刷新
          Navigator.pop(context, true);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('deleted'))));
        }
      }
    } else {
      // 不显示确认提示，直接删除（对应原项目 Line 614-617）
      await ref
          .read(bookInfoProvider.notifier)
          .deleteBook(
            deleteOriginal: book.isLocal
                ? LocalConfig.deleteBookOriginal
                : false,
          );
      if (mounted) {
        // 对应原项目 setResult(RESULT_OK); finish()
        Navigator.pop(context, true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('deleted'))));
      }
    }
  }

  void _changeSource(Book book) {
    showDialog(
      context: context,
      builder: (context) => ChangeSourceDialog(currentBook: book),
    );
  }

  /// 查看目录（对应原项目 BookInfoActivity.kt:480-496 tvTocView.setOnClickListener）
  ///
  /// 原项目逻辑：
  /// 1. 空检查: chapterListData 为空时 toast 提示并 return
  /// 2. 不在书架时: saveBook + saveChapterList 后 openChapterList
  /// 3. 在书架时: 直接 openChapterList
  /// 4. 目录页返回结果 null（取消）且不在书架时: delBook 清理
  Future<void> _viewToc() async {
    final state = ref.read(bookInfoProvider);
    final book = state.book;
    if (book == null) return;

    // 1. 空检查（对应原项目 if (viewModel.chapterListData.value.isNullOrEmpty())）
    if (state.chapterList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('chapter_list_empty'.getString(context))),
      );
      return;
    }

    // 2. 不在书架时先保存（对应原项目 if (!viewModel.inBookshelf) { saveBook + saveChapterList }）
    if (!state.inBookshelf) {
      await ref.read(bookInfoProvider.notifier).saveBook(book);
      await ref.read(bookInfoProvider.notifier).saveChapterList();
    }

    if (!mounted) return;

    // 3. 打开目录页（对应原项目 openChapterList() -> tocActivityResult.launch(bookUrl) -> TocActivity）
    // 原项目启动的是 TocActivity（全屏带 tabs：章节列表 + 书签），不是 bottom sheet
    final result = await Navigator.of(context).push<TocActivityResult>(
      MaterialPageRoute(builder: (context) => TocScreen(bookUrl: book.bookUrl)),
    );

    if (!mounted) return;

    // 4. 处理结果（对应原项目 tocActivityResult Line 90-108）
    if (result != null) {
      // 选择章节后跳转阅读
      await _openReaderAtChapter(result.index, result.chapterPos);
    } else if (!ref.read(bookInfoProvider).inBookshelf) {
      // 取消选择且不在书架时，删除书籍清理（对应原项目 if (!viewModel.inBookshelf) { viewModel.delBook() }）
      await ref.read(bookInfoProvider.notifier).deleteBook();
    }
  }

  /// 跳转到指定章节阅读（对应原项目目录选择后跳转阅读）
  ///
  /// 对齐原项目 BookInfoActivity.tocActivityResult 回调:
  /// - 选择章节后 update(book) 更新进度, 然后 startReadActivity(book)
  /// - readBookResult 回调中调用 viewModel.upBook(intent) 刷新书籍, 并在 RESULT_OK 时
  ///   设置 inBookshelf = true (阅读后书籍已保存到书架)
  Future<void> _openReaderAtChapter(int chapterIndex, int chapterPos) async {
    final state = ref.read(bookInfoProvider);
    final book = state.book;
    if (book == null) return;

    // 更新阅读进度（对应原项目 tocActivityResult 中 book.durChapterIndex = it.first）
    book.durChapterIndex = chapterIndex;
    book.durChapterPos = chapterPos;
    if (chapterIndex < state.chapterList.length) {
      book.durChapterTitle = state.chapterList[chapterIndex].title;
    }

    // 如果在书架，保存进度（对应原项目 appDb.bookDao.update(book)）
    if (state.inBookshelf) {
      await ref.read(bookInfoProvider.notifier).saveBook(book);
    }

    if (mounted) {
      await openReadBook(context, book: book, inBookshelf: state.inBookshelf);
      // 阅读返回后刷新书籍信息（对应原项目 readBookResult 回调中 viewModel.upBook(intent)）
      // 注意: 从目录进入阅读时, _viewToc 已调用 saveBook 保存书籍到数据库,
      // 阅读返回后需要调用 upBook 刷新 inBookshelf 状态, 否则按钮仍显示"加入书架"
      // 但书籍已在书架中, 导致状态不一致
      if (mounted) {
        await ref
            .read(bookInfoProvider.notifier)
            .upBook(name: book.name, author: book.author);
      }
    }
  }

  /// 打开阅读器（对应原项目 BookInfoActivity.kt:437-446 tvRead.setOnClickListener）
  ///
  /// 原项目逻辑：
  /// - book.isWebFile 时调用 showWebFileDownloadAlert { readBook(it) }
  /// - 否则直接 readBook(book)
  /// - readBook 内部: 不在书架时 addType(notShelf) + saveBook + saveChapterList
  void _openReader() async {
    final state = ref.read(bookInfoProvider);
    final book = state.book;
    if (book == null) return;

    // WebFile 类型书籍：弹出下载选择弹窗（对应原项目 if (book.isWebFile) { showWebFileDownloadAlert { readBook(it) } }）
    if (book.isWebFile) {
      _showWebFileDownloadAlert(
        onClick: (importedBook) async {
          if (!mounted) return;
          await openReadBook(context, book: importedBook, inBookshelf: true);
        },
      );
      return;
    }

    // 如果不在书架，先保存再跳转（对应原项目 readBook 函数）
    if (!state.inBookshelf) {
      // 添加 notShelf 标记（对应原项目 Book.addType(BookType.notShelf)）
      book.addType([BookType.notShelf]);
      // 保存书籍和章节列表
      await ref.read(bookInfoProvider.notifier).saveBook(book);
      if (state.chapterList.isNotEmpty) {
        await appDb.bookChapterDao.insertChapter(
          chaptersList: state.chapterList,
        );
      }
    }

    if (mounted) {
      await openReadBook(context, book: book, inBookshelf: state.inBookshelf);
      // 阅读返回后刷新书籍信息（对应原项目 readBookResult 回调中 viewModel.upBook(intent)）
      if (mounted) {
        await ref
            .read(bookInfoProvider.notifier)
            .upBook(name: book.name, author: book.author);
      }
    }
  }

  /// 编辑书籍信息（对应原项目 Line 450）
  ///
  /// 原项目逻辑：infoEditResult 注册 registerForActivityResult，
  /// 编辑页面返回 RESULT_OK 后调用 viewModel.upEditBook() 重新从数据库加载书籍数据，
  /// bookData.observe 触发 showBook() → showCover() 刷新封面。
  Future<void> _editBookInfo() async {
    final book = ref.read(bookInfoProvider).book;
    if (book == null) return;

    // 跳转到编辑页面（对应原项目 Line 451-456）
    // await 结果：编辑页面返回 true 表示有修改，需重新加载书籍数据（对应原项目 RESULT_OK）
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => BookInfoEditActivity(bookUrl: book.bookUrl),
      ),
    );

    if (!mounted) return;

    // 编辑返回后重新从数据库加载书籍数据（对应原项目 viewModel.upEditBook()）
    // 这会更新 state.book，触发 CoverImageView.didUpdateWidget → 重绘封面文字（本地书籍）
    if (result == true) {
      await ref.read(bookInfoProvider.notifier).upEditBook();
      // 强制刷新封面图片缓存与模糊大背景（网络图片重新下载，功能增强）
      // 对应原项目 showCover 回调中同时加载 ivCover 和 bg_book
      if (mounted) {
        await Future.wait([
          _coverKey.currentState?.reload() ?? Future<void>.value(),
          _blurKey.currentState?.reload() ?? Future<void>.value(),
        ]);
      }
    }
  }
}

/// 书源变量设置回调（对应原项目 VariableDialog.Callback）
class _SourceVariableCallback implements VariableDialogCallback {
  final WidgetRef ref;
  _SourceVariableCallback(this.ref);

  @override
  void setVariable(String key, String? variable) {
    final source = ref.read(bookInfoProvider).bookSource;
    source?.setVariable(variable);
  }
}

/// 书籍变量设置回调（对应原项目 VariableDialog.Callback + BookInfoActivity.setVariable Line 571-576）
///
/// 原项目逻辑：
/// - book.putCustomVariable(variable) 写入变量
/// - 若 inBookshelf 则 viewModel.saveBook(book) 落库
class _BookVariableCallback implements VariableDialogCallback {
  final WidgetRef ref;
  final Book book;
  _BookVariableCallback(this.ref, this.book);

  @override
  void setVariable(String key, String? variable) {
    book.putCustomVariable(variable);
    // 对应原项目: if (viewModel.inBookshelf) { viewModel.saveBook(it) }
    if (ref.read(bookInfoProvider).inBookshelf) {
      ref.read(bookInfoProvider.notifier).saveBook(book);
    }
  }
}
