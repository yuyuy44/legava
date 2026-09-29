/// HTTP 工具类 - 对应原项目的 help/http/OkHttpUtils.kt
///
/// 提供 HTTP 请求的扩展功能和便捷方法
///
/// Flutter优化方案：
/// - 使用 Dio 替代 OkHttp
/// - 提供与原项目一致的API接口
/// - 支持编码检测、ZIP解压等功能
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:archive/archive.dart'; // ZIP解压
import 'package:charset/charset.dart';
import 'package:legava/utils/app_charset.dart';
import '../../utils/encoding_detect.dart'; // 编码检测
import '../../utils/utf8_bom_utils.dart'; // UTF-8 BOM处理
import 'str_response.dart';

/// HTTP 工具类
///
/// 对应原项目: io.legado.app.help.http.OkHttpUtils
class HttpUtils {
  /// 静态正则：从 Content-Type 提取 charset（static final 避免重复编译）
  static final RegExp _charsetRegex = RegExp(
    r'charset\s*=\s*([^;]+)',
    caseSensitive: false,
  );

  /// 表单内容类型
  static const String formContentType = 'application/x-www-form-urlencoded';

  /// JSON 内容类型
  static const String jsonContentType = 'application/json; charset=UTF-8';

  /// ZIP 内容类型
  static const String zipContentType = 'application/zip';

  /// 构造函数（私有）
  HttpUtils._();

  // ==================== 异步请求方法 ====================

  /// 执行请求并获取响应（带重试）
  ///
  /// 对应原项目: suspend fun OkHttpClient.newCallResponse(retry: Int = 0, builder: Request.Builder.() -> Unit): Response
  ///
  /// [dio] Dio实例
  /// [retry] 重试次数
  /// [requestOptions] 请求配置构建器
  /// 返回: Response对象
  static Future<Response<dynamic>> executeWithRetry(
    Dio dio, {
    int retry = 0,
    required void Function(RequestOptions) requestOptions,
  }) async {
    final options = RequestOptions(path: '');
    requestOptions(options);

    Response<dynamic>? response;
    for (var i = 0; i <= retry; i++) {
      // 对应原项目: val response = newCall(request).await()
      // 异常直接传播，不在循环内捕获（原项目行为）
      // 仅当响应不成功（非 2xx）时才重试
      response = await dio.fetch(options);
      if (response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300) {
        return response;
      }
    }

    return response!;
  }

  /// 执行请求并获取响应体字节数据（带重试）
  ///
  /// 对应原项目: suspend fun OkHttpClient.newCallResponseBody(retry: Int = 0, builder: Request.Builder.() -> Unit): ResponseBody
  ///
  /// [dio] Dio实例
  /// [retry] 重试次数
  /// [requestOptions] 请求配置构建器
  /// 返回: 响应体字节数据
  static Future<Uint8List> executeBodyWithRetry(
    Dio dio, {
    int retry = 0,
    required void Function(RequestOptions) requestOptions,
  }) async {
    final response = await executeWithRetry(
      dio,
      retry: retry,
      requestOptions: requestOptions,
    );

    // 将响应数据转换为 Uint8List
    if (response.data is List<int>) {
      return Uint8List.fromList(response.data as List<int>);
    } else if (response.data is String) {
      return utf8.encode(response.data as String);
    } else {
      throw Exception(
        'Unsupported response data type: ${response.data.runtimeType}',
      );
    }
  }

  /// 执行请求并获取字符串响应（带重试）
  ///
  /// 对应原项目: suspend fun OkHttpClient.newCallStrResponse(retry: Int = 0, builder: Request.Builder.() -> Unit): StrResponse
  ///
  /// [dio] Dio实例
  /// [retry] 重试次数
  /// [requestOptions] 请求配置构建器
  /// 返回: StrResponse对象
  static Future<StrResponse> executeStrWithRetry(
    Dio dio, {
    int retry = 0,
    required void Function(RequestOptions) requestOptions,
  }) async {
    final response = await executeWithRetry(
      dio,
      retry: retry,
      requestOptions: requestOptions,
    );

    return StrResponse.fromDioResponse(response);
  }

  // ==================== 编码处理方法 ====================

  /// 将响应体转换为文本（自动检测编码）
  ///
  /// 对应原项目: fun ResponseBody.text(encode: String? = null): String
  ///
  /// [bytes] 响应字节数据
  /// [encode] 指定编码（可选）
  /// [contentType] 内容类型（用于检测编码）
  /// 返回: 解码后的字符串
  static Future<String> decodeText(
    Uint8List bytes, {
    String? encode,
    String? contentType,
  }) async {
    // 移除UTF-8 BOM
    final responseBytes = Utf8BomUtils.removeUTF8BOM(bytes);

    // 1. 如果指定了编码，直接使用
    if (encode != null && encode.isNotEmpty) {
      return _decodeWithCharset(responseBytes, encode);
    }

    // 2. 根据HTTP头判断编码
    if (contentType != null && contentType.isNotEmpty) {
      final charset = _extractCharsetFromContentType(contentType);
      if (charset != null) {
        return _decodeWithCharset(responseBytes, charset);
      }
    }

    // 3. 根据内容判断编码（异步）
    final detectedCharset = await EncodingDetect.getHtmlEncode(responseBytes);
    return _decodeWithCharset(responseBytes, detectedCharset);
  }

  /// 使用指定字符集解码
  static String _decodeWithCharset(Uint8List bytes, String charset) {
    try {
      final encoding = _getEncoding(charset);
      return encoding.decode(bytes);
    } catch (e) {
      // 如果解码失败，使用UTF-8
      return utf8.decode(bytes, allowMalformed: true);
    }
  }

  /// 从Content-Type中提取字符集
  static String? _extractCharsetFromContentType(String contentType) {
    // 例如: text/html; charset=utf-8
    final match = _charsetRegex.firstMatch(contentType);
    return match?.group(1)?.trim();
  }

  /// 获取编码对象
  /// 按编码名取 [Encoding]（对应原项目 `Charset.forName(charsetName)`）
  ///
  /// 原项目用的是 JVM 的 `Charset.forName`，**任意合法编码名都能解析**
  /// （GBK / Shift_JIS / EUC-JP / UTF-16 / BIG5 …）。
  /// 之前这里只认 utf-8 / gbk / latin1，其余全部静默降级成 UTF-8，
  /// 于是书源或网页声明 `shift_jis`、`euc-jp`、`utf-16` 时整页乱码。
  ///
  /// 现改为 `charset` 包的 [Charset.getByName]（约 330 个编码名，大小写不敏感）。
  /// 实测两个必须知道的点：
  /// - `utf8`（无连字符）它识别不了，返回 null —— 所以默认参数给 `utf8`；
  /// - **big5 它没有实现**（Dart 生态缺 codec），仍会降级到 UTF-8，
  ///   这是依赖限制，不是本函数能补的。
  static Encoding _getEncoding(String charset) {
    return AppCharset.getByName(charset, utf8) ?? utf8;
  }

  // ==================== ZIP解压方法 ====================

  /// 解压缩ZIP格式的响应体
  ///
  /// 对应原项目: fun ResponseBody.decompressed(): ResponseBody
  ///
  /// [bytes] ZIP格式的字节数据
  /// [contentType] 内容类型
  /// 返回: 解压后的字节数据
  static Uint8List decompressZip(Uint8List bytes, String? contentType) {
    // 如果不是ZIP格式，直接返回
    if (contentType != zipContentType) {
      return bytes;
    }

    try {
      // 使用 archive 包解压
      final archive = ZipDecoder().decodeBytes(bytes);

      // 返回第一个文件的内容
      if (archive.files.isNotEmpty) {
        final content = archive.files[0].content;
        // archive 包返回的是 List<int>，需要转换为 Uint8List
        return Uint8List.fromList(content);
      }

      return bytes;
    } catch (e) {
      // 如果解压失败，返回原始数据
      return bytes;
    }
  }

  // ==================== 请求构建方法 ====================

  /// 添加请求头
  ///
  /// 对应原项目: fun Request.Builder.addHeaders(headers: Map< String, String >)
  ///
  /// [headers] 请求头Map
  /// 返回: 请求头Map（便于链式调用）
  static Map<String, dynamic> addHeaders(Map<String, String> headers) {
    return Map<String, dynamic>.from(headers);
  }

  /// 构建GET请求URL（带查询参数）
  ///
  /// 对应原项目: fun Request.Builder.get(url: String, queryMap: Map< String, String >, encoded: Boolean = false)
  ///
  /// [baseUrl] 基础URL
  /// [queryMap] 查询参数Map
  /// [encoded] 是否已编码
  /// 返回: 完整的URL
  static String buildGetUrl(
    String baseUrl,
    Map<String, String> queryMap, {
    bool encoded = false,
  }) {
    final uri = Uri.parse(baseUrl);

    if (encoded) {
      // 对应原项目: builder.addEncodedQueryParameter(key, value)
      // 已编码的值不应再次编码，手动拼接查询字符串
      if (queryMap.isEmpty) return uri.toString();
      final queryStr = queryMap.entries
          .map((e) => '${e.key}=${e.value}')
          .join('&');
      return uri.replace(query: queryStr).toString();
    } else {
      // 对应原项目: builder.addQueryParameter(key, value)
      // 未编码的值由 Uri 自动编码
      return uri.replace(queryParameters: queryMap).toString();
    }
  }

  /// 构建GET请求URL（带已编码的查询字符串）
  ///
  /// 对应原项目: fun Request.Builder.get(url: String, encodedQuery: String?)
  ///
  /// [baseUrl] 基础URL
  /// [encodedQuery] 已编码的查询字符串
  /// 返回: 完整的URL
  static String buildGetUrlWithEncodedQuery(
    String baseUrl,
    String? encodedQuery,
  ) {
    if (encodedQuery == null || encodedQuery.isEmpty) {
      return baseUrl;
    }

    final uri = Uri.parse(baseUrl);
    return uri.replace(query: encodedQuery).toString();
  }

  /// 构建表单POST请求体（Map版本）
  ///
  /// 对应原项目: fun Request.Builder.postForm(form: Map< String, String >, encoded: Boolean = false)
  ///
  /// [form] 表单数据Map
  /// [encoded] 是否已编码
  /// 返回: FormData对象
  static FormData buildFormBody(
    Map<String, String> form, {
    bool encoded = false,
  }) {
    final formData = FormData();

    form.forEach((key, value) {
      if (encoded) {
        // 对应原项目: builder.addEncoded(key, value)
        // 已编码的值需要先解码，让 FormData 重新编码，避免双重编码
        formData.fields.add(MapEntry(key, Uri.decodeComponent(value)));
      } else {
        // 对应原项目: builder.add(key, value)
        // 未编码的值由 FormData 自动编码
        formData.fields.add(MapEntry(key, value));
      }
    });

    return formData;
  }

  /// 构建表单POST请求体（字符串版本）
  ///
  /// 对应原项目: fun Request.Builder.postForm(encodedForm: String)
  ///
  /// [encodedForm] 已编码的表单字符串（例如: "key1=value1&key2=value2"）
  /// 返回: 请求体Map（包含数据和Content-Type）
  static Map<String, dynamic> buildFormBodyFromString(String encodedForm) {
    return {'data': encodedForm, 'contentType': formContentType};
  }

  /// 构建Multipart POST请求体
  ///
  /// 对应原项目: fun Request.Builder.postMultipart(type: String?, form: Map< String, Any >)
  ///
  /// [type] 内容类型
  /// [form] 表单数据Map（值可以是String、File、Uint8List或Map）
  /// 返回: FormData对象
  static FormData buildMultipartBody(String? type, Map<String, dynamic> form) {
    final formData = FormData();

    // 设置内容类型
    if (type != null && type.isNotEmpty) {
      // Dio的FormData会自动设置正确的Content-Type
    }

    form.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        // 复杂字段（文件上传）
        final fileName = value['fileName'] as String?;
        final file = value['file'];
        final contentType = value['contentType'] as String?;

        if (file != null) {
          MultipartFile multipartFile;

          if (file is File) {
            // 文件对象
            multipartFile = MultipartFile.fromFileSync(
              file.path,
              filename: fileName,
              contentType: DioMediaType.parse(
                contentType ?? 'application/octet-stream',
              ),
            );
          } else if (file is Uint8List) {
            // 字节数组
            multipartFile = MultipartFile.fromBytes(
              file,
              filename: fileName,
              contentType: DioMediaType.parse(
                contentType ?? 'application/octet-stream',
              ),
            );
          } else if (file is String) {
            // 字符串
            multipartFile = MultipartFile.fromString(
              file,
              filename: fileName,
              contentType: DioMediaType.parse(contentType ?? 'text/plain'),
            );
          } else {
            // 其他类型（转为JSON）
            final jsonString = jsonEncode(file);
            multipartFile = MultipartFile.fromString(
              jsonString,
              filename: fileName,
              contentType: DioMediaType.parse(
                contentType ?? 'application/json',
              ),
            );
          }

          formData.files.add(MapEntry(key, multipartFile));
        }
      } else {
        // 简单字段
        formData.fields.add(MapEntry(key, value.toString()));
      }
    });

    return formData;
  }

  /// 构建JSON POST请求体
  ///
  /// 对应原项目: fun Request.Builder.postJson(json: String?)
  ///
  /// [json] JSON字符串
  /// 返回: 请求体Map
  static Map<String, dynamic>? buildJsonBody(String? json) {
    if (json == null || json.isEmpty) {
      return null;
    }

    return {'data': json, 'contentType': jsonContentType};
  }
}
