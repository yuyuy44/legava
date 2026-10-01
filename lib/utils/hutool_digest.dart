/// hutool `DigestUtil.digester` / `HMac` 的算法解析
///
/// 原项目 `JsEncodeUtils.kt:442/456/473/491` 走的是 hutool：
/// - `DigestUtil.digester(algorithm)` -> `MessageDigest.getInstance(algorithm)`
/// - `HMac(algorithm, key)` -> `SecretKeySpec(key, algorithm)` +
///   `Mac.getInstance(algorithm)`（`MacEngineFactory` 只对 `HmacSM3` 特判，
///   其余一律直传 JCA）
///
/// 也就是说 **算法名是任意 JCA 名**，不是一份固定清单。legava 之前把
/// `digestHex` / `HMacHex` 写成 5 个算法的 `switch`，两类常见书源写法直接抛
/// `UnsupportedError`：
/// - `java.digestHex(data, "SHA-224")` —— 原项目支持
/// - `java.HMacHex(data, "HmacSHA256", key)` —— **这才是 JCA 的 Mac 名**，
///   旧实现对 `Hmac*` 一律不认（只认裸的 `SHA256`）
///
/// 这里改成「按 JCA 名解析算法」，与 `MessageDigest.getInstance` /
/// `Mac.getInstance` 对齐：大小写不敏感，`SHA` / `SHA1` 是 `SHA-1` 的别名，
/// Mac 名统一是 `Hmac<摘要名>`。
library;

import 'dart:convert';

import 'package:pointycastle/export.dart' as pc;

/// hutool 摘要 / HMAC 的算法解析
class HutoolDigest {
  /// JCA 算法名（规范化后）-> pointycastle 的注册名
  ///
  /// 规范化规则：trim -> 转大写 -> 去掉 `-` `_` 与空格。
  /// 所以 `SHA-256`、`sha256`、`Sha_256` 都归到 `SHA256`。
  static const Map<String, String> _digesters = {
    'MD2': 'MD2',
    'MD4': 'MD4',
    'MD5': 'MD5',
    // JCA 里 SHA / SHA1 都是 SHA-1 的别名（Java 标准算法名表）
    'SHA': 'SHA-1',
    'SHA1': 'SHA-1',
    'SHA224': 'SHA-224',
    'SHA256': 'SHA-256',
    'SHA384': 'SHA-384',
    'SHA512': 'SHA-512',
    'SHA512/224': 'SHA-512/224',
    'SHA512/256': 'SHA-512/256',
    'SHA3224': 'SHA3-224',
    'SHA3256': 'SHA3-256',
    'SHA3384': 'SHA3-384',
    'SHA3512': 'SHA3-512',
    'RIPEMD128': 'RIPEMD-128',
    'RIPEMD160': 'RIPEMD-160',
    'RIPEMD256': 'RIPEMD-256',
    'RIPEMD320': 'RIPEMD-320',
    'TIGER': 'Tiger',
    'WHIRLPOOL': 'Whirlpool',
    'SM3': 'SM3',
    'BLAKE2B': 'Blake2b',
  };

  /// 对应 `DigestUtil.digester(algorithm)`：`MessageDigest.getInstance(name)`
  ///
  /// 算法名无法解析时抛 [UnsupportedError]，对应 JCA 的
  /// `NoSuchAlgorithmException`（hutool 会包成 `CryptoException`）。
  static pc.Digest digester(String algorithm) {
    return pc.Digest(_resolve(algorithm));
  }

  /// 把 JCA 摘要算法名解析成 pointycastle 的注册名
  ///
  /// `Sign` 解析 `<摘要>withRSA` 时复用同一套别名表，保证
  /// `digestHex(data, "SHA256")` 与 `createSign("SHA256withRSA")` 走到
  /// 同一个 `SHA-256`。
  static String resolveDigest(String algorithm) => _resolve(algorithm);

  /// 对应 `HMac(algorithm, key)`：`Mac.getInstance(name)`
  ///
  /// JCA 的 Mac 名是 `Hmac<摘要名>`（`HmacSHA256`、`HmacSHA1`…），
  /// 所以先剥掉 `Hmac` 前缀再按摘要名解析。
  ///
  /// **已知偏差（有意保留）**：裸摘要名（如 `SHA256`）在 JCA 里
  /// `Mac.getInstance` 会抛 `NoSuchAlgorithmException`，这里一并接受。
  /// 理由：legava 早期版本只认裸名，若改成一律拒绝会让已有书源报错；
  /// 这个放宽**只**影响原项目本来就失败的入参，不会改变任何成功结果。
  static pc.Mac mac(String algorithm) {
    final name = _resolve(algorithm, stripHmacPrefix: true);
    // pointycastle 为每个摘要都注册了 `<名>/HMAC`，块大小（HMAC 的 B）由
    // 注册表内部确定，比自己猜 padLength 可靠（SHA-3 是 136 不是 64）。
    return pc.Mac('$name/HMAC');
  }

  /// 摘要（小写十六进制）
  ///
  /// 对应 `Digester.digestHex(data)`：数据按 UTF-8 取字节（DigestUtil 的
  /// `digest(String)` 默认 `CharsetUtil.UTF_8`）。
  static String digestHex(String algorithm, String data) {
    return toHex(digester(algorithm).process(utf8.encode(data)));
  }

  /// 摘要（Base64，无换行、带 `=` 填充）
  ///
  /// 对应 `JsEncodeUtils.digestBase64Str` 的
  /// `Base64.encodeToString(digest, Base64.NO_WRAP)`：android.util.Base64 的
  /// NO_WRAP 只去掉换行，**保留填充**，等价于标准 base64。
  static String digestBase64(String algorithm, String data) {
    return base64Encode(digester(algorithm).process(utf8.encode(data)));
  }

  /// HMAC（小写十六进制）
  ///
  /// 对应 `HMac(algorithm, key).digestHex(data)`：key 是
  /// `key.toByteArray()`（Kotlin = UTF-8），data 同样按 UTF-8。
  static String hmacHex(String algorithm, String data, String key) {
    return toHex(_hmac(algorithm, key).process(utf8.encode(data)));
  }

  /// HMAC（Base64，无换行、带 `=` 填充）
  static String hmacBase64(String algorithm, String data, String key) {
    return base64Encode(_hmac(algorithm, key).process(utf8.encode(data)));
  }

  static pc.Mac _hmac(String algorithm, String key) {
    final keyBytes = utf8.encode(key);
    // 对齐 `new SecretKeySpec(key, algorithm)`：空密钥会抛
    // IllegalArgumentException（JDK 实测），不是产出空摘要。
    if (keyBytes.isEmpty) {
      throw ArgumentError.value(key, 'key', 'HMAC 密钥不能为空');
    }
    return mac(algorithm)..init(pc.KeyParameter(keyBytes));
  }

  /// 字节 -> 小写十六进制（对应 hutool `HexUtil.encodeHexStr`）
  static String toHex(List<int> bytes) {
    final out = StringBuffer();
    for (final b in bytes) {
      out.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return out.toString();
  }

  /// 把 JCA 算法名解析成 pointycastle 的注册名
  static String _resolve(String algorithm, {bool stripHmacPrefix = false}) {
    var name = algorithm.trim();
    if (stripHmacPrefix && name.toLowerCase().startsWith('hmac')) {
      name = name.substring(4);
    }
    final key = name.toUpperCase().replaceAll(RegExp(r'[-_ ]'), '');
    final resolved = _digesters[key];
    if (resolved == null) {
      throw UnsupportedError('不支持的算法: $algorithm');
    }
    return resolved;
  }
}
