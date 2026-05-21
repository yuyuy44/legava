import 'package:flutter/material.dart';

/// 阅读页全文搜索底栏（对应原项目 SearchMenu 底部导航）
class ReadBookSearchBar extends StatelessWidget {
  final int currentIndex;
  final int total;
  final String query;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenSearch;
  final VoidCallback onExit;

  const ReadBookSearchBar({
    super.key,
    required this.currentIndex,
    required this.total,
    required this.query,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenSearch,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final info = total > 0 ? '${currentIndex + 1}/$total' : '0/0';
    return Material(
      color: const Color(0xFF2C2C2C),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, color: Colors.white),
                onPressed: currentIndex > 0 ? onPrevious : null,
                tooltip: '上一个',
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      info,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    if (query.isNotEmpty)
                      Text(
                        query,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, color: Colors.white),
                onPressed: currentIndex < total - 1 ? onNext : null,
                tooltip: '下一个',
              ),
              TextButton(
                onPressed: onOpenSearch,
                child: const Text('搜索', style: TextStyle(color: Colors.white)),
              ),
              TextButton(
                onPressed: onExit,
                child: const Text('退出', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
