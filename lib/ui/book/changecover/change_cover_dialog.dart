import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'change_cover_view_model.dart';

/// 封面更换对话框 - 对应原 Android 项目的 ChangeCoverDialog
class ChangeCoverDialog extends ConsumerStatefulWidget {
  final String bookName;
  final String bookAuthor;
  final Function(String coverUrl)? onCoverSelected; // 回调函数

  const ChangeCoverDialog({
    super.key,
    required this.bookName,
    required this.bookAuthor,
    this.onCoverSelected,
  });

  @override
  ConsumerState<ChangeCoverDialog> createState() => _ChangeCoverDialogState();
}

class _ChangeCoverDialogState extends ConsumerState<ChangeCoverDialog> {
  @override
  void initState() {
    super.initState();
    // 初始化只在 createState 时执行一次，避免 build 中重复调用导致抖动
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(changeCoverViewModelProvider.notifier)
          .init(widget.bookName, widget.bookAuthor);
    });
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(changeCoverViewModelProvider.notifier);
    final state = ref.watch(changeCoverViewModelProvider);

    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(8),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '更换封面',
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      state.isSearching ? Icons.stop : Icons.refresh,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                    tooltip: state.isSearching ? '停止搜索' : '重新搜索',
                    onPressed: () => notifier.toggleSearch(),
                  ),
                ],
              ),
            ),

            // 内容区域
            Expanded(
              child: state.error != null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('错误: ${state.error}'),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => notifier.startSearch(),
                            child: const Text('重试'),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(8),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 0.7,
                          ),
                      itemCount: state.searchBooks.length + 1, // +1 为默认封面
                      itemBuilder: (context, index) {
                        final SearchBook searchBook;

                        if (index == 0) {
                          // 第一个是默认封面选项
                          searchBook = notifier.getDefaultCover();
                        } else {
                          searchBook = state.searchBooks[index - 1];
                        }

                        final isDefaultCover =
                            searchBook.coverUrl == 'use_default_cover';

                        return GestureDetector(
                          onTap: () {
                            final coverUrl = isDefaultCover
                                ? ''
                                : (searchBook.coverUrl ?? '');
                            widget.onCoverSelected?.call(coverUrl);
                            Navigator.pop(context);
                          },
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 封面图片
                                Expanded(
                                  child: isDefaultCover
                                      ? Container(
                                          color: Colors.grey[200],
                                          child: const Icon(
                                            Icons.image,
                                            size: 48,
                                            color: Colors.grey,
                                          ),
                                        )
                                      : searchBook.coverUrl != null &&
                                            searchBook.coverUrl!.isNotEmpty
                                      ? Image(
                                          image: ResizeImage(
                                            NetworkImage(searchBook.coverUrl!),
                                            width: 360,
                                          ),
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) {
                                                return Container(
                                                  color: Colors.grey[200],
                                                  child: const Icon(
                                                    Icons.broken_image,
                                                    color: Colors.grey,
                                                  ),
                                                );
                                              },
                                        )
                                      : Container(
                                          color: Colors.grey[200],
                                          child: const Icon(
                                            Icons.image_not_supported,
                                            color: Colors.grey,
                                          ),
                                        ),
                                ),

                                // 书源名称
                                Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Text(
                                    searchBook.originName,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // 底部进度条
            if (state.isSearching) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
