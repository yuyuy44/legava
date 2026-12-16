/// 导入 URL 对话框 - 支持历史记录和自动补全（对应原项目 showImportDialog）
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/history_toggle.dart';
import 'package:legava/ui/widget/dialog/keyboard_safe_dialog.dart';
import 'package:legava/utils/import_url_cache.dart';
import 'package:legava/utils/string_extensions.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 导入 URL 对话框（对应原项目 showImportDialog）
///
/// 支持历史记录筛选、删除单条历史记录
class ImportUrlDialog extends StatefulWidget {
  /// 对话框标题
  final String title;

  /// 输入框提示文字
  final String hintText;

  /// ImportUrlCache 的缓存 key
  final String cacheKey;

  const ImportUrlDialog({
    super.key,
    required this.title,
    required this.hintText,
    required this.cacheKey,
  });

  @override
  State<ImportUrlDialog> createState() => _ImportUrlDialogState();
}

class _ImportUrlDialogState extends State<ImportUrlDialog> {
  late TextEditingController _controller;
  late List<String> _allUrls;

  /// 过滤后的 URL 列表，用 ValueNotifier 局部重建历史列表区域
  /// 避免每次输入都 setState 重建整个 Dialog（对应原项目 AutoCompleteTextView 局部刷新）
  late final ValueNotifier<List<String>> _filteredUrlsNotifier;

  @override
  void initState() {
    super.initState();
    _allUrls = ImportUrlCache.getUrls(widget.cacheKey);
    _filteredUrlsNotifier = ValueNotifier<List<String>>(List.from(_allUrls));
    _controller = TextEditingController();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _filteredUrlsNotifier.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final text = _controller.text.toLowerCase();
    if (text.isEmpty) {
      _filteredUrlsNotifier.value = List.from(_allUrls);
    } else {
      _filteredUrlsNotifier.value = _allUrls
          .where((url) => url.toLowerCase().contains(text))
          .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardSafeDialog(
      child: AlertDialog(
        title: Text(widget.title),
        content: KeyboardSafeContent(
          child: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                // 历史 URL 列表（对应原项目 editView.setFilterValues(cacheUrls)）
                // 用 ValueListenableBuilder 局部重建，避免输入时 setState 重建整个 Dialog
                ValueListenableBuilder<List<String>>(
                  valueListenable: _filteredUrlsNotifier,
                  builder: (context, filteredUrls, _) {
                    if (_allUrls.isEmpty) return const SizedBox.shrink();
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 8),
                        const Divider(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'history_record'.getString(context),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            HistoryToggle(
                              onSettingsChanged: () => setState(() {}),
                            ),
                          ],
                        ),
                        Visibility(
                          visible: AppConfig.instance.showSearchHistory,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: SizedBox(
                            height: 180,
                            child: ListView.builder(
                              itemCount: filteredUrls.length,
                              itemBuilder: (context, index) {
                                final url = filteredUrls[index];
                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    url,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    onPressed: () {
                                      // 删除单条历史记录（对应原项目 editView.delCallBack）
                                      ImportUrlCache.removeUrl(
                                        widget.cacheKey,
                                        url,
                                      );
                                      _allUrls.remove(url);
                                      // 触发重新过滤（对应原项目 editView.notify filter）
                                      _onTextChanged();
                                    },
                                  ),
                                  onTap: () {
                                    // 选择历史 URL 填入输入框
                                    _controller.text = url;
                                    _controller.selection =
                                        TextSelection.fromPosition(
                                          TextPosition(offset: url.length),
                                        );
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              final url = _controller.text.trim();
              if (url.isNotEmpty) {
                if (url.isAbsUrl()) {
                  ImportUrlCache.addUrl(widget.cacheKey, url);
                }
                Navigator.pop(context, url);
              }
            },
            child: Text('import_str'.getString(context)),
          ),
        ],
      ),
    );
  }
}
