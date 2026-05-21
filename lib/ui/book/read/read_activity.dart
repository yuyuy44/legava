import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/dao/book_chapter_dao.dart';
import 'package:legado_flutter/data/dao/book_source_dao.dart'; // BookSourceDao
import 'package:legado_flutter/data/dao/book_dao.dart'; // BookDao
import 'package:legado_flutter/data/dao/bookmark_dao.dart'; // BookmarkDao
import 'package:legado_flutter/constants/constants.dart';
import 'package:legado_flutter/models/local_book/text_file.dart';
import 'package:legado_flutter/models/local_book/epub_file.dart';
import 'package:legado_flutter/models/local_book/pdf_file.dart';
import 'package:legado_flutter/models/local_book/mobi_file.dart';
import 'package:legado_flutter/models/local_book/umd_file.dart';
import 'package:legado_flutter/helpers/book/book_help.dart'; // BookHelp
import 'package:legado_flutter/models/web_book/web_book.dart'; // WebBook
import 'package:legado_flutter/models/read_aloud.dart';
import 'package:screen_brightness/screen_brightness.dart'; // ScreenBrightness
import 'package:legado_flutter/ui/book/bookmark/bookmark_dialog.dart'; // BookmarkDialog
import 'package:legado_flutter/ui/book/read/config/read_style_dialog.dart'; // ReadStyleDialog
import 'package:legado_flutter/ui/book/read/config/read_aloud_dialog.dart';
import '../toc/toc_activity_result.dart'; // TocActivityResult

/// 文本阅读器界面 - 对应原 Android 项目的 BookReadActivity
class TextReaderActivity extends ConsumerStatefulWidget {
  final Book book;
  final int? initialChapterIndex;

  const TextReaderActivity({
    super.key,
    required this.book,
    this.initialChapterIndex,
  });

  @override
  ConsumerState<TextReaderActivity> createState() => _TextReaderActivityState();
}

class _TextReaderActivityState extends ConsumerState<TextReaderActivity> {
  late final BookChapterDao _chapterDao;
  late final BookSourceDao _bookSourceDao;
  late final BookDao _bookDao;
  late final BookmarkDao _bookmarkDao;

  int _currentChapterIndex = 0;
  String _content = '';
  bool _isLoading = true;
  bool _showMenu = false;

  // 阅读设置
  double _fontSize = 18.0;
  Color _backgroundColor = const Color(0xFFF5F5DC); // 米黄色背景
  Color _textColor = Colors.black87;

  // 滚动控制器（用于跟踪阅读位置）
  final ScrollController _scrollController = ScrollController();

  // 当前阅读的字符位置（对应原项目 durChapterPos）
  int _currentCharPosition = 0;

  @override
  void initState() {
    super.initState();
    _chapterDao = appDb.bookChapterDao;
    _bookSourceDao = appDb.bookSourceDao;
    _bookDao = appDb.bookDao;
    _bookmarkDao = appDb.bookmarkDao;

    _currentChapterIndex =
        widget.initialChapterIndex ?? widget.book.durChapterIndex;
    _loadChapter();

    // 监听滚动事件，更新字符位置
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// 滚动事件监听（用于跟踪阅读位置）
  void _onScroll() {
    if (_content.isEmpty) return;

    // 计算当前滚动位置对应的字符偏移
    final scrollOffset = _scrollController.offset;
    final maxScrollExtent = _scrollController.position.maxScrollExtent;

    if (maxScrollExtent > 0) {
      // 根据滚动比例估算字符位置
      final scrollRatio = scrollOffset / maxScrollExtent;
      _currentCharPosition = (_content.length * scrollRatio).round();

      // 确保字符位置在有效范围内
      _currentCharPosition = _currentCharPosition.clamp(0, _content.length);
    } else {
      _currentCharPosition = 0;
    }
  }

  Future<void> _loadChapter() async {
    setState(() => _isLoading = true);

    try {
      String content;

      // 判断是否为本地书籍
      if (BookType.hasType(widget.book.type, BookType.local)) {
        // 获取章节信息
        final chapters = await _chapterDao.getChapterList(widget.book.bookUrl);
        if (_currentChapterIndex < 0 ||
            _currentChapterIndex >= chapters.length) {
          throw Exception('章节索引超出范围');
        }
        final chapter = chapters[_currentChapterIndex];

        // 根据文件扩展名选择解析器
        final extension = widget.book.bookUrl.split('.').last.toLowerCase();
        String? parsedContent;

        switch (extension) {
          case 'txt':
            parsedContent = await TextFile.parseContent(widget.book, chapter);
            break;
          case 'epub':
            parsedContent = await EpubFile.parseContent(widget.book, chapter);
            break;
          case 'pdf':
            parsedContent = await PdfFile.parseContent(widget.book, chapter);
            break;
          case 'mobi':
          case 'azw':
          case 'azw3':
            final mobiFile = MobiFile(widget.book);
            parsedContent = await mobiFile.getContent(widget.book, chapter);
            break;
          case 'umd':
            final umdFile = UmdFile(widget.book);
            parsedContent = await umdFile.getContent(widget.book, chapter);
            break;
          default:
            throw Exception('不支持的文件格式: .$extension');
        }

        content = parsedContent ?? '[内容为空]';
      } else {
        // 从网络书源加载章节内容（对应原项目 ReadBook.loadContentAwait）
        content = await _loadNetworkBookContent();
      }

      if (mounted) {
        setState(() {
          _content = content;
          _isLoading = false;
        });

        // 保存阅读进度
        _saveReadingProgress();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('加载章节失败: $e')));
      }
    }
  }

  /// 从网络书源加载章节内容（对应原项目 ReadBook.loadContentAwait Line 65-84）
  Future<String> _loadNetworkBookContent() async {
    try {
      // 1. 获取章节信息
      final chapters = await _chapterDao.getChapterList(widget.book.bookUrl);
      if (_currentChapterIndex < 0 || _currentChapterIndex >= chapters.length) {
        throw Exception('章节索引超出范围');
      }
      final chapter = chapters[_currentChapterIndex];

      print('TextReaderActivity - 开始加载网络书籍章节: ${chapter.title}');

      // 2. 先从缓存读取（对应原项目 BookHelp.getContent Line 400-421）
      final cachedContent = await BookHelp.getContent(widget.book, chapter);
      if (cachedContent != null && cachedContent.isNotEmpty) {
        print('TextReaderActivity - 从缓存读取成功');
        return cachedContent;
      }

      print('TextReaderActivity - 缓存不存在，需要从书源下载');

      // 3. 获取书源（对应原项目 ReadBook.bookSource）
      final bookSource = await _bookSourceDao.getBookSource(widget.book.origin);

      if (bookSource == null) {
        final errorMsg = '加载正文失败\n没有书源';
        print('TextReaderActivity - $errorMsg');
        return errorMsg;
      }

      print('TextReaderActivity - 开始从书源下载内容');
      print('  - 书源: ${bookSource.bookSourceName}');
      print('  - 书源URL: ${bookSource.bookSourceUrl}');

      // 4. 从书源下载内容（对应原项目 WebBook.getContentAwait）
      final content = await WebBook.getContentAwait(
        bookSource,
        widget.book,
        chapter,
        needSave: true, // 自动保存到缓存
      );

      print('TextReaderActivity - 下载成功');
      print('  - 内容长度: ${content.length} 字符');

      return content;
    } catch (e) {
      print('TextReaderActivity - 加载网络书籍章节失败: $e');
      return '加载正文失败\n$e';
    }
  }

  /// 保存阅读进度（对应原项目 ReadBook.saveRead Line 901-923）
  Future<void> _saveReadingProgress() async {
    try {
      // 1. 创建书籍副本，避免修改原始对象
      final book = widget.book.copyWith();

      // 2. 更新阅读时间戳（对应原项目 Line 906）
      book.durChapterTime = DateTime.now().millisecondsSinceEpoch;

      // 3. 检查章节是否变化（对应原项目 Line 907）
      final chapterChanged = book.durChapterIndex != _currentChapterIndex;

      // 4. 更新章节索引和位置（对应原项目 Line 908-909）
      book.durChapterIndex = _currentChapterIndex;
      book.durChapterPos = _currentCharPosition; // 使用跟踪的字符位置

      // 5. 如果章节变化，获取章节标题并更新（对应原项目 Line 910-917）
      if (chapterChanged) {
        final chapters = await _chapterDao.getChapterList(book.bookUrl);
        if (_currentChapterIndex >= 0 &&
            _currentChapterIndex < chapters.length) {
          final chapter = chapters[_currentChapterIndex];
          book.durChapterTitle = chapter.title;
        }
      }

      // 6. 保存到数据库（对应原项目 Line 918）
      await _bookDao.updateBook(book: book);

      print('TextReaderActivity - 保存阅读进度成功');
      print('  - 章节索引: ${book.durChapterIndex}');
      print('  - 章节标题: ${book.durChapterTitle}');
      print('  - 阅读时间: ${book.durChapterTime}');
    } catch (e) {
      print('TextReaderActivity - 保存阅读进度失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: Stack(
        children: [
          // 阅读内容区域
          GestureDetector(
            onTap: () {
              setState(() {
                _showMenu = !_showMenu;
              });
            },
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    controller: _scrollController, // 绑定滚动控制器
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _content,
                      style: TextStyle(
                        fontSize: _fontSize,
                        color: _textColor,
                        height: 1.8,
                      ),
                    ),
                  ),
          ),

          // 顶部菜单
          if (_showMenu) _buildTopMenu(),

          // 底部菜单
          if (_showMenu) _buildBottomMenu(),
        ],
      ),
    );
  }

  Widget _buildTopMenu() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          bottom: 8,
          left: 16,
          right: 16,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                Navigator.pop(context);
              },
              tooltip: '返回',
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.book.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '第${_currentChapterIndex + 1}章',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.bookmark_border),
              onPressed: () {
                _addBookmark();
              },
              tooltip: '书签',
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'toc':
                    _openToc();
                    break;
                  case 'settings':
                    _showSettings();
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem<String>(
                  value: 'toc',
                  child: Row(
                    children: [
                      Icon(Icons.list),
                      SizedBox(width: 8),
                      Text('目录'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.settings),
                      SizedBox(width: 8),
                      Text('设置'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomMenu() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 4,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 进度条
            Slider(
              value: _currentChapterIndex.toDouble(),
              min: 0,
              max: (widget.book.totalChapterNum - 1).toDouble(),
              divisions: widget.book.totalChapterNum > 1
                  ? widget.book.totalChapterNum - 1
                  : 1,
              onChanged: (value) {
                setState(() {
                  _currentChapterIndex = value.toInt();
                });
              },
              onChangeEnd: (value) {
                _loadChapter();
              },
            ),

            // 操作按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                IconButton(
                  icon: const Icon(Icons.volume_up),
                  onPressed: _showReadAloudDialog,
                  tooltip: '朗读',
                ),
                IconButton(
                  icon: const Icon(Icons.format_size),
                  onPressed: () {
                    _changeFontSize();
                  },
                  tooltip: '字体',
                ),
                IconButton(
                  icon: const Icon(Icons.palette),
                  onPressed: () {
                    _changeTheme();
                  },
                  tooltip: '主题',
                ),
                IconButton(
                  icon: const Icon(Icons.light_mode),
                  onPressed: () {
                    _adjustBrightness();
                  },
                  tooltip: '亮度',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 添加书签（对应原项目 ReadBookActivity.addBookmark Line 1545-1557）
  Future<void> _addBookmark() async {
    // 获取当前章节信息
    final chapters = await _chapterDao.getChapterList(widget.book.bookUrl);
    if (_currentChapterIndex < 0 || _currentChapterIndex >= chapters.length) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('无法获取章节信息')));
      return;
    }

    final chapter = chapters[_currentChapterIndex];

    // 创建书签对象（对应原项目 book.createBookMark()）
    final bookmark = widget.book.createBookMark();
    bookmark.chapterIndex = _currentChapterIndex;
    bookmark.chapterPos = _currentCharPosition;
    bookmark.chapterName = chapter.title;

    // 获取当前页面的文本内容（简化实现：取前200个字符）
    final textStart = _currentCharPosition.clamp(0, _content.length);
    final textEnd = (textStart + 200).clamp(0, _content.length);
    bookmark.bookText = _content.substring(textStart, textEnd).trim();

    // 显示书签编辑对话框（对应原项目 showDialogFragment(BookmarkDialog(bookmark))）
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => BookmarkDialog(
        bookmark: bookmark,
        position: -1, // -1 表示新建书签
        onDelete: () {
          Navigator.pop(context); // 删除按钮不显示，这里不会调用
        },
        onUpdate: (updatedBookmark) async {
          // 保存书签到数据库（对应原项目 BookmarkDialog Line 63: appDb.bookmarkDao.insert(bookmark)）
          await _bookmarkDao.insertBookmark(bookmark: updatedBookmark);
          if (!context.mounted) return;
          final navigator = Navigator.of(context);
          final messenger = ScaffoldMessenger.of(context);
          navigator.pop();
          messenger.showSnackBar(const SnackBar(content: Text('书签已保存')));
        },
      ),
    );
  }

  /// 打开目录（对应原项目 ReadBookActivity Line 159-163）
  void _openToc() {
    setState(() {
      _showMenu = false;
    });

    // 跳转到目录页面（对应原项目 TocActivityResult）
    if (!mounted) return;
    Navigator.pushNamed(context, '/toc/${widget.book.bookUrl}').then((result) {
      // 如果从目录返回了选中的章节，跳转到该章节
      if (result != null && result is TocActivityResult && mounted) {
        setState(() {
          _currentChapterIndex = result.index;
          _currentCharPosition = result.chapterPos;
        });
        _loadChapter();
      }
    });
  }

  /// 显示阅读设置对话框（对应原项目 ReadBookActivity Line 1209）
  void _showSettings() {
    setState(() {
      _showMenu = false;
    });

    // 显示阅读样式对话框（对应原项目 showDialogFragment<ReadStyleDialog>()）
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => const ReadStyleDialog(),
    ).then((_) {
      // 对话框关闭后，重新加载章节以应用新的设置
      if (mounted) {
        _loadChapter();
      }
    });
  }

  ReadAloudDialogCallBack get _readAloudCallBack => ReadAloudDialogCallBack(
        showMenuBar: () {
          if (!mounted) return;
          setState(() => _showMenu = true);
        },
        openChapterList: _openToc,
        onClickReadAloud: _onClickReadAloud,
        finish: _exitReaderWhileAloud,
      );

  /// 显示朗读对话框（对应原项目 ReadBookActivity.showReadAloudDialog）
  void _showReadAloudDialog() {
    setState(() => _showMenu = false);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => ReadAloudDialog(callBack: _readAloudCallBack),
    );
  }

  /// 朗读播放/暂停（对应原项目 ReadBookActivity.onClickReadAloud）
  Future<void> _onClickReadAloud() async {
    final aloud = ref.read(readAloudProvider);
    final notifier = ref.read(readAloudProvider.notifier);

    if (!aloud.isSpeaking) {
      if (_content.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('内容为空，无法朗读')),
        );
        return;
      }
      await notifier.start(
        chapterIndex: _currentChapterIndex,
        paragraphIndex: 0,
        textContent: _content,
      );
      return;
    }

    await notifier.toggle();
  }

  /// 后台朗读：退出阅读页，朗读继续（对应原项目 ReadAloudDialog llToBackstage -> finish）
  void _exitReaderWhileAloud() {
    if (!mounted) return;
    Navigator.pop(context);
  }

  void _changeFontSize() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('字体大小'),
        content: StatefulBuilder(
          builder: (context, setDialogState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Slider(
                value: _fontSize,
                min: 12,
                max: 30,
                divisions: 18,
                label: _fontSize.toStringAsFixed(0),
                onChanged: (value) {
                  setDialogState(() {
                    _fontSize = value;
                  });
                  setState(() {
                    _fontSize = value;
                  });
                },
              ),
              Text(
                '${_fontSize.toStringAsFixed(0)} px',
                style: TextStyle(fontSize: _fontSize),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _changeTheme() {
    final themes = [
      {'name': '米黄', 'bg': const Color(0xFFF5F5DC), 'text': Colors.black87},
      {'name': '白色', 'bg': Colors.white, 'text': Colors.black87},
      {'name': '绿色', 'bg': const Color(0xFFE0F2E9), 'text': Colors.black87},
      {'name': '夜间', 'bg': const Color(0xFF1a1a1a), 'text': Colors.white70},
    ];

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '选择主题',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: themes.map((theme) {
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _backgroundColor = theme['bg'] as Color;
                        _textColor = theme['text'] as Color;
                      });
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: theme['bg'] as Color,
                        border: Border.all(
                          color: _backgroundColor == theme['bg']
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade300,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          theme['name'] as String,
                          style: TextStyle(
                            color: theme['text'] as Color,
                            fontWeight: _backgroundColor == theme['bg']
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 调节屏幕亮度（对应原项目 ReadBookActivity Line 1224-1228）
  Future<void> _adjustBrightness() async {
    setState(() {
      _showMenu = false;
    });

    try {
      // 获取当前应用亮度（使用新 API）
      final currentBrightness = await ScreenBrightness().application;

      if (!mounted) return;

      // 显示亮度调节对话框
      await showDialog(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) {
            double brightness = currentBrightness;

            return AlertDialog(
              title: const Text('屏幕亮度'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Slider(
                    value: brightness,
                    min: 0.0,
                    max: 1.0,
                    divisions: 10,
                    label: '${(brightness * 100).round()}%',
                    onChanged: (value) async {
                      setDialogState(() {
                        brightness = value;
                      });
                      // 设置应用屏幕亮度（使用新 API）
                      await ScreenBrightness().setApplicationScreenBrightness(
                        value,
                      );
                    },
                  ),
                  Text(
                    '${(brightness * 100).round()}%',
                    style: const TextStyle(fontSize: 16),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    // 重置为系统亮度（使用新 API）
                    await ScreenBrightness().resetApplicationScreenBrightness();
                    // 对话框关闭时 dialogContext 会自动失效，无需 mounted 检查
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  },
                  child: const Text('重置'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('确定'),
                ),
              ],
            );
          },
        ),
      );

      print('TextReaderActivity - 亮度调节完成');
    } catch (e) {
      print('TextReaderActivity - 亮度调节失败: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('亮度调节失败: $e')));
    }
  }
}
