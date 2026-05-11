import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';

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

  @override
  void initState() {
    super.initState();
    _loadSources();

    // 监听搜索输入
    _searchController.addListener(() {
      _loadSources(searchKey: _searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
        sources = await appDb.bookSourceDao.getAllEnabled();
      } else {
        // 使用 getAllEnabled，然后手动过滤
        final allSources = await appDb.bookSourceDao.getAllEnabled();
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
        _error = '加载书源失败: $e';
        _isLoading = false;
      });

      AppLog().put('SourcePicker: 加载书源失败', error: e);
    }
  }

  /// 显示换源延迟设置对话框（对应原项目 onMenuAdapterClick）
  void _showChangeSourceDelayDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('换源延迟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('批量换源时，每个书源之间的延迟时间（秒）'),
            const SizedBox(height: 16),
            TextField(
              keyboardType: TextInputType.number,
              controller: TextEditingController(
                text: AppConfig().batchChangeSourceDelay.toString(),
              ),
              decoration: const InputDecoration(
                labelText: '延迟时间（秒）',
                border: OutlineInputBorder(),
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
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.8,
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
                      '选择书源',
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings, color: Colors.white),
                    tooltip: '换源延迟设置',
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
                  hintText: '搜索书源',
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
                            child: const Text('重试'),
                          ),
                        ],
                      ),
                    )
                  : _sources.isEmpty
                  ? const Center(child: Text('没有找到书源'))
                  : ListView.builder(
                      itemCount: _sources.length,
                      itemBuilder: (context, index) {
                        final source = _sources[index];
                        return ListTile(
                          title: Text(source.bookSourceName),
                          subtitle:
                              source.bookSourceGroup != null &&
                                  source.bookSourceGroup!.isNotEmpty
                              ? Text('分组: ${source.bookSourceGroup}')
                              : null,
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
