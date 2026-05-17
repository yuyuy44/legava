/// 阅读器包装器 - 使用 Riverpod 加载 Book 对象
///
/// 对应原项目：ReadBookActivity.kt
///
/// 功能：
/// - 根据 bookUrl 加载 Book 对象
/// - 显示加载状态和错误处理
/// - 集成 TextReaderActivity 显示阅读器
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/constants/app_log.dart'; // AppLog
import '../models/read_book.dart'; // ReadBook Model
import '../data/entities/book.dart'; // Book
import 'book/read/read_activity.dart'; // TextReaderActivity

/// 阅读器包装器
class ReaderWrapper extends ConsumerStatefulWidget {
  final String bookUrl;

  const ReaderWrapper({super.key, required this.bookUrl});

  @override
  ConsumerState<ReaderWrapper> createState() => _ReaderWrapperState();
}

class _ReaderWrapperState extends ConsumerState<ReaderWrapper> {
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

    // 显示阅读器（集成 TextReaderActivity）
    if (_book != null) {
      AppLog().put('ReaderWrapper: 加载书籍成功: ${_book!.name}');
      return TextReaderActivity(
        book: _book!,
        initialChapterIndex: _book!.durChapterIndex,
      );
    }

    // 默认状态
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
