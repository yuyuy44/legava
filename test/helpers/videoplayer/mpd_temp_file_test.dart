import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/videoplayer/mpd_temp_file.dart';

void main() {
  test('MPD 文本判定：以 < 开头（允许前导空白）', () {
    expect(MpdTempFile.isMpdText('<?xml version="1.0"?><MPD/>'), isTrue);
    expect(MpdTempFile.isMpdText('  <MPD/>'), isTrue);
    expect(MpdTempFile.isMpdText('https://a/b.mpd'), isFalse);
    expect(MpdTempFile.isMpdText(''), isFalse);
  });

  test('内容寻址文件名稳定', () {
    const mpd = '<?xml version="1.0"?><MPD><Period/></MPD>';
    final name = MpdTempFile.fileName(mpd);
    expect(name, matches(RegExp(r'^[0-9a-f]{32}\.mpd$')));
    expect(MpdTempFile.fileName(mpd), name);
    expect(MpdTempFile.fileName('$mpd '), isNot(name));
  });

  test('播放页在相对地址补全前识别 MPD 文本', () {
    final src = File(
      'lib/ui/video/video_player_activity.dart',
    ).readAsStringSync();
    final start = src.indexOf('Future<_PlayInfo?> _resolvePlayInfo(');
    final body = src.substring(start, start + 1400);
    final mpd = body.indexOf('MpdTempFile.isMpdText(url)');
    final relative = body.indexOf("url.contains('://')");
    expect(mpd, greaterThan(0));
    expect(mpd < relative, isTrue, reason: 'MPD 判断必须在相对地址补全前');
    expect(body.contains('MpdTempFile.write(url)'), isTrue);
  });

  test('退出时清理临时清单', () {
    final src = File(
      'lib/ui/video/video_player_activity.dart',
    ).readAsStringSync();
    final dispose = src.indexOf('void dispose()');
    expect(
      src.substring(dispose, dispose + 400).contains('MpdTempFile.clearAll()'),
      isTrue,
    );
  });
}
