import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/services/web_service.dart';
import 'package:shelf/shelf.dart' as shelf;

void main() {
  // ==========================================================================
  // WebServiceConfig._validatePort (tested indirectly via constructor)
  // The actual logic: if port > 65530 || port < 1024, return 1122 (default)
  // ==========================================================================
  group('WebServiceConfig._validatePort', () {
    test('valid port 1122 returns 1122', () {
      final config = WebServiceConfig(httpPort: 1122);
      expect(config.httpPort, 1122);
    });

    test('valid port 1024 returns 1024', () {
      final config = WebServiceConfig(httpPort: 1024);
      expect(config.httpPort, 1024);
    });

    test('valid port 8080 returns 8080', () {
      final config = WebServiceConfig(httpPort: 8080);
      expect(config.httpPort, 8080);
    });

    test('valid port 65530 returns 65530', () {
      final config = WebServiceConfig(httpPort: 65530);
      expect(config.httpPort, 65530);
    });

    test('invalid port -1 returns default 1122', () {
      final config = WebServiceConfig(httpPort: -1);
      expect(config.httpPort, 1122);
    });

    test('invalid port 0 returns default 1122', () {
      final config = WebServiceConfig(httpPort: 0);
      expect(config.httpPort, 1122);
    });

    test('invalid port 80 (below 1024) returns default 1122', () {
      final config = WebServiceConfig(httpPort: 80);
      expect(config.httpPort, 1122);
    });

    test('invalid port 443 (below 1024) returns default 1122', () {
      final config = WebServiceConfig(httpPort: 443);
      expect(config.httpPort, 1122);
    });

    test('invalid port 65531 (above 65530) returns default 1122', () {
      final config = WebServiceConfig(httpPort: 65531);
      expect(config.httpPort, 1122);
    });

    test('invalid port 65536 returns default 1122', () {
      final config = WebServiceConfig(httpPort: 65536);
      expect(config.httpPort, 1122);
    });

    test('invalid port 70000 returns default 1122', () {
      final config = WebServiceConfig(httpPort: 70000);
      expect(config.httpPort, 1122);
    });

    test('webSocketPort also validated independently', () {
      final config = WebServiceConfig(webSocketPort: 8080);
      expect(config.webSocketPort, 8080);
    });

    test('webSocketPort invalid falls back to default 1122', () {
      final config = WebServiceConfig(webSocketPort: 0);
      expect(config.webSocketPort, 1122);
    });

    test('default httpPort is 1122', () {
      final config = WebServiceConfig();
      expect(config.httpPort, 1122);
    });

    test('default webSocketPort is 1123', () {
      final config = WebServiceConfig();
      expect(config.webSocketPort, 1123);
    });
  });

  // ==========================================================================
  // _guessImageContentType (replicated logic for testing)
  // The actual method is private, so we replicate the logic here.
  // ==========================================================================
  group('_guessImageContentType', () {
    // Replicate the private method logic for testing
    String guessImageContentType(List<int> bytes) {
      if (bytes.length < 4) return 'image/png';
      if (bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return 'image/png';
      }
      if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
        return 'image/jpeg';
      }
      if (bytes[0] == 0x47 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x38) {
        return 'image/gif';
      }
      if (bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46) {
        return 'image/webp';
      }
      return 'image/png';
    }

    test('JPEG magic bytes return image/jpeg', () {
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
      expect(guessImageContentType(bytes), 'image/jpeg');
    });

    test('JPEG with varying 4th byte still detected', () {
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0x00]);
      expect(guessImageContentType(bytes), 'image/jpeg');
    });

    test('PNG magic bytes return image/png', () {
      final bytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
      expect(guessImageContentType(bytes), 'image/png');
    });

    test('GIF magic bytes return image/gif', () {
      final bytes = Uint8List.fromList([0x47, 0x49, 0x46, 0x38]);
      expect(guessImageContentType(bytes), 'image/gif');
    });

    test('WebP magic bytes return image/webp', () {
      final bytes = Uint8List.fromList([0x52, 0x49, 0x46, 0x46]);
      expect(guessImageContentType(bytes), 'image/webp');
    });

    test('unknown bytes return default image/png', () {
      final bytes = Uint8List.fromList([0x00, 0x00, 0x00, 0x00]);
      expect(guessImageContentType(bytes), 'image/png');
    });

    test('empty bytes return default image/png', () {
      final bytes = Uint8List.fromList([]);
      expect(guessImageContentType(bytes), 'image/png');
    });

    test('bytes with length < 4 return default image/png', () {
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF]);
      expect(guessImageContentType(bytes), 'image/png');
    });
  });

  // ==========================================================================
  // _isJson (replicated logic for testing)
  // The actual method is private, so we replicate the logic here.
  // ==========================================================================
  group('_isJson', () {
    // Replicate the private method logic for testing
    bool isJson(String str) {
      try {
        final decoded = jsonDecode(str);
        return decoded is Map || decoded is List;
      } catch (e) {
        return false;
      }
    }

    test('valid JSON object returns true', () {
      expect(isJson('{"key": "value"}'), true);
    });

    test('valid JSON array returns true', () {
      expect(isJson('[1, 2, 3]'), true);
    });

    test('valid JSON with nested objects returns true', () {
      expect(
        isJson('{"outer": {"inner": "value"}, "list": [1, 2]}'),
        true,
      );
    });

    test('plain string is not JSON (returns false)', () {
      expect(isJson('not json'), false);
    });

    test('HTML string is not JSON (returns false)', () {
      expect(isJson('<html>'), false);
    });

    test('empty string is not JSON (returns false)', () {
      expect(isJson(''), false);
    });

    test('broken JSON object returns false', () {
      expect(isJson('{broken'), false);
    });

    test('JSON number literal is not considered JSON (returns false)', () {
      expect(isJson('42'), false);
    });

    test('JSON string literal is not considered JSON (returns false)', () {
      expect(isJson('"hello"'), false);
    });

    test('JSON null literal is not considered JSON (returns false)', () {
      expect(isJson('null'), false);
    });

    test('JSON boolean literal is not considered JSON (returns false)', () {
      expect(isJson('true'), false);
    });

    test('deeply nested JSON object returns true', () {
      expect(
        isJson('{"a": {"b": {"c": {"d": 1}}}}'),
        true,
      );
    });
  });

  // ==========================================================================
  // _jsonResponse (replicated logic for testing)
  // Tests the response structure: ensures isSuccess, errorMsg, data fields
  // and snake_to_camel key conversion.
  // ==========================================================================
  group('_jsonResponse', () {
    // Replicate the private _jsonResponse logic for testing
    shelf.Response jsonResponse(Map<String, dynamic> data) {
      final normalizedData = <String, dynamic>{
        'isSuccess': data['isSuccess'] ?? false,
        'errorMsg': data['errorMsg'] ?? '',
        'data': data['data'],
      };
      for (final entry in data.entries) {
        if (!normalizedData.containsKey(entry.key)) {
          normalizedData[entry.key] = entry.value;
        }
      }

      // Inline snakeToCamel conversion for the standard keys
      final convertedData = <String, dynamic>{};
      for (final entry in normalizedData.entries) {
        if (entry.value == null) continue;
        String key = entry.key;
        key = key.replaceAllMapped(
          RegExp(r'_([a-z])'),
          (m) => m[1]!.toUpperCase(),
        );
        convertedData[key] = entry.value;
      }

      String jsonStr;
      try {
        jsonStr = jsonEncode(convertedData);
      } catch (e) {
        jsonStr = jsonEncode({
          'isSuccess': false,
          'errorMsg': 'JSON序列化错误: $e',
        });
      }
      return shelf.Response.ok(
        jsonStr,
        headers: {'Content-Type': 'application/json'},
      );
    }

    test('response contains isSuccess, errorMsg, data fields', () async {
      final response = jsonResponse({
        'isSuccess': true,
        'data': 'hello',
      });
      final body = await response.readAsString();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      expect(decoded['isSuccess'], true);
      expect(decoded['errorMsg'], '');
      expect(decoded['data'], 'hello');
    });

    test('default isSuccess is false when not provided', () async {
      final response = jsonResponse({'data': null});
      final body = await response.readAsString();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      expect(decoded['isSuccess'], false);
    });

    test('default errorMsg is empty string when not provided', () async {
      final response = jsonResponse({'isSuccess': true});
      final body = await response.readAsString();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      expect(decoded['errorMsg'], '');
    });

    test('snake_case keys are converted to camelCase', () async {
      final response = jsonResponse({
        'isSuccess': true,
        'error_msg': 'test error',
        'data': null,
      });
      final body = await response.readAsString();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      expect(decoded.containsKey('errorMsg'), true);
      expect(decoded['errorMsg'], 'test error');
    });

    test('response Content-Type is application/json', () {
      final response = jsonResponse({'isSuccess': true});
      expect(response.headers['Content-Type'], 'application/json');
    });

    test('response status code is 200', () {
      final response = jsonResponse({'isSuccess': true});
      expect(response.statusCode, 200);
    });

    test('null data field is excluded from output (snakeToCamel skips null)',
        () async {
      final response = jsonResponse({
        'isSuccess': false,
        'errorMsg': 'error',
        'data': null,
      });
      final body = await response.readAsString();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      expect(decoded.containsKey('data'), false);
    });
  });

  // ==========================================================================
  // WebServiceConfig.copyWith
  // ==========================================================================
  group('WebServiceConfig.copyWith', () {
    test('copyWith preserves unchanged fields', () {
      final original = WebServiceConfig(
        httpPort: 2000,
        webSocketPort: 2001,
        enabled: true,
        token: 'abc',
      );
      final copy = original.copyWith();
      expect(copy.httpPort, 2000);
      expect(copy.webSocketPort, 2001);
      expect(copy.enabled, true);
      expect(copy.token, 'abc');
    });

    test('copyWith overrides specified fields', () {
      final original = WebServiceConfig(httpPort: 2000);
      final copy = original.copyWith(httpPort: 3000);
      expect(copy.httpPort, 3000);
    });

    test('copyWith validates new port', () {
      final original = WebServiceConfig(httpPort: 2000);
      final copy = original.copyWith(httpPort: 0);
      expect(copy.httpPort, 1122);
    });
  });
}
