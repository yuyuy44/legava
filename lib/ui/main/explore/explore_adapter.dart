/// 发现页适配器 - 对应原 Android 项目的 ExploreAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/rule/explore_kind.dart'; // ExploreKind
import 'package:legado_flutter/helpers/source/book_source_extensions.dart'; // exploreKinds
import 'package:legado_flutter/data/app_database.dart'; // appDb

/// 书源项数据模型
class BookSourceItem {
  final String bookSourceUrl;
  final String bookSourceName;
  final String? bookSourceGroup;
  final bool enabled;
  final int customOrder;

  const BookSourceItem({
    required this.bookSourceUrl,
    required this.bookSourceName,
    this.bookSourceGroup,
    this.enabled = true,
    this.customOrder = 0,
  });
}

/// 发现页适配器回调接口
abstract class ExploreAdapterCallback {
  /// 点击书源
  void clickSource(BookSourceItem source);

  /// 长按书源（显示菜单）
  void longClickSource(BookSourceItem source);

  /// 探索分类变化
  void exploreKindChanged(int index);
}

/// 发现页适配器
class ExploreAdapter extends StatefulWidget {
  final List<BookSourceItem> sources;
  final ExploreAdapterCallback callback;
  final int exIndex; // 当前选中的探索分类索引

  const ExploreAdapter({
    super.key,
    required this.sources,
    required this.callback,
    this.exIndex = -1,
  });

  @override
  State<ExploreAdapter> createState() => _ExploreAdapterState();
}

class _ExploreAdapterState extends State<ExploreAdapter> {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: widget.sources.length,
      itemBuilder: (context, index) {
        final source = widget.sources[index];
        return _buildSourceItem(source, index);
      },
    );
  }

  /// 构建书源项
  Widget _buildSourceItem(BookSourceItem source, int index) {
    return SourceItemWidget(
      source: source,
      index: index,
      exIndex: widget.exIndex,
      callback: widget.callback,
    );
  }
}

/// 书源项 Widget（支持异步加载探索分类）
class SourceItemWidget extends StatefulWidget {
  final BookSourceItem source;
  final int index;
  final int exIndex;
  final ExploreAdapterCallback callback;

  const SourceItemWidget({
    super.key,
    required this.source,
    required this.index,
    required this.exIndex,
    required this.callback,
  });

  @override
  State<SourceItemWidget> createState() => _SourceItemWidgetState();
}

class _SourceItemWidgetState extends State<SourceItemWidget> {
  bool _isLoading = false;
  List<ExploreKind>? _exploreKinds;

  @override
  void initState() {
    super.initState();
    // 如果当前项被选中，自动加载探索分类
    if (widget.exIndex == widget.index) {
      _loadExploreKinds();
    }
  }

  @override
  void didUpdateWidget(SourceItemWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 当 exIndex 变化时，重新加载探索分类
    if (widget.exIndex == widget.index && oldWidget.exIndex != widget.index) {
      _loadExploreKinds();
    } else if (oldWidget.exIndex == widget.index &&
        widget.exIndex != widget.index) {
      // 取消选中时，清空探索分类
      setState(() {
        _exploreKinds = null;
      });
    }
  }

  /// 加载探索分类（对应原项目 Line 66-76）
  Future<void> _loadExploreKinds() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 从数据库获取完整的 BookSource 实体
      final bookSource = await appDb.bookSourceDao.getBookSource(
        widget.source.bookSourceUrl,
      );

      if (bookSource == null) {
        setState(() {
          _isLoading = false;
          _exploreKinds = [];
        });
        return;
      }

      // 调用 exploreKinds 扩展方法获取分类列表
      final kinds = await bookSource.exploreKinds();

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _exploreKinds = kinds;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _exploreKinds = [ExploreKind(title: 'ERROR: $e', url: '')];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => widget.callback.clickSource(widget.source),
      onLongPress: () => widget.callback.longClickSource(widget.source),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 书源名称
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.source.bookSourceName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: widget.source.enabled ? null : Colors.grey,
                      ),
                    ),
                  ),
                  // 启用状态指示器
                  Icon(
                    widget.source.enabled ? Icons.check_circle : Icons.cancel,
                    color: widget.source.enabled ? Colors.green : Colors.red,
                    size: 20,
                  ),
                ],
              ),

              const SizedBox(height: 4),

              // 书源分组
              if (widget.source.bookSourceGroup != null &&
                  widget.source.bookSourceGroup!.isNotEmpty)
                Text(
                  widget.source.bookSourceGroup!,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),

              const SizedBox(height: 8),

              // 探索分类标签（Flexbox 布局）
              // 对应原项目 Line 86-108: upKindList
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (_exploreKinds != null && _exploreKinds!.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: _exploreKinds!.asMap().entries.map((entry) {
                    final index = entry.key;
                    final kind = entry.value;
                    return ChoiceChip(
                      label: Text(kind.title),
                      selected: widget.exIndex == index,
                      onSelected: (selected) {
                        if (selected) {
                          widget.callback.exploreKindChanged(index);
                        }
                      },
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
