import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_i18n.dart';

/// 书源选择对话框（对应原项目 SourcePickerDialog）
class SourcePickerDialog extends ConsumerStatefulWidget {
  final Function(BookSource)? onSourceSelected;

  const SourcePickerDialog({super.key, this.onSourceSelected});

  @override
  ConsumerState<SourcePickerDialog> createState() => _SourcePickerDialogState();
}

class _SourcePickerDialogState extends ConsumerState<SourcePickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<BookSource> _sources = [];
  bool _isLoading = true;
  String? _error;

  /// 缓存所有启用的书源，搜索时在内存过滤避免每次按键都查 DB
  /// （对应原项目 SourcePickerDialog 一次性加载 + 内存过滤）
  List<BookSource>? _allSourcesCache;

  /// 搜索防抖定时器（对应原项目搜索框 debounce）
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSources());

    // 监听搜索输入（带防抖，避免每次按键都查 DB）
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// 搜索输入变化回调（防抖 300ms，对应原项目搜索延迟过滤）
  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _applySearchFilter(_searchController.text);
    });
  }

  /// 加载书源列表（对应原项目 initData）
  Future<void> _loadSources({String? searchKey}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      List<BookSource> sources;

      if (searchKey == null || searchKey.isEmpty) {
        // 加载所有启用的书源
        sources = await appDb.bookSourceDao.allEnabled;
        _allSourcesCache = sources;
      } else {
        // 优先使用缓存，避免每次按键都查 DB
        final allSources = _allSourcesCache ??=
            await appDb.bookSourceDao.allEnabled;
        sources = allSources.where((source) {
          return source.bookSourceName.contains(searchKey) ||
              source.bookSourceUrl.contains(searchKey);
        }).toList();
      }

      if (!mounted) return;

      setState(() {
        _sources = sources;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = AppI18n.tFormat('load_book_source_failed_arg', [e]);
        _isLoading = false;
      });
    }
  }

  /// 从缓存中过滤书源（不查 DB，对应原项目内存过滤）
  void _applySearchFilter(String searchKey) {
    if (!mounted) return;
    final cache = _allSourcesCache;
    if (cache == null) {
      unawaited(_loadSources(searchKey: searchKey));
      return;
    }
    setState(() {
      if (searchKey.isEmpty) {
        _sources = cache;
      } else {
        _sources = cache.where((source) {
          return source.bookSourceName.contains(searchKey) ||
              source.bookSourceUrl.contains(searchKey);
        }).toList();
      }
    });
  }

  /// 显示换源延迟设置对话框（对应原项目 onMenuAdapterClick）
  Future<void> _showChangeSourceDelayDialog() async {
    final controller = TextEditingController(
      text: AppConfig().batchChangeSourceDelay.toString(),
    );
    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('change_source_delay'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('batch_change_source_delay_desc'.getString(context)),
              const SizedBox(height: 16),
              TextField(
                keyboardType: TextInputType.number,
                controller: controller,
                decoration: InputDecoration(
                  labelText: 'delay_time_seconds'.getString(context),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (value) {
                  final delay = int.tryParse(value);
                  if (delay != null && delay >= 0 && delay <= 9999) {
                    AppConfig().batchChangeSourceDelay = delay;
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(8),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'select_book_source'.getString(context),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Theme.of(context).appBarTheme.foregroundColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.settings,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                    tooltip: 'change_source_delay_setting'.getString(context),
                    onPressed: _showChangeSourceDelayDialog,
                  ),
                ],
              ),
            ),

            // 搜索框
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'search_book_source'.getString(context),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                          },
                        )
                      : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),

            // 书源列表
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_error!),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => _loadSources(),
                            child: Text('retry'.getString(context)),
                          ),
                        ],
                      ),
                    )
                  : _sources.isEmpty
                  ? EmptyView(text: 'no_book_source_found'.getString(context))
                  : ListView.builder(
                      itemCount: _sources.length,
                      itemBuilder: (context, index) {
                        final source = _sources[index];
                        return ListTile(
                          title: Text(source.getDisPlayNameGroup()),
                          onTap: () {
                            widget.onSourceSelected?.call(source);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 显示书源选择对话框
Future<BookSource?> showSourcePickerDialog(BuildContext context) async {
  BookSource? selectedSource;

  await showDialog(
    context: context,
    builder: (context) => SourcePickerDialog(
      onSourceSelected: (source) {
        selectedSource = source;
      },
    ),
  );

  return selectedSource;
}
