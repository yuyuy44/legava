/// 章节换源适配器 - 对应原项目 ChangeChapterSourceAdapter.kt
///
/// 功能：
/// - 显示搜索结果列表（书源名称、作者、最新章节）
/// - 支持评分（好评/差评）
/// - 支持长按菜单（置顶、置底、编辑、禁用、删除）
/// - 显示响应时间和当前章节字数
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_i18n.dart';

import 'dart:async';

/// 章节换源适配器回调接口
abstract class ChangeChapterSourceCallback {
  /// 旧书籍 URL（用于标记当前使用的书源）
  String? get oldBookUrl;

  /// 打开目录
  void openToc(SearchBook searchBook);

  /// 置顶书源
  void topSource(SearchBook searchBook);

  /// 置底书源
  void bottomSource(SearchBook searchBook);

  /// 编辑书源
  void editSource(SearchBook searchBook);

  /// 禁用书源
  void disableSource(SearchBook searchBook);

  /// 删除书源
  void deleteSource(SearchBook searchBook);

  /// 设置书源评分
  void setBookScore(SearchBook searchBook, int score);

  /// 获取书源评分
  int getBookScore(SearchBook searchBook);
}

/// 章节换源适配器
class ChangeChapterSourceAdapter extends StatelessWidget {
  final List<SearchBook> items;
  final ChangeChapterSourceCallback callback;

  // 静态缓存：Colors.grey.shadeXXX 非 const，每次 build 都会创建新对象，提取为 static final 避免重复分配
  static final Color _greyShade200 = Colors.grey.shade200;
  static final Color _greyShade300 = Colors.grey.shade300;
  static final Color _greyShade500 = Colors.grey.shade500;
  static final Color _greyShade600 = Colors.grey.shade600;
  static final Color _greyShade700 = Colors.grey.shade700;
  static final TextStyle _authorStyle = TextStyle(
    fontSize: 14,
    color: _greyShade600,
  );
  static final TextStyle _lastChapterStyle = TextStyle(
    fontSize: 13,
    color: _greyShade700,
  );
  static final TextStyle _originStyle = TextStyle(
    fontSize: 12,
    color: _greyShade500,
  );

  const ChangeChapterSourceAdapter({
    super.key,
    required this.items,
    required this.callback,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _buildItem(context, item);
      },
    );
  }

  Widget _buildItem(BuildContext context, SearchBook item) {
    final isCurrentSource = callback.oldBookUrl == item.bookUrl;
    final score = callback.getBookScore(item);

    return GestureDetector(
      onTap: () => callback.openToc(item),
      onLongPress: () => _showMenu(context, item),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: _greyShade200)),
        ),
        child: Row(
          children: [
            // 左侧：勾选图标（当前书源）
            if (isCurrentSource)
              const Icon(Icons.check, color: Colors.green, size: 20)
            else
              const SizedBox(width: 20),
            const SizedBox(width: 8),

            // 中间：书源信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 书源名称
                  Text(
                    item.originName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),

                  // 作者
                  Text(item.author, style: _authorStyle),
                  const SizedBox(height: 4),

                  // 最新章节
                  Text(
                    item.getDisplayLastChapterTitle(),
                    style: _lastChapterStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  // 当前章节字数和响应时间
                  if (AppConfig().changeSourceLoadWordCount &&
                      item.chapterWordCountText != null &&
                      item.chapterWordCountText!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        item.chapterWordCountText!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue.shade600,
                        ),
                      ),
                    ),

                  if (AppConfig().changeSourceLoadWordCount &&
                      item.respondTime >= 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        AppI18n.tFormat('response_time_arg', [
                          item.respondTime,
                        ]),
                        style: _originStyle,
                      ),
                    ),
                ],
              ),
            ),

            // 右侧：评分按钮
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 好评按钮
                IconButton(
                  icon: Icon(
                    Icons.thumb_up,
                    color: score > 0 ? Colors.red : _greyShade300,
                    size: 20,
                  ),
                  onPressed: () {
                    if (score > 0) {
                      callback.setBookScore(item, 0);
                    } else {
                      callback.setBookScore(item, 1);
                    }
                  },
                ),

                // 差评按钮
                IconButton(
                  icon: Icon(
                    Icons.thumb_down,
                    color: score < 0 ? Colors.blue : _greyShade300,
                    size: 20,
                  ),
                  onPressed: () {
                    if (score < 0) {
                      callback.setBookScore(item, 0);
                    } else {
                      callback.setBookScore(item, -1);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 显示长按菜单
  void _showMenu(BuildContext context, SearchBook searchBook) {
    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.arrow_upward),
                title: Text('top_source'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  callback.topSource(searchBook);
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_downward),
                title: Text('bottom_source'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  callback.bottomSource(searchBook);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit),
                title: Text('edit_book_source'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  callback.editSource(searchBook);
                },
              ),
              ListTile(
                leading: const Icon(Icons.block),
                title: Text('disable_book_source'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  callback.disableSource(searchBook);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: Text(
                  'delete_source'.getString(context),
                  style: const TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(context);
                  callback.deleteSource(searchBook);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
