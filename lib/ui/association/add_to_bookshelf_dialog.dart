/// 添加到书架对话框 - 对应原项目 AddToBookshelfDialog.kt (177行)
///
/// 功能：
/// - 添加书籍链接到书架，需要对应网站书源
/// - 按以下顺序尝试匹配书源并添加网址：
///   1. UrlOption中的指定的书源网址bookSourceUrl
///   2. 在所有启用的书源中匹配origin
///   3. 在所有启用的书源中使用详情页正则匹配${origin}/${path}
/// - 保存搜索记录并跳转到书籍详情页
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:legava/utils/app_i18n.dart';
import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../view_models/web_book.dart';
import '../../utils/network_utils.dart';
import '../../utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import '../book/info/book_info_activity.dart';

/// 添加到书架对话框
class AddToBookshelfDialog extends ConsumerStatefulWidget {
  /// 书籍 URL
  final String bookUrl;

  /// 关闭时是否结束 Activity
  final bool finishOnDismiss;

  const AddToBookshelfDialog({
    super.key,
    required this.bookUrl,
    this.finishOnDismiss = false,
  });

  @override
  ConsumerState<AddToBookshelfDialog> createState() =>
      _AddToBookshelfDialogState();
}

class _AddToBookshelfDialogState extends ConsumerState<AddToBookshelfDialog> {
  bool isLoading = false;

  @override
  void initState() {
    super.initState();

    // 验证 URL
    if (widget.bookUrl.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('url_empty'.getString(context))));
        Navigator.of(context).pop();
      });
      return;
    }

    // 自动开始加载
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadBook(widget.bookUrl));
    });
  }

  /// 加载书籍信息
  ///
  /// 对应原项目: AddToBookshelfDialog.ViewModel.load() L103-152
  Future<void> _loadBook(String bookUrl) async {
    setState(() {
      isLoading = true;
    });

    try {
      // 1. 检查书籍是否已在书架
      final existingBook = await appDb.bookDao.getBook(bookUrl);
      if (existingBook != null) {
        throw Exception('${existingBook.name} 已在书架');
      }

      // 2. 获取 base URL
      final baseUrl = NetworkUtils.getBaseUrl(bookUrl);
      if (baseUrl == null) {
        throw Exception('书籍地址格式不对');
      }

      // 3. 尝试匹配书源（按以下顺序）
      Book? matchedBook;

      // 3.1 从 URL 选项中提取 origin（书源 URL）
      final urlMatcher = AnalyzeUrl.paramPattern.firstMatch(bookUrl);
      if (urlMatcher != null) {
        final optionJson = bookUrl.substring(urlMatcher.end);
        try {
          final optionMap = jsonDecode(optionJson) as Map<String, dynamic>;
          final urlOption = UrlOption.fromJson(optionMap);
          final origin = urlOption.getOrigin();

          if (origin != null) {
            // 根据 origin 获取书源
            final source = await appDb.bookSourceDao.getBookSource(origin);
            if (source != null) {
              matchedBook = await _getBookInfo(bookUrl, source);
            }
          }
        } catch (e) {
          // JSON 解析失败，继续下一步
        }
      }

      // 3.2 在所有启用的书源中匹配 origin
      if (matchedBook == null) {
        final source = await appDb.bookSourceDao.getBookSourceAddBook(baseUrl);
        if (source != null) {
          matchedBook = await _getBookInfo(bookUrl, source);
        }
      }

      // 3.3 在所有启用的书源中使用详情页正则匹配
      if (matchedBook == null) {
        final sources = await appDb.bookSourceDao.hasBookUrlPattern;
        for (final sourcePart in sources) {
          try {
            final bs = await sourcePart.getBookSource();
            if (bs != null && bs.bookUrlPattern != null) {
              // 检查 URL 是否匹配正则
              // 原项目: bookUrl.matches(bs.bookUrlPattern!!.toRegex())
              final pattern = JavaRegex.compile(bs.bookUrlPattern!);
              if (pattern.hasMatch(bookUrl)) {
                matchedBook = await _getBookInfo(bookUrl, bs);
                if (matchedBook != null) {
                  break;
                }
              }
            }
          } catch (e) {
            // 忽略异常，继续下一个书源
          }
        }
      }

      // 4. 如果未找到匹配书源
      if (matchedBook == null) {
        throw Exception('未找到匹配书源');
      }

      // 5. 保存搜索记录并跳转
      await _saveAndNavigate(matchedBook);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
      Navigator.of(context).pop();
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  /// 获取书籍信息
  ///
  /// 对应原项目: AddToBookshelfDialog.ViewModel.getBookInfo() L154-163
  Future<Book?> _getBookInfo(String bookUrl, BookSource source) async {
    try {
      final book = Book(
        bookUrl: bookUrl,
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
      );
      return await WebBook.getBookInfoAwait(source, book);
    } catch (e) {
      return null;
    }
  }

  /// 保存搜索记录并跳转
  Future<void> _saveAndNavigate(Book book) async {
    try {
      // 转换为 SearchBook 并保存
      final searchBook = book.toSearchBook();
      await appDb.searchBookDao.insertSearchBook(searchBook: searchBook);

      if (!mounted) return;

      // 跳转到书籍详情页（对应原项目 AddToBookshelfDialog.saveAndNavigate L138-145）
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => BookInfoActivity(
            name: book.name,
            author: book.author,
            bookUrl: book.bookUrl,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('save_failed_format', [e]))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.zero,
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Toolbar
            _buildToolbar(),

            // 内容区域
            _buildContent(),

            // 底部按钮
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  /// 构建 Toolbar
  Widget _buildToolbar() {
    return Container(
      color: Theme.of(context).primaryColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'add_to_bookshelf_title'.getString(context),
              style: TextStyle(
                color: Theme.of(context).appBarTheme.foregroundColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建内容区域
  Widget _buildContent() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading)
            const CircularProgressIndicator()
          else
            const Icon(Icons.library_add, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            isLoading ? 'loading_book_info'.getString(context) : 'ready_add_book_to_shelf'.getString(context),
            style: const TextStyle(fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            widget.bookUrl,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// 构建底部按钮
  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () {
              if (widget.finishOnDismiss) {
                // 结束 Activity（Flutter 中直接 pop）
                Navigator.of(context).pop();
              }
              Navigator.of(context).pop();
            },
            child: Text('cancel'.getString(context)),
          ),
        ],
      ),
    );
  }
}
