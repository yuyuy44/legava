/// 数字签名工具类
/// 
/// 对应原项目: io.legado.app.help.crypto.Sign
/// 
/// 原项目 `Sign(algorithm)` 继承 hutool 的 `cn.hutool.crypto.asymmetric.Sign`，
/// `init()` 里第一件事就是 `SecureUtil.createSignature(algorithm)` =
/// **`Signature.getInstance(algorithm)`**——算法名是**任意 JCA 签名算法名**，
/// 不是一份固定清单。
///
/// legava 以前把算法名写成 4 个分支的 `if`：`SHA256withRSA` / `SHA1withRSA` /
/// `MD5withRSA`，其余**含 RSA 的一律默认 SHA-256**，不含 RSA 的直接抛错。
/// 于是 `SHA512withRSA`、`SHA384withRSA`、`SHA224withRSA`、`MD2withRSA`
/// 全部被**静默算成 SHA-256**——不报错，只给出完全错误的签名值。
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import '../../utils/hutool_digest.dart';
import 'rsa_key_parser.dart';

/// 数字签名类
class Sign {
  final String algorithm;
  RSAPublicKey? _publicKey;
  RSAPrivateKey? _privateKey;

  /// pointycastle 的签名引擎（`<摘要>/RSA`）
  ///
  /// 在构造时就建好：**对齐原项目的报错时机**——hutool 的 `Sign(algorithm)`
  /// 在构造阶段就 `Signature.getInstance(algorithm)`，算法名非法当场抛
  /// `CryptoException`（JDK 25 实测 `RSA` / `abc` / `''` / `MD4withRSA` /
  /// `RIPEMD160withRSA` 全部构造失败）。legava 以前是懒解析，非法算法一路
  /// 走到 `sign()` 才失败，而且 js_bridge 会把异常吞成 `null`。
  ///
  /// 实例可以复用：`init()` 每次会 `reset()`（见
  /// `RSASigner.init`），与原项目每次 `signature.initSign(privateKey)` 等价。
  final Signer _engine;

  /// 构造函数
  /// 
  /// [algorithm] 签名算法，如 "SHA256withRSA"
  Sign(this.algorithm) : _engine = _createEngine(algorithm);

  /// 设置私钥（PEM格式字符串）
  Sign setPrivateKey(String key) {
    try {
      _privateKey = RsaKeyParser.parsePrivateKeyPem(key);
    } catch (e) {
      throw ArgumentError('Invalid private key format: $e');
    }
    return this;
  }
  
  /// 设置公钥（PEM格式字符串）
  Sign setPublicKey(String key) {
    try {
      _publicKey = RsaKeyParser.parsePublicKeyPem(key);
    } catch (e) {
      throw ArgumentError('Invalid public key format: $e');
    }
    return this;
  }
  
  /// 签名数据
  /// 
  /// [data] 待签名数据
  Uint8List sign(Uint8List data) {
    if (_privateKey == null) {
      throw StateError('Private key not set');
    }
    
    _engine.init(true, PrivateKeyParameter<RSAPrivateKey>(_privateKey!));
    final signature = _engine.generateSignature(data);
    
    // RSASignature类型转换
    if (signature is RSASignature) {
      return signature.bytes;
    }
    
    // 其他类型的Signature需要序列化
    throw UnimplementedError('Unsupported signature type: ${signature.runtimeType}');
  }
  
  /// 签名为Base64字符串
  String signBase64(dynamic data) {
    final signature = sign(_asBytes(data));
    return base64Encode(signature);
  }
  
  /// 签名为十六进制字符串
  ///
  /// 对应 hutool `Sign.signHex(String)` = `HexUtil.encodeHexStr(sign(data))`
  /// ——小写十六进制（书源文档 jsHelp.md 里 `sign.signHex(data)` 是公开 API）。
  String signHex(dynamic data) {
    final signature = sign(_asBytes(data));
    return HutoolDigest.toHex(signature);
  }
  
  /// 验证签名
  /// 
  /// [data] 原始数据
  /// [signature] 签名数据
  bool verify(Uint8List data, Uint8List signature) {
    if (_publicKey == null) {
      throw StateError('Public key not set');
    }
    
    _engine.init(false, PublicKeyParameter<RSAPublicKey>(_publicKey!));
    
    try {
      final rsaSignature = RSASignature(signature);
      return _engine.verifySignature(data, rsaSignature);
    } catch (e) {
      return false;
    }
  }
  
  /// 验证Base64签名
  bool verifyBase64(dynamic data, String signatureBase64) {
    // 先转换 data：类型不支持时应抛 ArgumentError（与 signBase64/signHex 一致）。
    // 若先解 base64，签名串非法会先抛 FormatException，掩盖真正的类型错误。
    final bytes = _asBytes(data);
    return verify(bytes, base64Decode(signatureBase64));
  }
  
  // ==================== 内部方法 ====================
  
  /// 创建签名引擎，对应 `Signature.getInstance(algorithm)`
  static Signer _createEngine(String algorithm) {
    final name = _resolveSignerName(algorithm);
    try {
      return Signer(name);
    } on RegistryFactoryException {
      // pointycastle 的 `RSASigner` 只为 10 个摘要登记了 DER DigestInfo
      // （MD2/MD4/MD5/RIPEMD-128/160/256、SHA-1/224/256/384/512），
      // 其余摘要走到这里就是 `RegistryFactoryException`。
      // 转成 UnsupportedError，对齐 JCA 的 NoSuchAlgorithmException。
      throw UnsupportedError('不支持的签名算法: $algorithm');
    }
  }

  /// 把 JCA 签名算法名解析成 pointycastle 的注册名
  ///
  /// JCA 的签名算法名形如 `<摘要>with<密钥算法>`（`SHA256withRSA`、
  /// `SHA1withECDSA`、`SHA256withRSA/PSS`…），大小写不敏感。
  static String _resolveSignerName(String algorithm) {
    final name = algorithm.trim();
    final lower = name.toLowerCase();
    final i = lower.lastIndexOf('with');
    if (i <= 0) {
      // 没有 `with`（`RSA`、`RSASSA-PSS`、`abc`、`''`）在 JCA 里
      // `Signature.getInstance` 也是抛 NoSuchAlgorithmException
      // （JDK 25 实测 `RSA` / `abc` / `''` 都失败）。
      throw UnsupportedError('不支持的签名算法: $algorithm');
    }
    final digestPart = name.substring(0, i);
    final keyPart =
        name.substring(i + 4).toUpperCase().replaceAll(RegExp(r'[-_ ]'), '');

    // legava 的密钥解析（`RsaKeyParser`）只有 RSA，DSA/ECDSA 拿到密钥这一步
    // 就必然失败。原项目把它们交给 JCA 是能用的，这里属于**能力缺口**——
    // 明确报"不支持"，而不是像改之前那样静默退化成 RSA-SHA256 给出错误签名。
    if (keyPart != 'RSA') {
      throw UnsupportedError(
          '暂不支持的签名算法: $algorithm（legava 目前只解析 RSA 密钥）');
    }
    // `NONEwithRSA` = 不摘要、直接对原文做 RSA 运算（原文必须短于模长）。
    // pointycastle 的 `RSASigner` 必须带 DigestInfo，做不到。
    if (digestPart.trim().toUpperCase() == 'NONE') {
      throw UnsupportedError('暂不支持 NONEwithRSA（不做摘要的裸 RSA 签名）');
    }

    // 复用 hutool 摘要名的解析（`SHA1` / `SHA256` / `SHA-384` …），
    // 与 `MessageDigest.getInstance` 用同一套别名。
    final digest = HutoolDigest.resolveDigest(digestPart);
    return '$digest/RSA';
  }

  /// 把 `String` / `Uint8List` / `List<int>` 统一成字节
  ///
  /// 对应 hutool `Sign.sign(String)` 的 `StrUtil.bytes(data, UTF-8)`。
  static Uint8List _asBytes(dynamic data) {
    if (data is String) {
      return Uint8List.fromList(utf8.encode(data));
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    }
    throw ArgumentError('Unsupported data type: ${data.runtimeType}');
  }
}
