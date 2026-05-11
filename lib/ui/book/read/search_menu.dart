import 'package:flutter/material.dart';

/// 搜索菜单 - 对应原 Android 项目的 SearchMenu.kt
///
/// TODO: 需要实现全文搜索功能
/// 包括：搜索框、搜索结果列表、跳转到指定位置等
class SearchMenu extends StatefulWidget {
  final String bookUrl;

  const SearchMenu({super.key, required this.bookUrl});

  @override
  State<SearchMenu> createState() => _SearchMenuState();
}

class _SearchMenuState extends State<SearchMenu> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch() async {
    if (_searchController.text.isEmpty) return;

    setState(() => _isSearching = true);

    // TODO: 需要实现全文搜索逻辑
    // 1. 遍历所有章节内容
    // 2. 使用正则表达式匹配搜索关键词
    // 3. 返回匹配的章节和位置

    await Future.delayed(const Duration(seconds: 1)); // 模拟搜索

    if (mounted) {
      setState(() {
        _searchResults = []; // TODO: 填充实际搜索结果
        _isSearching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: '搜索全文...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _performSearch(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _isSearching ? null : _performSearch,
                  child: const Text('搜索'),
                ),
              ],
            ),
          ),

          // 搜索结果列表
          Expanded(
            child: _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _searchResults.isEmpty
                ? const Center(child: Text('暂无搜索结果'))
                : ListView.builder(
                    itemCount: _searchResults.length,
                    itemBuilder: (context, index) {
                      final result = _searchResults[index];
                      return ListTile(
                        title: Text(result['chapterTitle'] ?? ''),
                        subtitle: Text(result['content'] ?? ''),
                        onTap: () {
                          // TODO: 跳转到指定章节和位置
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
