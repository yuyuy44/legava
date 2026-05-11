/// 目录页包装器 - 使用 Riverpod 加载 Book 对象
///
/// TODO: 完整实现需要集成章节列表和跳转逻辑
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/read_book.dart'; // ReadBook Model
import '../data/entities/book.dart'; // Book

/// 目录页包装器
class TocWrapper extends ConsumerStatefulWidget {
  final String bookUrl;

  const TocWrapper({super.key, required this.bookUrl});

  @override
  ConsumerState<TocWrapper> createState() => _TocWrapperState();
}

class _TocWrapperState extends ConsumerState<TocWrapper> {
  Book? _book;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBook();
  }

  Future<void> _loadBook() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final book = await ReadBookNotifier.loadBookByUrl(widget.bookUrl);
      if (mounted) {
        setState(() {
          _book = book;
          _isLoading = false;
          if (book == null) {
            _error = '书籍不存在 (URL: ${widget.bookUrl})';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = '加载书籍失败: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 显示加载状态
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // 显示错误状态
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('错误')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error!),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _loadBook, child: const Text('重试')),
            ],
          ),
        ),
      );
    }

    // 显示目录页（TODO: 集成真实的 TocActivity）
    if (_book != null) {
      return Scaffold(
        appBar: AppBar(title: Text('${_book!.name} - 目录')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.list, size: 64),
              const SizedBox(height: 16),
              Text('书籍: ${_book!.name}'),
              const SizedBox(height: 8),
              Text('作者: ${_book!.author}'),
              const SizedBox(height: 16),
              const Text('TODO: 集成 TocActivity 和章节列表'),
            ],
          ),
        ),
      );
    }

    // 默认状态
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
