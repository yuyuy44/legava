import 'package:flutter/material.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/dao/book_chapter_dao.dart';
import 'package:legado_flutter/constants/constants.dart';
import 'package:legado_flutter/models/local_book/text_file.dart';
import 'package:legado_flutter/models/local_book/epub_file.dart';
import 'package:legado_flutter/models/local_book/pdf_file.dart';
import 'package:legado_flutter/models/local_book/mobi_file.dart';
import 'package:legado_flutter/models/local_book/umd_file.dart';

/// 文本阅读器界面 - 对应原 Android 项目的 BookReadActivity
class TextReaderActivity extends StatefulWidget {
  final Book book;
  final int? initialChapterIndex;

  const TextReaderActivity({
    super.key,
    required this.book,
    this.initialChapterIndex,
  });

  @override
  State<TextReaderActivity> createState() => _TextReaderActivityState();
}

class _TextReaderActivityState extends State<TextReaderActivity> {
  final BookChapterDao _chapterDao = appDb.bookChapterDao;

  int _currentChapterIndex = 0;
  String _content = '';
  bool _isLoading = true;
  bool _showMenu = false;

  // 阅读设置
  double _fontSize = 18.0;
  Color _backgroundColor = const Color(0xFFF5F5DC); // 米黄色背景
  Color _textColor = Colors.black87;

  @override
  void initState() {
    super.initState();
    _currentChapterIndex =
        widget.initialChapterIndex ?? widget.book.durChapterIndex;
    _loadChapter();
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
        // TODO: 从网络书源加载章节内容
        await Future.delayed(const Duration(milliseconds: 500));
        content =
            '''
这是第${_currentChapterIndex + 1}章的内容。

Lorem ipsum dolor sit amet, consectetur adipiscing elit. Sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.

TODO: 这里将显示从书源解析的真实章节内容。

功能待实现：
1. 网络书源章节加载
2. 章节缓存管理
3. 预加载下一章
        ''';
      }

      if (mounted) {
        setState(() {
          _content = content;
          _isLoading = false;
        });

        // TODO: 保存阅读进度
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

  Future<void> _saveReadingProgress() async {
    // TODO: 保存阅读进度到数据库
    // 更新 book 的 durChapterIndex, durChapterPos, durChapterTime
    print('保存阅读进度: 章节=$_currentChapterIndex');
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
                // TODO: 添加书签
                _addBookmark();
              },
              tooltip: '书签',
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'toc':
                    // TODO: 打开目录
                    _openToc();
                    break;
                  case 'settings':
                    // TODO: 阅读设置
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
                  onPressed: () {
                    // TODO: TTS朗读
                    _startTTS();
                  },
                  tooltip: '朗读',
                ),
                IconButton(
                  icon: const Icon(Icons.format_size),
                  onPressed: () {
                    // TODO: 调整字体
                    _changeFontSize();
                  },
                  tooltip: '字体',
                ),
                IconButton(
                  icon: const Icon(Icons.palette),
                  onPressed: () {
                    // TODO: 切换主题
                    _changeTheme();
                  },
                  tooltip: '主题',
                ),
                IconButton(
                  icon: const Icon(Icons.light_mode),
                  onPressed: () {
                    // TODO: 调节亮度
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

  void _addBookmark() {
    // TODO: 实现添加书签功能
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('添加书签功能开发中')));
  }

  void _openToc() {
    // TODO: 打开目录页面
    setState(() {
      _showMenu = false;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('目录功能开发中')));
  }

  void _showSettings() {
    // TODO: 显示阅读设置对话框
    setState(() {
      _showMenu = false;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('设置功能开发中')));
  }

  void _startTTS() {
    // TODO: 启动TTS朗读
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('TTS朗读功能开发中')));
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
    // TODO: 显示主题选择对话框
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

  void _adjustBrightness() {
    // TODO: 调节屏幕亮度
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('亮度调节功能开发中')));
  }
}
