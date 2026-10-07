/// 局域网备份的加解密与摘要
///
/// 对应原项目: help/storage/LanBackupTransfer.kt Line 218-264 / 388-398 / 446-449
///
/// 与描述层一样是**纯逻辑**（只依赖 pointycastle 与 crypto），可独立单测。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:pointycastle/export.dart';

import 'lan_backup_descriptor.dart';

/// 局域网备份的加解密（对应原项目 AES_TRANSFORMATION = "AES/GCM/NoPadding"）
class LanBackupCipher {
  const LanBackupCipher._();

  /// GCM 认证标签长度（位）
  static const int macBits = 128;

  /// 密钥长度（字节）：AES-256
  static const int keyBytes = 32;

  /// 初始化向量长度（字节）：GCM 推荐值
  static const int ivBytes = 12;

  /// 构造 GCM 的附加认证数据（对应原项目 createCipher Line 395）
  ///
  /// AAD 参与认证但不加密。把协议名、版本、会话令牌都绑进去，意味着：
  /// 令牌不同则解密必然失败——令牌不只是"连接口令"，还是密钥完整性的一部分。
  static Uint8List aad(String token) => Uint8List.fromList(
        utf8.encode(
          '${LanBackupProtocol.name}:${LanBackupProtocol.version}:$token',
        ),
      );

  static GCMBlockCipher _cipher(
    bool forEncryption,
    Uint8List key,
    Uint8List iv,
    String token,
  ) {
    if (key.length != keyBytes) {
      throw ArgumentError('密钥必须为 $keyBytes 字节，实际 ${key.length}');
    }
    if (iv.length != ivBytes) {
      throw ArgumentError('IV 必须为 $ivBytes 字节，实际 ${iv.length}');
    }
    return GCMBlockCipher(AESEngine())
      ..init(
        forEncryption,
        AEADParameters(KeyParameter(key), macBits, iv, aad(token)),
      );
  }

  /// 加密（对应原项目 encryptBackup）
  static Uint8List encrypt(
    Uint8List plain,
    Uint8List key,
    Uint8List iv,
    String token,
  ) =>
      _cipher(true, key, iv, token).process(plain);

  /// 解密（对应原项目 decryptBackup）
  ///
  /// 数据被篡改、密钥/IV/令牌任一不符时，GCM 的认证会失败并抛异常
  /// （pointycastle 为 InvalidCipherTextException）。这比"解出乱码"安全得多。
  static Uint8List decrypt(
    Uint8List cipherText,
    Uint8List key,
    Uint8List iv,
    String token,
  ) =>
      _cipher(false, key, iv, token).process(cipherText);
}

/// 十六进制与 SHA-256 工具（对应原项目 toHex / hexToBytes / sha256）
class LanBackupHex {
  const LanBackupHex._();

  /// 字节转小写十六进制（对应原项目 ByteArray.toHex）
  static String encode(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  /// 十六进制转字节（对应原项目 String.hexToBytes）
  ///
  /// 长度不符或含非法字符时抛 [FormatException]，与描述层校验的口径一致。
  static Uint8List decode(String hex, {int? expectedLength}) {
    if (expectedLength != null && hex.length != expectedLength) {
      throw FormatException('十六进制长度应为 $expectedLength，实际 ${hex.length}');
    }
    if (!RegExp(r'^[0-9a-f]+$').hasMatch(hex)) {
      throw const FormatException('十六进制含非法字符');
    }
    if (hex.length.isOdd) {
      throw const FormatException('十六进制长度必须为偶数');
    }
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  /// 生成随机字节（对应原项目 randomBytes）
  ///
  /// 会话令牌与密钥必须用密码学安全的随机源，不能用 Random()。
  static Uint8List randomBytes(int size) {
    final rnd = SecureRandom('Fortuna');
    rnd.seed(KeyParameter(
      Uint8List.fromList(
        List<int>.generate(
          32,
          (_) => DateTime.now().microsecondsSinceEpoch & 0xFF,
        ),
      ),
    ));
    return rnd.nextBytes(size);
  }

  /// 字节的 SHA-256（对应原项目 sha256）
  static Uint8List sha256(Uint8List data) =>
      Uint8List.fromList(crypto.sha256.convert(data).bytes);

  /// 字节的 SHA-256 十六进制（描述里的 sha256 字段即此值）
  static String sha256Hex(Uint8List data) => encode(sha256(data));
}
