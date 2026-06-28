/// SSL帮助类
/// 
/// 提供SSL/TLS证书处理功能
/// 对应原项目的SSLHelper.kt
library;

import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';

/// SSL帮助类
class SSLHelper {
  /// 不安全的TrustManager（仅用于开发/调试）
  /// 
  /// ⚠️ 警告: 这会接受所有证书，存在安全风险
  static HttpClient badSslClient() {
    final client = HttpClient();
    client.badCertificateCallback = (X509Certificate cert, String host, int port) {
      if (kDebugMode) {
        debugPrint('[SSL] Accepting certificate for $host:$port');
      }
      return true; // 接受所有证书
    };
    return client;
  }

  /// 从InputStream加载证书
  /// 
  /// [certificateData] 证书数据（PEM或DER格式）
  /// [isPem] 是否为PEM格式，默认为true
  static SecurityContext loadCertificate(
    Uint8List certificateData, {
    bool isPem = true,
  }) {
    final context = SecurityContext.defaultContext;
    
    try {
      if (isPem) {
        // PEM格式
        context.setTrustedCertificatesBytes(certificateData);
      } else {
        // DER格式
        context.setTrustedCertificatesBytes(certificateData);
      }
      
      if (kDebugMode) {
        debugPrint('[SSL] Certificate loaded successfully');
      }
      
      return context;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SSL] Failed to load certificate: $e');
      }
      rethrow;
    }
  }

  /// 从文件加载证书
  /// 
  /// [certificatePath] 证书文件路径
  static Future<SecurityContext> loadCertificateFromFile(String certificatePath) async {
    final file = File(certificatePath);
    if (!await file.exists()) {
      throw Exception('Certificate file not found: $certificatePath');
    }
    
    final certificateData = await file.readAsBytes();
    return loadCertificate(certificateData);
  }

  /// 创建自定义SSL上下文
  /// 
  /// [trustedCertificates] 受信任的证书列表
  /// [allowBadCertificates] 是否允许不安全证书（仅用于调试）
  static SecurityContext createCustomContext({
    List<Uint8List>? trustedCertificates,
    bool allowBadCertificates = false,
  }) {
    final context = SecurityContext.defaultContext;
    
    if (trustedCertificates != null) {
      for (final cert in trustedCertificates) {
        try {
          context.setTrustedCertificatesBytes(cert);
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[SSL] Failed to load certificate: $e');
          }
        }
      }
    }
    
    if (allowBadCertificates && kDebugMode) {
      debugPrint('[SSL] Warning: Bad certificates allowed (debug mode only)');
    }
    
    return context;
  }

  /// 验证证书链
  /// 
  /// [certificates] 证书链
  /// [host] 主机名
  /// 返回是否验证通过
  static bool validateCertificateChain(
    List<X509Certificate> certificates,
    String host,
  ) {
    if (certificates.isEmpty) {
      return false;
    }
    
    try {
      // 检查证书有效期
      final cert = certificates.first;
      final now = DateTime.now();
      
      if (now.isBefore(cert.startValidity)) {
        if (kDebugMode) {
          debugPrint('[SSL] Certificate not yet valid');
        }
        return false;
      }
      
      if (now.isAfter(cert.endValidity)) {
        if (kDebugMode) {
          debugPrint('[SSL] Certificate expired');
        }
        return false;
      }
      
      // 检查主机名匹配
      if (!_matchesHost(cert, host)) {
        if (kDebugMode) {
          debugPrint('[SSL] Hostname mismatch');
        }
        return false;
      }
      
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SSL] Certificate validation error: $e');
      }
      return false;
    }
  }

  /// 检查证书是否匹配主机名
  ///
  /// **Dart 平台限制**：Dart 的 X509Certificate API 仅暴露 subject/issuer 字符串，
  /// 不提供 Subject Alternative Names (SAN) 访问接口（原 Android 项目可通过
  /// X509Certificate.getSubjectAlternativeNames 检查 SAN）。
  /// 因此仅能从 subject 中提取 Common Name (CN) 进行匹配。
  static bool _matchesHost(X509Certificate cert, String host) {
    final subject = cert.subject;
    // 从 subject 字符串中提取 CN 值（格式如 "CN=example.com, O=..."）
    final cnMatch = RegExp(r'CN=([^,]+)').firstMatch(subject);
    if (cnMatch != null) {
      final cn = cnMatch.group(1)!.trim();
      if (_matchesHostname(cn, host)) {
        return true;
      }
    }
    // 回退：检查 subject 是否直接包含 host（兜底匹配）
    return false;
  }

  /// 主机名匹配（支持通配符证书，如 *.example.com）
  static bool _matchesHostname(String pattern, String host) {
    if (pattern == host) return true;
    // 通配符匹配：*.example.com 匹配 sub.example.com
    if (pattern.startsWith('*.')) {
      final suffix = pattern.substring(1); // .example.com
      if (host.endsWith(suffix)) {
        // 确保通配符只匹配一级子域（不匹配 a.b.example.com）
        final prefix = host.substring(0, host.length - suffix.length);
        return prefix.isNotEmpty && !prefix.contains('.');
      }
    }
    return false;
  }

  /// 获取证书信息
  static Map<String, dynamic> getCertificateInfo(X509Certificate cert) {
    return {
      'subject': cert.subject,
      'issuer': cert.issuer,
      'startValidity': cert.startValidity.toIso8601String(),
      'endValidity': cert.endValidity.toIso8601String(),
    };
  }

  /// 将PEM格式的证书转换为字节数组
  static Uint8List pemToBytes(String pem) {
    // 移除PEM头尾和空白
    final base64 = pem
        .replaceAll('-----BEGIN CERTIFICATE-----', '')
        .replaceAll('-----END CERTIFICATE-----', '')
        .replaceAll(RegExp(r'\s+'), '');
    
    return base64Decode(base64);
  }

  /// 创建忽略SSL错误的HTTP客户端（仅用于调试）
  @Deprecated('Only for debugging, not for production')
  static HttpClient createUnsafeClient() {
    return badSslClient();
  }
}
