import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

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
    // 跟随系统深浅主题，避免深色栏在浅色界面突兀
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor = isDark
        ? const Color(0xFF2C2C2C)
        : Theme.of(context).colorScheme.surface;
    final iconColor = isDark ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return Material(
      color: barColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.chevron_left, color: iconColor),
                onPressed: currentIndex > 0 ? onPrevious : null,
                tooltip: 'skip_previous'.getString(context),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      info,
                      style: TextStyle(color: iconColor, fontSize: 14),
                    ),
                    if (query.isNotEmpty)
                      Text(
                        query,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: iconColor.withValues(alpha: 0.7),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.chevron_right, color: iconColor),
                onPressed: currentIndex < total - 1 ? onNext : null,
                tooltip: 'skip_next'.getString(context),
              ),
              TextButton(
                onPressed: onOpenSearch,
                child: Text(
                  'action_search'.getString(context),
                  style: TextStyle(color: iconColor),
                ),
              ),
              TextButton(
                onPressed: onExit,
                child: Text(
                  'exit'.getString(context),
                  style: TextStyle(color: iconColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
