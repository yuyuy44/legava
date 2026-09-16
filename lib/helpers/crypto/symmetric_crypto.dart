/// 对称加密工具类（AES/DES/3DES）
///
/// 对应原项目: io.legado.app.help.crypto.SymmetricCryptoAndroid
///
/// **支持算法**: AES, DES, 3DES (DESede)
/// **支持模式**: ECB, CBC, CFB, OFB
/// **支持填充**: PKCS7, NoPadding
///
/// **实现方式**:
/// - AES/3DES: pointycastle PaddedBlockCipher (Registry API)
/// - DES: dart_des (仅支持 ECB/CBC)
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'package:dart_des/dart_des.dart' as des_lib;

/// 对称加密类
class SymmetricCrypto {
  final String algorithm;
  final Uint8List? key;

  /// 初始化向量（可选）
  ///
  /// 对齐原项目 `JsEncodeUtils.createSymmetricCrypto(transformation, key, iv)`：
  /// 原项目在 iv 非空时调用 `setIv(iv)`，否则不设置（交由 Hutool/JCE 决定）。
  /// 此处同样：传入则使用；未传入（null）时沿用全零 IV，
  /// 以保证既有调用（目前为 ECB，不使用 IV）行为不变。
  final Uint8List? iv;

  /// 构造函数
  ///
  /// [algorithm] 算法名称，如 "AES/ECB/PKCS7"
  /// [key] 密钥字节数组
  /// [iv] 初始化向量，CBC/CFB/OFB 模式使用；ECB 忽略
  SymmetricCrypto(this.algorithm, this.key, [this.iv]);

  /// 加密数据（字节数组）
  Uint8List encryptBytes(Uint8List data) {
    if (key == null) {
      throw StateError('Key not set');
    }

    final algo = algorithm.toUpperCase();
    final parts = algo.split('/');
    final baseAlgo = parts[0];

    // DES 使用 dart_des
    if (baseAlgo == 'DES') {
      return _desEncrypt(data, parts);
    }

    // AES/3DES 使用 pointycastle Registry API
    try {
      // 转换 transformation 格式：AES/CBC/PKCS7 -> AES/CBC/PKCS7
      final transformation = algorithm; // 不需要修改，保持原样

      final cipher = PaddedBlockCipher(transformation);
      final params = _createPaddedBlockCipherParameters();
      cipher.init(true, params); // true = 加密
      return cipher.process(data);
    } catch (e) {
      throw Exception('Encryption failed: $e');
    }
  }

  /// 加密字符串
  Uint8List encrypt(String data, {String? charset}) {
    final bytes = charset != null ? utf8.encode(data) : utf8.encode(data);
    return encryptBytes(Uint8List.fromList(bytes));
  }

  /// 加密为Base64字符串
  String encryptBase64(dynamic data, {String? charset}) {
    Uint8List bytes;

    if (data is String) {
      bytes = encrypt(data, charset: charset);
    } else if (data is Uint8List) {
      bytes = encryptBytes(data);
    } else if (data is List<int>) {
      bytes = encryptBytes(Uint8List.fromList(data));
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }

    return base64Encode(bytes);
  }

  /// 加密为十六进制字符串
  String encryptHex(dynamic data, {String? charset}) {
    Uint8List bytes;

    if (data is String) {
      bytes = encrypt(data, charset: charset);
    } else if (data is Uint8List) {
      bytes = encryptBytes(data);
    } else if (data is List<int>) {
      bytes = encryptBytes(Uint8List.fromList(data));
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }

    return _bytesToHex(bytes);
  }

  /// 解密数据（字节数组）
  Uint8List decryptBytes(Uint8List data) {
    if (key == null) {
      throw StateError('Key not set');
    }

    final algo = algorithm.toUpperCase();
    final parts = algo.split('/');
    final baseAlgo = parts[0];

    // DES 使用 dart_des
    if (baseAlgo == 'DES') {
      return _desDecrypt(data, parts);
    }

    // AES/3DES 使用 pointycastle Registry API
    try {
      final transformation = algorithm;

      final cipher = PaddedBlockCipher(transformation);
      final params = _createPaddedBlockCipherParameters();
      cipher.init(false, params); // false = 解密
      return cipher.process(data);
    } catch (e) {
      throw Exception('Decryption failed: $e');
    }
  }

  /// 解密字符串
  String decrypt(dynamic data, {String? charset}) {
    Uint8List bytes;

    if (data is String) {
      // 判断是hex还是base64
      if (_isHex(data)) {
        bytes = _hexToBytes(data);
      } else {
        bytes = base64Decode(data);
      }
    } else if (data is Uint8List) {
      bytes = data;
    } else if (data is List<int>) {
      bytes = Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }

    final decrypted = decryptBytes(bytes);
    return charset != null ? utf8.decode(decrypted) : utf8.decode(decrypted);
  }

  // ==================== 内部方法 ====================

  /// 创建加密参数
  CipherParameters _createParameters() {
    if (key == null) {
      throw StateError('Key not set');
    }

    final algo = algorithm.toUpperCase();

    // 解析算法模式（例如: AES/CBC/PKCS7）
    final parts = algo.split('/');
    final mode = parts.length > 1 ? parts[1] : 'ECB';

    // 根据算法确定 IV 长度
    final int ivLength;
    if (algo.contains('AES')) {
      ivLength = 16; // AES block size = 16 bytes
    } else if (algo.contains('DES')) {
      ivLength = 8; // DES/3DES block size = 8 bytes
    } else {
      ivLength = 16; // 默认
    }

    // ECB 模式（不需要IV）
    if (mode == 'ECB') {
      return KeyParameter(key!);
    }

    // CBC/CFB/OFB 模式（需要IV）—— 三者的参数构造完全相同，合并处理
    if (mode == 'CBC' || mode == 'CFB' || mode == 'OFB') {
      // 优先使用外部传入的 IV（对齐原项目 setIv）；
      // 未提供时沿用全零，以保证既有调用行为不变。
      //
      // 注：原项目基于 Hutool 的 SymmetricCrypto(algorithm, key)（未传 IV）时，
      // 其 AES 分支在 iv==null 时不设置 IvParameterSpec，实际交由 JCE 处理，
      // 与"全零"并不等价。但本类当前仅被 base_source.dart 以
      // 'AES/ECB/PKCS7' 调用（ECB 不使用 IV），该分支尚未被触发，
      // 故保持现状；若将来启用带 IV 的模式，应先用真实数据做互通验证。
      final ivBytes = (iv != null && iv!.length >= ivLength)
          ? Uint8List.fromList(iv!.sublist(0, ivLength))
          : Uint8List(ivLength);
      return ParametersWithIV(KeyParameter(key!), ivBytes);
    }

    // 不支持的模式
    throw UnimplementedError(
      'Unsupported mode: $mode in algorithm: $algorithm. '
      'Supported modes: ECB, CBC, CFB, OFB',
    );
  }

  /// 判断是否为十六进制字符串
  bool _isHex(String str) {
    return RegExp(r'^[0-9a-fA-F]+$').hasMatch(str);
  }

  /// 十六进制字符串转字节数组
  Uint8List _hexToBytes(String hex) {
    if (hex.length % 2 != 0) {
      throw ArgumentError('Invalid hex string length');
    }

    final bytes = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < hex.length; i += 2) {
      bytes[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
    }
    return bytes;
  }

  /// 字节数组转十六进制字符串
  String _bytesToHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  // ==================== PKCS7 Padding ====================

  /// PKCS7 填充
  Uint8List _pkcs7Pad(Uint8List data, int blockSize) {
    final padLength = blockSize - (data.length % blockSize);
    final padded = Uint8List(data.length + padLength);
    padded.setRange(0, data.length, data);
    for (var i = data.length; i < padded.length; i++) {
      padded[i] = padLength;
    }
    return padded;
  }

  /// 移除 PKCS7 填充
  Uint8List _pkcs7Unpad(Uint8List data, int blockSize) {
    if (data.isEmpty) {
      throw ArgumentError('Cannot unpad empty data');
    }
    final padLength = data[data.length - 1];
    if (padLength <= 0 || padLength > blockSize) {
      throw ArgumentError('Invalid padding length: $padLength');
    }
    return data.sublist(0, data.length - padLength);
  }

  // ==================== DES Implementation ====================

  /// DES 加密
  Uint8List _desEncrypt(Uint8List data, List<String> parts) {
    final mode = parts.length > 1 ? parts[1] : 'ECB';
    final padding = parts.length > 2 ? parts[2] : 'PKCS7';

    // 获取 IV（如果需要）
    Uint8List? iv;
    if (mode == 'CBC') {
      final params = _createParameters();
      if (params is ParametersWithIV) {
        iv = params.iv;
      } else {
        iv = Uint8List(8); // 默认全零 IV
      }
    }

    // 创建 DES 实例
    final desMode = mode == 'CBC' ? des_lib.DESMode.CBC : des_lib.DESMode.ECB;
    final des = des_lib.DES(key: key!, mode: desMode, iv: iv ?? Uint8List(8));

    // 应用填充
    Uint8List paddedData;
    if (padding.contains('NoPadding')) {
      paddedData = data;
    } else {
      paddedData = _pkcs7Pad(data, 8);
    }

    return Uint8List.fromList(des.encrypt(paddedData));
  }

  /// DES 解密
  Uint8List _desDecrypt(Uint8List data, List<String> parts) {
    final mode = parts.length > 1 ? parts[1] : 'ECB';
    final padding = parts.length > 2 ? parts[2] : 'PKCS7';

    // 获取 IV（如果需要）
    Uint8List? iv;
    if (mode == 'CBC') {
      final params = _createParameters();
      if (params is ParametersWithIV) {
        iv = params.iv;
      } else {
        iv = Uint8List(8);
      }
    }

    // 创建 DES 实例
    final desMode = mode == 'CBC' ? des_lib.DESMode.CBC : des_lib.DESMode.ECB;
    final des = des_lib.DES(key: key!, mode: desMode, iv: iv ?? Uint8List(8));

    final decrypted = des.decrypt(data);

    // 移除填充
    if (padding.contains('NoPadding')) {
      return Uint8List.fromList(decrypted);
    } else {
      return _pkcs7Unpad(Uint8List.fromList(decrypted), 8);
    }
  }

  // ==================== PaddedBlockCipher Parameters ====================

  /// 创建 PaddedBlockCipher 参数（用于 AES/3DES）
  PaddedBlockCipherParameters _createPaddedBlockCipherParameters() {
    final algo = algorithm.toUpperCase();
    final parts = algo.split('/');
    final mode = parts.length > 1 ? parts[1] : 'ECB';

    // ECB 模式（不需要IV）
    if (mode == 'ECB') {
      return PaddedBlockCipherParameters(KeyParameter(key!), null);
    }

    // CBC/CFB/OFB 模式（需要IV）
    final int ivLength;
    if (algo.contains('AES')) {
      ivLength = 16;
    } else if (algo.contains('DES')) {
      ivLength = 8;
    } else {
      ivLength = 16;
    }

    // 优先使用外部传入的 IV（对齐原项目 setIv）；
    // 未提供时沿用全零，以保证既有调用（ECB）行为不变。
    final ivBytes = (iv != null && iv!.length >= ivLength)
        ? Uint8List.fromList(iv!.sublist(0, ivLength))
        : Uint8List(ivLength);
    return PaddedBlockCipherParameters(
      ParametersWithIV(KeyParameter(key!), ivBytes),
      null,
    );
  }
}
