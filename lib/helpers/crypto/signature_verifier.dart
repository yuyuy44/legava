
/// APK 签名校验器 - 对应原项目 AppConst.kt 的 sha256Signature / isOfficial / isBeta
///
/// 跨平台设计（采用适合 Flutter 跨平台的方式）：
/// - Android: 通过 MethodChannel 调用 PackageManager 获取 APK 签名证书，
///   计算 SHA256 大写十六进制，与硬编码常量比对（对齐原项目逻辑）
/// - iOS/Windows: APK 签名概念不适用，返回 null，由调用方回退处理
///
/// 对应原项目 AppConst.kt L29-32, L85-94:
/// ```kotlin
/// private const val OFFICIAL_SIGNATURE =
///     "8DACBF25EC667C9B1374DB1450C1A866C2AAA1173016E80BF6AD2F06FABDDC08"
/// private const val BETA_SIGNATURE =
///     "93A28468B0F69E8D14C8A99AB45841CEF902BBBA3761BBFEE02E67CBA801563E"
///
/// private val sha256Signature: String by lazy {
///     val packageInfo = appCtx.packageManager.getPackageInfo(
///         appCtx.packageName, PackageManager.GET_SIGNATURES)
///     DigestUtil.sha256Hex(packageInfo.signatures!![0].toByteArray()).uppercase()
/// }
/// private val isOfficial = sha256Signature == OFFICIAL_SIGNATURE
/// private val isBeta = sha256Signature == BETA_SIGNATURE || BuildConfig.DEBUG
/// ```
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../constants/app_const.dart';

/// APK 签名校验器
///
/// 在 Android 平台通过 [MethodChannel] 获取 APK 签名证书的 SHA256，
/// 与 [AppConst.officialSignature] / [AppConst.betaSignature] 比对，
/// 用于判定 [AppVariant]（对应原项目 isOfficial/isBeta）。
///
/// iOS/Windows 平台 APK 签名概念不适用，返回 null（平台限制）。
class SignatureVerifier {
  SignatureVerifier._();

  /// 平台方法通道（与 MainActivity.kt 的 CHANNEL 一致）
  static const MethodChannel _channel =
      MethodChannel('com.legado.flutter/platform');

  /// 缓存的签名 SHA256（对齐原项目 lazy 语义，避免重复调用平台代码）
  static String? _cachedSha256;

  /// 是否已完成查询（区分"未查询"与"查询返回 null"）
  static bool _queried = false;

  /// 获取 APK 签名证书的 SHA256（大写十六进制字符串）
  ///
  /// 对应原项目: `sha256Signature`
  ///
  /// - Android: 调用平台代码计算真实签名 SHA256
  /// - iOS/Windows: 返回 null（平台限制，APK 签名概念不适用）
  /// - Debug 构建: 仍返回真实签名，由 [isBeta] 结合 [kDebugMode] 判定
  static Future<String?> get sha256Signature async {
    if (_queried) return _cachedSha256;
    _queried = true;

    // iOS/Windows 平台限制：APK 签名概念不适用
    if (!Platform.isAndroid) {
      return null;
    }

    try {
      _cachedSha256 = await _channel.invokeMethod<String>(
        'getApkSignatureSha256',
      );
    } on PlatformException {
      _cachedSha256 = null;
    } on MissingPluginException {
      // 平台端未实现该方法（如插件未注册）
      _cachedSha256 = null;
    }
    return _cachedSha256;
  }

  /// 是否为官方签名
  ///
  /// 对应原项目: `isOfficial = sha256Signature == OFFICIAL_SIGNATURE`
  static Future<bool> get isOfficial async {
    final sig = await sha256Signature;
    return sig != null && sig == AppConst.officialSignature;
  }

  /// 是否为 Beta 签名
  ///
  /// 对应原项目: `isBeta = sha256Signature == BETA_SIGNATURE || BuildConfig.DEBUG`
  /// Flutter 端 [kDebugMode] 对齐原项目 `BuildConfig.DEBUG`，Debug 构建视为 Beta
  static Future<bool> get isBeta async {
    if (kDebugMode) return true;
    final sig = await sha256Signature;
    return sig != null && sig == AppConst.betaSignature;
  }

  /// 重置缓存（仅用于测试或语言/配置变更后强制重新查询）
  @visibleForTesting
  static void resetCache() {
    _cachedSha256 = null;
    _queried = false;
  }
}
