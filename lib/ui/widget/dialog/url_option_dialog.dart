/// URL 选项对话框 - 对应原项目的 UrlOptionDialog.kt (51行)
///
/// 功能：
/// - 编辑 URL 请求选项
/// - 支持 Method/Charset/Headers/Body/Retry/Type/WebJs/Js
/// - 支持 useWebView 开关
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/app_const.dart'; // AppConst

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
  String _headers = '';
  String _body = '';
  String _retry = '';
  String _type = '';
  String _webJs = '';
  String _js = '';

  // 过滤器值（对齐原项目 Line 29-30）
  final List<String> _methodFilters = ['POST', 'GET'];
  final List<String> _charsetFilters =
      AppConst.charsets; // 对应原项目 AppConst.charsets

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.9,
        child: Column(
          children: [
            // Toolbar
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  const Text(
                    'URL Options',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.check, color: Colors.white),
                    onPressed: _saveOptions,
                    tooltip: '保存',
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // useWebView
                    SwitchListTile(
                      title: const Text('Use WebView'),
                      value: _useWebView,
                      onChanged: (value) {
                        setState(() {
                          _useWebView = value;
                        });
                      },
                    ),

                    const Divider(),

                    // method
                    _buildDropdownField('Method', _method, _methodFilters, (
                      value,
                    ) {
                      setState(() {
                        _method = value ?? 'GET';
                      });
                    }),

                    // charset
                    _buildDropdownField('Charset', _charset, _charsetFilters, (
                      value,
                    ) {
                      setState(() {
                        _charset = value ?? '';
                      });
                    }),

                    // headers
                    _buildTextField(
                      'Headers',
                      _headers,
                      maxLines: 3,
                      onChanged: (value) {
                        setState(() {
                          _headers = value;
                        });
                      },
                    ),

                    // body
                    _buildTextField(
                      'Body',
                      _body,
                      maxLines: 5,
                      onChanged: (value) {
                        setState(() {
                          _body = value;
                        });
                      },
                    ),

                    // retry
                    _buildTextField(
                      'Retry',
                      _retry,
                      onChanged: (value) {
                        setState(() {
                          _retry = value;
                        });
                      },
                    ),

                    // type
                    _buildTextField(
                      'Type',
                      _type,
                      onChanged: (value) {
                        setState(() {
                          _type = value;
                        });
                      },
                    ),

                    // webJs
                    _buildTextField(
                      'WebJs',
                      _webJs,
                      maxLines: 3,
                      onChanged: (value) {
                        setState(() {
                          _webJs = value;
                        });
                      },
                    ),

                    // js
                    _buildTextField(
                      'Js',
                      _js,
                      maxLines: 3,
                      onChanged: (value) {
                        setState(() {
                          _js = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
    String label,
    String value, {
    int maxLines = 1,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        maxLines: maxLines,
        controller: TextEditingController(text: value),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildDropdownField(
    String label,
    String value,
    List<String> items,
    ValueChanged<String?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        initialValue: items.contains(value) ? value : null,
        items: items.map((item) {
          return DropdownMenuItem(value: item, child: Text(item));
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }

  void _saveOptions() {
    // 构建 URL 选项对象（对应原项目 Line 37-48: getUrlOption()）
    final urlOption = {
      'useWebView': _useWebView,
      'method': _method,
      'charset': _charset,
      'headers': _headers,
      'body': _body,
      'retry': _retry,
      'type': _type,
      'webJs': _webJs,
      'js': _js,
    };

    // 转换为 JSON 字符串（对应原项目 Line 32: GSON.toJson(getUrlOption())）
    final jsonOptions = jsonEncode(urlOption);

    widget.callback?.onSuccess(jsonOptions);
    Navigator.of(context).pop();
  }
}
