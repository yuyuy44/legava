import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/book_source_part.dart'; // BookSourcePart

// AppStrings
import 'search_scope.dart';

/// 搜索范围对话框 - 对应原 Android 项目的 SearchScopeDialog.kt
class SearchScopeDialog extends StatefulWidget {
  final SearchScope currentScope;
  final Function(SearchScope) onConfirm;

  const SearchScopeDialog({
    super.key,
    required this.currentScope,
    required this.onConfirm,
  });

  @override
  State<SearchScopeDialog> createState() => _SearchScopeDialogState();
}

class _SearchScopeDialogState extends State<SearchScopeDialog> {
  List<String> _groups = [];
  List<BookSourcePart> _sources = [];
  String _sourceSearchText = '';
  Set<String> _selectedGroups = {};
  BookSourcePart? _selectedSource;
  bool _isSourceMode = false; // false=分组模式, true=书源模式

  @override
  void initState() {
    super.initState();
    unawaited(_loadData());
  }

  /// 加载数据
  Future<void> _loadData() async {
    try {
      // 获取所有启用的分组
      final groups = await appDb.bookSourceDao.allEnabledGroups();

      if (mounted) {
        setState(() {
          _groups = groups;
        });
      }

      // 解析当前选中的范围
      _parseCurrentScope();
    } catch (e) {
      debugPrint('加载搜索范围数据失败: $e');
    }
  }

  /// 书源模式空输入时加载全部启用书源（对应上游 flowAll 分支）
  Future<void> _loadAllSources() async {
    try {
      final sources = await appDb.bookSourceDao.flowEnabled().first;
      if (mounted) setState(() => _sources = sources);
    } catch (e) {
      debugPrint('加载全部书源失败: $e');
    }
  }

  /// 解析当前搜索范围
  void _parseCurrentScope() {
    final scope = widget.currentScope.scope;

    if (scope.isEmpty) {
      // 全部书源
      return;
    }

    if (scope.contains('::')) {
      // 单个书源模式
      setState(() {
        _isSourceMode = true;
      });
      // 从 URL 查找对应的书源（对应原项目 SearchScope.getBookSourceParts Line 109-114）
      final bookSourceUrl = scope.substringAfter('::');
      unawaited(
        appDb.bookSourceDao.getBookSourcePart(bookSourceUrl).then((source) {
          if (source != null && mounted) {
            setState(() {
              _selectedSource = source;
            });
          }
        }),
      );
    } else {
      // 分组模式
      final selectedGroups = scope
          .split(',')
          .where((s) => s.trim().isNotEmpty)
          .toSet();
      setState(() {
        _selectedGroups = selectedGroups;
      });
    }
  }

  /// 搜索书源
  Future<void> _searchSources(String searchText) async {
    _sourceSearchText = searchText;
    if (searchText.trim().isEmpty) {
      await _loadAllSources();
      return;
    }

    try {
      final sources = await appDb.bookSourceDao.flowSearch(searchText).first;
      if (mounted) {
        setState(() {
          _sources = sources;
        });
      }
    } catch (e) {
      debugPrint('搜索书源失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Text('search_scope'.getString(context)),
          const Spacer(),
          // 切换按钮
          IconButton(
            icon: Icon(_isSourceMode ? Icons.group : Icons.book),
            onPressed: () {
              setState(() {
                _isSourceMode = !_isSourceMode;
                if (!_isSourceMode) {
                  _selectedSource = null;
                }
              });
              // 上游 SearchScopeDialog:128-138：书源模式空输入时展示全部书源
              if (_isSourceMode && _sourceSearchText.trim().isEmpty) {
                unawaited(_loadAllSources());
              }
            },
            tooltip: _isSourceMode
                ? 'switch_to_group'.getString(context)
                : 'switch_to_source'.getString(context),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 搜索框（仅书源模式显示）
            if (_isSourceMode)
              TextField(
                decoration: InputDecoration(
                  hintText: 'search_book_source'.getString(context),
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                ),
                onChanged: _searchSources,
              ),

            if (_isSourceMode) const SizedBox(height: 8),

            // 内容区域
            Expanded(
              child: _isSourceMode ? _buildSourceList() : _buildGroupList(),
            ),
          ],
        ),
      ),
      actions: [
        // 取消
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        // 全部书源
        TextButton(
          onPressed: () {
            widget.onConfirm(SearchScope(''));
            Navigator.pop(context);
          },
          child: Text('all_source'.getString(context)),
        ),
        // 确定
        ElevatedButton(
          onPressed: () {
            if (_isSourceMode) {
              // 书源模式
              if (_selectedSource != null) {
                widget.onConfirm(
                  SearchScope.fromBookSourcePart(_selectedSource!),
                );
              } else {
                widget.onConfirm(SearchScope(''));
              }
            } else {
              // 分组模式
              if (_selectedGroups.isNotEmpty) {
                widget.onConfirm(
                  SearchScope.fromGroups(_selectedGroups.toList()),
                );
              } else {
                widget.onConfirm(SearchScope(''));
              }
            }
            Navigator.pop(context);
          },
          child: Text('confirm'.getString(context)),
        ),
      ],
    );
  }

  /// 构建分组列表
  Widget _buildGroupList() {
    if (_groups.isEmpty) {
      return EmptyView(text: 'no_groups'.getString(context));
    }

    return ListView.builder(
      itemCount: _groups.length,
      itemBuilder: (context, index) {
        final group = _groups[index];
        return CheckboxListTile(
          title: Text(group),
          value: _selectedGroups.contains(group),
          onChanged: (checked) {
            setState(() {
              if (checked == true) {
                _selectedGroups.add(group);
              } else {
                _selectedGroups.remove(group);
              }
            });
          },
        );
      },
    );
  }

  /// 构建书源列表
  Widget _buildSourceList() {
    if (_sources.isEmpty) {
      return EmptyView(text: 'input_search_keyword'.getString(context));
    }

    return RadioGroup<BookSourcePart>(
      groupValue: _selectedSource,
      onChanged: (value) {
        setState(() {
          _selectedSource = value;
        });
      },
      child: ListView.builder(
        itemCount: _sources.length,
        itemBuilder: (context, index) {
          final source = _sources[index];
          return ListTile(
            title: Text(source.bookSourceName),
            subtitle: Text(source.bookSourceUrl),
            leading: Radio<BookSourcePart>(value: source),
            onTap: () {
              setState(() {
                _selectedSource = source;
              });
            },
          );
        },
      ),
    );
  }
}
