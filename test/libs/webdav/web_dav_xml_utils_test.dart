/// WebDAV XML 解析回归测试
///
/// `parsePropfindResponse` 是 WebDAV 文件列表的唯一入口：
/// 解析出错会导致备份/恢复时文件列表错乱，而该模块此前零测试。
/// 这些方法是纯函数（输入 XML 字符串，输出文件列表），无需网络即可覆盖。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/libs/webdav/authorization.dart';
import 'package:legava_flutter/libs/webdav/web_dav_file.dart';
import 'package:legava_flutter/libs/webdav/web_dav_xml_utils.dart';

/// 构造 PROPFIND 多状态响应
String _multistatus(String body) => '''<?xml version="1.0" encoding="utf-8"?>
<d:multistatus xmlns:d="DAV:">
$body
</d:multistatus>''';

void main() {
  const baseUrl = 'https://example.com/dav/';
  final auth = Authorization(username: 'user', password: 'pass');

  group('parsePropfindResponse 基本解析', () {
    test('解析目录与文件', () {
      final xml = _multistatus('''
  <d:response>
    <d:href>/dav/legado/</d:href>
    <d:propstat>
      <d:prop>
        <d:displayname>legado</d:displayname>
        <d:resourcetype><d:collection/></d:resourcetype>
      </d:prop>
      <d:status>HTTP/1.1 200 OK</d:status>
    </d:propstat>
  </d:response>
  <d:response>
    <d:href>/dav/legado/backup.zip</d:href>
    <d:propstat>
      <d:prop>
        <d:displayname>backup.zip</d:displayname>
        <d:getcontenttype>application/zip</d:getcontenttype>
        <d:getcontentlength>2048</d:getcontentlength>
        <d:resourcetype/>
      </d:prop>
      <d:status>HTTP/1.1 200 OK</d:status>
    </d:propstat>
  </d:response>''');

      final files = WebDavXmlUtils.parsePropfindResponse(xml, baseUrl, auth);

      expect(files.length, 2);

      final dir = files[0];
      expect(dir.displayName, 'legado');
      expect(dir.isDir, isTrue);
      expect(dir.url, endsWith('/'));

      final file = files[1];
      expect(file.displayName, 'backup.zip');
      expect(file.size, 2048);
      expect(file.isDir, isFalse);
      expect(file.url, 'https://example.com/dav/legado/backup.zip');
    });

    test('displayname 缺失时回退为文件名', () {
      final xml = _multistatus('''
  <d:response>
    <d:href>/dav/legado/noName.txt</d:href>
    <d:propstat>
      <d:prop>
        <d:getcontentlength>10</d:getcontentlength>
      </d:prop>
    </d:propstat>
  </d:response>''');

      final files = WebDavXmlUtils.parsePropfindResponse(xml, baseUrl, auth);

      expect(files.length, 1);
      expect(files.first.displayName, 'noName.txt');
    });

    test('URL 编码的中文文件名被正确解码', () {
      // /dav/中文备份.zip 的百分号编码
      final xml = _multistatus('''
  <d:response>
    <d:href>/dav/%E4%B8%AD%E6%96%87%E5%A4%87%E4%BB%BD.zip</d:href>
    <d:propstat>
      <d:prop>
        <d:displayname>%E4%B8%AD%E6%96%87%E5%A4%87%E4%BB%BD.zip</d:displayname>
        <d:getcontentlength>123</d:getcontentlength>
      </d:prop>
    </d:propstat>
  </d:response>''');

      final files = WebDavXmlUtils.parsePropfindResponse(xml, baseUrl, auth);

      expect(files.length, 1);
      expect(files.first.displayName, '中文备份.zip');
    });

    test('非法 XML 时不抛异常且回退解析', () {
      // 缺少闭合标签，XmlDocument.parse 会失败，应回退到 _simpleParseResponse
      const broken = '<d:multistatus xmlns:d="DAV:"><d:response>'
          '<d:href>/dav/broken.zip</d:href>';

      expect(
        () => WebDavXmlUtils.parsePropfindResponse(broken, baseUrl, auth),
        returnsNormally,
      );
    });
  });

  group('getlastmodified 解析', () {
    test('RFC 1123 格式（WebDAV 标准）应被正确解析', () {
      // WebDAV 的 getlastmodified 使用的正是 RFC 1123 格式。
      // 若解析失败会静默返回 0，导致备份列表丢失修改时间。
      final xml = _multistatus('''
  <d:response>
    <d:href>/dav/legado/backup.zip</d:href>
    <d:propstat>
      <d:prop>
        <d:displayname>backup.zip</d:displayname>
        <d:getlastmodified>Mon, 01 Jan 2024 00:00:00 GMT</d:getlastmodified>
      </d:prop>
    </d:propstat>
  </d:response>''');

      final files = WebDavXmlUtils.parsePropfindResponse(xml, baseUrl, auth);

      expect(files.length, 1);
      // 2024-01-01T00:00:00Z
      expect(
        files.first.lastModify,
        DateTime.utc(2024).millisecondsSinceEpoch,
        reason: 'RFC 1123 日期应解析为正确时间戳，而不是回退为 0',
      );
    });
  });

  group('错误响应解析', () {
    test('parseError 提取 message', () {
      const errorXml = '''<?xml version="1.0"?>
<d:error xmlns:d="DAV:">
  <s:message>The resource does not exist</s:message>
</d:error>''';
      expect(WebDavXmlUtils.parseError(errorXml), 'The resource does not exist');
    });

    test('isObjectNotFoundError 判定 ObjectNotFound', () {
      const errorXml = '''<?xml version="1.0"?>
<d:error xmlns:d="DAV:">
  <s:exception>ObjectNotFound</s:exception>
</d:error>''';
      expect(WebDavXmlUtils.isObjectNotFoundError(errorXml), isTrue);
    });

    test('isObjectNotFoundError 对其它异常返回 false', () {
      const errorXml = '''<?xml version="1.0"?>
<d:error xmlns:d="DAV:">
  <s:exception>SomeOtherError</s:exception>
</d:error>''';
      expect(WebDavXmlUtils.isObjectNotFoundError(errorXml), isFalse);
    });
  });

  group('请求体构建', () {
    test('buildPropfindRequest 包含核心属性与额外属性', () {
      final body = WebDavXmlUtils.buildPropfindRequest(
        extraProps: ['getetag'],
      );
      expect(body, contains('propfind'));
      expect(body, contains('displayname'));
      expect(body, contains('getcontentlength'));
      expect(body, contains('getetag'));
    });

    test('buildExistsRequest 包含 resourcetype', () {
      expect(WebDavXmlUtils.buildExistsRequest(), contains('resourcetype'));
    });
  });

  group('WebDavFile.isDirectory', () {
    test('httpd/unix-directory 判为目录', () {
      expect(WebDavFile.isDirectory('httpd/unix-directory', ''), isTrue);
    });

    test('resourcetype 含 collection 判为目录', () {
      expect(WebDavFile.isDirectory('', '<d:collection/>'), isTrue);
    });

    test('普通文件不判为目录', () {
      expect(WebDavFile.isDirectory('application/zip', ''), isFalse);
    });
  });
}
