import 'package:test/test.dart';
import 'package:legava/utils/hutool_validator.dart';

/// 期望值取自 JDK 25 + hutool-core 5.8.22 的实测输出（37023 组对拍，0 差异）。
///
/// 注意这里测的是 hutool `Validator` 本身（`Validator.isIpv4` / `isIpv6`）；
/// `NetworkUtils.isIPv4Address` / `isIPv6Address` 在这之上还加了两道前置判断
/// （首字符必须 '1'..'9'、必须恰好 3 个 '.' / 必须含 ':'），那两道判断也包含在
/// 上述对拍里（`network_utils.dart` 带 Flutter 依赖，无法纯 dart 跑）。
void main() {
  group('HutoolValidator.isIpv4', () {
    test('常规地址', () {
      expect(HutoolValidator.isIpv4('1.2.3.4'), isTrue);
      expect(HutoolValidator.isIpv4('9.9.9.9'), isTrue);
      expect(HutoolValidator.isIpv4('127.0.0.1'), isTrue);
      expect(HutoolValidator.isIpv4('255.255.255.255'), isTrue);
    });

    test('第二段 [0-1]?\\d?\\d 允许前导零（InternetAddress.tryParse 会拒绝）', () {
      expect(HutoolValidator.isIpv4('0.0.0.0'), isTrue);
      expect(HutoolValidator.isIpv4('01.2.3.4'), isTrue);
      expect(HutoolValidator.isIpv4('1.02.3.4'), isTrue);
      expect(HutoolValidator.isIpv4('1.2.3.04'), isTrue);
      expect(HutoolValidator.isIpv4('099.1.1.1'), isTrue);
    });

    test('越界与畸形', () {
      expect(HutoolValidator.isIpv4('256.1.1.1'), isFalse);
      expect(HutoolValidator.isIpv4('1.2.3.256'), isFalse);
      expect(HutoolValidator.isIpv4('1.2.3'), isFalse);
      expect(HutoolValidator.isIpv4('1.2.3.4.5'), isFalse);
      expect(HutoolValidator.isIpv4('1.2.3.4:80'), isFalse);
      expect(HutoolValidator.isIpv4('localhost'), isFalse);
      expect(HutoolValidator.isIpv4(''), isFalse);
    });

    test('null 返回 false（对应 ReUtil.isMatch 的 content == null 分支）', () {
      expect(HutoolValidator.isIpv4(null), isFalse);
    });
  });

  group('HutoolValidator.isIpv6', () {
    test('常见写法', () {
      expect(HutoolValidator.isIpv6('::1'), isTrue);
      expect(HutoolValidator.isIpv6('::'), isTrue);
      expect(HutoolValidator.isIpv6('fe80::1'), isTrue);
      expect(HutoolValidator.isIpv6('2001:db8::1'), isTrue);
      expect(HutoolValidator.isIpv6('1:2:3:4:5:6:7:8'), isTrue);
      expect(HutoolValidator.isIpv6('0:0:0:0:0:0:0:0'), isTrue);
      expect(HutoolValidator.isIpv6('FFFF::FFFF'), isTrue);
      expect(HutoolValidator.isIpv6('abcd::'), isTrue);
      expect(HutoolValidator.isIpv6('ABCD::1'), isTrue);
      expect(HutoolValidator.isIpv6('::ffff:1.2.3.4'), isTrue);
      expect(HutoolValidator.isIpv6('::ffff:255.255.255.255'), isTrue);
    });

    test('只有 fe80: 开头的才认带作用域 ID 的写法', () {
      expect(HutoolValidator.isIpv6('fe80::1%eth0'), isTrue);
      expect(HutoolValidator.isIpv6('fe80::%eth0'), isTrue);
      // InternetAddress.tryParse 这个也接受，hutool 不接受
      expect(HutoolValidator.isIpv6('::1%eth0'), isFalse);
    });

    test('畸形', () {
      expect(HutoolValidator.isIpv6('1::2::3'), isFalse);
      expect(HutoolValidator.isIpv6('12345::1'), isFalse);
      expect(HutoolValidator.isIpv6('g::1'), isFalse);
      expect(HutoolValidator.isIpv6('1:2:3:4:5:6:7'), isFalse);
      expect(HutoolValidator.isIpv6('::ffff:256.1.1.1'), isFalse);
      expect(HutoolValidator.isIpv6('localhost'), isFalse);
      expect(HutoolValidator.isIpv6('1.2.3.4'), isFalse);
      expect(HutoolValidator.isIpv6(''), isFalse);
    });

    test('null 返回 false', () {
      expect(HutoolValidator.isIpv6(null), isFalse);
    });
  });
}
