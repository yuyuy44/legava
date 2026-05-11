/// 书架页面 - 对应原 Android 项目的 BookshelfFragment
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'bookshelf_view_model.dart';

/// 书架页面
class BookshelfPage extends ConsumerWidget {
  const BookshelfPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bookshelfProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('书架'),
        actions: [
          // TODO: 添加搜索、管理等功能按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              // TODO: 打开搜索页面
            },
          ),
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () {
              // TODO: 显示更多菜单
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // TODO: 实现书架列表/网格视图
          // 对应原项目 BaseBookshelfFragment 的不同样式（style1, style2）
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.book, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  '书架为空',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                const Text(
                  '点击右下角按钮添加书籍',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
          ),

          // 显示添加进度
          if (state.addBookProgress >= 0)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('正在添加书籍...'),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: null, // 不确定进度
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // TODO: 显示添加书籍对话框
          _showAddBookDialog(context, ref);
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  /// 显示添加书籍对话框
  void _showAddBookDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加书籍'),
        content: const TextField(
          decoration: InputDecoration(hintText: '输入书籍 URL（每行一个）'),
          maxLines: 5,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              // TODO: 获取文本内容并调用 addBookByUrl
              Navigator.pop(context);
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }
}
