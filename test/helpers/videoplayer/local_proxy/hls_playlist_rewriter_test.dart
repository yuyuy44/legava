import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/videoplayer/local_proxy/hls_playlist_rewriter.dart';

void main() {
  final playlist = Uri.parse('https://cdn.example.com/vod/index.m3u8');
  final proxy = Uri.parse('http://127.0.0.1:12345');
  const token = 'abc123';

  String rewrite(String text) => HlsPlaylistRewriter.rewritePlaylist(
    text: text,
    realPlaylistUri: playlist,
    proxyBase: proxy,
    token: token,
  );

  Uri proxiedUrl(String result) {
    final line = result.split('\n').firstWhere(
      (l) => l.startsWith('http'),
    );
    return Uri.parse(line);
  }

  test('相对路径 segment 重写为代理 URL', () {
    const m3u8 = '#EXTM3U\n#EXT-X-VERSION:3\nseg0.ts\nseg1.ts\n#EXT-X-ENDLIST';
    final result = rewrite(m3u8);
    // 原来的独立 segment 行应消失（代理 URL 的 u 参数里仍含文件名属正常）
    expect(result.split('\n').any((l) => l.trim() == 'seg0.ts'), isFalse);
    final u = proxiedUrl(result);
    expect(u.pathSegments, ['p', token]);
    expect(
      u.queryParameters['u'],
      'https://cdn.example.com/vod/seg0.ts',
    );
    expect(result.split('\n').where((l) => l.startsWith('http')).length, 2);
  });

  test('父目录相对路径解析', () {
    final uri = HlsPlaylistRewriter.proxyUrlFor(
      playlist.resolve('../seg/up.ts'),
      proxy,
      token,
    );
    expect(
      uri.queryParameters['u'],
      'https://cdn.example.com/seg/up.ts',
    );
  });

  test('绝对 URL 直接使用', () {
    final uri = HlsPlaylistRewriter.proxyUrlFor(
      Uri.parse('https://other.example.com/a.ts'),
      proxy,
      token,
    );
    expect(uri.queryParameters['u'], 'https://other.example.com/a.ts');
  });

  test('master playlist 的 variant URL 被重写', () {
    const m3u8 = '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1000\n720p/index.m3u8';
    final result = rewrite(m3u8);
    expect(result.contains('#EXT-X-STREAM-INF'), isTrue);
    final variant = result.split('\n').last;
    expect(
      Uri.parse(variant).queryParameters['u'],
      'https://cdn.example.com/vod/720p/index.m3u8',
    );
  });

  test('KEY/MAP 的 URI 属性被重写', () {
    const m3u8 = '#EXTM3U\n'
        '#EXT-X-KEY:METHOD=AES-128,URI="key.bin",IV=0x123\n'
        '#EXT-X-MAP:URI="init.mp4"\nseg0.ts';
    final result = rewrite(m3u8);
    expect(result.contains('URI="key.bin"'), isFalse);
    expect(result.contains('URI="init.mp4"'), isFalse);
    expect(result.contains('URI="http://127.0.0.1:12345/p/abc123?u='), isTrue);
    expect(result.contains('METHOD=AES-128'), isTrue);
  });

  test('防重复包裹：已是代理地址原样返回', () {
    final already = HlsPlaylistRewriter.proxyUrlFor(
      Uri.parse('https://cdn.example.com/vod/seg0.ts'),
      proxy,
      token,
    );
    final again = HlsPlaylistRewriter.proxyUrlFor(already, proxy, token);
    expect(again.toString(), already.toString());
  });

  test('realUrlFromProxy 取回真实 URL', () {
    final p = HlsPlaylistRewriter.proxyUrlFor(
      Uri.parse('https://cdn.example.com/vod/seg0.ts'),
      proxy,
      token,
    );
    expect(
      HlsPlaylistRewriter.realUrlFromProxy(p).toString(),
      'https://cdn.example.com/vod/seg0.ts',
    );
    expect(HlsPlaylistRewriter.realUrlFromProxy(proxy), isNull);
  });

  test('保真：BOM/CRLF/注释/ENDLIST/数字时长行保留', () {
    const text = '\uFEFF#EXTM3U\r\n#EXTINF:10.0,\r\nseg0.ts\r\n'
        '#EXT-X-ENDLIST\r\n';
    final result = rewrite(text);
    expect(result.startsWith('\uFEFF'), isTrue);
    expect(result.contains('\r\n'), isTrue);
    expect(result.contains('#EXTINF:10.0,'), isTrue);
    expect(result.contains('#EXT-X-ENDLIST'), isTrue);
  });

  test('注释与空行数不变（URI 行替换不改结构）', () {
    const m3u8 = '#EXTM3U\n\n#EXTINF:4,\na.ts\n\n#EXT-X-ENDLIST\n';
    final result = rewrite(m3u8);
    expect(result.split('\n').length, m3u8.split('\n').length);
    expect(result.contains('\n\n'), isTrue);
  });
}
