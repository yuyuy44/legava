import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/network_utils.dart';

void main() {
  group('NetworkUtils.isLanIPv4', () {
    test('私网地址可用', () {
      for (final ip in ['192.168.1.7', '10.0.0.5', '172.16.3.9', '172.31.255.1']) {
        expect(NetworkUtils.isLanIPv4(ip), isTrue, reason: ip);
      }
    });

    test('回环/链路本地/组播/公网/CGNAT 不可用', () {
      for (final ip in [
        '127.0.0.1',
        '169.254.1.1', // iOS awdl0（AirDrop）
        '0.0.0.0',
        '224.0.0.1',
        '8.8.8.8',
        '100.64.0.1', // 运营商 CGNAT，电脑连不上
        '172.32.0.1', // 172.16/12 之外的 172 段
        '192.169.1.1',
      ]) {
        expect(NetworkUtils.isLanIPv4(ip), isFalse, reason: ip);
      }
    });

    test('非法/非 IPv4 输入返回 false', () {
      for (final ip in ['', 'abc', '192.168.1', '999.1.1.1', 'fe80::1']) {
        expect(NetworkUtils.isLanIPv4(ip), isFalse, reason: ip);
      }
    });
  });
}
