/// 对称加密工具类（AES/DES/3DES）
///
/// 对应原项目: io.legado.app.help.crypto.SymmetricCryptoAndroid
///
/// **支持算法**: AES, DES, 3DES (DESede)
/// **支持模式**: ECB, CBC, CFB, OFB, CTR
/// **支持填充**: PKCS5Padding / PKCS7Padding, NoPadding, ZeroPadding
///
/// **实现方式**:
/// - AES/3DES: pointycastle（PKCS7 走 PaddedBlockCipher，其余走裸 BlockCipher）
/// - DES: dart_des（仅支持 ECB/CBC）
///
/// ## transformation 是 JCE 名，不是 pointycastle 名
///
/// 原项目把 transformation **原样**交给 `Cipher.getInstance`
/// （hutool `SymmetricCrypto.init` → `new CipherWrapper(algorithm)`），
/// 所以书源写的是 **JCE 名**：`AES/ECB/PKCS7Padding`、`AES/CBC/PKCS5Padding`、
/// `AES/ECB/NoPadding`、`AES/ECB/ZeroPadding`……
///
/// legava 以前把 transformation 原样传给 pointycastle 的
/// `PaddedBlockCipher(transformation)`，而 pointycastle 的注册表里
/// **只有 `PKCS7` 和 `ISO7816d4` 两个 Padding**——`PKCS7Padding` /
/// `PKCS5Padding` / `NoPadding` / `ZeroPadding` 全部
/// `RegistryFactoryException`，再被 js_bridge 的 `catch → null` 吞掉。
/// 实测 15 个常见 transformation 里 **13 个静默返回 null**，
/// 只有 `DES/ECB/PKCS5Padding` / `DES/CBC/PKCS5Padding` 碰巧能用
/// （走 dart_des 分支、且 `NoPadding` 判断没命中就当 PKCS7 处理）。
///
/// 这里补上 JCE transformation → pointycastle 的解析，见 [_resolve]。
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'package:dart_des/dart_des.dart' as des_lib;

import '../../utils/app_charset.dart';

/// [_fitInput] 的结果：实际喂给 cipher 的字节 + 输出应保留的长度
class _FittedInput {
  final Uint8List input;
  final int outputLength;

  const _FittedInput(this.input, this.outputLength);
}

/// JCE 里的流语义模式：可以处理任意长度的数据
const Set<String> _streamModes = {'CFB', 'OFB', 'CTR'};

/// 填充方式
enum _SymPadding {
  /// `PKCS5Padding` / `PKCS7Padding`（对块密码是同一套填充）
  pkcs7,

  /// `NoPadding`：不做填充，数据长度必须是块长整数倍
  none,

  /// `ZeroPadding`：hutool 特判——补 0 到块倍数，解密后去掉末尾所有 0
  zero,
}

/// 解析后的 transformation
class _Transformation {
  /// 基础算法：`AES` / `DESede` / `DES`
  final String base;

  /// 模式：`ECB` / `CBC` / `CFB` / `OFB` / `CTR`
  final String mode;

  /// CFB / OFB 的段位数（JCE 默认 = 块长 * 8，如 AES 的 CFB128）
  final int? segmentBits;

  final _SymPadding padding;

  final int blockSize;

  const _Transformation({
    required this.base,
    required this.mode,
    required this.padding,
    required this.blockSize,
    this.segmentBits,
  });

  /// pointycastle 的 BlockCipher 注册名
  ///
  /// CFB / OFB 在 pointycastle 里必须带位数（`AES/CFB-128`），
  /// 不认裸的 `/CFB`。
  String get engineName {
    final m = segmentBits == null ? mode : '$mode-$segmentBits';
    return '$base/$m';
  }
}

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
  ///
  /// **已知差异**：原项目不设 IV 时，JCE 对 CBC 等模式会**随机生成** IV，
  /// 密文不可复现；legava 用全零。见评审文档「待办 34」。
  final Uint8List? iv;

  /// 构造函数
  ///
  /// [algorithm] 算法名称，JCE 写法如 "AES/ECB/PKCS7Padding"
  /// [key] 密钥字节数组
  /// [iv] 初始化向量，CBC/CFB/OFB/CTR 模式使用；ECB 忽略
  ///
  /// 算法无法解析时抛 [UnsupportedError]（对齐
  /// `Cipher.getInstance` 的 `NoSuchAlgorithmException`）。
  SymmetricCrypto(this.algorithm, this.key, [this.iv])
      : _t = _resolve(algorithm);

  final _Transformation _t;

  /// 加密数据（字节数组）
  Uint8List encryptBytes(Uint8List data) {
    if (key == null) {
      throw StateError('Key not set');
    }
    if (_t.base == 'DES') {
      return _desRun(data, true);
    }

    final params = _createEngineParameters();
    if (_t.padding == _SymPadding.pkcs7) {
      final cipher = PaddedBlockCipher('${_t.engineName}/PKCS7');
      cipher.init(true, PaddedBlockCipherParameters(params, null));
      return cipher.process(data);
    }

    final cipher = BlockCipher(_t.engineName);
    cipher.init(true, params);
    final input = _fitInput(data, cipher.blockSize);
    final out = _processBlocks(cipher, input.input);
    return Uint8List.sublistView(out, 0, input.outputLength);
  }

  /// 解密数据（字节数组）
  Uint8List decryptBytes(Uint8List data) {
    if (key == null) {
      throw StateError('Key not set');
    }
    if (_t.base == 'DES') {
      return _desRun(data, false);
    }

    final params = _createEngineParameters();
    if (_t.padding == _SymPadding.pkcs7) {
      final cipher = PaddedBlockCipher('${_t.engineName}/PKCS7');
      cipher.init(false, PaddedBlockCipherParameters(params, null));
      return cipher.process(data);
    }

    final cipher = BlockCipher(_t.engineName);
    cipher.init(false, params);
    final input = _fitInput(data, cipher.blockSize);
    final out = _processBlocks(cipher, input.input);
    final cut = Uint8List.sublistView(out, 0, input.outputLength);
    return _t.padding == _SymPadding.zero ? _zeroUnpad(cut) : cut;
  }

  /// 加密字符串
  ///
  /// 对应 hutool `SymmetricCrypto.encrypt(String data, Charset charset)`。
  Uint8List encrypt(String data, {String? charset}) {
    final bytes = _encode(data, charset);
    return encryptBytes(Uint8List.fromList(bytes));
  }

  /// 解密字符串
  String decrypt(dynamic data, {String? charset}) {
    Uint8List bytes;

    if (data is String) {
      // 对应 legado `SymmetricCryptoAndroid.decrypt(String)`：
      //   `if (data.isHex()) HexUtil.decodeHex(data) else Base64.decode(data)`
      // 注意这里用的是 **legado 自己的 `String.isHex()`**
      // （`StringExtensions.kt`，逐字符 `all { ... }`、空串为 true），
      // 与非对称那条链的 hutool `Validator.isHex`（`^[a-fA-F0-9]+$` 全串匹配）
      // 不是同一个函数。两者只在空串上有差别，而空串无论走哪支都得到空字节。
      if (_isHex(data)) {
        bytes = _hexToBytes(data);
      } else {
        bytes = Uint8List.fromList(base64Decode(data));
      }
    } else if (data is Uint8List) {
      bytes = data;
    } else if (data is List<int>) {
      bytes = Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }

    final decrypted = decryptBytes(bytes);
    return _decode(decrypted, charset);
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

  // ==================== transformation 解析 ====================

  /// 基础算法（规范化后的大写 key）-> 块长
  ///
  /// pointycastle 注册的 BlockCipher 只有 AES / RC2 / DESede（外加各 mode 后缀），
  /// 没有 DES，所以 DES 单独走 dart_des。
  static const Map<String, int> _blockSizes = {
    'AES': 16,
    'DESEDE': 8,
    'DES': 8,
  };

  /// 基础算法（规范化后的大写 key）-> 引擎用的算法名
  ///
  /// 不能直接用规范化后的名字：pointycastle 的注册表查找**大小写敏感**，
  /// 注册名是 `DESede` 而不是 `DESEDE`。
  static const Map<String, String> _engineNames = {
    'AES': 'AES',
    'DESEDE': 'DESede',
    'DES': 'DES',
  };

  /// 把 JCE transformation 解析成 pointycastle 能认的形式
  ///
  /// JCE 规则（与 `Cipher.getInstance` 一致）：
  /// - 只写算法（`AES`）时默认 `ECB` + `PKCS5Padding`；
  /// - 只写两段（`AES/CBC`）时 padding 默认 `PKCS5Padding`；
  /// - 名字大小写不敏感。
  static _Transformation _resolve(String algorithm) {
    final parts = algorithm.trim().split('/');
    if (parts.isEmpty || parts.length > 3 || parts[0].trim().isEmpty) {
      throw UnsupportedError('不支持的 transformation: $algorithm');
    }

    final baseKey = _norm(parts[0]);
    // JCE 里 3DES 与 DESede 等价
    final base = baseKey == '3DES' ? 'DESEDE' : baseKey;
    final blockSize = _blockSizes[base];
    if (blockSize == null) {
      throw UnsupportedError(
          '暂不支持的对称算法: ${parts[0]}（legava 目前支持 AES / DES / DESede）');
    }

    // ---- 模式 ----
    final modePart = parts.length > 1 && parts[1].trim().isNotEmpty
        ? _norm(parts[1])
        : 'ECB';
    var mode = modePart;
    int? segmentBits;
    if (modePart.startsWith('CFB')) {
      mode = 'CFB';
      segmentBits = _segmentBits(modePart, 3, blockSize, algorithm);
    } else if (modePart.startsWith('OFB')) {
      mode = 'OFB';
      segmentBits = _segmentBits(modePart, 3, blockSize, algorithm);
    } else if (modePart != 'ECB' &&
        modePart != 'CBC' &&
        modePart != 'CTR' &&
        modePart != 'NONE') {
      throw UnsupportedError('暂不支持的模式: ${parts[1]}');
    }
    // JCE 里 CFB/OFB/CTR 都要求 IV，ECB 不需要

    // ---- 填充 ----
    final padPart = parts.length > 2 && parts[2].trim().isNotEmpty
        ? _norm(parts[2])
        : 'PKCS5PADDING';
    _SymPadding padding;
    switch (padPart) {
      case 'PKCS5PADDING':
      case 'PKCS7PADDING':
        // 对块密码，SunJCE 的 PKCS5Padding 就是 PKCS#7 填充，两者等价
        padding = _SymPadding.pkcs7;
        break;
      case 'PKCS5':
      case 'PKCS7':
        // pointycastle 自己的名字，legava 内部（base_source.dart）在用
        padding = _SymPadding.pkcs7;
        break;
      case 'NOPADDING':
        padding = _SymPadding.none;
        break;
      case 'ZEROPADDING':
        // hutool 的 init() 会把 ZeroPadding 换成 NoPadding 并标记单独处理
        padding = _SymPadding.zero;
        break;
      default:
        throw UnsupportedError('暂不支持的填充: ${parts[2]}');
    }

    return _Transformation(
      base: _engineNames[base]!,
      mode: mode,
      padding: padding,
      blockSize: blockSize,
      segmentBits: segmentBits,
    );
  }

  /// 规范化：去空白、转大写、去掉 `-` `_` 与空格
  static String _norm(String s) =>
      s.trim().toUpperCase().replaceAll(RegExp(r'[-_ ]'), '');

  /// `CFB128` / `CFB8` / `CFB` 的位数，缺省为块长 * 8（JCE 的默认段长）
  static int _segmentBits(
      String modePart, int prefixLen, int blockSize, String algorithm) {
    final digits = modePart.substring(prefixLen);
    if (digits.isEmpty) return blockSize * 8;
    final v = int.tryParse(digits);
    if (v == null || v % 8 != 0) {
      throw UnsupportedError('不支持的段长度: $algorithm');
    }
    return v;
  }

  // ==================== 引擎参数 ====================

  /// 创建底层 cipher 的参数
  CipherParameters _createEngineParameters() {
    final keyParam = KeyParameter(key!);
    if (_t.mode == 'ECB' || _t.mode == 'NONE') {
      return keyParam;
    }
    return ParametersWithIV(keyParam, _ivBytes());
  }

  /// IV 字节：优先用外部传入的，不足则补零、超出则截断
  Uint8List _ivBytes() {
    final n = _t.blockSize;
    if (iv != null && iv!.length >= n) {
      return Uint8List.fromList(iv!.sublist(0, n));
    }
    if (iv != null && iv!.isNotEmpty) {
      final out = Uint8List(n);
      out.setRange(0, iv!.length, iv!);
      return out;
    }
    return Uint8List(n);
  }

  /// 用裸 BlockCipher 逐块处理（NoPadding / ZeroPadding 用）
  static Uint8List _processBlocks(BlockCipher cipher, Uint8List input) {
    final bs = cipher.blockSize;
    if (input.isEmpty) return Uint8List(0);
    if (input.length % bs != 0) {
      throw ArgumentError(
          '数据长度 ${input.length} 不是块长 $bs 的整数倍（NoPadding 要求整除）');
    }
    final out = Uint8List(input.length);
    for (var off = 0; off < input.length; off += bs) {
      cipher.processBlock(input, off, out, off);
    }
    return out;
  }

  /// NoPadding / ZeroPadding 的输入适配
  ///
  /// - `ZeroPadding`：补 0 到块倍数，输出就是补后的长度（对齐 hutool）。
  /// - `NoPadding`：**块模式**（ECB/CBC）要求长度整除，否则抛错；
  ///   **流模式**（CFB/OFB/CTR）在 JCE 里可以处理任意长度，末块补 0 处理后
  ///   截断回原长——CFB/OFB/CTR 的 keystream 与明文无关，截断不影响前面的字节，
  ///   所以结果与 JCE 一致（实测 `AES/CFB/NoPadding` 加密 5 字节得到 5 字节密文）。
  _FittedInput _fitInput(Uint8List data, int bs) {
    if (_t.padding == _SymPadding.zero) {
      final padded = _zeroPad(data, bs);
      return _FittedInput(padded, padded.length);
    }
    if (data.length % bs == 0) {
      return _FittedInput(data, data.length);
    }
    if (!_streamModes.contains(_t.mode)) {
      throw ArgumentError(
          '数据长度 ${data.length} 不是块长 $bs 的整数倍（NoPadding 要求整除）');
    }
    return _FittedInput(_zeroPad(data, bs), data.length);
  }

  /// ZeroPadding 加密侧：补 0 到块倍数（已整除则**不补**，对齐 hutool）
  static Uint8List _zeroPad(Uint8List data, int blockSize) {
    final rem = data.length % blockSize;
    if (rem == 0) return data;
    final out = Uint8List(data.length + blockSize - rem);
    out.setRange(0, data.length, data);
    return out;
  }

  /// ZeroPadding 解密侧：去掉末尾**所有** 0（对齐 hutool
  /// `copyForZeroPadding` 的 `while (i >= 0 && 0 == buffer[i]) i--`）
  static Uint8List _zeroUnpad(Uint8List data) {
    var i = data.length - 1;
    while (i >= 0 && data[i] == 0) {
      i--;
    }
    return Uint8List.sublistView(data, 0, i + 1);
  }

  // ==================== 编解码 ====================

  List<int> _encode(String data, String? charset) {
    return (AppCharset.getByName(charset) ?? utf8).encode(data);
  }

  String _decode(List<int> bytes, String? charset) {
    return (AppCharset.getByName(charset) ?? utf8).decode(bytes);
  }

  /// 字节数组转十六进制字符串
  String _bytesToHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  // ==================== PKCS7 Padding（DES 分支用） ====================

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

  /// DES 加/解密（dart_des 只支持 ECB / CBC）
  Uint8List _desRun(Uint8List data, bool forEncryption) {
    if (_t.mode != 'ECB' && _t.mode != 'CBC') {
      throw UnsupportedError('DES 暂不支持模式 ${_t.mode}（dart_des 仅 ECB/CBC）');
    }

    final desMode = _t.mode == 'CBC' ? des_lib.DESMode.CBC : des_lib.DESMode.ECB;
    final des = des_lib.DES(
      key: key!,
      mode: desMode,
      iv: _ivBytes(),
      // dart_des 的 `encrypt()` / `decrypt()` 会**自己**调
      // `DESPadding.pad/unpad`，而构造默认又是 `OneAndZeroes`——
      // 不显式关掉就会和我们外面的填充叠加（实测密文多出一整块）。
      paddingType: des_lib.DESPaddingType.None,
    );

    if (forEncryption) {
      Uint8List input;
      switch (_t.padding) {
        case _SymPadding.pkcs7:
          input = _pkcs7Pad(data, 8);
          break;
        case _SymPadding.zero:
          input = _zeroPad(data, 8);
          break;
        case _SymPadding.none:
          input = data;
          break;
      }
      return Uint8List.fromList(des.encrypt(input));
    }

    final out = Uint8List.fromList(des.decrypt(data));
    switch (_t.padding) {
      case _SymPadding.pkcs7:
        return _pkcs7Unpad(out, 8);
      case _SymPadding.zero:
        return _zeroUnpad(out);
      case _SymPadding.none:
        return out;
    }
  }

  // ==================== 输入判定 ====================

  /// 判断是否为十六进制字符串
  ///
  /// 对应 legado `String.isHex()`（`StringExtensions.kt`）：
  /// `all { c in '0'..'9' || c in 'A'..'F' || c in 'a'..'f' }`。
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
}
