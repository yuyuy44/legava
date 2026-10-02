/// 字符集查询的统一入口
///
/// 原项目跑在 JVM 上，书源声明的编码名直接交给 `Charset.forName`。legava 用
/// `charset` 包代替，但它**不支持 Big5**（`Charset.getByName('BIG5')` 会静默
/// 回退 UTF-8，导致繁体书源的请求参数与网页内容全错），EUC-KR 的码表也不全
/// （缺希腊字母等映射，`encode` 直接返回**空**）。所以这里在委托给 `charset`
/// 包之前先补上这两张自带的码表。背景见 `legava_architecture_review.md`
/// 待办 25-A（Big5）与待办 25-C（EUC-KR）。
///
/// **为什么用统一入口而不是在启动时 `Charset.register`**：legava 有后台 isolate
/// 走自己的入口、不执行 `main()`，注册会漏掉；统一入口没有时序依赖。
library;

import 'dart:convert';

import 'package:charset/charset.dart';

import 'package:legava/utils/big5_codec.dart';
import 'package:legava/utils/euc_kr_codec.dart';

/// 按编码名取 [Encoding]
class AppCharset {
  const AppCharset._();

  /// 对应原项目 `Charset.forName(name)`
  ///
  /// [defaultEncoding] 与原项目不同：原项目对认不出的名字会抛
  /// `UnsupportedCharsetException`，这里按调用点的既有约定回退到它。
  static Encoding? getByName(String? name, [Encoding? defaultEncoding]) {
    if (name == null) return defaultEncoding;
    if (Big5Codec.isBig5(name)) return Big5Codec.instance;
    if (EucKrCodec.isEucKr(name)) return EucKrCodec.instance;
    return Charset.getByName(name, defaultEncoding);
  }
}
