/// 目录页包装器 - 使用 Riverpod 加载 Book 对象
///
/// 对应原项目：TocActivity.kt
///
/// 功能：
/// - 根据 bookUrl 加载 Book 对象
/// - 显示加载状态和错误处理
/// - 集成 TocScreen 显示目录页
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/app_i18n.dart';

import '../view_models/read_book.dart'; // ReadBook Model
import '../data/entities/book.dart'; // Book
import 'book/toc/toc_activity.dart'; // TocScreen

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
    unawaited(_loadBook());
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
            _error = AppI18n.tFormat('book_not_exist_with_url', [
              widget.bookUrl,
            ]);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = AppI18n.tFormat('load_book_failed', [e]);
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
        appBar: AppBar(title: Text('error'.getString(context))),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error!),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadBook,
                child: Text('retry'.getString(context)),
              ),
            ],
          ),
        ),
      );
    }

    // 显示目录页（集成 TocScreen）
    if (_book != null) {
      AppLog().put('TocWrapper: 加载书籍成功: ${_book!.name}');
      return TocScreen(bookUrl: widget.bookUrl);
    }

    // 默认状态
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
