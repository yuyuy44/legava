import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/constants/book_type.dart';
import 'package:legado_flutter/ui/book/changecover/change_cover_dialog.dart';
import 'package:legado_flutter/helpers/book/book_help.dart'; // BookHelp
import 'package:legado_flutter/models/read_book.dart'; // readBookProvider
import 'package:image_picker/image_picker.dart'; // ImagePicker
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart'; // getApplicationDocumentsDirectory
import 'dart:io';
import 'package:legado_flutter/utils/md5_utils.dart'; // MD5Utils
import 'book_info_edit_view_model.dart';

/// 书籍编辑页面 - 对应原 Android 项目的 BookInfoEditActivity
class BookInfoEditActivity extends ConsumerStatefulWidget {
  final String bookUrl;

  const BookInfoEditActivity({super.key, required this.bookUrl});

  @override
  ConsumerState<BookInfoEditActivity> createState() =>
      _BookInfoEditActivityState();
}

class _BookInfoEditActivityState extends ConsumerState<BookInfoEditActivity> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _authorController = TextEditingController();
  final _coverUrlController = TextEditingController();
  final _introController = TextEditingController();
  int _selectedType = 0; // 0=text, 1=audio, 2=image
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    // 加载书籍信息
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookInfoEditProvider.notifier).loadBook(widget.bookUrl);
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _authorController.dispose();
    _coverUrlController.dispose();
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookInfoEditProvider);

    // 当书籍数据加载完成后，更新表单
    if (state.book != null && !_initialized) {
      _updateFormFromBook(state.book!);
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('编辑书籍'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: '保存',
            onPressed: state.isLoading ? null : _saveData,
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
          ? Center(child: Text('错误: ${state.error}'))
          : state.book == null
          ? const Center(child: Text('未找到书籍'))
          : _buildForm(state.book!),
    );
  }

  /// 从书籍数据更新表单
  void _updateFormFromBook(Book book) {
    _nameController.text = book.name;
    _authorController.text = book.author;
    _coverUrlController.text = book.getDisplayCover() ?? '';
    _introController.text = book.getDisplayIntro() ?? '';

    // 设置书籍类型
    if (book.isImage) {
      _selectedType = 2;
    } else if (book.isAudio) {
      _selectedType = 1;
    } else {
      _selectedType = 0;
    }
  }

  /// 构建表单（对应原项目 activity_book_info_edit.xml）
  Widget _buildForm(Book book) {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 封面与书名/作者水平排列（对应原项目第一个 LinearLayout horizontal）
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 左侧封面 90x130（对应原项目 iv_cover 90dp x 130dp）
                GestureDetector(
                  onTap: () => _showChangeCoverDialog(book),
                  child: Container(
                    width: 90,
                    height: 130,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.network(
                        book.getDisplayCover() ?? '',
                        cacheWidth: 180,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(Icons.broken_image, size: 40),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                // 右侧书名/作者输入框（对应原项目右侧 LinearLayout vertical）
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Column(
                      children: [
                        // 书名输入框（对应原项目 til_book_name，下划线风格）
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: '书名',
                            border: UnderlineInputBorder(),
                            enabledBorder: UnderlineInputBorder(),
                            focusedBorder: UnderlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return '请输入书名';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 8),
                        // 作者输入框（对应原项目 til_book_author，下划线风格）
                        TextFormField(
                          controller: _authorController,
                          decoration: const InputDecoration(
                            labelText: '作者',
                            border: UnderlineInputBorder(),
                            enabledBorder: UnderlineInputBorder(),
                            focusedBorder: UnderlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return '请输入作者';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 书籍类型行（对应原项目 书籍类型 Spinner 行，水平排列：标签 + Spinner）
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 7, right: 3),
                    child: Text('书籍类型'),
                  ),
                  DropdownButton<int>(
                    value: _selectedType,
                    underline: Container(
                      height: 1,
                      color: Colors.grey,
                    ),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('文本')),
                      DropdownMenuItem(value: 1, child: Text('音频')),
                      DropdownMenuItem(value: 2, child: Text('漫画')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedType = value;
                        });
                      }
                    },
                  ),
                ],
              ),
            ),

            // 封面 URL 输入框（对应原项目 til_cover_url，下划线风格）
            TextFormField(
              controller: _coverUrlController,
              decoration: const InputDecoration(
                labelText: '封面路径',
                border: UnderlineInputBorder(),
                enabledBorder: UnderlineInputBorder(),
                focusedBorder: UnderlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
            ),

            // 封面操作按钮行（对应原项目 StrokeTextView 行：选择本地图片 / 换封面来源 / 刷新封面）
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              child: Row(
                children: [
                  // 选择本地图片（对应原项目 tv_select_cover StrokeTextView）
                  _buildStrokeTextButton(
                    text: '选择本地图片',
                    onTap: () => _selectCoverImage(),
                  ),
                  const SizedBox(width: 10),
                  // 换封面来源（对应原项目 tv_change_cover StrokeTextView）
                  _buildStrokeTextButton(
                    text: '换封面来源',
                    onTap: () => _showChangeCoverDialog(book),
                  ),
                  const SizedBox(width: 10),
                  // 刷新封面（对应原项目 tv_refresh_cover StrokeTextView）
                  _buildStrokeTextButton(
                    text: '刷新封面',
                    onTap: () {
                      setState(() {
                        book.customCoverUrl = _coverUrlController.text;
                      });
                    },
                  ),
                ],
              ),
            ),

            // 简介输入框（对应原项目 til_book_jj，下划线风格）
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextFormField(
                controller: _introController,
                decoration: const InputDecoration(
                  labelText: '简介',
                  border: UnderlineInputBorder(),
                  enabledBorder: UnderlineInputBorder(),
                  focusedBorder: UnderlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建 StrokeTextView 风格按钮（对应原项目 StrokeTextView：带边框的文字按钮）
  Widget _buildStrokeTextButton({
    required String text,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).hintColor),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).textTheme.bodyMedium?.color,
          ),
        ),
      ),
    );
  }

  /// 保存数据
  Future<void> _saveData() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final book = ref.read(bookInfoEditProvider).book;
    if (book == null) return;

    // 保存旧书籍副本（用于 BookHelp.updateCacheFolder）（对应原项目 Line 256）
    final oldBook = book.copyWith();

    // 更新书籍信息
    book.name = _nameController.text;
    book.author = _authorController.text;

    // 更新书籍类型（对应原项目 Line 264-278）
    final local = book.isLocal ? BookType.local : 0;
    int bookType;
    switch (_selectedType) {
      case 2:
        bookType = BookType.image | local;
        break;
      case 1:
        bookType = BookType.audio | local;
        break;
      default:
        bookType = BookType.text | local;
    }
    book.removeType([
      BookType.local,
      BookType.image,
      BookType.audio,
      BookType.text,
    ]);
    book.addType([bookType]);

    // 更新自定义封面 URL
    final customCoverUrl = _coverUrlController.text;
    book.customCoverUrl = customCoverUrl == book.coverUrl
        ? null
        : customCoverUrl;

    // 更新自定义简介
    final customIntro = _introController.text;
    book.customIntro = customIntro == book.intro ? null : customIntro;

    try {
      // 更新缓存文件夹（对应原项目 Line 291）
      await BookHelp.updateCacheFolder(oldBook, book);

      // 通知 ReadBook 书籍信息已更新（对应原项目 Line 27-29）
      ref.read(readBookProvider.notifier).updateBook(book);

      await ref.read(bookInfoEditProvider.notifier).saveBook(book);

      if (!mounted) return;

      // 返回结果
      Navigator.of(context).pop(true);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('保存成功')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('保存失败: $e')));
    }
  }

  /// 显示更换封面对话框
  Future<void> _showChangeCoverDialog(Book book) async {
    await showDialog(
      context: context,
      builder: (context) => ChangeCoverDialog(
        bookName: book.name,
        bookAuthor: book.author,
        onCoverSelected: (coverUrl) {
          if (mounted) {
            setState(() {
              book.customCoverUrl = coverUrl;
              _coverUrlController.text = coverUrl;
            });
            Navigator.of(context).pop();
          }
        },
      ),
    );
  }

  /// 选择封面图片（对应原项目 Line 334）
  Future<void> _selectCoverImage() async {
    try {
      // 1. 使用 image_picker 选择图片
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);

      if (pickedFile == null) return;

      // 2. 保存图片到 covers 目录
      final book = ref.read(bookInfoEditProvider).book;
      if (book == null) return;

      // 获取应用文档目录
      final appDocDir = await getApplicationDocumentsDirectory();
      final coverDir = Directory('${appDocDir.path}/covers');
      if (!await coverDir.exists()) {
        await coverDir.create(recursive: true);
      }

      // 3. 使用 MD5 命名文件（对应原项目 Line 156-157）
      final sourceFile = File(pickedFile.path);
      final fileBytes = await sourceFile.readAsBytes();
      final md5Hash = MD5Utils.md5EncodeFile(fileBytes);
      final extension = path.extension(pickedFile.path);
      final fileName = '$md5Hash$extension';
      final coverPath = '${coverDir.path}/$fileName';

      // 复制文件
      await sourceFile.copy(coverPath);

      // 4. 更新封面 URL
      setState(() {
        _coverUrlController.text = coverPath;
      });

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('封面图片已选择')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('选择图片失败: $e')));
    }
  }
}

/// Book 扩展方法
extension BookExtension on Book {
  /// 获取显示封面（优先使用自定义封面）
  String getDisplayCover() {
    return customCoverUrl ?? coverUrl ?? '';
  }

  /// 获取显示简介（优先使用自定义简介）
  String getDisplayIntro() {
    return customIntro ?? intro ?? '';
  }

  /// 是否为本地书籍
  bool get isLocal => (type & BookType.local) != 0;

  /// 是否为音频书籍
  bool get isAudio => (type & BookType.audio) != 0;

  /// 是否为漫画书籍
  bool get isImage => (type & BookType.image) != 0;
}
