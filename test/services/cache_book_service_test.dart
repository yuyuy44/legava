/// CacheBookService unit tests for pure-logic methods
library;

import 'dart:convert';
import 'package:flutter/foundation.dart'; // debugPrint
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/services/cache_book_service.dart';

// ============================================================================
// Pure-logic mirrors of private methods in CacheBookService.
// These replicate the exact logic so we can test it in isolation.
// ============================================================================

/// Mirrors CacheBookService._checkImage
bool checkImage(List<int> bytes) {
  if (bytes.isEmpty) return false;

  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return true; // JPEG
  }

  if (bytes.length >= 4 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return true; // PNG
  }

  if (bytes.length >= 4 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return true; // GIF
  }

  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return true; // WebP
  }

  return true; // unrecognised → assume valid
}

/// Mirrors CacheBookService._getImageSuffix
String getImageSuffix(String imageUrl) {
  try {
    final urlWithoutQuery = imageUrl.split('?').first;
    final lastDotIndex = urlWithoutQuery.lastIndexOf('.');
    if (lastDotIndex != -1 && lastDotIndex < urlWithoutQuery.length - 1) {
      final suffix = urlWithoutQuery.substring(lastDotIndex + 1).toLowerCase();
      if ([
        'jpg',
        'jpeg',
        'png',
        'gif',
        'webp',
        'bmp',
        'svg',
      ].contains(suffix)) {
        return suffix;
      }
    }
  } catch (e) {
    // 探测后缀失败时按 jpg 兜底，失败本身不构成测试错误，但需可见
    debugPrint('探测图片后缀失败: $e');
  }
  return 'jpg';
}

/// Mirrors CacheBookService._bookToJson
String bookToJson(Book book) {
  final Map<String, dynamic> json = {
    'name': book.name,
    'author': book.author,
    'origin': book.origin,
    'bookUrl': book.bookUrl,
  };
  try {
    return const JsonEncoder().convert(json);
  } catch (e) {
    return '{}';
  }
}

void main() {
  // ===========================================================================
  // _checkImage tests
  // ===========================================================================
  group('_checkImage', () {
    test('returns true for JPEG magic bytes FF D8 FF', () {
      final bytes = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10];
      expect(checkImage(bytes), isTrue);
    });

    test('returns true for minimal JPEG (exactly 3 bytes)', () {
      final bytes = [0xFF, 0xD8, 0xFF];
      expect(checkImage(bytes), isTrue);
    });

    test(
      'returns true for JPEG-like bytes with only 2 bytes (unrecognised → valid)',
      () {
        // Only 2 bytes, not enough for JPEG check, falls through to "assume valid"
        final bytes = [0xFF, 0xD8];
        expect(checkImage(bytes), isTrue);
      },
    );

    test('returns true for PNG magic bytes 89 50 4E 47', () {
      final bytes = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
      expect(checkImage(bytes), isTrue);
    });

    test('returns true for minimal PNG (exactly 4 bytes)', () {
      final bytes = [0x89, 0x50, 0x4E, 0x47];
      expect(checkImage(bytes), isTrue);
    });

    test(
      'returns true for PNG-like bytes with only 3 bytes (unrecognised → valid)',
      () {
        // Only 3 bytes, not enough for PNG check, falls through to "assume valid"
        final bytes = [0x89, 0x50, 0x4E];
        expect(checkImage(bytes), isTrue);
      },
    );

    test('returns true for GIF magic bytes 47 49 46 38', () {
      final bytes = [0x47, 0x49, 0x46, 0x38, 0x39, 0x61];
      expect(checkImage(bytes), isTrue);
    });

    test('returns true for minimal GIF (exactly 4 bytes)', () {
      final bytes = [0x47, 0x49, 0x46, 0x38];
      expect(checkImage(bytes), isTrue);
    });

    test('returns true for WebP magic bytes RIFF....WEBP', () {
      final bytes = [
        0x52, 0x49, 0x46, 0x46, // RIFF
        0x24, 0x00, 0x00, 0x00, // file size placeholder
        0x57, 0x45, 0x42, 0x50, // WEBP
        0x56, 0x50, 0x38, 0x20, // VP8
      ];
      expect(checkImage(bytes), isTrue);
    });

    test('returns true for minimal WebP (exactly 12 bytes)', () {
      final bytes = [
        0x52, 0x49, 0x46, 0x46, // RIFF
        0x00, 0x00, 0x00, 0x00, // file size placeholder
        0x57, 0x45, 0x42, 0x50, // WEBP
      ];
      expect(checkImage(bytes), isTrue);
    });

    test(
      'returns true for WebP-like bytes with only 11 bytes (unrecognised → valid)',
      () {
        // Only 11 bytes, not enough for WebP check, falls through to "assume valid"
        final bytes = [
          0x52, 0x49, 0x46, 0x46,
          0x00, 0x00, 0x00, 0x00,
          0x57, 0x45, 0x42, // missing final 0x50
        ];
        expect(checkImage(bytes), isTrue);
      },
    );

    test('returns true for unknown bytes (unrecognised format)', () {
      final bytes = [0x00, 0x01, 0x02, 0x03];
      expect(checkImage(bytes), isTrue);
    });

    test('returns false for empty bytes', () {
      expect(checkImage([]), isFalse);
    });

    test('returns true for single byte (unrecognised → valid)', () {
      // Single byte doesn't match any format, falls through to "assume valid"
      expect(checkImage([0xFF]), isTrue);
    });
  });

  // ===========================================================================
  // _getImageSuffix tests
  // ===========================================================================
  group('_getImageSuffix', () {
    test('returns jpg for URL ending with .jpg', () {
      expect(getImageSuffix('https://example.com/image.jpg'), 'jpg');
    });

    test('returns png for URL ending with .png', () {
      expect(getImageSuffix('https://example.com/image.png'), 'png');
    });

    test('returns gif for URL ending with .gif', () {
      expect(getImageSuffix('https://example.com/image.gif'), 'gif');
    });

    test('returns webp for URL ending with .webp', () {
      expect(getImageSuffix('https://example.com/image.webp'), 'webp');
    });

    test('returns jpeg for URL ending with .jpeg', () {
      expect(getImageSuffix('https://example.com/image.jpeg'), 'jpeg');
    });

    test('returns bmp for URL ending with .bmp', () {
      expect(getImageSuffix('https://example.com/image.bmp'), 'bmp');
    });

    test('returns svg for URL ending with .svg', () {
      expect(getImageSuffix('https://example.com/image.svg'), 'svg');
    });

    test('extracts suffix before query parameters', () {
      expect(
        getImageSuffix('https://example.com/image.png?width=200&height=300'),
        'png',
      );
    });

    test('extracts suffix before query with fragment', () {
      expect(
        getImageSuffix('https://example.com/path/image.jpg?v=1#section'),
        'jpg',
      );
    });

    test('returns default jpg for URL with no image extension', () {
      expect(getImageSuffix('https://example.com/image'), 'jpg');
    });

    test('returns default jpg for URL with non-image extension', () {
      expect(getImageSuffix('https://example.com/page.html'), 'jpg');
    });

    test('returns default jpg for URL ending with dot only', () {
      expect(getImageSuffix('https://example.com/image.'), 'jpg');
    });

    test('handles uppercase extension by converting to lowercase', () {
      expect(getImageSuffix('https://example.com/image.PNG'), 'png');
    });

    test('handles mixed-case extension', () {
      expect(getImageSuffix('https://example.com/image.JpG'), 'jpg');
    });

    test('extracts suffix from URL with multiple dots in path', () {
      expect(
        getImageSuffix('https://example.com/v2.0/chapter.1/image.webp'),
        'webp',
      );
    });
  });

  // ===========================================================================
  // _bookToJson tests
  // ===========================================================================
  group('_bookToJson', () {
    test('serializes Book fields to JSON string', () {
      final book = Book(
        name: 'Test Book',
        author: 'Test Author',
        origin: 'https://example.com',
        bookUrl: 'https://example.com/book1',
      );
      final result = bookToJson(book);
      final decoded = jsonDecode(result) as Map<String, dynamic>;

      expect(decoded['name'], 'Test Book');
      expect(decoded['author'], 'Test Author');
      expect(decoded['origin'], 'https://example.com');
      expect(decoded['bookUrl'], 'https://example.com/book1');
    });

    test('only includes name, author, origin, bookUrl fields', () {
      final book = Book(
        name: 'My Book',
        author: 'Author',
        origin: 'origin',
        bookUrl: 'url',
        intro: 'Some intro',
        coverUrl: 'https://cover.jpg',
        type: 1,
      );
      final result = bookToJson(book);
      final decoded = jsonDecode(result) as Map<String, dynamic>;

      expect(decoded.length, 4);
      expect(decoded.containsKey('intro'), isFalse);
      expect(decoded.containsKey('coverUrl'), isFalse);
      expect(decoded.containsKey('type'), isFalse);
    });

    test('handles empty string fields', () {
      final book = Book(name: '', author: '', origin: '', bookUrl: '');
      final result = bookToJson(book);
      final decoded = jsonDecode(result) as Map<String, dynamic>;

      expect(decoded['name'], '');
      expect(decoded['author'], '');
      expect(decoded['origin'], '');
      expect(decoded['bookUrl'], '');
    });

    test('produces valid JSON output', () {
      final book = Book(
        name: 'Book with "quotes"',
        author: 'Author',
        origin: 'origin',
        bookUrl: 'url',
      );
      final result = bookToJson(book);
      // Should not throw
      expect(() => jsonDecode(result), returnsNormally);
    });
  });

  // ===========================================================================
  // CacheTaskItem.progressPercent tests
  // ===========================================================================
  group('CacheTaskItem.progressPercent', () {
    test('returns 0.0 when chapters is empty', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: [],
        currentIndex: 0,
      );
      expect(item.progressPercent, 0.0);
    });

    test('returns 0.0 at the start (currentIndex=0)', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          10,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 0,
      );
      expect(item.progressPercent, 0.0);
    });

    test('returns 50.0 at halfway point', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          10,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 5,
      );
      expect(item.progressPercent, 50.0);
    });

    test('returns 100.0 when currentIndex equals chapters length', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          10,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 10,
      );
      expect(item.progressPercent, 100.0);
    });

    test('returns correct percent for single chapter at index 1', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: [
          BookChapter(bookUrl: 'url', url: 'ch0', title: 'Ch', index: 0),
        ],
        currentIndex: 1,
      );
      expect(item.progressPercent, 100.0);
    });

    test('returns correct percent for 3 of 20 chapters', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          20,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 3,
      );
      expect(item.progressPercent, closeTo(15.0, 0.001));
    });
  });

  // ===========================================================================
  // CacheTaskItem.successRate tests
  // ===========================================================================
  group('CacheTaskItem.successRate', () {
    test('returns 0.0 when currentIndex is 0', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          5,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 0,
        successCount: 0,
      );
      expect(item.successRate, 0.0);
    });

    test('returns 100.0 when all chapters succeeded', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          10,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 10,
        successCount: 10,
      );
      expect(item.successRate, 100.0);
    });

    test('returns 50.0 when half succeeded', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          10,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 10,
        successCount: 5,
      );
      expect(item.successRate, 50.0);
    });

    test('returns 0.0 when all failed', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          10,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 10,
        successCount: 0,
      );
      expect(item.successRate, 0.0);
    });

    test('calculates correct rate for partial progress', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          20,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 8,
        successCount: 6,
      );
      // 6 / 8 * 100 = 75.0
      expect(item.successRate, 75.0);
    });

    test('calculates correct rate with single processed chapter', () {
      final item = CacheTaskItem(
        book: Book(name: 'test', author: 'a', bookUrl: 'url'),
        chapters: List.generate(
          5,
          (i) => BookChapter(
            bookUrl: 'url',
            url: 'ch$i',
            title: 'Chapter $i',
            index: i,
          ),
        ),
        currentIndex: 1,
        successCount: 1,
      );
      expect(item.successRate, 100.0);
    });
  });
}
