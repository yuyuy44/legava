import 'dart:convert';

/// cURL 命令与书源 URL 规则的双向转换
///
/// 对应上游 `ui/code/CurlAnalyzeUrlConverter.kt`。
/// 书源 URL 规则格式：`url` 或 `url,{"method":..,"headers":..,"body":..}`。
/// 只处理共享请求字段，运行期默认值（UA 等）不参与转换。
enum CurlConvertErrorReason {
  emptyInput,
  invalidCurl,
  missingUrl,
  invalidAnalyzeUrl,
  unsupportedMethod,
  unsupportedOption,
}

/// 转换失败：`reason` 供 UI 映射成文案，`detail` 是具体原因（如选项名）
class CurlConvertException implements Exception {
  const CurlConvertException(this.reason, [this.detail = '']);

  final CurlConvertErrorReason reason;
  final String detail;

  @override
  String toString() =>
      'CurlConvertException(${reason.name}${detail.isEmpty ? '' : ': $detail'})';
}

class CurlAnalyzeUrlConverter {
  static final RegExp _curlCommand = RegExp(
    r'^\s*curl(?:\.exe)?(?:\s|$)',
    caseSensitive: false,
  );

  static const Set<String> _supportedMethods = {'GET', 'POST', 'HEAD'};

  static const Set<String> _ignoredOptions = {
    '-s', '--silent', '-S', '--show-error', '-sS', '-Ss',
    '-f', '--fail', '--fail-with-body',
    '--no-progress-meter', '--progress-bar',
    '-L', '--location', // 默认跟随重定向，与上游 followRedirects 缺省一致
  };

  static const Set<String> _ignoredOptionsWithValue = {
    '-o', '--output', '-w', '--write-out', '--connect-timeout', '-m',
    '--max-time', '--compressed',
  };

  static bool looksLikeCurl(String text) => _curlCommand.hasMatch(text);

  // ==================== cURL → 书源 URL 规则 ====================

  static String curlToAnalyzeUrl(String text) {
    if (text.trim().isEmpty) {
      throw const CurlConvertException(CurlConvertErrorReason.emptyInput);
    }
    final request = _parseCurl(text);
    if (request.url.isEmpty) {
      throw const CurlConvertException(CurlConvertErrorReason.missingUrl);
    }

    final method = request.customMethod ?? (request.bodyParts.isEmpty ? 'GET' : 'POST');
    if (!_supportedMethods.contains(method)) {
      throw CurlConvertException(
        CurlConvertErrorReason.unsupportedMethod,
        method,
      );
    }

    final body = request.bodyParts.isEmpty
        ? null
        : request.bodyParts.join('&');
    if (body != null && body.trim().isEmpty) {
      final contentType = request.headers['Content-Type'];
      if (!request.bodyParts.any((part) => part.isEmpty) &&
          contentType != 'application/x-www-form-urlencoded') {
        throw const CurlConvertException(
          CurlConvertErrorReason.unsupportedOption,
          'blank body',
        );
      }
    }

    final options = <String, dynamic>{};
    if (method != 'GET' || body != null) {
      options['method'] = method;
    }
    if (request.headers.isNotEmpty) {
      options['headers'] = request.headers;
    }
    if (body != null) {
      options['body'] = body;
    }
    // 上游：curl 默认跟随重定向，所以只有显式 -L 之外才写 false；
    // 这里沿用「不写就是不跟随」的本端既有语义，仅显式 -L 时省略。
    if (!request.followRedirects) {
      options['followRedirects'] = false;
    }

    return options.isEmpty
        ? request.url
        : '${request.url},${jsonEncode(options)}';
  }

  // ==================== 书源 URL 规则 → cURL ====================

  static String analyzeUrlToCurl(String text) {
    final raw = text.trim();
    if (raw.isEmpty) {
      throw const CurlConvertException(CurlConvertErrorReason.emptyInput);
    }

    var url = raw;
    Map<String, dynamic>? options;
    final splitIndex = _findOptionStart(raw);
    if (splitIndex > 0) {
      url = raw.substring(0, splitIndex).trim();
      // splitIndex 指向逗号，选项 JSON 从逗号后一个字符开始
      final optionJson = raw.substring(splitIndex + 1).trim();
      if (!optionJson.startsWith('{')) {
        throw const CurlConvertException(
          CurlConvertErrorReason.invalidAnalyzeUrl,
        );
      }
      try {
        final decoded = jsonDecode(optionJson);
        if (decoded is Map<String, dynamic>) options = decoded;
      } catch (_) {
        throw const CurlConvertException(
          CurlConvertErrorReason.invalidAnalyzeUrl,
        );
      }
    }
    if (url.isEmpty) {
      throw const CurlConvertException(CurlConvertErrorReason.missingUrl);
    }

    final method = (options?['method'] as String?)?.toUpperCase() ?? 'GET';
    final headers = <String, String>{};
    final rawHeaders = options?['headers'];
    if (rawHeaders is Map) {
      rawHeaders.forEach((key, value) {
        if (key is String && value != null) headers[key] = value.toString();
      });
    }
    final body = options?['body']?.toString();

    final buffer = StringBuffer("curl '${_shellQuote(url)}'");
    if (method != 'GET') buffer.write(" -X $method");
    headers.forEach((name, value) {
      buffer.write(" -H '${_shellQuote('$name: $value')}'");
    });
    if (body != null) {
      buffer.write(" --data-raw '${_shellQuote(body)}'");
    }
    if (options?['followRedirects'] == true) buffer.write(' -L');
    return buffer.toString();
  }

  /// URL 规则里选项部分的起点：第一个 `,{`
  static int _findOptionStart(String raw) {
    final index = raw.indexOf(',{');
    return index;
  }

  // ==================== shell 分词 ====================

  static _CurlRequest _parseCurl(String text) {
    final tokens = _tokenize(text);
    if (tokens.isEmpty || !_curlCommand.hasMatch(tokens.first)) {
      throw const CurlConvertException(CurlConvertErrorReason.invalidCurl);
    }

    final request = _CurlRequest();
    var index = 1;
    while (index < tokens.length) {
      final token = tokens[index];
      String requireValue() {
        if (index + 1 >= tokens.length) {
          throw CurlConvertException(
            CurlConvertErrorReason.unsupportedOption,
            token,
          );
        }
        index += 1;
        return tokens[index];
      }

      // 组合短选项（-sS）
      if (token.startsWith('-') && !token.startsWith('--') && token.length > 2) {
        if (_ignoredOptions.contains(token)) {
          index += 1;
          continue;
        }
        // -XPOST / -H'x: y' 这类粘连写法
        final flag = token.substring(0, 2);
        final attached = token.substring(2);
        switch (flag) {
          case '-X':
            request.customMethod = attached.toUpperCase();
          case '-H':
            _addHeader(request, attached);
          case '-d':
            request.bodyParts.add(attached);
          case '-A':
            request.headers['User-Agent'] = attached;
          default:
            throw CurlConvertException(
              CurlConvertErrorReason.unsupportedOption,
              token,
            );
        }
        index += 1;
        continue;
      }

      switch (token) {
        case '--url':
          request.url = requireValue();
        case '-X':
        case '--request':
          request.customMethod = requireValue().toUpperCase();
        case '-H':
        case '--header':
          _addHeader(request, requireValue());
        case '-d':
        case '--data':
        case '--data-raw':
        case '--data-binary':
        case '--data-ascii':
          request.bodyParts.add(requireValue());
        case '--data-urlencode':
          request.bodyParts.add(_urlEncodeData(requireValue()));
        case '-A':
        case '--user-agent':
          request.headers['User-Agent'] = requireValue();
        case '-e':
        case '--referer':
          request.headers['Referer'] = requireValue();
        case '-b':
        case '--cookie':
          request.headers['Cookie'] = requireValue();
        case '-I':
        case '--head':
          request.head = true;
          request.customMethod ??= 'HEAD';
        case '-G':
        case '--get':
          request.globOff = true;
        case '-L':
        case '--location':
          request.followRedirects = true;
        default:
          if (_ignoredOptions.contains(token)) {
            index += 1;
            continue;
          }
          if (_ignoredOptionsWithValue.contains(token)) {
            requireValue();
            index += 1;
            continue;
          }
          if (token.startsWith('-')) {
            throw CurlConvertException(
              CurlConvertErrorReason.unsupportedOption,
              token,
            );
          }
          if (request.url.isEmpty) {
            request.url = token;
          }
      }
      index += 1;
    }

    // -G：把 body 拼回 query
    if (request.globOff && request.bodyParts.isNotEmpty) {
      final query = request.bodyParts.join('&');
      request.url = request.url.contains('?')
          ? '${request.url}&$query'
          : '${request.url}?$query';
      request.bodyParts.clear();
      request.customMethod = 'GET';
    }

    // -d 但没显式方法时按 POST
    if (request.bodyParts.isNotEmpty && request.customMethod == null) {
      request.customMethod = 'POST';
    }

    // 浏览器「复制为 cURL」常带 --compressed / --insecure
    request.headers.remove('\$');

    return request;
  }

  static void _addHeader(_CurlRequest request, String header) {
    final separator = header.indexOf(':');
    if (separator <= 0) return;
    final name = header.substring(0, separator).trim();
    var value = header.substring(separator + 1).trim();
    // curl 里 `-H 'Accept:'` 表示移除该头
    if (value.isEmpty) {
      request.headers.remove(name);
      return;
    }
    request.headers[name] = value;
  }

  /// `name=value` 或 `name@file`；前者按上游语义做 URL 编码
  static String _urlEncodeData(String value) {
    final eq = value.indexOf('=');
    if (eq <= 0) return value;
    final name = value.substring(0, eq);
    final raw = value.substring(eq + 1);
    return '$name=${Uri.encodeQueryComponent(raw)}';
  }

  /// POSIX shell 分词：支持单引号、双引号、反斜杠续行与转义
  static List<String> _tokenize(String text) {
    final tokens = <String>[];
    final buffer = StringBuffer();
    var hasToken = false;
    var quote = '';
    var escaped = false;

    void flush() {
      if (!hasToken) return;
      tokens.add(buffer.toString());
      buffer.clear();
      hasToken = false;
    }

    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (escaped) {
        if (char == '\n' || char == '\r') {
          escaped = false;
          continue;
        }
        buffer.write(char);
        hasToken = true;
        escaped = false;
        continue;
      }
      if (char == r'\') {
        escaped = true;
        hasToken = true;
        continue;
      }
      if (quote.isNotEmpty) {
        if (char == quote) {
          quote = '';
        } else {
          buffer.write(char);
        }
        continue;
      }
      if (char == "'" || char == '"') {
        quote = char;
        hasToken = true;
        continue;
      }
      if (char == '\n' || char == '\r' || char == ' ' || char == '\t') {
        flush();
        continue;
      }
      buffer.write(char);
      hasToken = true;
    }
    flush();
    return tokens;
  }

  static String _shellQuote(String value) =>
      value.replaceAll("'", r"'\''");
}

class _CurlRequest {
  String url = '';
  String? customMethod;
  final Map<String, String> headers = <String, String>{};
  final List<String> bodyParts = <String>[];
  bool head = false;
  bool followRedirects = false;

  /// 复用为「-G 把 body 拼进 query」标记
  bool globOff = false;
}
