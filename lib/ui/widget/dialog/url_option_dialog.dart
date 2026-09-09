/// URL 选项对话框 - 对应原项目的 UrlOptionDialog.kt (51行)
///
/// 功能：
/// - 编辑 URL 请求选项
/// - 支持 Method/Charset/Headers/Body/Retry/Type/WebJs/Js
/// - 支持 useWebView 开关
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:legava_flutter/constants/app_const.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

/// URL 选项回调接口
abstract class UrlOptionCallback {
  /// 成功回调（返回 JSON 字符串）
  void onSuccess(String jsonOptions);
}

/// URL 选项对话框
class UrlOptionDialog extends StatefulWidget {
  /// 回调接口
  final UrlOptionCallback? callback;

  const UrlOptionDialog({super.key, this.callback});

  @override
  State<UrlOptionDialog> createState() => _UrlOptionDialogState();
}

class _UrlOptionDialogState extends State<UrlOptionDialog> {
  // 对齐原项目 Line 38-48: AnalyzeUrl.UrlOption 字段
  bool _useWebView = false;
  String _method = 'GET';
  String _charset = '';
  // 文本字段使用 controller 避免重建时丢失焦点
  late final TextEditingController _headersController;
  late final TextEditingController _bodyController;
  late final TextEditingController _typeController;
  late final TextEditingController _retryController;
  late final TextEditingController _webJsController;
  late final TextEditingController _jsController;

  // 过滤器值（对齐原项目 Line 29-30）
  final List<String> _methodFilters = ['POST', 'GET'];
  final List<String> _charsetFilters =
      AppConst.charsets; // 对应原项目 AppConst.charsets

  @override
  void initState() {
    super.initState();
    _headersController = TextEditingController();
    _bodyController = TextEditingController();
    _typeController = TextEditingController();
    _retryController = TextEditingController();
    _webJsController = TextEditingController();
    _jsController = TextEditingController();
  }

  @override
  void dispose() {
    _headersController.dispose();
    _bodyController.dispose();
    _typeController.dispose();
    _retryController.dispose();
    _webJsController.dispose();
    _jsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 UrlOptionDialog.kt Line 20: setLayout(1f, MATCH_PARENT)
    final screen = MediaQuery.of(context).size;
    return Dialog(
      child: SizedBox(
        width: screen.width,
        height: screen.height,
        child: Column(
          children: [
            // 标题行（对齐原项目 XML Line 18-45: url_option 标题 + tv_ok）
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 4, 10),
              child: Row(
                children: [
                  const Text(
                    'Url parameter',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _saveOptions,
                    child: Text(AppI18n.t('ok')),
                  ),
                ],
              ),
            ),

            // Content（对齐原项目 XML 字段顺序: useWebView → method → charset →
            // headers → body → type → retry → webJs → js）
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ThemeCheckBox cb_use_web_view（对齐原项目 XML Line 57-62）
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(AppI18n.t('use_web_view')),
                      value: _useWebView,
                      onChanged: (value) {
                        setState(() {
                          _useWebView = value ?? false;
                        });
                      },
                    ),

                    // method（AutoCompleteTextView，对齐原项目 XML Line 64-76）
                    _buildAutocompleteField(
                      'method',
                      _method,
                      _methodFilters,
                      (value) {
                        _method = value;
                      },
                    ),

                    // charset（AutoCompleteTextView，对齐原项目 XML Line 78-90）
                    _buildAutocompleteField(
                      'charset',
                      _charset,
                      _charsetFilters,
                      (value) {
                        _charset = value;
                      },
                    ),

                    // headers（对齐原项目 XML Line 92-104）
                    _buildTextField('headers', _headersController),

                    // body（对齐原项目 XML Line 106-118）
                    _buildTextField('body', _bodyController, maxLines: 5),

                    // type（对齐原项目 XML Line 120-132，type 在 retry 之前）
                    _buildTextField('type', _typeController),

                    // retry（对齐原项目 XML Line 134-147，number 输入）
                    _buildTextField(
                      'retry',
                      _retryController,
                      keyboardType: TextInputType.number,
                    ),

                    // webJs（对齐原项目 XML Line 149-161）
                    _buildTextField('webJs', _webJsController, maxLines: 3),

                    // js（对齐原项目 XML Line 163-175）
                    _buildTextField('js', _jsController, maxLines: 3),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 文本输入字段（对齐原项目 TextInputLayout + AutoCompleteTextView 普通输入）
  Widget _buildTextField(
    String hint,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        maxLines: maxLines,
        keyboardType: keyboardType,
      ),
    );
  }

  /// 自动补全字段（对齐原项目 AutoCompleteTextView + setFilterValues）
  Widget _buildAutocompleteField(
    String hint,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Autocomplete<String>(
        initialValue: TextEditingValue(text: value),
        optionsBuilder: (textEditingValue) {
          final text = textEditingValue.text.toLowerCase();
          if (text.isEmpty) return options;
          return options
              .where((o) => o.toLowerCase().contains(text))
              .toList();
        },
        fieldViewBuilder:
            (context, fieldController, focusNode, onFieldSubmitted) {
          return TextField(
            controller: fieldController,
            focusNode: focusNode,
            decoration: InputDecoration(
              hintText: hint,
              border: const OutlineInputBorder(),
            ),
            onChanged: onChanged,
            onSubmitted: (_) => onFieldSubmitted(),
          );
        },
        onSelected: onChanged,
      ),
    );
  }

  void _saveOptions() {
    // 构建 URL 选项对象（对应原项目 Line 37-48: getUrlOption()）
    final urlOption = {
      'useWebView': _useWebView,
      'method': _method,
      'charset': _charset,
      'headers': _headersController.text,
      'body': _bodyController.text,
      'retry': _retryController.text,
      'type': _typeController.text,
      'webJs': _webJsController.text,
      'js': _jsController.text,
    };

    // 转换为 JSON 字符串（对应原项目 Line 32: GSON.toJson(getUrlOption())）
    final jsonOptions = jsonEncode(urlOption);

    widget.callback?.onSuccess(jsonOptions);
    Navigator.of(context).pop();
  }
}
