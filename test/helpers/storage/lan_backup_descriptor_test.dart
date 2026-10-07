import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/lan_backup_descriptor.dart';

/// 重复字符串（Dart 的 String 没有 * 运算符，且常量上下文里不能用 List.filled）
String _rep(String s, int n) {
  final sb = StringBuffer();
  for (var i = 0; i < n; i++) {
    sb.write(s);
  }
  return sb.toString();
}

void main() {
  const now = 1_700_000_000_000;

  // 参数刻意设为可空并在体内兜底：默认参数值必须是常量，而 _rep() 是
  // 方法调用，不能出现在常量上下文里。
  LanBackupDescriptor base({
    String? protocol,
    int? version,
    List<String>? hosts,
    int? port,
    String? token,
    String? key,
    String? iv,
    int? size,
    String? sha256,
    String? deviceName,
    int? expiresAt,
  }) =>
      LanBackupDescriptor(
        protocol: protocol ?? LanBackupProtocol.name,
        version: version ?? LanBackupProtocol.version,
        hosts: hosts ?? const ['192.168.1.10'],
        port: port ?? 8080,
        token: token ?? _rep('a', 32),
        key: key ?? _rep('b', 64),
        iv: iv ?? _rep('c', 24),
        size: size ?? 1024,
        sha256: sha256 ?? _rep('d', 64),
        deviceName: deviceName ?? 'pixel',
        expiresAt: expiresAt ?? now + 60_000,
      );

  group('IPv4 判定', () {
    test('合法地址', () {
      expect(LanBackupDescriptor.isIPv4('192.168.1.1'), isTrue);
      expect(LanBackupDescriptor.isIPv4('10.0.0.255'), isTrue);
    });

    test('非法地址', () {
      expect(LanBackupDescriptor.isIPv4('192.168.1'), isFalse);
      expect(LanBackupDescriptor.isIPv4('192.168.1.256'), isFalse);
      expect(LanBackupDescriptor.isIPv4('192.168.01.1'), isFalse);
      expect(LanBackupDescriptor.isIPv4('example.com'), isFalse);
    });
  });

  group('私网地址判定', () {
    test('三段私网放行', () {
      expect(LanBackupDescriptor.isSiteLocalAddress('10.1.2.3'), isTrue);
      expect(LanBackupDescriptor.isSiteLocalAddress('172.16.0.1'), isTrue);
      expect(LanBackupDescriptor.isSiteLocalAddress('172.31.255.255'), isTrue);
      expect(LanBackupDescriptor.isSiteLocalAddress('192.168.0.1'), isTrue);
    });

    test('公网与边界外不放行', () {
      expect(LanBackupDescriptor.isSiteLocalAddress('8.8.8.8'), isFalse);
      expect(LanBackupDescriptor.isSiteLocalAddress('172.15.0.1'), isFalse);
      expect(LanBackupDescriptor.isSiteLocalAddress('172.32.0.1'), isFalse);
      expect(LanBackupDescriptor.isSiteLocalAddress('11.0.0.1'), isFalse);
    });
  });

  group('校验通过', () {
    test('合法描述不抛异常', () {
      expect(() => base().validate(now: now), returnsNormally);
    });

    test('二维码往返', () {
      final d = base();
      final decoded = LanBackupDescriptor.decode(d.toQrText(), now: now);
      expect(decoded.port, d.port);
      expect(decoded.token, d.token);
      expect(decoded.hosts, d.hosts);
    });
  });

  group('校验失败（各项对应上游 require）', () {
    test('协议名不符', () {
      expect(
        () => base(protocol: 'other').validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('版本不符', () {
      expect(
        () => base(version: 2).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('hosts 为空或超过 8 个', () {
      expect(
        () => base(hosts: const []).validate(now: now),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => base(hosts: List.filled(9, '192.168.1.1')).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('非私网地址被拒（安全关键）', () {
      expect(
        () => base(hosts: const ['8.8.8.8']).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('端口越界', () {
      expect(
        () => base(port: 80).validate(now: now),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => base(port: 70000).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('十六进制字段长度不符', () {
      expect(
        () => base(token: _rep('a', 31)).validate(now: now),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => base(key: _rep('b', 63)).validate(now: now),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => base(iv: _rep('c', 23)).validate(now: now),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => base(sha256: _rep('d', 63)).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('十六进制含非法字符', () {
      expect(
        () => base(token: _rep('g', 32)).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('size 越界', () {
      expect(
        () => base(size: 16).validate(now: now),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => base(size: LanBackupProtocol.maxEncryptedBytes + 1)
            .validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('设备名过长', () {
      expect(
        () => base(deviceName: _rep('x', 81)).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('会话已过期', () {
      expect(
        () => base(expiresAt: now - LanBackupProtocol.clockSkewMs - 1)
            .validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('过期时间在时钟偏移容忍内可通过', () {
      expect(
        () => base(expiresAt: now - LanBackupProtocol.clockSkewMs + 1000)
            .validate(now: now),
        returnsNormally,
      );
    });

    test('会话时间过远', () {
      expect(
        () => base(
          expiresAt:
              now + LanBackupProtocol.sessionMs + LanBackupProtocol.clockSkewMs + 1,
        ).validate(now: now),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('decode 异常输入', () {
    test('非 JSON 抛错', () {
      expect(
        () => LanBackupDescriptor.decode('not json', now: now),
        throwsA(isA<FormatException>()),
      );
    });

    test('JSON 非对象抛错', () {
      expect(
        () => LanBackupDescriptor.decode('[1,2]', now: now),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
