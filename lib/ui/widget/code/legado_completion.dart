/// 书源规则里「运行期对象」的成员表（代码编辑器自动补全用）
///
/// 对应上游 `RuntimeObjectCompletionLanguage`：输入 `java.` / `source.` /
/// `book.` 等前缀时提示可用的方法/属性。
///
/// **这张表不是照抄上游**：上游是给 Rhino 手写的，本端 `java` / `source` /
/// `book` 是自研桥接，成员必须与实际注册的一致，否则会提示出不存在的 API。
/// `java` / `source` / `book` 三组从绑定脚本里提取：
/// - `java`：`java_bindings.dart` 中 `var java = { ... }` 的直接成员
///   （只取 4 空格缩进；更深层是 `createAsymmetricCrypto()` 之类返回对象的成员，
///   不属于 java 本身）
/// - `source` / `book`：`js_source_runtime.dart` 里 `xxx.name = function` 的定义
///
/// 新增桥接方法时记得同步这张表。
library;

/// 运行期对象成员表（对象名 → 成员名列表，均已按字母排序）
const Map<String, List<String>> kRuntimeMembers = {
  'java': <String>[
    'HMacBase64',
    'HMacHex',
    'JSONParse',
    'JSONStringify',
    'aesBase64DecodeToByteArray',
    'aesBase64DecodeToString',
    'aesDecodeArgsBase64Str',
    'aesDecodeToByteArray',
    'aesDecodeToString',
    'aesEncodeArgsBase64Str',
    'aesEncodeToBase64ByteArray',
    'aesEncodeToBase64String',
    'aesEncodeToByteArray',
    'aesEncodeToString',
    'ajax',
    'ajaxAll',
    'ajaxAllAsync',
    'ajaxAsync',
    'ajaxTestAll',
    'androidId',
    'base64Decode',
    'base64DecodeToByteArray',
    'base64Encode',
    'bytesToStr',
    'cacheContent',
    'cacheFile',
    'connect',
    'connectAsync',
    'createAsymmetricCrypto',
    'createSign',
    'createSymmetricCrypto',
    'decodeURI',
    'deleteFile',
    'desBase64DecodeToString',
    'desDecodeToString',
    'desEncodeToBase64String',
    'desEncodeToString',
    'digestBase64Str',
    'digestHex',
    'downloadFile',
    'encodeURI',
    'escape',
    'formatDate',
    'get',
    'get7zByteArrayContent',
    'get7zStringContent',
    'getCookie',
    'getElement',
    'getElements',
    'getFile',
    'getKey',
    'getRarByteArrayContent',
    'getRarStringContent',
    'getReadBookConfig',
    'getReadBookConfigMap',
    'getSource',
    'getStrResponse',
    'getString',
    'getStringList',
    'getTag',
    'getThemeConfig',
    'getThemeConfigMap',
    'getThemeMode',
    'getTxtInFolder',
    'getVerificationCode',
    'getWebViewUA',
    'getZipByteArrayContent',
    'getZipStringContent',
    'head',
    'hexDecodeToByteArray',
    'hexDecodeToString',
    'hexEncodeToString',
    'htmlDecode',
    'htmlEncode',
    'htmlFormat',
    'importScript',
    'isJson',
    'isJsonArray',
    'isJsonObject',
    'lock',
    'log',
    'logType',
    'longToast',
    'md5',
    'md5Encode',
    'md5Encode16',
    'open',
    'openUrl',
    'openVideoPlayer',
    'post',
    'put',
    'queryBase64TTF',
    'queryTTF',
    'queryTTFAsync',
    'randomUUID',
    'reGetBook',
    'reLoginView',
    'readFile',
    'readTxtFile',
    'refreshBookInfo',
    'refreshBookToc',
    'refreshContent',
    'refreshExplore',
    'refreshTocUrl',
    'replaceFont',
    's2t',
    'setContent',
    'setCookie',
    'sha1',
    'sha256',
    'showBrowser',
    'singleFlight',
    'startBrowser',
    'startBrowserAwait',
    'strToBytes',
    't2s',
    'tick',
    'timeFormat',
    'timeFormatUTC',
    'timestamp',
    'toNumChapter',
    'toURL',
    'toast',
    'tripleDESDecodeArgsBase64Str',
    'tripleDESDecodeStr',
    'tripleDESEncodeArgsBase64Str',
    'tripleDESEncodeBase64Str',
    'un7zFile',
    'unArchiveFile',
    'unicodeEscape',
    'unicodeUnescape',
    'unrarFile',
    'unzipFile',
    'utf8ToGbk',
    'uuid',
    'webView',
    'webViewAsync',
    'webViewGetOverrideUrl',
    'webViewGetSource',
  ],
  'source': <String>[
    'get',
    'getConcurrentRate',
    'getHeaderMap',
    'getKey',
    'getLoginHeader',
    'getLoginHeaderMap',
    'getLoginInfo',
    'getLoginInfoMap',
    'getTag',
    'getVariable',
    'put',
    'putConcurrent',
    'putLoginHeader',
    'putLoginInfo',
    'setVariable',
  ],
  'book': <String>[
    'getAuthor',
    'getKind',
    'getName',
    'getUrl',
    'getVariable',
    'putVariable',
  ],
  // 以下三组对齐上游手写表，本端均已实现同名桥接
  'cookie': <String>[
    'getCookie',
    'getKey',
    'removeCookie',
    'replaceCookie',
    'setCookie',
  ],
  'cache': <String>['delete', 'get', 'getFile', 'put', 'putFile'],
  'chapter': <String>[
    'getAbsoluteURL',
    'getDisplayTitle',
    'getFileName',
    'getVariable',
    'isPay',
    'isVip',
    'isVolume',
    'putVariable',
  ],
};

/// `对象.` 上下文（匹配光标前最后一个 `xxx.` 片段）
final RegExp _memberCallRegex = RegExp(r'([A-Za-z_$][\w$]*)\.([\w$]*)$');

/// 当前单词（用于文档词补全）
final RegExp _wordBeforeCaretRegex = RegExp(r'[A-Za-z_$][\w$]*$');

/// 文档里出现的标识符（长度 ≥ 3，避免噪音）
final RegExp _identifierRegex = RegExp(r'[A-Za-z_$][\w$]{2,}');

/// 单个候选项上限（列表太长反而难选）
const int _maxCandidates = 40;

/// 文档词补全的文本长度上限
///
/// jsLib 常有几十万字符，每次按键全文扫描会明显卡顿；超过这个长度
/// 只保留「运行期对象成员」补全（查表，O(成员数)）。
const int _maxTextLengthForWordCompletion = 100000;

/// 计算补全候选
///
/// [textBeforeCaret] 光标之前的文本；[fullText] 全文（仅用于文档词补全）。
///
/// 两层，顺序与上游一致：
/// 1. `java.` / `source.` / `book.` 等运行期对象 → 成员表
/// 2. 其余情况 → 文档里已出现过的词元
List<String> completionCandidates(String textBeforeCaret, String fullText) {
  // 1. 运行期对象成员
  final memberMatch = _memberCallRegex.firstMatch(textBeforeCaret);
  if (memberMatch != null) {
    final members = kRuntimeMembers[memberMatch.group(1)];
    if (members != null) {
      final prefix = memberMatch.group(2)!.toLowerCase();
      return members
          .where((m) => m.toLowerCase().startsWith(prefix))
          .take(_maxCandidates)
          .toList();
    }
    // 对象名不在表里：不猜，交给文档词补全
  }

  // 2. 文档词元
  final wordMatch = _wordBeforeCaretRegex.firstMatch(textBeforeCaret);
  if (wordMatch == null) return const [];
  final word = wordMatch.group(0)!;
  if (word.length < 2) return const [];
  if (fullText.length > _maxTextLengthForWordCompletion) return const [];

  final lower = word.toLowerCase();
  final seen = <String>{};
  final out = <String>[];
  for (final m in _identifierRegex.allMatches(fullText)) {
    final candidate = m.group(0)!;
    if (candidate == word) continue;
    if (!candidate.toLowerCase().startsWith(lower)) continue;
    if (!seen.add(candidate)) continue;
    out.add(candidate);
    if (out.length >= _maxCandidates) break;
  }
  return out;
}
