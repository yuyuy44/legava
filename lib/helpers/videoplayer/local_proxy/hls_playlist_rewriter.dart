/// HLS(m3u8) 清单重写（边播边缓存阶段2）
///
/// 把清单里的 segment / variant / KEY / MAP URI 改写成走本地代理的地址，
/// 否则播放器会绕过代理直连公网、拿不到书源 header 也不缓存分片。
/// 纯函数，无副作用，便于单测。
library;

class HlsPlaylistRewriter {
  HlsPlaylistRewriter._();

  /// 重写清单文本
  ///
  /// [text] 原始 m3u8
  /// [realPlaylistUri] 清单的真实网络地址（用于解析相对 URI）
  /// [proxyBase] 本地代理 base，如 `http://127.0.0.1:12345`
  /// [token] 注册 token（承载书源 header）
  static String rewritePlaylist({
    required String text,
    required Uri realPlaylistUri,
    required Uri proxyBase,
    required String token,
  }) {
    // 保留 BOM 与原始行尾风格
    final hasBom = text.startsWith('\uFEFF');
    final body = hasBom ? text.substring(1) : text;
    final crlf = body.contains('\r\n');
    final lines = body.split(RegExp(r'\r\n|\n|\r'));
    final out = <String>[];
    var expectVariantUrl = false;

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        out.add(line);
        continue;
      }

      // master playlist：#EXT-X-STREAM-INF 的下一非空行是 variant URL
      if (trimmed.startsWith('#EXT-X-STREAM-INF')) {
        expectVariantUrl = true;
        out.add(line);
        continue;
      }

      if (trimmed.startsWith('#')) {
        out.add(_rewriteTagUri(
          line,
          realPlaylistUri: realPlaylistUri,
          proxyBase: proxyBase,
          token: token,
        ));
        expectVariantUrl = false;
        continue;
      }

      if (expectVariantUrl || _looksLikeUri(trimmed)) {
        out.add(
          proxyUrlFor(
            _resolve(trimmed, realPlaylistUri),
            proxyBase,
            token,
          ).toString(),
        );
        expectVariantUrl = false;
        continue;
      }

      out.add(line);
    }

    final joined = out.join(crlf ? '\r\n' : '\n');
    return hasBom ? '\uFEFF$joined' : joined;
  }

  /// 构造某个绝对资源 URL 的代理地址
  ///
  /// 格式：`proxyBase/p/<token>?u=<encodedAbsoluteUrl>`
  /// 已是本代理的地址则原样返回（防重复包裹）。
  static Uri proxyUrlFor(Uri absolute, Uri proxyBase, String token) {
    if (absolute.toString().startsWith(proxyBase.toString())) return absolute;
    return proxyBase.replace(
      pathSegments: ['p', token],
      query: 'u=${Uri.encodeComponent(absolute.toString())}',
      fragment: '',
    );
  }

  /// 从代理地址中取出真实资源 URL；无 u 参数返回 null
  static Uri? realUrlFromProxy(Uri proxyUrl) {
    final encoded = proxyUrl.queryParameters['u'];
    if (encoded == null || encoded.isEmpty) return null;
    return Uri.tryParse(encoded);
  }

  /// 相对 URI 按清单地址解析；绝对地址直接用
  static Uri _resolve(String raw, Uri playlistUri) {
    final uri = Uri.tryParse(raw);
    if (uri == null) return playlistUri;
    if (uri.hasScheme) return uri;
    // 协议相对 //host/path
    if (raw.startsWith('//')) return playlistUri.replace(scheme: playlistUri.scheme, path: raw.substring(1), query: '', fragment: '');
    return playlistUri.resolve(raw);
  }

  /// 重写带 URI= 属性的标签（EXT-X-KEY / EXT-X-MAP 等）
  static String _rewriteTagUri(
    String line, {
    required Uri realPlaylistUri,
    required Uri proxyBase,
    required String token,
  }) {
    final match = RegExp(r'URI="([^"]*)"').firstMatch(line);
    if (match == null) return line;
    final raw = match.group(1)!;
    final absolute = _resolve(raw, realPlaylistUri);
    final proxied = proxyUrlFor(absolute, proxyBase, token).toString();
    return line.replaceRange(
      match.start + 5, // 'URI="' 长度（U,R,I,=,"）
      match.end - 1, // 保留结尾引号
      proxied,
    );
  }

  /// 非注释行是否是 URI（而非时长/序号等纯数字）
  static bool _looksLikeUri(String raw) {
    if (raw.isEmpty) return false;
    if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(raw)) return false;
    // #EXTINF 之后的时长行已按数字排除；其余按 URI 处理
    return true;
  }
}
