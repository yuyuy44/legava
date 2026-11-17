import 'dart:convert';

/// 启动公告解析结果
typedef StartupMessage = ({bool shouldShow, String content, String? id});

/// 解析网络下发的启动公告内容
///
/// 支持两种格式（便于后续简单快速地发一条纯文本公告）：
///
/// 1. JSON 对象，字段均可选：
///    ```json
///    {"show": true, "id": "2026-11-17", "content": "## 公告\n正文"}
///    ```
///    - `show`：是否弹窗；缺省 true。**只有显式 false 才不弹**
///    - `id`：去重标识；与本地已展示 id 相同则跳过。缺省不去重
///    - `content`：Markdown 正文；空串等同 show=false
///
/// 2. 纯 Markdown 文本：非空即弹，不去重。
///
/// JSON 解析失败（例如服务端临时返回 HTML 错误页）时按纯文本处理，
/// 但 HTML 页通常不该弹给用户，所以若文本以 `<` 开头则直接丢弃。
StartupMessage parseStartupMessage(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return (shouldShow: false, content: '', id: null);

  try {
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) {
      final show = decoded['show'];
      final shouldShow = show is bool ? show : show != false;
      final content = (decoded['content'] ?? '').toString().trim();
      final id = decoded['id']?.toString().trim();
      return (
        shouldShow: shouldShow && content.isNotEmpty && !_looksLikeHtml(content),
        content: shouldShow ? content : '',
        id: id == null || id.isEmpty ? null : id,
      );
    }
  } catch (_) {
    // 不是 JSON：退化为纯 Markdown
  }

  if (_looksLikeHtml(text)) {
    return (shouldShow: false, content: '', id: null);
  }
  return (shouldShow: true, content: text, id: null);
}

/// 服务端错误页/占位 HTML 不应作为公告弹出
bool _looksLikeHtml(String text) =>
    text.startsWith('<') && text.contains(RegExp(r'</?[a-zA-Z][^>]*>'));
