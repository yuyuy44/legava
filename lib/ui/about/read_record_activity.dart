/// 阅读记录页面 - 对应原项目 ReadRecordActivity
///
/// 功能：
/// - 显示所有书籍的阅读记录（阅读时长、最后阅读时间）
/// - 支持排序（按名称、阅读时长、阅读时间）
/// - 支持搜索（AppBar 内嵌 SearchView，实时过滤）
/// - 支持启用/禁用阅读记录功能
/// - 支持单条删除记录（对应原项目滑动删除）
///
/// D1 阅读记录增强：
/// - 顶部统计：总时长 / 今日时长 / 已坚持天数
/// - 列表按天分组，条目展示封面、作者与最后阅读章节
/// - 卡片 / 列表布局切换、显示秒数开关
library;

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:legava/ui/widget/image/cover_image_view.dart';

import 'read_record_cover.dart';

import 'package:legava/ui/widget/popup_action.dart'; // AccentCheckedPopupMenuItem
import 'package:legava/utils/app_i18n.dart';

import '../../data/app_database.dart';
import '../../data/entities/read_record_show.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/config/local_config.dart';
import '../../utils/string_extensions.dart';

/// 阅读记录页面
class ReadRecordActivity extends StatefulWidget {
  const ReadRecordActivity({super.key});

  @override
  State<ReadRecordActivity> createState() => _ReadRecordActivityState();
}

class _ReadRecordActivityState extends State<ReadRecordActivity> {
  List<ReadRecordShow> _records = [];
  bool _isLoading = true;
  // 排序模式：0-按名称, 1-按阅读时长, 2-按阅读时间
  // 对应原项目 sortMode get/set 使用 LocalConfig.putInt("readRecordSort", value)
  int _sortMode = LocalConfig.prefs.getInt('readRecordSort') ?? 0;
  String _searchKeyword = '';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// 统计快照（总时长 / 今日时长 / 已坚持天数）
  int _totalTime = 0;
  int _todayTime = 0;
  int _activeDays = 0;

  /// D1：是否显示秒数（时长超过 1 小时时省略秒）
  late bool _showSeconds = AppConfig.instance.readRecordShowSeconds;

  /// 时长是否按「天」显示（对应上游 readRecordUseDays，默认关）
  late bool _useDays = AppConfig.instance.readRecordUseDays;

  /// 统计区简单布局（对应上游 readRecordSimpleLayout，默认开）
  late bool _simpleLayout = AppConfig.instance.readRecordSimpleLayout;

  /// 增强卡片固定顶部（对应上游 readRecordFixedCard，默认开）
  late bool _fixedCard = AppConfig.instance.readRecordFixedCard;

  /// D1：是否使用卡片布局
  late bool _cardLayout = AppConfig.instance.readRecordCardLayout;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecords());
    unawaited(_loadStats());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 加载阅读记录（对应原项目 initData(searchKey)）
  /// 搜索时从数据库重新查询（对应原项目 appDb.readRecordDao.search(newText)）
  Future<void> _loadRecords() async {
    setState(() => _isLoading = true);

    try {
      List<ReadRecordShow> records;
      if (_searchKeyword.isNotEmpty) {
        // 对应原项目 initData(newText): appDb.readRecordDao.search(searchKey)
        records = await appDb.readRecordDao.search(_searchKeyword);
      } else {
        // 对应原项目 initData(): appDb.readRecordDao.search("")
        records = await appDb.readRecordDao.allShow;
      }

      setState(() {
        _records = _sortRecords(records);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('load_failed_arg', [e]))),
        );
      }
    }
  }

  /// 编辑展示元数据（对应上游 ReadRecordEditDialog）
  ///
  /// 只改展示名：`bookName` / `author` 是身份键，合并、累计时长、恢复匹配都靠
  /// 它们，改名会把同一条记录拆成两条。写入后由 DAO 记下编辑时间，
  /// 恢复备份时以较新的一侧为准。
  Future<void> _editRecordMetadata(ReadRecordShow record) async {
    final nameController = TextEditingController(text: record.shownBookName);
    final authorController = TextEditingController(text: record.shownAuthor);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('read_record'.getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'book_name'.getString(context),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: authorController,
              decoration: InputDecoration(
                labelText: 'author'.getString(context),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('no'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('yes'.getString(context)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await appDb.readRecordDao.updateDisplayMetadata(
      bookName: record.bookName,
      author: record.author,
      displayBookName: nameController.text.trim(),
      displayAuthor: authorController.text.trim(),
    );
    if (!mounted) return;
    await _loadRecords();
  }

  /// 加载顶部统计数据（D1）
  Future<void> _loadStats() async {
    try {
      final results = await Future.wait([
        appDb.readRecordDao.allTime,
        appDb.readRecordDao.todayTime,
        appDb.readRecordDao.activeDays,
      ]);
      if (!mounted) return;
      setState(() {
        _totalTime = results[0];
        _todayTime = results[1];
        _activeDays = results[2];
      });
    } catch (e) {
      AppI18n.tFormat('load_failed_arg', [e]);
    }
  }

  /// 排序记录
  List<ReadRecordShow> _sortRecords(List<ReadRecordShow> records) {
    switch (_sortMode) {
      case 1:
        // 按阅读时长降序
        return records..sort((a, b) => b.readTime.compareTo(a.readTime));
      case 2:
        // 按最后阅读时间降序
        return records..sort((a, b) => b.lastRead.compareTo(a.lastRead));
      default:
        // 按名称升序（中文拼音排序，对应原项目 Collator.getInstance(Locale.CHINA).compare）
        return records
          ..sort((a, b) => a.shownBookName.cnCompare(b.shownBookName));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 对应原项目 view_search.xml: 圆角半透明背景搜索栏
    final searchBgColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);
    // 搜索框在 AppBar 里，背景是 primaryColor，文字必须按 **primaryColor**
    // 亮度取色（appBarTheme.foregroundColor）；用 textTheme.bodyLarge
    // （按页面背景取色）会得到深色文字，压在深色 AppBar 上看不清。
    final searchTextColor =
        theme.appBarTheme.foregroundColor ?? theme.colorScheme.onPrimary;

    return Scaffold(
      appBar: AppBar(
        // 对应原项目 TitleBar: 标题 + 搜索栏嵌入（SearchView 始终可见）
        title: SizedBox(
          height: 30,
          // 对应原项目 bg_searchview: 圆角35dp半透明背景
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            decoration: InputDecoration(
              // 对应原项目 queryHint = "搜索"
              hintText: 'search'.getString(context),
              hintStyle: TextStyle(
                fontSize: 14,
                color: searchTextColor.withValues(alpha: 0.7),
              ),
              // 对应原项目 searchHintIcon = ic_search_hint
              prefixIcon: Icon(
                Icons.search,
                size: 16,
                color: searchTextColor.withValues(alpha: 0.8),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 28),
              suffixIcon: _searchController.text.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _searchKeyword = '';
                        unawaited(_loadRecords());
                      },
                      child: Icon(
                        Icons.clear,
                        size: 16,
                        color: searchTextColor.withValues(alpha: 0.8),
                      ),
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(minWidth: 28),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(),
              filled: true,
              fillColor: searchBgColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
            ),
            style: TextStyle(fontSize: 14, color: searchTextColor),
            textInputAction: TextInputAction.search,
            // 对应原项目 onQueryTextChange: 从数据库重新查询（对应原项目 initData(newText)）
            onChanged: (value) {
              _searchKeyword = value;
              unawaited(_loadRecords());
            },
            // 对应原项目 onQueryTextSubmit: 清除焦点
            onSubmitted: (value) {
              _searchFocusNode.unfocus();
            },
          ),
        ),
        actions: [
          // 排序按钮（对应原项目 menu_sort: ic_baseline_sort_24, showAsAction="always"）
          PopupMenuButton<int>(
            icon: const Icon(Icons.sort),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'sort'.getString(context),
            onSelected: (value) {
              // 对应原项目 sortMode = value + LocalConfig.putInt("readRecordSort", value)
              unawaited(LocalConfig.prefs.setInt('readRecordSort', value));
              setState(() {
                _sortMode = value;
              });
              unawaited(_loadRecords());
            },
            itemBuilder: (context) => [
              // 对应原项目 menu_group_sort: checkableBehavior="single"
              AccentCheckedPopupMenuItem<int>(
                value: 0,
                checked: _sortMode == 0,
                label: 'sort_by_name'.getString(context),
              ),
              AccentCheckedPopupMenuItem<int>(
                value: 1,
                checked: _sortMode == 1,
                label: 'reading_time_sort'.getString(context),
              ),
              AccentCheckedPopupMenuItem<int>(
                value: 2,
                checked: _sortMode == 2,
                label: 'last_read_time_sort'.getString(context),
              ),
            ],
          ),
          // 更多：启用阅读记录 / 显示秒数 / 布局切换（对应原项目 menu_enable_record）
          PopupMenuButton<int>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              switch (value) {
                case 0:
                  setState(() {
                    AppConfig.instance.enableReadRecord =
                        !AppConfig.instance.enableReadRecord;
                  });
                case 1:
                  setState(() {
                    _showSeconds = !_showSeconds;
                    AppConfig.instance.readRecordShowSeconds = _showSeconds;
                  });
                case 2:
                  setState(() {
                    _cardLayout = !_cardLayout;
                    AppConfig.instance.readRecordCardLayout = _cardLayout;
                  });
                case 3:
                  setState(() {
                    _useDays = !_useDays;
                    AppConfig.instance.readRecordUseDays = _useDays;
                  });
                case 4:
                  setState(() {
                    _simpleLayout = !_simpleLayout;
                    AppConfig.instance.readRecordSimpleLayout = _simpleLayout;
                  });
                case 5:
                  setState(() {
                    _fixedCard = !_fixedCard;
                    AppConfig.instance.readRecordFixedCard = _fixedCard;
                  });
              }
            },
            itemBuilder: (context) => [
              AccentCheckedPopupMenuItem<int>(
                value: 0,
                checked: AppConfig.instance.enableReadRecord,
                label: 'enable_record'.getString(context),
              ),
              AccentCheckedPopupMenuItem<int>(
                value: 1,
                checked: _showSeconds,
                label: 'read_record_show_seconds'.getString(context),
              ),
              AccentCheckedPopupMenuItem<int>(
                value: 2,
                checked: _cardLayout,
                label: 'read_record_card_layout'.getString(context),
              ),
              AccentCheckedPopupMenuItem<int>(
                value: 3,
                checked: _useDays,
                label: 'read_record_use_days'.getString(context),
              ),
              AccentCheckedPopupMenuItem<int>(
                value: 4,
                checked: _simpleLayout,
                label: 'read_record_simple_layout'.getString(context),
              ),
              AccentCheckedPopupMenuItem<int>(
                value: 5,
                checked: _fixedCard,
                label: 'read_record_fixed_card'.getString(context),
              ),
            ],
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          // 简单布局 → 一行紧凑数字；增强布局 → 带封面的卡片
          // 增强卡片在「固定卡片」关闭时并入列表头部，随列表一起滚动
          final enhanced = !_simpleLayout;
          final headerInList = enhanced && !_fixedCard;
          return Column(
            children: [
              if (!headerInList) _buildSummary(context, enhanced: enhanced),

              // 阅读记录列表
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _records.isEmpty
                    ? EmptyView(text: 'no_read_records'.getString(context))
                    : _buildRecordList(),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 统计区：简单布局是一行数字，增强布局是带封面的卡片
  ///
  /// 对应上游 compactSummary / enhancedSummary 两套统计区。
  Widget _buildSummary(BuildContext context, {required bool enhanced}) {
    if (!enhanced) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildStatCell(
                  'all_read_time'.getString(context),
                  _formatDuration(_totalTime),
                ),
                _buildStatCell(
                  'read_record_today'.getString(context),
                  _formatDuration(_todayTime),
                ),
                _buildStatCell(
                  'read_record_days'.getString(context),
                  '$_activeDays',
                ),
                TextButton(
                  onPressed: _clearAllRecords,
                  child: Text('clear'.getString(context)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 前三本书（按阅读时长降序）的封面
    final top = [..._records]..sort((a, b) => b.readTime.compareTo(a.readTime));
    final covers = top.take(3).toList();
    // 阅读记录统计卡片背景（日/夜各一张，对应上游 readRecordCover / Dark）
    final coverPath = readRecordCoverPath(
      isNight: AppConfig.instance.isNightTheme,
      dayPath: AppConfig.instance.readRecordCover,
      nightPath: AppConfig.instance.readRecordCoverDark,
    );
    final hasCover = coverPath.isNotEmpty && File(coverPath).existsSync();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            image: hasCover
                ? DecorationImage(
                    image: FileImage(File(coverPath)),
                    fit: BoxFit.cover,
                    // 压暗背景保证统计文字可读
                    colorFilter: ColorFilter.mode(
                      Colors.black.withValues(alpha: 0.35),
                      BlendMode.darken,
                    ),
                  )
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${_records.length}',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    // 单位与按钮之间用 Spacer 顶开；窗口很窄时单位可省略，
                    // 避免这一行 RenderFlex 溢出
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'read_record_books'.getString(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _clearAllRecords,
                      child: Text('clear'.getString(context)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${'all_read_time'.getString(context)} '
                  '${_formatDuration(_totalTime)}',
                  style: const TextStyle(fontSize: 13),
                ),
                if (covers.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final r in covers)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: CoverImageView(
                            imageUrl: r.coverUrl,
                            name: r.shownBookName,
                            author: r.shownAuthor,
                            width: 36,
                            height: 50,
                            radius: 4,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 统计卡片中的单个数据格
  Widget _buildStatCell(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  /// 记录列表：按天分组，卡片/列表两种布局（D1）
  Widget _buildRecordList() {
    final rows = _buildGroupedRows();
    // 增强卡片并入列表头部（对应上游 addHeaderView），随列表滚动
    final headerInList = !_simpleLayout && !_fixedCard;
    final extra = headerInList ? 1 : 0;
    return ListView.builder(
      itemCount: rows.length + extra,
      itemBuilder: (context, index) {
        if (headerInList && index == 0) {
          return _buildSummary(context, enhanced: true);
        }
        final row = rows[index - extra];
        if (row.record == null) {
          return _buildDayHeader(row.dayLabel!);
        }
        return _cardLayout
            ? _buildRecordCard(row.record!)
            : _buildRecordTile(row.record!);
      },
    );
  }

  /// 按「最后阅读日期」分组，组头插在每天第一条之前
  List<_RecordRow> _buildGroupedRows() {
    final rows = <_RecordRow>[];
    String? currentDay;
    for (final record in _records) {
      final day = _dayLabel(record.lastRead);
      if (day != currentDay) {
        rows.add(_RecordRow.header(day));
        currentDay = day;
      }
      rows.add(_RecordRow.item(record));
    }
    return rows;
  }

  /// 分组标题
  Widget _buildDayHeader(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  /// 列表布局条目（D1）
  Widget _buildRecordTile(ReadRecordShow record) {
    return Dismissible(
      key: Key('${record.bookName}#${record.author}'),
      direction: DismissDirection.endToStart,
      background: _buildDeleteBackground(),
      confirmDismiss: (direction) => _confirmDeleteRecord(record),
      onDismissed: (direction) => _deleteRecord(record),
      child: ListTile(
        leading: _buildCover(record, 40),
        title: Text(record.shownBookName),
        subtitle: Text(_buildSubtitle(record)),
        trailing: IconButton(
          icon: const Icon(Icons.close, size: 18),
          tooltip: 'delete_record'.getString(context),
          onPressed: () => _deleteRecordWithConfirm(record),
        ),
        onTap: () => _openBook(record),
        onLongPress: () => _editRecordMetadata(record),
      ),
    );
  }

  /// 卡片布局条目（D1）
  Widget _buildRecordCard(ReadRecordShow record) {
    return Dismissible(
      key: Key('card_${record.bookName}#${record.author}'),
      direction: DismissDirection.endToStart,
      background: _buildDeleteBackground(),
      confirmDismiss: (direction) => _confirmDeleteRecord(record),
      onDismissed: (direction) => _deleteRecord(record),
      child: Card(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openBook(record),
          onLongPress: () => _editRecordMetadata(record),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCover(record, 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.shownBookName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _buildSubtitle(record),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  tooltip: 'delete_record'.getString(context),
                  onPressed: () => _deleteRecordWithConfirm(record),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 滑动删除背景
  Widget _buildDeleteBackground() {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      color: Colors.red,
      child: const Icon(Icons.delete, color: Colors.white),
    );
  }

  /// 封面快照；无快照时退化为首字母占位
  Widget _buildCover(ReadRecordShow record, double size) {
    final url = record.coverUrl;
    if (url == null || url.isEmpty) {
      return SizedBox(
        width: size,
        height: size * 1.4,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Text(
              record.shownBookName.isEmpty ? '?' : record.shownBookName[0],
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ),
      );
    }
    return CoverImageView(
      imageUrl: url,
      name: record.shownBookName,
      author: record.shownAuthor,
      width: size,
      height: size * 1.4,
      radius: 4,
    );
  }

  /// 条目副标题：作者 + 最后章节 + 时长 + 最后阅读时间
  String _buildSubtitle(ReadRecordShow record) {
    final lines = <String>[];
    if (record.shownAuthor.isNotEmpty) {
      lines.add(record.shownAuthor);
    }
    if (record.hasSnapshot) {
      final chapter = record.lastChapterTitle;
      lines.add(
        chapter == null || chapter.isEmpty
            ? AppI18n.tFormat('read_record_chapter_index', [
                record.lastChapterIndex + 1,
              ])
            : chapter,
      );
    }
    lines.add(
      '${'reading_time_tag'.getString(context)} '
      '${_formatDuration(record.readTime)}',
    );
    lines.add(
      '${'last_read'.getString(context)}: ${_formatTime(record.lastRead)}',
    );
    return lines.join('\n');
  }

  /// 打开书籍（对齐原项目 Line 185-196）
  ///
  /// D1 快照：记录里的最后阅读章节/位置是该书最近一次阅读的位置，
  /// 点击记录应回到那里；书架里的书若进度落后（例如从备份恢复过），
  /// 以记录快照为准写回书籍，再进入阅读器。
  Future<void> _openBook(ReadRecordShow record) async {
    try {
      // 根据书名从数据库查找 Book
      final books = await appDb.bookDao.findByName([record.bookName]);
      // D1：同名不同作者分开匹配，避免跳到另一本书
      final matched = books.where((b) => b.author == record.author);
      final book = matched.isNotEmpty ? matched.first : books.firstOrNull;

      if (book == null) {
        // 找不到书籍，跳转到搜索页面
        if (mounted) {
          context.go('/search?keyword=${Uri.encodeComponent(record.bookName)}');
        }
      } else {
        // 应用记录快照（章节序号/位置），使阅读器回到记录里的位置
        if (record.hasSnapshot &&
            (book.durChapterIndex != record.lastChapterIndex ||
                book.durChapterPos != record.lastChapterPos)) {
          book.durChapterIndex = record.lastChapterIndex;
          book.durChapterPos = record.lastChapterPos;
          if (record.lastChapterTitle != null &&
              record.lastChapterTitle!.isNotEmpty) {
            book.durChapterTitle = record.lastChapterTitle;
          }
          await appDb.bookDao.updateBook(book: book);
        }
        // 找到书籍，跳转到阅读器
        if (mounted) {
          context.go('/reader/${Uri.encodeComponent(book.bookUrl)}');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('open_book_failed_arg', [e]))),
        );
      }
    }
  }

  /// 确认删除单条记录（Dismissible 滑动删除确认）
  // 对应原项目 ReadRecordActivity.sureDelAlert Line 206-215
  // alert(R.string.delete) { setMessage(getString(R.string.sure_del_any, item.bookName)) ... }
  Future<bool> _confirmDeleteRecord(ReadRecordShow record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('delete'.getString(context)),
        content: Text(AppI18n.tFormat('sure_del_any', [record.bookName])),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('no'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('yes'.getString(context)),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// 删除单条记录
  Future<void> _deleteRecord(ReadRecordShow record) async {
    try {
      await appDb.readRecordDao.deleteByKey(
        bookName: record.bookName,
        author: record.author,
      );
      if (mounted) {
        setState(() {
          _records.removeWhere(
            (r) => r.bookName == record.bookName && r.author == record.author,
          );
        });
        unawaited(_loadStats());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('read_record_deleted_format', [record.bookName]),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('delete_failed_arg', [e]))),
        );
      }
    }
  }

  /// 点击删除按钮删除单条记录（带确认对话框）
  Future<void> _deleteRecordWithConfirm(ReadRecordShow record) async {
    final confirmed = await _confirmDeleteRecord(record);
    if (confirmed) {
      await _deleteRecord(record);
    }
  }

  /// 格式化时长（对应原项目 formatDuring）
  ///
  /// [showSeconds] 为 false 且时长超过 1 小时时省略秒，避免长文本挤占列表。
  String _formatDuration(int seconds) {
    if (seconds <= 0) return AppI18n.t('duration_zero');

    // 按天显示（对应上游 readRecordUseDays）：关闭时小时不折算成天，
    // 30 小时显示「30小时」而不是「1天2小时」
    final totalHours = seconds ~/ 3600;
    final days = _useDays ? totalHours ~/ 24 : 0;
    final hours = _useDays ? totalHours % 24 : totalHours;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    final parts = <String>[];

    if (days > 0) {
      parts.add(AppI18n.tFormat('duration_days_format', [days]));
    }
    if (hours > 0) {
      parts.add(AppI18n.tFormat('duration_hours_format', [hours]));
    }
    if (minutes > 0) {
      parts.add(AppI18n.tFormat('duration_minutes_format', [minutes]));
    }
    if (secs > 0) {
      // D1：显示秒数关闭且时长已达小时级时省略秒；
      // 否则沿用原项目行为，始终显示秒。
      if (!_showSeconds && (days > 0 || hours > 0)) return parts.join();
      parts.add(AppI18n.tFormat('duration_seconds_format', [secs]));
    }

    return parts.join();
  }

  /// 格式化时间（仅显示日期，对应原项目 yyyy-MM-dd 格式）
  String _formatTime(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  /// 分组标题：今天 / 昨天 / yyyy-MM-dd
  String _dayLabel(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return AppI18n.t('read_record_today_label');
    if (diff == 1) return AppI18n.t('read_record_yesterday_label');
    return _formatTime(timestamp);
  }

  /// 清除全部阅读记录（对应原项目 ReadRecordActivity 清除按钮）
  Future<void> _clearAllRecords() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('clear_all_read_records'.getString(context)),
        content: Text('clear_all_read_records_confirm'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'clear'.getString(context),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await appDb.readRecordDao.clear();
        if (mounted) {
          setState(() {
            _records.clear();
            _totalTime = 0;
            _todayTime = 0;
            _activeDays = 0;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppI18n.t('read_records_cleared'))),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppI18n.tFormat('clear_failed_arg', [e]))),
          );
        }
      }
    }
  }
}

/// 列表行：dayLabel 非空表示分组标题，record 非空表示记录条目
class _RecordRow {
  const _RecordRow.header(this.dayLabel) : record = null;

  const _RecordRow.item(this.record) : dayLabel = null;

  final String? dayLabel;
  final ReadRecordShow? record;
}
