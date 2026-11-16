import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/ui/book/changecover/change_cover_dialog.dart';
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/view_models/read_book.dart'; // readBookProvider
import 'package:legava/ui/widget/image/cover_image_view.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:image_picker/image_picker.dart'; // ImagePicker
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart'; // getApplicationDocumentsDirectory

import 'dart:io';

import 'package:legava/utils/md5_utils.dart'; // MD5Utils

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

  /// 表单初始值快照，用于判断是否有未保存改动
  String? _initialName;
  String? _initialAuthor;
  String? _initialCoverUrl;
  String? _initialIntro;
  int? _initialType;

  /// 是否存在未保存的改动
  bool get _hasChanges {
    // 书籍尚未加载完成时无从比较，视为无改动
    if (_initialName == null) return false;
    return _nameController.text != _initialName ||
        _authorController.text != _initialAuthor ||
        _coverUrlController.text != _initialCoverUrl ||
        _introController.text != _initialIntro ||
        _selectedType != _initialType;
  }

  @override
  void initState() {
    super.initState();
    // 加载书籍信息
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(bookInfoEditViewModelProvider.notifier)
            .loadBook(widget.bookUrl),
      );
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
    final state = ref.watch(bookInfoEditViewModelProvider);

    // 当书籍数据加载完成后，更新表单
    if (state.book != null && !_initialized) {
      _updateFormFromBook(state.book!);
      _initialized = true;
    }

    return PopScope(
      // 有未保存改动时先拦截返回，交由确认对话框决定，
      // 避免用户改了书名/简介后误触返回键直接丢失编辑内容。
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          unawaited(_showExitConfirmDialog());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('book_info_edit'.getString(context)),
          actions: [
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: 'action_save'.getString(context),
              onPressed: state.isLoading ? null : _saveData,
            ),
          ],
        ),
        body: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : state.error != null
            ? EmptyView(text: I18nFmt.errorArg(state.error))
            : state.book == null
            ? EmptyView(text: 'book_not_found'.getString(context))
            : _buildForm(state.book!),
      ),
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

    // 记录初始值，供返回时判断是否有未保存改动
    _initialName = _nameController.text;
    _initialAuthor = _authorController.text;
    _initialCoverUrl = _coverUrlController.text;
    _initialIntro = _introController.text;
    _initialType = _selectedType;
  }

  /// 有未保存改动时返回键的确认（与书源编辑页行为一致）
  Future<void> _showExitConfirmDialog() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppI18n.t('exit')),
        content: Text(AppI18n.t('exit_no_save')),
        actions: [
          // "否" - 退出页面
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(AppI18n.t('no')),
          ),
          // "是" - 留下继续编辑
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppI18n.t('yes')),
          ),
        ],
      ),
    );

    if (shouldExit == true && mounted) {
      Navigator.of(context).pop();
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
                    child: CoverImageView(
                      imageUrl: book.getDisplayCover(),
                      name: book.name,
                      author: book.author,
                      radius: 4,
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
                          decoration: InputDecoration(
                            labelText: 'book_name'.getString(context),
                            border: const UnderlineInputBorder(),
                            enabledBorder: const UnderlineInputBorder(),
                            focusedBorder: const UnderlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppI18n.t('please_input_book_name');
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 8),
                        // 作者输入框（对应原项目 til_book_author，下划线风格）
                        TextFormField(
                          controller: _authorController,
                          decoration: InputDecoration(
                            labelText: 'author'.getString(context),
                            border: const UnderlineInputBorder(),
                            enabledBorder: const UnderlineInputBorder(),
                            focusedBorder: const UnderlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppI18n.t('please_input_author');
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
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 7, right: 3),
                    child: Text('book_type'.getString(context)),
                  ),
                  DropdownButton<int>(
                    value: _selectedType,
                    underline: Container(height: 1, color: Colors.grey),
                    items: [
                      DropdownMenuItem(
                        value: 0,
                        child: Text('text_type'.getString(context)),
                      ),
                      DropdownMenuItem(
                        value: 1,
                        child: Text('audio'.getString(context)),
                      ),
                      DropdownMenuItem(
                        value: 2,
                        child: Text('image_type'.getString(context)),
                      ),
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
              decoration: InputDecoration(
                labelText: 'cover_path'.getString(context),
                border: const UnderlineInputBorder(),
                enabledBorder: const UnderlineInputBorder(),
                focusedBorder: const UnderlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),

            // 封面操作按钮行（对应原项目 StrokeTextView 行：选择本地图片 / 换封面来源 / 刷新封面）
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              child: Row(
                children: [
                  // 选择本地图片（对应原项目 tv_select_cover StrokeTextView）
                  _buildStrokeTextButton(
                    text: 'select_local_image'.getString(context),
                    onTap: () => _selectCoverImage(),
                  ),
                  const SizedBox(width: 10),
                  // 换封面来源（对应原项目 tv_change_cover StrokeTextView）
                  _buildStrokeTextButton(
                    text: 'change_cover_source'.getString(context),
                    onTap: () => _showChangeCoverDialog(book),
                  ),
                  const SizedBox(width: 10),
                  // 刷新封面（对应原项目 tv_refresh_cover StrokeTextView）
                  _buildStrokeTextButton(
                    text: 'refresh_cover'.getString(context),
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
                decoration: InputDecoration(
                  labelText: 'book_intro'.getString(context),
                  border: const UnderlineInputBorder(),
                  enabledBorder: const UnderlineInputBorder(),
                  focusedBorder: const UnderlineInputBorder(),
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

    final book = ref.read(bookInfoEditViewModelProvider).book;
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

    // 书名/作者变了才需要同步书签与阅读记录（对应上游 Line 156-166）
    final metadataChanged =
        oldBook.name != book.name || oldBook.author != book.author;
    var syncMetadata = AppConfig.instance.bookMetadataSync == 'always';
    if (metadataChanged && AppConfig.instance.bookMetadataSync == 'ask') {
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('book_metadata_sync'.getString(ctx)),
          content: Text('book_metadata_sync_question'.getString(ctx)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('book_metadata_sync_always'.getString(ctx)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('book_metadata_sync_never'.getString(ctx)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel'.getString(ctx)),
            ),
          ],
        ),
      );
      // 取消：整个保存放弃，留在编辑页（与上游 neutralButton 一致）
      if (choice == null || !mounted) return;
      syncMetadata = choice;
    }

    try {
      // 更新缓存文件夹（对应原项目 Line 291）
      await BookHelp.updateCacheFolder(oldBook, book);

      // 通知 ReadBook 书籍信息已更新（对应原项目 Line 27-29）
      ref.read(readBookProvider.notifier).updateBook(book);

      await ref
          .read(bookInfoEditViewModelProvider.notifier)
          .saveBook(book, oldBook: oldBook, synchronizeMetadata: syncMetadata);

      if (!mounted) return;

      // 返回结果
      Navigator.of(context).pop(true);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppI18n.t('save_success'))));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(I18nFmt.saveFailedArg(e))),
      );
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
      final book = ref.read(bookInfoEditViewModelProvider).book;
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.t('cover_image_selected'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.selectImageFailedArg(e)),
        ),
      );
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
