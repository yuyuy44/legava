library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/models/auto_task/auto_task.dart'; // AutoTask
import 'package:legava/ui/auto_task/auto_task_edit_page.dart'; // AutoTaskEditPage
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/app_webdav.dart';
import 'package:legava/helpers/book/local_book_restore.dart';
import 'package:legava/helpers/book/book_extensions.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/local_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/source/source_call_back.dart';
import 'package:legava/models/book_cover.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/ui/book/changecover/change_cover_dialog.dart';
import 'package:legava/ui/book/read/open_read_book.dart';
import 'package:legava/ui/book/search/book_search_activity.dart';
import 'package:legava/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava/ui/book/toc/toc_activity.dart';
import 'package:legava/ui/book/toc/toc_activity_result.dart';
import 'package:legava/models/web_book/book_intro.dart'; // BookIntro
import 'package:legava/ui/book/info/book_intro_web_page.dart'; // BookIntroWebPage
import 'package:legava/ui/widget/html_view.dart'; // HtmlView
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/widget/dialog/photo_dialog.dart';
import 'package:legava/ui/widget/dialog/variable_dialog.dart';
import 'package:legava/ui/widget/image/arc_view.dart';
import 'package:legava/ui/widget/image/cover_image_view.dart';
import 'package:legava/ui/widget/labels_bar.dart';
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../changesource/change_book_source_dialog.dart';
import '../group/group_select_dialog.dart';
import 'book_info_view_model.dart';
import 'edit/book_info_edit_activity.dart'; // BookInfoEditActivity
import 'package:legava/utils/app_toast.dart';

part 'book_info_activity_parts.dart';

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

  /// 简介是否展开（对应上游默认展开；仅长简介显示折叠按钮）
  bool _introExpanded = true;

  /// 简介实际排版后是否溢出（对应上游 updateIntroOverflow）
  bool _introHasOverflow = false;

  /// 简介是否可折叠（上游按实际排版溢出判断，useweb 不参与）
  bool get _introCollapsible {
    final currentBook = ref.read(bookInfoViewModelProvider).book;
    final raw = currentBook?.getDisplayIntro() ?? '';
    if (raw.isEmpty) return false;
    return BookIntro.parse(raw).collapsible && _introHasOverflow;
  }

  /// 书籍状态监听订阅（必须在 dispose 释放）
  ///
  /// 不释放的话，页面关闭后 provider 每次变化仍会回调到这里，
  /// 用已失效的 ref 去 loadGroup 会抛异常，打断后续状态更新
  ///（表现：之后再进详情页一直转圈、封面不出来）。
  ProviderSubscription<BookInfoState>? _bookInfoSubscription;

  /// 书源 java.refreshBookInfo() / java.reGetBook() 的刷新订阅
  void Function()? _refreshBookInfoSubscription;

  /// 书源 java.refreshTocUrl() 的目录刷新订阅
  void Function()? _refreshTocSubscription;

  final GlobalKey<CoverImageViewState> _coverKey = GlobalKey();
  final GlobalKey<BlurCoverViewState> _blurKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(bookInfoViewModelProvider.notifier)
            .initData(
              bookUrl: widget.bookUrl,
              name: widget.name,
              author: widget.author,
            ),
      );
    });
    // 监听书籍加载完成后加载分组名称
    _bookInfoSubscription = ref.listenManual(bookInfoViewModelProvider, (
      previous,
      next,
    ) {
      if (next.book != null && previous?.book != next.book) {
        unawaited(
          ref
              .read(bookInfoViewModelProvider.notifier)
              .loadGroup(next.book!.group),
        );
      }
    });

    // 书源脚本请求刷新书籍详情（对应上游 BookInfoActivity 监听 REFRESH_BOOK_INFO）
    // 事件携带 sourceKey；为避免别的书源脚本误刷本页面，键不匹配时忽略。
    // 空键（取不到 source key 的旧脚本）按「刷新当前书」处理。
    _refreshBookInfoSubscription = observeEvent(
      EventBus.refreshBookInfo,
      (data) {
        final book = ref.read(bookInfoViewModelProvider).book;
        if (book == null || !mounted) return;
        final key = data is String ? data.trim() : '';
        if (key.isNotEmpty && book.origin.isNotEmpty && key != book.origin) {
          return;
        }
        unawaited(
          ref.read(bookInfoViewModelProvider.notifier).refreshBook(book),
        );
      },
    );

    _refreshTocSubscription = observeEvent(
      EventBus.refreshBookToc,
      (data) {
        final book = ref.read(bookInfoViewModelProvider).book;
        if (book == null || !mounted) return;
        final key = data is String ? data.trim() : '';
        if (key.isNotEmpty && book.origin.isNotEmpty && key != book.origin) {
          return;
        }
        unawaited(ref.read(bookInfoViewModelProvider.notifier).refreshToc());
      },
    );
  }

  @override
  void dispose() {
    _bookInfoSubscription?.close();
    _refreshBookInfoSubscription?.call();
    _refreshTocSubscription?.call();
    _introFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookInfoViewModelProvider);
    final notifier = ref.read(bookInfoViewModelProvider.notifier);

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
                  unawaited(
                    notifier.initData(
                      bookUrl: widget.bookUrl,
                      name: widget.name,
                      author: widget.author,
                    ),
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
        body: EmptyView(text: 'book_not_exist'.getString(context)),
      );
    }

    final blurWidget = AppConfig.instance.isEInkMode
        ? Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          )
        : BlurCoverView(
            key: _blurKey,
            url: book.getDisplayCover(),
            sourceOrigin: book.getCoverSourceOrigin(),
          );
    // 对应原项目 BookInfoActivity.kt:160-162
    // arcView.setBgColor(backgroundColor); llInfo.setBackgroundColor(backgroundColor)
    //
    // 必须取**当前主题**的背景色：原项目 ThemeConfig.backgroundColor 会随日夜切换，
    // 直接读 colorBackground 只会拿到日间值 —— 夜间模式下就变成
    // 「浅色信息面板 + 白色文字」，文字与背景融为一体看不见。
    final backgroundColor = Color(AppConfig.instance.curBackgroundColor);
    final bottomBackground = Color(AppConfig.instance.curBottomBackgroundColor);
    final accentColor = Color(ThemeConfig.getAccentColor());
    final onAccentColor = ColorUtils.getSecondaryTextColor(
      ColorUtils.isColorLight(accentColor),
    );
    // 对应原项目: tv_text_summary tint 用于信息行图标色
    // 原项目在 values/values-night 各定义一份，Flutter 端直接取主题语义色即可，
    // 无需再手写 isDark 分支（原先浅色用近黑 0xDE000000、深色用纯白，
    // 绕过 Theme 导致与系统主题不一致）。
    final colorScheme = Theme.of(context).colorScheme;
    final summaryColor = colorScheme.onSurfaceVariant;
    // 对应原项目: primaryText/secondaryText 用于书名/简介
    final primaryTextColor = colorScheme.onSurface;
    // 对应原项目: tvShelf 文字色 = getPrimaryTextColor(isColorLight(bottomBackground))
    final shelfTextColor = ColorUtils.getPrimaryTextColor(
      ColorUtils.isColorLight(bottomBackground),
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 顶部加载进度提示（对应上游 2026/07/22：网络加载书籍信息或目录时显示）
          if (state.isLoading || state.isTocLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
              ),
            ),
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
              onRefresh: () => ref
                  .read(bookInfoViewModelProvider.notifier)
                  .refreshBook(book),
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
                      // 书源自定义按钮（对应上游 menu_custom_btn，仅 customButton 为 true 时显示）
                      if (state.bookSource?.customButton == true)
                        IconButton(
                          icon: const Icon(Icons.extension),
                          tooltip: 'custom_button'.getString(context),
                          onPressed: () => unawaited(
                            _handleMenuAction('custom_button', book),
                          ),
                        ),
                      // 分享按钮（对应原项目 menu_share_it）
                      IconButton(
                        icon: const Icon(Icons.share),
                        onPressed: () => unawaited(_shareBook(book)),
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
                              child: Text(
                                'upload_to_remote'.getString(context),
                              ),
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
                          // 生成目录更新任务（对应上游 menu_create_book_update_task：
                          // 仅在书架内、有书源、非本地、可更新时显示）
                          if (state.inBookshelf &&
                              state.bookSource != null &&
                              !book.isLocal &&
                              book.canUpdate)
                            PopupMenuItem(
                              value: 'auto_task_refresh',
                              child: Text(
                                'auto_task_refresh'.getString(context),
                              ),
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
                              child: MouseDragScroll(
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: GestureDetector(
                                    // 点击/长按书名：书源可接管，否则按书名搜索
                                    onTap: () => unawaited(
                                      _searchAfterSource(
                                        SourceCallBack.clickBookName,
                                        book,
                                        book.name,
                                      ),
                                    ),
                                    onLongPress: () => unawaited(
                                      _searchAfterSource(
                                        SourceCallBack.longClickBookName,
                                        book,
                                        book.name,
                                      ),
                                    ),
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
                          ),
                          // kind 标签（对应原项目 lb_kind LabelsBar，居中）
                          // 上游 2026/07/14：书籍详情页标签支持自动换行和逐行居中
                          // （LabelsBar 内部即 Wrap，多行时逐行居中；搜索/发现列表仍单行）
                          // 调用 upKinds(book) 获取 kindList（字数+类型，本地书籍含文件大小）
                          if (state.kinds.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                              child: Center(
                                child: LabelsBar(
                                  labels: state.kinds,
                                  // 点击标签搜索；长按只交给书源（上游无默认动作）
                                  onLabelTap: (kind) => unawaited(
                                    _searchAfterSource(
                                      SourceCallBack.clickBookLabel,
                                      book,
                                      kind,
                                    ),
                                  ),
                                  onLabelLongPress: (kind) => unawaited(
                                    _handledBySource(
                                      SourceCallBack.longClickBookLabel,
                                      book,
                                      result: kind,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          // 信息行列表（对应原项目 LinearLayout padding 8/8/8）
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              children: [
                                // 作者行（对应原项目 tv_author，点击/长按触发书源回调或按作者搜索）
                                GestureDetector(
                                  onTap: () => unawaited(
                                    _searchAfterSource(
                                      SourceCallBack.clickAuthor,
                                      book,
                                      book.author,
                                    ),
                                  ),
                                  onLongPress: () => unawaited(
                                    _searchAfterSource(
                                      SourceCallBack.longClickAuthor,
                                      book,
                                      book.author,
                                    ),
                                  ),
                                  child: _buildInfoRow(
                                    I18nFmt.authorShow(book.author,),
                                    Icons.person_outline,
                                    summaryColor,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                // 书源名称 + 换源按钮（对应原项目 tvOrigin + tvChangeSource）
                                // 原项目 origin_show = "来源：%s"，图标 ic_web_outline
                                InkWell(
                                  onTap: () =>
                                      _editSource(book, state.bookSource),
                                  child: _buildInfoRowWithAction(
                                    I18nFmt.originShow(book.originName,),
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
                                  I18nFmt.lastedShow(book.latestChapterTitle ?? '',),
                                  Icons.bookmark,
                                  summaryColor,
                                ),
                                const SizedBox(height: 3),
                                // 分组 + 换组按钮（对应原项目 tvGroup + tvChangeGroup，图标 ic_groups）
                                _buildInfoRowWithAction(
                                  I18nFmt.groupS(_getGroupLabel(state),),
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
                                    // 上游 2026/07/31：目录信息支持显示阅读进度 (x/y)
                                    I18nFmt.tocS(state.isTocLoading
                                          ? 'loading'.getString(context)
                                          : state.chapterList.isEmpty
                                          ? 'error_load_toc'.getString(context)
                                          : _tocDisplayText(book, state),),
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
                          // 上游 2026/07/22：长文本简介支持折叠和展开，默认展开
                          // 上游 2026/08/01：简介支持 Web/Markdown 渲染
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // 简介内容：检测 Markdown/HTML 并相应渲染
                                _buildIntroContent(book, context),
                                if (_introCollapsible)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: () {
                                        setState(() {
                                          _introExpanded = !_introExpanded;
                                        });
                                      },
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        minimumSize: const Size(0, 32),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        _introExpanded
                                            ? 'collapse'.getString(context)
                                            : 'expand'.getString(context),
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: accentColor,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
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
                  // 封面
                  child: GestureDetector(
                    onTap: () => _changeCover(book),
                    onLongPress: () {
                      // 长按封面查看大图（对应原项目 ivCover.setOnLongClickListener → PhotoDialog）
                      final coverUrl = book.getDisplayCover();
                      if (coverUrl != null && coverUrl.isNotEmpty) {
                        _showCoverPreviewImpl(
                          context,
                          coverUrl,
                          book.origin,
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
                          sourceOrigin: book.getCoverSourceOrigin(),
                          // 显式指定封面尺寸 110x154（对应原项目 iv_cover 110x160dp +
                          // CoverImageView.onMeasure 强制 height=width*7/5=154dp）
                          width: 110,
                          height: 154,
                          radius: 5,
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

  /// 目录行显示文本（对应上游 2026/07/31：目录信息显示阅读进度）
  ///
  /// 格式：`当前章节标题 (x/y)`；无标题时仅显示进度。
  String _tocDisplayText(Book book, BookInfoState state) {
    final total = state.chapterList.length;
    final title = book.durChapterTitle ?? '';
    if (total <= 0) return title;
    final index = book.durChapterIndex + 1;
    final progress = '($index/$total)';
    return title.isEmpty ? progress : '$title $progress';
  }

  /// 构建简介内容（对应上游 2026/08/01：简介 Web/Markdown 渲染）
  ///
  /// 三种前缀由书源决定渲染方式（对应上游 BookInfoActivity.showBookIntro）：
  /// - `<md>` → Markdown 渲染
  /// - `<usehtml>` → HTML 富文本渲染（自建 DOM→Widget）
  /// - `<useweb>` → WebView 渲染（这里用入口卡片打开全屏页，避免内联 WebView
  ///   在可滚动详情页里的高度/手势冲突）
  /// 无前缀时按 Markdown 语法猜测，否则纯文本。
  Widget _buildIntroContent(Book book, BuildContext context) {
    final rawIntro = book.getDisplayIntro() ?? '';
    if (rawIntro.isEmpty) return const SizedBox.shrink();

    final intro = BookIntro.parse(rawIntro);
    late final Widget content;
    switch (intro.kind) {
      case BookIntroKind.markdown:
        content = _clampCollapsed(
          _buildMarkdownIntro(intro.content, book, context),
        );
        return _IntroOverflowProbe(
          text: intro.content,
          isPlain: false,
          onChanged: (value) {
            if (mounted && _introHasOverflow != value) {
              setState(() => _introHasOverflow = value);
            }
          },
          child: content,
        );
      case BookIntroKind.html:
        content = _clampCollapsed(
          HtmlView(
            data: intro.content,
            baseUrl: book.bookUrl,
            textColor: Theme.of(context).colorScheme.onSurfaceVariant,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.6,
            ),
            onTapLink: (href) => _handleIntroLink(href, book),
            onLongPressImage: (url) =>
                _showCoverPreviewImpl(context, url, book.origin),
          ),
        );
        return _IntroOverflowProbe(
          text: intro.content,
          isPlain: false,
          onChanged: (value) {
            if (mounted && _introHasOverflow != value) {
              setState(() => _introHasOverflow = value);
            }
          },
          child: content,
        );
      case BookIntroKind.web:
        return _buildWebIntroCard(book, intro.content, context);
      case BookIntroKind.plain:
        break;
    }

    // 无前缀：内容含 Markdown 语法时按 Markdown 渲染
    final hasMarkdown = RegExp(
      r'^(#{1,6}\s|```|> |\- |\* |\d+\. |\[.*\]\(.*|!\[.*\]\(.*|__|\*\*|\*)',
      multiLine: true,
    ).hasMatch(rawIntro);

    if (hasMarkdown) {
      content = _clampCollapsed(_buildMarkdownIntro(rawIntro, book, context));
      return _IntroOverflowProbe(
        text: rawIntro,
        isPlain: false,
        onChanged: (value) {
          if (mounted && _introHasOverflow != value) {
            setState(() => _introHasOverflow = value);
          }
        },
        child: content,
      );
    }

    // 非 Markdown 内容，使用可选择文本；段落首行缩进对齐上游 introIndentRanges
    final indented = rawIntro.replaceAllMapped(
      RegExp(r'^(\S)', multiLine: true),
      (match) => '\u00A0\u00A0${match.group(1)}',
    );
    content = SelectableText(
      indented,
      focusNode: _introFocusNode,
      maxLines: _introExpanded ? null : 3,
      // 对应原项目 binding.tvIntro.hasSelection()
      // 用于 dispatchTouchEvent 中判断是否有选中文本
      onSelectionChanged: (selection, cause) {
        _introHasSelection = !selection.isCollapsed;
      },
      style: TextStyle(
        fontSize: 14,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        height: 1.6,
      ),
    );
    return _IntroOverflowProbe(
      text: rawIntro,
      isPlain: true,
      onChanged: (value) {
        if (mounted && _introHasOverflow != value) {
          setState(() => _introHasOverflow = value);
        }
      },
      child: content,
    );
  }

  /// 折叠裁剪：未展开时限制最大高度，避免 Markdown/HTML 内容吃掉整屏
  Widget _clampCollapsed(Widget child) {
    if (_introExpanded) return child;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 120),
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: double.infinity,
          child: child,
        ),
      ),
    );
  }

  /// `<usehtml>` 里的链接与上游自定义按钮统一分发。
  void _handleIntroLink(String href, Book book) {
    if (href.startsWith('legado-button:')) {
      unawaited(_runIntroButton(href, book));
      return;
    }
    // javascript: 在 <usehtml> 的 Spannable 渲染里不可执行，忽略即可；
    // 需要执行脚本的书源应写 <button>@onclick: 或 <useweb>。
    if (href.toLowerCase().startsWith('javascript:')) return;
    final absolute = NetworkUtils.getAbsoluteURL(book.bookUrl, href);
    unawaited(launchUrl(Uri.parse(absolute)));
  }

  /// 执行 `<button>名称@onclick:JS</button>` 里的书源 JS。
  Future<void> _runIntroButton(String href, Book book) async {
    try {
      final payload = href.substring('legado-button:'.length);
      final separator = payload.indexOf('|');
      if (separator < 0) return;
      final click = Uri.decodeComponent(payload.substring(separator + 1));
      if (click.isEmpty) return;
      final source = ref.read(bookInfoViewModelProvider).bookSource;
      if (source == null) return;
      source.evalJS(
        click,
        bindingsConfig: (engine) {
          engine.evaluate('var result = null;');
          engine.evaluate('var book = ${jsonEncode(book.toJson())};');
        },
      );
    } catch (e) {
      if (mounted) {
        AppToast.showMessage('${AppI18n.t('load_failed')}: $e');
      }
    }
  }

  /// `<useweb>` 简介：入口卡片 + 打开全屏 WebView
  ///
  /// 内联 WebView 在可滚动页面里无法自适应高度且会抢滚动手势，
  /// 这里按上游"用网页渲染"的意图提供等价入口。
  Widget _buildWebIntroCard(Book book, String html, BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => unawaited(
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BookIntroWebPage(
                html: html,
                title: book.name,
                baseUrl: book.bookUrl,
                sourceKey: book.origin,
              ),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.public, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppI18n.t('book_intro_web_hint'),
                  style: TextStyle(
                    fontSize: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Markdown 渲染（简介统一版式）
  Widget _buildMarkdownIntro(String data, Book book, BuildContext context) {
    return MarkdownBody(
      data: data,
      styleSheet: MarkdownStyleSheet(
        p: TextStyle(
          fontSize: 14,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          height: 1.6,
        ),
        h1: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        h2: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        h3: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        code: TextStyle(
          fontSize: 13,
          fontFamily: 'monospace',
          backgroundColor: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest,
        ),
        blockquote: TextStyle(
          fontSize: 14,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      ),
      onTapLink: (text, href, title) {
        if (href != null) _handleIntroLink(href, book);
      },
      selectable: true,
    );
  }

  /// 处理菜单操作（对应原项目 onCompatOptionsItemSelected）
  /// 点击作者/书名/标签：书源未接管时按关键字搜索
  /// （对应上游 SourceCallBack.callBackBtn 的 noCall → SearchActivity.start）
  Future<void> _searchAfterSource(
    String event,
    Book book,
    String keyword,
  ) async {
    if (await _handledBySource(event, book, result: keyword)) return;
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SearchScreen(query: keyword)),
    );
  }

  /// 书源是否已经接管该点击动作（返回 true 时调用方跳过默认行为）
  Future<bool> _handledBySource(
    String event,
    Book book, {
    String? result,
  }) async {
    final outcome = await SourceCallBack.callBackBtn(
      event: event,
      source: ref.read(bookInfoViewModelProvider).bookSource,
      book: book,
      result: result,
    );
    return outcome.skipsDefaultAction;
  }

  Future<void> _handleMenuAction(String action, Book book) async {
    final notifier = ref.read(bookInfoViewModelProvider.notifier);
    switch (action) {
      case 'upload':
        // 对应原项目 confirmAndUploadBook：只有远端已存在同名文件才确认覆盖。
        final webDav = AppWebDav().defaultBookWebDav;
        var remoteExists = false;
        if (webDav != null) {
          final remoteBooks = await webDav.getRemoteBookList(webDav.rootBookUrl);
          final fileName = book.isArchive ? book.archiveName : book.originName;
          remoteExists = findExactRemoteBook(remoteBooks, fileName) != null;
        }
        if (remoteExists) {
          if (!mounted) break;
          final confirmed = await _confirmUploadImpl(context);
          if (confirmed != true) break;
        }
        unawaited(_uploadBook(book));
        break;
      case 'refresh':
        unawaited(notifier.refreshBook(book));
        break;
      case 'login':
        final bookSource = ref.read(bookInfoViewModelProvider).bookSource;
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
        unawaited(notifier.topBook());
        AppToast.showMessage('set_to_topped'.getString(context));
        break;
      case 'set_source_variable':
        _setSourceVariable();
        break;
      case 'set_book_variable':
        _setBookVariable(book);
        break;
      case 'copy_book_url':
        if (await _handledBySource(
          SourceCallBack.clickCopyBookUrl,
          book,
          result: book.bookUrl,
        )) {
          break;
        }
        if (!mounted) break;
        unawaited(Clipboard.setData(ClipboardData(text: book.bookUrl)));
        AppToast.showMessage('book_url_copied'.getString(context));
        break;
      case 'copy_toc_url':
        if (await _handledBySource(
          SourceCallBack.clickCopyTocUrl,
          book,
          result: book.tocUrl,
        )) {
          break;
        }
        if (!mounted) break;
        unawaited(Clipboard.setData(ClipboardData(text: book.tocUrl)));
        AppToast.showMessage('toc_url_copied'.getString(context));
        break;
      case 'custom_button':
        // 上游把该菜单项只用于触发回调，没有默认动作
        await _handledBySource(SourceCallBack.clickCustomButton, book);
        break;
      case 'can_update':
        book.canUpdate = !book.canUpdate;
        if (ref.read(bookInfoViewModelProvider).inBookshelf) {
          if (!book.canUpdate) {
            book.removeType([BookType.updateError]);
          }
          unawaited(notifier.saveBook(book));
        }
        setState(() {});
        break;
      case 'split_long_chapter':
        // 对应原项目 menu_split_long_chapter Line 253-260
        final newSplit = !book.getSplitLongChapter();
        book.setSplitLongChapter(newSplit);
        unawaited(notifier.loadBookInfo(book, canReName: false));
        if (!newSplit) {
          AppToast.showMessage('close_split_long_chapter_tip'.getString(context));
        }
        setState(() {});
        break;
      case 'clear_cache':
        if (await _handledBySource(SourceCallBack.clickClearCache, book)) {
          break;
        }
        if (!mounted) break;
        unawaited(notifier.clearCache());
        AppToast.showMessage('cache_cleared'.getString(context));
        break;
      case 'auto_task_refresh':
        // 生成单书目录更新任务（对应上游 menu_auto_task_refresh）
        await _generateAutoTask(book);
        break;
      case 'delete_alert':
        // 对应原项目 menu_delete_alert Line 268
        LocalConfig.bookInfoDeleteAlert = !LocalConfig.bookInfoDeleteAlert;
        setState(() {});
        break;
      case 'log':
        // 对应原项目 menu_log Line 257
        _showAppLogImpl(context);
        break;
    }
  }

  /// 打开单书目录更新任务（对应上游 BookInfoActivity.openBookUpdateTask）
  ///
  /// 上游：已有任务直接跳 AutoTaskEditActivity；否则弹 ImportAutoTaskDialog
  /// 让用户确认预填任务。本端用 AutoTaskEditPage 同时覆盖两种场景——
  /// 传入预填 task 走新建（用户点保存才入库），已有任务则编辑。
  Future<void> _generateAutoTask(Book book) async {
    final existing = await appDb.autoTaskDao.all;
    final found = AutoTask.findBookUpdateTask(existing, book);
    final task =
        found ??
        AutoTask.buildBookUpdateTask(
          book,
          book.name.isEmpty ? book.bookUrl : book.name,
        );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AutoTaskEditPage(task: task),
      ),
    );
  }

  /// 上传书籍到WebDav（对应原项目 BookInfoActivity.upLoadBook）
  Future<void> _uploadBook(Book book) async {
    // 显示加载对话框
    unawaited(_showUploadingDialogImpl(context));

    try {
      final bookWebDav = AppWebDav().defaultBookWebDav;
      if (bookWebDav == null) {
        if (!mounted) return;
        Navigator.of(context).pop(); // 关闭加载对话框
        AppToast.showMessage(AppI18n.t('webdav_not_configured'));
        return;
      }
      await bookWebDav.upload(book);
      book.lastCheckTime = DateTime.now().millisecondsSinceEpoch;
      await ref.read(bookInfoViewModelProvider.notifier).saveBook(book);
      if (!mounted) return;
      Navigator.of(context).pop(); // 关闭加载对话框
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('upload_book_success'))));
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(); // 关闭加载对话框
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  /// 换封面（对应原项目 ivCover.setOnClickListener Line 423-428 + coverChangeTo Line 735-743）
  void _changeCover(Book book) =>
      _showChangeCoverDialogImpl(context: context, book: book, state: this);

  /// 分享书籍（对应原项目 menu_share_it）
  ///
  /// 原项目逻辑:
  ///   val bookJson = GSON.toJson(it)
  ///   val shareStr = "${it.bookUrl}#$bookJson"
  ///   shareWithQr(shareStr, it.name)
  /// shareWithQr 同时分享文本和由 shareStr 生成的二维码图片
  Future<void> _shareBook(Book book) async {
    final bookJson = jsonEncode(book.toJson());
    final shareStr = '${book.bookUrl}#$bookJson';
    // 书源事件监听：脚本返回真值时由书源接管分享，不再弹默认二维码
    // （对应上游 BookInfoActivity CLICK_SHARE_BOOK 的 noCall 语义）
    final source = ref.read(bookInfoViewModelProvider).bookSource;
    final outcome = await SourceCallBack.callBackBtn(
      event: SourceCallBack.clickShareBook,
      source: source,
      book: book,
      result: shareStr,
    );
    if (outcome.skipsDefaultAction || !mounted) return;
    _showShareQrDialog(shareStr, book.name);
  }

  /// 显示分享二维码对话框（对应原项目 ContextExtensions.shareWithQr）
  void _showShareQrDialog(String data, String title) => _showShareQrDialogImpl(
    context: context,
    data: data,
    title: title,
    state: this,
  );

  /// 设置源变量（对应原项目 menu_set_source_variable）
  void _setSourceVariable() =>
      _showSourceVariableDialogImpl(context: context, state: this);

  /// 设置书籍变量（对应原项目 menu_set_book_variable）
  void _setBookVariable(Book book) =>
      _setBookVariableDialogImpl(context: context, state: this, book: book);

  /// 加入/移出书架（对应原项目 BookInfoActivity.kt:448-462 tvShelf.setOnClickListener）
  ///
  /// 原项目逻辑：
  /// - 在书架时: deleteBook()
  /// - 不在书架 + isWebFile: showWebFileDownloadAlert()（无回调，仅下载导入）
  /// - 不在书架 + 非 WebFile: addToBookshelf { upTvBookshelf() }
  Future<void> _toggleBookshelf(Book book, bool inBookshelf) async {
    if (inBookshelf) {
      // 移出书架
      unawaited(_confirmDelete(book));
    } else if (book.isWebFile) {
      // WebFile 类型：弹出下载选择弹窗（对应原项目 if (book.isWebFile) { showWebFileDownloadAlert() }）
      _showWebFileDownloadAlert();
    } else {
      // 加入书架
      await ref.read(bookInfoViewModelProvider.notifier).addToBookshelf();
      if (mounted) {
        AppToast.showMessage(AppI18n.t('added_to_bookshelf'));
      }
    }
  }

  /// WebFile 下载选择弹窗（对应原项目 showWebFileDownloadAlert Line 626-671）
  void _showWebFileDownloadAlert({void Function(Book)? onClick}) =>
      _showWebFileDownloadAlertImpl(
        context: context,
        state: this,
        onClick: onClick,
      );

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
          .read(bookInfoViewModelProvider.notifier)
          .importOrDownloadWebFile<Book>(
            webFile,
            success: (book) {
              onClick?.call(book);
            },
          );
    } else if (webFile.isSupportDecompress) {
      // 压缩文件：先下载再解压选择（对应原项目 importOrDownloadWebFile<Uri>(webFile) { ... }）
      await ref
          .read(bookInfoViewModelProvider.notifier)
          .importOrDownloadWebFile<String>(
            webFile,
            success: (archivePath) async {
              // 获取压缩包内文件名列表（对应原项目 viewModel.getArchiveFilesName(uri) { fileNames -> ... }）
              final fileNames = await ref
                  .read(bookInfoViewModelProvider.notifier)
                  .getArchiveFilesName(archivePath);
              if (!mounted) return;
              if (fileNames.length == 1) {
                // 仅一个条目：直接导入（对应原项目 viewModel.importArchiveBook(uri, fileNames[0]) { onClick?.invoke(it) }）
                await ref
                    .read(bookInfoViewModelProvider.notifier)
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
      // 不支持的文件类型（对应原项目 alert(title=draw, message=file_not_supported) ...）
      await _showUnsupportedFileDialogImpl(context, webFile, this);
    }
  }

  /// 解压后选择书籍弹窗（对应原项目 showDecompressFileImportAlert Line 673-690）
  void _showDecompressFileImportAlert(
    String archiveFilePath,
    List<String> fileNames,
    void Function(Book)? onSuccess,
  ) => _showDecompressFileImportAlertImpl(
    context: context,
    state: this,
    archiveFilePath: archiveFilePath,
    fileNames: fileNames,
    onSuccess: onSuccess,
  );

  /// 分组选择（对应原项目 tvChangeGroup.setOnClickListener）
  Future<void> _changeGroup(Book book) async {
    final result = await _showGroupSelectDialogImpl(context, book);

    if (result != null && mounted) {
      book.group = result;

      // 如果不在书架且 groupId > 0，自动加入书架（对应原项目 BookInfoActivity 分组选择后自动加入书架逻辑）
      if (!ref.read(bookInfoViewModelProvider).inBookshelf && result > 0) {
        await ref.read(bookInfoViewModelProvider.notifier).addToBookshelf();
        if (!mounted) return;
        // 加入书架后再设置分组
        book.group = result;
        await ref.read(bookInfoViewModelProvider.notifier).saveBook(book);
        if (!mounted) return;
        // 重新加载分组名称
        await ref.read(bookInfoViewModelProvider.notifier).loadGroup(result);
        if (!mounted) return;
        AppToast.showMessage(AppI18n.t('added_to_bookshelf_with_group'));
        setState(() {});
      } else {
        await ref.read(bookInfoViewModelProvider.notifier).saveBook(book);
        // 重新加载分组名称
        await ref.read(bookInfoViewModelProvider.notifier).loadGroup(result);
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
      AppToast.showMessage('source_not_exists'.getString(context));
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

  Future<void> _confirmDelete(Book book) =>
      _confirmDeleteImpl(context: context, book: book, state: this);

  void _changeSource(Book book) =>
      _showChangeSourceDialogImpl(context: context, book: book);

  /// 查看目录（对应原项目 BookInfoActivity.kt:480-496 tvTocView.setOnClickListener）
  ///
  /// 原项目逻辑：
  /// 1. 空检查: chapterListData 为空时 toast 提示并 return
  /// 2. 不在书架时: saveBook + saveChapterList 后 openChapterList
  /// 3. 在书架时: 直接 openChapterList
  /// 4. 目录页返回结果 null（取消）且不在书架时: delBook 清理
  Future<void> _viewToc() async {
    final state = ref.read(bookInfoViewModelProvider);
    final book = state.book;
    if (book == null) return;

    // 1. 空检查（对应原项目 if (viewModel.chapterListData.value.isNullOrEmpty())）
    if (state.chapterList.isEmpty) {
      AppToast.showMessage('chapter_list_empty'.getString(context));
      return;
    }

    // 2. 不在书架时先保存（对应原项目 if (!viewModel.inBookshelf) { saveBook + saveChapterList }）
    if (!state.inBookshelf) {
      await ref.read(bookInfoViewModelProvider.notifier).saveBook(book);
      await ref.read(bookInfoViewModelProvider.notifier).saveChapterList();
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
    } else if (!ref.read(bookInfoViewModelProvider).inBookshelf) {
      // 取消选择且不在书架时，删除书籍清理（对应原项目 if (!viewModel.inBookshelf) { viewModel.delBook() }）
      await ref.read(bookInfoViewModelProvider.notifier).deleteBook();
    }
  }

  /// 跳转到指定章节阅读（对应原项目目录选择后跳转阅读）
  ///
  /// 对齐原项目 BookInfoActivity.tocActivityResult 回调:
  /// - 选择章节后 update(book) 更新进度, 然后 startReadActivity(book)
  /// - readBookResult 回调中调用 viewModel.upBook(intent) 刷新书籍, 并在 RESULT_OK 时
  ///   设置 inBookshelf = true (阅读后书籍已保存到书架)
  Future<void> _openReaderAtChapter(int chapterIndex, int chapterPos) async {
    final state = ref.read(bookInfoViewModelProvider);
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
      await ref.read(bookInfoViewModelProvider.notifier).saveBook(book);
    } else {
      // 不在书架：按「临时书籍」落库（对齐上游 readBook 的
      // addType(notShelf) → saveBook → saveChapterList）。
      // 此前这里直接打开阅读器，阅读过程中的保存会把这本书以
      // 「在书架」的形态写进 books 表，于是没加入书架也会出现在书架里。
      book.addType([BookType.notShelf]);
      await ref.read(bookInfoViewModelProvider.notifier).saveBook(book);
      if (state.chapterList.isNotEmpty) {
        await appDb.bookChapterDao.insertChapter(
          chaptersList: state.chapterList,
        );
      }
    }

    if (mounted) {
      await openReadBook(context, book: book, inBookshelf: state.inBookshelf);
      // 阅读返回后刷新书籍信息（对应原项目 readBookResult 回调中 viewModel.upBook(intent)）
      // 注意: 从目录进入阅读时, _viewToc 已调用 saveBook 保存书籍到数据库,
      // 阅读返回后需要调用 upBook 刷新 inBookshelf 状态, 否则按钮仍显示"加入书架"
      // 但书籍已在书架中, 导致状态不一致
      if (mounted) {
        await ref
            .read(bookInfoViewModelProvider.notifier)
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
  Future<void> _openReader() async {
    final state = ref.read(bookInfoViewModelProvider);
    final book = state.book;
    if (book == null) return;

    // WebFile 类型书籍：弹出下载选择弹窗（对应原项目 if (book.isWebFile) { showWebFileDownloadAlert { readBook(it) } }）
    if (book.isWebFile) {
      _showWebFileDownloadAlert(
        onClick: (importedBook) async {
          if (!mounted) return;
          await openReadBook(context, book: importedBook);
        },
      );
      return;
    }

    // 如果不在书架，先保存再跳转（对应原项目 readBook 函数）
    if (!state.inBookshelf) {
      // 添加 notShelf 标记（对应原项目 Book.addType(BookType.notShelf)）
      book.addType([BookType.notShelf]);
      // 保存书籍和章节列表
      await ref.read(bookInfoViewModelProvider.notifier).saveBook(book);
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
            .read(bookInfoViewModelProvider.notifier)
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
    final book = ref.read(bookInfoViewModelProvider).book;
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
      await ref.read(bookInfoViewModelProvider.notifier).upEditBook();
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
    final source = ref.read(bookInfoViewModelProvider).bookSource;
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
    if (ref.read(bookInfoViewModelProvider).inBookshelf) {
      unawaited(ref.read(bookInfoViewModelProvider.notifier).saveBook(book));
    }
  }
}

class _IntroOverflowProbe extends StatefulWidget {
  const _IntroOverflowProbe({
    required this.text,
    required this.isPlain,
    required this.onChanged,
    required this.child,
  });

  final String text;
  final bool isPlain;
  final ValueChanged<bool> onChanged;
  final Widget child;

  @override
  State<_IntroOverflowProbe> createState() => _IntroOverflowProbeState();
}

class _IntroOverflowProbeState extends State<_IntroOverflowProbe> {
  bool? _last;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final overflow = _estimate(context, constraints.maxWidth);
        if (_last != overflow) {
          _last = overflow;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onChanged(overflow);
          });
        }
        return widget.child;
      },
    );
  }

  bool _estimate(BuildContext context, double maxWidth) {
    if (!widget.isPlain) return widget.text.length > 100;
    if (!maxWidth.isFinite || maxWidth <= 0) return false;
    final style = DefaultTextStyle.of(context).style.copyWith(
      fontSize: 14,
      height: 1.6,
    );
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      maxLines: 3,
      textDirection: Directionality.of(context),
    )..layout(maxWidth: maxWidth);
    return painter.didExceedMaxLines;
  }
}
