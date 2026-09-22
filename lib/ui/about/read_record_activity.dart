/// 阅读记录页面 - 对应原项目 ReadRecordActivity
///
/// 功能：
/// - 显示所有书籍的阅读记录（阅读时长、最后阅读时间）
/// - 支持排序（按名称、阅读时长、阅读时间）
/// - 支持搜索（AppBar 内嵌 SearchView，实时过滤）
/// - 支持启用/禁用阅读记录功能
/// - 支持单条删除记录（对应原项目滑动删除）
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:go_router/go_router.dart';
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

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecords());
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('load_failed_arg', [e]))),
        );
      }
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
        return records..sort((a, b) => a.bookName.cnCompare(b.bookName));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 对应原项目 view_search.xml: 圆角半透明背景搜索栏
    final searchBgColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);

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
              hintStyle: const TextStyle(fontSize: 14),
              // 对应原项目 searchHintIcon = ic_search_hint
              prefixIcon: const Icon(Icons.search, size: 16),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 28, minHeight: 0),
              suffixIcon: _searchController.text.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _searchKeyword = '';
                        unawaited(_loadRecords());
                      },
                      child: const Icon(Icons.clear, size: 16),
                    )
                  : null,
              suffixIconConstraints:
                  const BoxConstraints(minWidth: 28, minHeight: 0),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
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
            style: const TextStyle(fontSize: 14),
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
          // 启用阅读记录（对应原项目 menu_enable_record: checkable, showAsAction="never"）
          PopupMenuButton<int>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              if (value == 0) {
                setState(() {
                  AppConfig.instance.enableReadRecord =
                      !AppConfig.instance.enableReadRecord;
                });
              }
            },
            itemBuilder: (context) => [
              AccentCheckedPopupMenuItem<int>(
                value: 0,
                checked: AppConfig.instance.enableReadRecord,
                label: 'enable_record'.getString(context),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 总阅读时间
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FutureBuilder<int>(
                  future: appDb.readRecordDao.allTime,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const CircularProgressIndicator();
                    }
                    final totalTime = snapshot.data ?? 0;
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                'all_read_time'.getString(context),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _formatDuration(totalTime),
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _clearAllRecords,
                          child: Text('clear'.getString(context)),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),

          // 阅读记录列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _records.isEmpty
                ? Center(child: Text('no_read_records'.getString(context)))
                : ListView.builder(
                    itemCount: _records.length,
                    itemBuilder: (context, index) {
                      final record = _records[index];
                      return Dismissible(
                        key: Key(record.bookName),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: Colors.red,
                          child: const Icon(
                            Icons.delete,
                            color: Colors.white,
                          ),
                        ),
                        confirmDismiss: (direction) =>
                            _confirmDeleteRecord(record),
                        onDismissed: (direction) => _deleteRecord(record),
                        child: ListTile(
                          title: Text(record.bookName),
                          subtitle: Text(
                            '${'reading_time_tag'.getString(context)} '
                            '${_formatDuration(record.readTime)}\n'
                            '${'last_read'.getString(context)}: '
                            '${_formatTime(record.lastRead)}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            tooltip: 'delete_record'.getString(context),
                            onPressed: () =>
                                _deleteRecordWithConfirm(record),
                          ),
                          onTap: () => _openBook(record),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// 打开书籍（对齐原项目 Line 185-196）
  Future<void> _openBook(ReadRecordShow record) async {
    try {
      // 根据书名从数据库查找 Book
      final books = await appDb.bookDao.findByName([record.bookName]);
      final book = books.firstOrNull;

      if (book == null) {
        // 找不到书籍，跳转到搜索页面
        if (mounted) {
          context.go('/search?keyword=${Uri.encodeComponent(record.bookName)}');
        }
      } else {
        // 找到书籍，跳转到阅读器
        if (mounted) {
          context.go('/reader/${Uri.encodeComponent(book.bookUrl)}');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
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
        content: Text(
          AppI18n.tFormat('sure_del_any', [record.bookName]),
        ),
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
      await appDb.readRecordDao.deleteByName(record.bookName);
      if (mounted) {
        setState(() {
          _records.removeWhere((r) => r.bookName == record.bookName);
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('read_record_deleted_format', [record.bookName]),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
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
  /// 原项目始终显示秒，不因天数而省略
  String _formatDuration(int seconds) {
    if (seconds <= 0) return AppI18n.t('duration_zero');

    final days = seconds ~/ 86400;
    final hours = (seconds % 86400) ~/ 3600;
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
      // 对应原项目 formatDuring: 始终显示秒（移除 days==0 条件）
      parts.add(AppI18n.tFormat('duration_seconds_format', [secs]));
    }

    return parts.join('');
  }

  /// 格式化时间（仅显示日期，对应原项目 yyyy-MM-dd 格式）
  String _formatTime(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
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
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            SnackBar(content: Text(AppI18n.t('read_records_cleared'))),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            SnackBar(content: Text(AppI18n.tFormat('clear_failed_arg', [e]))),
          );
        }
      }
    }
  }
}
