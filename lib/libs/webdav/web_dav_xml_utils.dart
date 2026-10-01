
/// WebDAV XML解析工具
///
/// 对应原项目: lib/webdav/WebDav.kt parseBody() 和 checkResult() 方法
///
/// 提供PROPFIND响应解析和错误处理功能
library;

import 'dart:convert';
import 'package:xml/xml.dart';
import 'package:legava/utils/network_utils.dart'; // getAbsoluteURL
import 'package:legava/utils/url_encoder.dart'; // hutoolDecodeForPath
import 'web_dav_file.dart';
import 'authorization.dart';

/// URL解码工具类
///
/// 对应原项目 `WebDav.kt:191/201` 的 hutool `URLDecoder.decodeForPath(href, UTF-8)`，
/// **不是** `Uri.decodeComponent`：后者遇到不合规的 `%`（`%zz`、串尾的 `%4`）会抛
/// `ArgumentError`，hutool 是原样跳过。
class URLDecoder {
  /// [encoding] 保留只为兼容既有调用点；原项目两处都写死 `UTF-8`
  /// （`decodeForPath(href, UTF-8)`），所以这里不往下传。
  // ignore: unused_element_parameter
  static String decode(String encoded, {Encoding encoding = utf8}) {
    return UrlEncoder.hutoolDecodeForPath(encoded);
  }
}

/// WebDAV XML解析工具类
class WebDavXmlUtils {
  /// DAV命名空间
  static const String davNamespace = 'DAV:';

  /// 解析PROPFIND响应XML
  ///
  /// [xmlContent] XML响应内容
  /// [baseUrl] 基础URL
  /// [authorization] 授权信息
  ///
  /// 返回: WebDavFile列表
  static List<WebDavFile> parsePropfindResponse(
    String xmlContent,
    String baseUrl,
    Authorization authorization,
  ) {
    final list = <WebDavFile>[];

    try {
      // 解析XML
      final document = XmlDocument.parse(xmlContent);

      // 查找DAV命名空间前缀
      final nsPrefix = _findNSPrefix(document, davNamespace);

      // 获取所有response元素
      final responses = document.findAllElements('${nsPrefix}response');

      // 规范化基础URL
      final normalizedBaseUrl = _normalizeBaseUrl(baseUrl);

      for (final response in responses) {
        try {
          // 获取href
          final hrefElement = response.findElements('${nsPrefix}href').firstOrNull;
          if (hrefElement == null) continue;

          // XmlElement.value 对元素恒为 null（只有 text/attribute 节点才有 value），
          // 必须用 innerText 取文本内容，否则 href 恒为空。
          var href = hrefElement.innerText.trim();
          href = URLDecoder.decode(href, encoding: utf8);

          // 移除末尾斜杠并提取文件名
          final hrefWithoutSlash = href.endsWith('/') ? href.substring(0, href.length - 1) : href;
          final fileName = hrefWithoutSlash.split('/').lastWhere(
                (s) => s.isNotEmpty,
                orElse: () => '',
              );

          // 处理URL名称
          String urlName;
          if (hrefWithoutSlash.isEmpty) {
            urlName = Uri.parse(baseUrl).path.replaceAll('/', '');
          } else {
            urlName = hrefWithoutSlash;
          }

          // 获取displayname
          String displayName;
          // 属性嵌套在 propstat/prop 之下，findElements 只搜直接子元素会漏掉，
          // 必须用 findAllElements 递归查找。
          final displayNameElement =
              response.findAllElements('${nsPrefix}displayname').firstOrNull;
          final displayNameText = displayNameElement?.innerText.trim() ?? '';
          if (displayNameText.isNotEmpty) {
            displayName = URLDecoder.decode(displayNameText, encoding: utf8);
          } else {
            displayName = fileName;
          }

          // 获取contentType
          final contentTypeElement =
              response.findAllElements('${nsPrefix}getcontenttype').firstOrNull;
          final contentType = contentTypeElement?.innerText.trim() ?? '';

          // 获取resourceType
          // resourcetype 必须保留 innerXml：判目录依赖 <collection/> 这类子元素标签，
          // 而 innerText 对自闭合元素为空，会导致目录被误判为文件。
          final resourceTypeElement =
              response.findAllElements('${nsPrefix}resourcetype').firstOrNull;
          final resourceType = resourceTypeElement?.innerXml.trim() ?? '';

          // 获取size
          final sizeElement =
              response.findAllElements('${nsPrefix}getcontentlength').firstOrNull;
          final size = sizeElement != null
              ? int.tryParse(sizeElement.innerText.trim()) ?? 0
              : 0;

          // 获取lastModify
          final lastModifyElement =
              response.findAllElements('${nsPrefix}getlastmodified').firstOrNull;
          final lastModify =
              _parseLastModified(lastModifyElement?.innerText.trim());

          // 构建完整URL
          var fullUrl = _getAbsoluteUrl(normalizedBaseUrl, href);

          // 如果是目录，确保URL以斜杠结尾
          if (WebDavFile.isDirectory(contentType, resourceType) &&
              !fullUrl.endsWith('/')) {
            fullUrl += '/';
          }

          // 创建WebDavFile对象
          final webDavFile = WebDavFile(
            urlStr: fullUrl,
            authorization: authorization,
            displayName: displayName,
            urlName: urlName,
            size: size,
            contentType: contentType,
            resourceType: resourceType,
            lastModify: lastModify,
          );

          list.add(webDavFile);
        } catch (e) {
          // 单个文件解析失败，继续处理下一个
          continue;
        }
      }
    } catch (e) {
      // XML解析失败，尝试使用简单解析
      list.addAll(_simpleParseResponse(xmlContent, baseUrl, authorization));
    }

    return list;
  }

  /// _simpleParseResponse 使用的预编译 RegExp（避免每次调用重复编译）
  static final RegExp _responsePattern = RegExp(r'<response[^>]*>(.*?)</response>', dotAll: true);
  static final RegExp _hrefPattern = RegExp(r'<href[^>]*>([^<]+)</href>');
  static final RegExp _displayNamePattern = RegExp(r'<displayname[^>]*>([^<]+)</displayname>');
  static final RegExp _contentTypePattern = RegExp(r'<getcontenttype[^>]*>([^<]*)</getcontenttype>');
  static final RegExp _resourceTypePattern = RegExp(r'<resourcetype[^>]*>([^<]*)</resourcetype>', dotAll: true);
  static final RegExp _contentLengthPattern = RegExp(r'<getcontentlength[^>]*>([^<]+)</getcontentlength>');

  /// 简单解析响应（当标准XML解析失败时使用）
  static List<WebDavFile> _simpleParseResponse(
    String content,
    String baseUrl,
    Authorization authorization,
  ) {
    final list = <WebDavFile>[];

    try {
      // 查找所有response块
      final matches = _responsePattern.allMatches(content);

      for (final match in matches) {
        final responseContent = match.group(1);
        if (responseContent == null) continue;

        // 提取href
        final hrefMatch = _hrefPattern.firstMatch(responseContent);
        if (hrefMatch == null) continue;
        var href = hrefMatch.group(1)!.trim();
        href = URLDecoder.decode(href, encoding: utf8);

        // 提取displayname
        final displayNameMatch =
            _displayNamePattern.firstMatch(responseContent);
        String displayName = displayNameMatch?.group(1)?.trim() ?? '';
        if (displayName.isEmpty) {
          displayName = href.split('/').lastWhere((s) => s.isNotEmpty, orElse: () => '');
        }

        // 提取contenttype
        final contentTypeMatch =
            _contentTypePattern.firstMatch(responseContent);
        final contentType = contentTypeMatch?.group(1)?.trim() ?? '';

        // 提取resourcetype
        final resourceTypeMatch =
            _resourceTypePattern.firstMatch(responseContent);
        final resourceType = resourceTypeMatch?.group(1)?.trim() ?? '';

        // 提取size
        final sizeMatch =
            _contentLengthPattern.firstMatch(responseContent);
        final size = sizeMatch != null ? int.tryParse(sizeMatch.group(1)!) ?? 0 : 0;

        // 构建完整URL
        var fullUrl = _getAbsoluteUrl(baseUrl, href);
        if (WebDavFile.isDirectory(contentType, resourceType) && !fullUrl.endsWith('/')) {
          fullUrl += '/';
        }

        list.add(WebDavFile(
          urlStr: fullUrl,
          authorization: authorization,
          displayName: displayName,
          urlName: href.split('/').lastWhere((s) => s.isNotEmpty, orElse: () => ''),
          size: size,
          contentType: contentType,
          resourceType: resourceType,
          lastModify: 0,
        ));
      }
    } catch (e) {
      // 解析失败，返回空列表
    }

    return list;
  }

  /// 解析错误信息
  ///
  /// [errorXml] 错误响应的XML内容
  ///
  /// 返回: 错误信息字符串
  static String? parseError(String errorXml) {
    try {
      final document = XmlDocument.parse(errorXml);

      // 查找异常信息
      // findElements 只搜直接子元素，而错误信息位于根元素内部，需递归查找
      final exceptionElement = document.findAllElements('exception').firstOrNull ??
          document.findAllElements('s:exception').firstOrNull;
      final messageElement = document.findAllElements('message').firstOrNull ??
          document.findAllElements('s:message').firstOrNull;

      final messageText = messageElement?.innerText.trim() ?? '';
      if (messageText.isNotEmpty) {
        return messageText;
      }

      final exceptionText = exceptionElement?.innerText.trim() ?? '';
      if (exceptionText.isNotEmpty) {
        return exceptionText;
      }
    } catch (e) {
      // XML解析失败，尝试简单提取
      final messageMatch = RegExp(r'<message[^>]*>([^<]+)</message>', caseSensitive: false)
          .firstMatch(errorXml);
      if (messageMatch != null) {
        return messageMatch.group(1);
      }
    }

    return null;
  }

  /// 检查是否为ObjectNotFound错误
  static bool isObjectNotFoundError(String errorXml) {
    try {
      final document = XmlDocument.parse(errorXml);
      final exceptionElement = document.findAllElements('exception').firstOrNull ??
          document.findAllElements('s:exception').firstOrNull;
      return exceptionElement?.innerText.trim() == 'ObjectNotFound';
    } catch (e) {
      return errorXml.contains('ObjectNotFound');
    }
  }

  /// 查找命名空间前缀
  static String _findNSPrefix(XmlDocument document, String namespace) {
    // 检查根元素的命名空间声明
    final root = document.rootElement;
    for (final attribute in root.attributes) {
      if (attribute.name.prefix == 'xmlns' && attribute.value == namespace) {
        final prefix = attribute.name.local;
        return prefix.isEmpty ? '' : '$prefix:';
      }
    }

    // 默认使用空前缀或d:前缀
    return '';
  }

  /// 规范化基础URL
  static String _normalizeBaseUrl(String baseUrl) {
    var url = baseUrl;

    // 移除末尾斜杠
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }

    return url;
  }

  /// 获取绝对URL
  ///
  /// 对应原项目 WebDav.kt Line 219: `NetworkUtils.getAbsoluteURL(baseUrl, hrefDecode)`
  ///
  /// 原先这里手写了一版：大小写敏感的 http 前缀判断、根节点拼接丢端口、
  /// 相对路径只是简单拼接（不处理 `../`）。直接复用 NetworkUtils 的实现。
  static String _getAbsoluteUrl(String baseUrl, String href) {
    return NetworkUtils.getAbsoluteURL(baseUrl, href);
  }

  /// RFC 1123 月份缩写（WebDAV 的 getlastmodified 使用英文月份）
  static const Map<String, int> _rfc1123Months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  /// 解析 RFC 1123 日期（WebDAV getlastmodified 的标准格式）
  ///
  /// 例：`Mon, 01 Jan 2024 00:00:00 GMT`；无法解析时返回 0。
  static int _parseRfc1123(String value) {
    final parts = value.trim().split(RegExp(r'\s+'));
    if (parts.length < 4) return 0;

    final day = int.tryParse(parts[1]);
    final month = _rfc1123Months[parts[2].toLowerCase()];
    final year = int.tryParse(parts[3]);
    if (day == null || month == null || year == null) return 0;

    var hour = 0;
    var minute = 0;
    var second = 0;
    if (parts.length > 4) {
      final timeParts = parts[4].split(':');
      if (timeParts.length >= 2) {
        hour = int.tryParse(timeParts[0]) ?? 0;
        minute = int.tryParse(timeParts[1]) ?? 0;
        second = timeParts.length > 2 ? int.tryParse(timeParts[2]) ?? 0 : 0;
      }
    }

    // WebDAV 的 GMT 即 UTC
    return DateTime.utc(year, month, day, hour, minute, second)
        .millisecondsSinceEpoch;
  }

  /// 解析最后修改时间
  static int _parseLastModified(String? lastModifiedStr) {
    if (lastModifiedStr == null || lastModifiedStr.isEmpty) {
      return 0;
    }

    // WebDAV 的 getlastmodified 采用 RFC 1123 格式
    // （如 Mon, 01 Jan 2024 00:00:00 GMT），而 DateTime.parse 只接受 ISO 8601，
    // 无法解析该格式，若不单独处理则修改时间会静默退化为 0。
    final rfc1123 = _parseRfc1123(lastModifiedStr);
    if (rfc1123 != 0) return rfc1123;

    try {
      // ISO 8601 等格式
      final dateTime = DateTime.parse(lastModifiedStr);
      return dateTime.millisecondsSinceEpoch;
    } catch (e) {
      // 尝试其他格式
      try {
        final dateTime = DateTime.parse(lastModifiedStr.replaceFirst('GMT', ''));
        return dateTime.millisecondsSinceEpoch;
      } catch (_) {
        return 0;
      }
    }
  }

  /// 构建PROPFIND请求体（列出目录）
  ///
  /// [depth] 深度（0表示当前资源，1表示当前资源及其直接子资源）
  /// [extraProps] 额外的属性列表
  static String buildPropfindRequest({
    int depth = 1,
    List<String> extraProps = const [],
  }) {
    final propsBuilder = StringBuffer();
    for (final prop in extraProps) {
      propsBuilder.writeln('<d:$prop/>');
    }

    return '''<?xml version="1.0"?>
<d:propfind xmlns:d="DAV:">
    <d:prop>
        <d:displayname/>
        <d:resourcetype/>
        <d:getcontentlength/>
        <d:creationdate/>
        <d:getlastmodified/>
        ${propsBuilder.toString()}
    </d:prop>
</d:propfind>''';
  }

  /// 构建EXISTS请求体（检查资源是否存在）
  static String buildExistsRequest() {
    return '''<?xml version="1.0"?>
<propfind xmlns="DAV:">
   <prop>
      <resourcetype />
   </prop>
</propfind>''';
  }
}