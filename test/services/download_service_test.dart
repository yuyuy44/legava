import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/services/download_service.dart';

void main() {
  group('DownloadTask._formatBytes (via formattedTotalSize)', () {
    DownloadTask makeTask(int totalBytes) => DownloadTask(
          id: 1,
          url: 'http://example.com/file.txt',
          savePath: '/tmp/file.txt',
          fileName: 'file.txt',
          totalBytes: totalBytes,
        );

    test('0 bytes -> "0 B"', () {
      expect(makeTask(0).formattedTotalSize, '0 B');
    });

    test('1 byte -> "1 B"', () {
      expect(makeTask(1).formattedTotalSize, '1 B');
    });

    test('1023 bytes -> "1023 B"', () {
      expect(makeTask(1023).formattedTotalSize, '1023 B');
    });

    test('1024 bytes -> "1.0 KB"', () {
      expect(makeTask(1024).formattedTotalSize, '1.0 KB');
    });

    test('1536 bytes -> "1.5 KB"', () {
      expect(makeTask(1536).formattedTotalSize, '1.5 KB');
    });

    test('1048576 bytes (1 MB) -> "1.0 MB"', () {
      expect(makeTask(1048576).formattedTotalSize, '1.0 MB');
    });

    test('1073741824 bytes (1 GB) -> "1.00 GB"', () {
      expect(makeTask(1073741824).formattedTotalSize, '1.00 GB');
    });

    test('very large number (2 GB) -> "2.00 GB"', () {
      expect(makeTask(2 * 1024 * 1024 * 1024).formattedTotalSize, '2.00 GB');
    });
  });

  group('DownloadTask.formattedDownloadedSize', () {
    test('formats downloadedBytes correctly', () {
      final task = DownloadTask(
        id: 1,
        url: 'http://example.com/file.txt',
        savePath: '/tmp/file.txt',
        fileName: 'file.txt',
        totalBytes: 1048576,
        downloadedBytes: 1024,
      );
      expect(task.formattedDownloadedSize, '1.0 KB');
    });
  });

  group('DownloadTask.progressPercent', () {
    DownloadTask makeTask(int downloaded, int total) => DownloadTask(
          id: 1,
          url: 'http://example.com/file.txt',
          savePath: '/tmp/file.txt',
          fileName: 'file.txt',
          totalBytes: total,
          downloadedBytes: downloaded,
        );

    test('0/0 -> 0.0', () {
      expect(makeTask(0, 0).progressPercent, 0.0);
    });

    test('0/100 -> 0.0', () {
      expect(makeTask(0, 100).progressPercent, 0.0);
    });

    test('50/100 -> 50.0', () {
      expect(makeTask(50, 100).progressPercent, 50.0);
    });

    test('100/100 -> 100.0', () {
      expect(makeTask(100, 100).progressPercent, 100.0);
    });

    test('75/200 -> 37.5', () {
      expect(makeTask(75, 200).progressPercent, 37.5);
    });
  });

  group('DownloadProgressEvent', () {
    test('constructor sets all required fields', () {
      const event = DownloadProgressEvent(
        id: 42,
        fileName: 'test.pdf',
        downloadedBytes: 500,
        totalBytes: 1000,
        status: DownloadStatus.downloading,
      );
      expect(event.id, 42);
      expect(event.fileName, 'test.pdf');
      expect(event.downloadedBytes, 500);
      expect(event.totalBytes, 1000);
      expect(event.status, DownloadStatus.downloading);
      expect(event.error, isNull);
    });

    test('progress with totalBytes > 0', () {
      const event = DownloadProgressEvent(
        id: 1,
        fileName: 'file.txt',
        downloadedBytes: 250,
        totalBytes: 1000,
        status: DownloadStatus.downloading,
      );
      expect(event.progress, 25.0);
    });

    test('progress with totalBytes == 0 returns 0', () {
      const event = DownloadProgressEvent(
        id: 1,
        fileName: 'file.txt',
        downloadedBytes: 500,
        totalBytes: 0,
        status: DownloadStatus.downloading,
      );
      expect(event.progress, 0.0);
    });

    test('progress is clamped at 100', () {
      const event = DownloadProgressEvent(
        id: 1,
        fileName: 'file.txt',
        downloadedBytes: 1500,
        totalBytes: 1000,
        status: DownloadStatus.downloading,
      );
      expect(event.progress, 100.0);
    });

    test('progress at 0 percent', () {
      const event = DownloadProgressEvent(
        id: 1,
        fileName: 'file.txt',
        downloadedBytes: 0,
        totalBytes: 100,
        status: DownloadStatus.waiting,
      );
      expect(event.progress, 0.0);
    });

    test('error field can be set', () {
      const event = DownloadProgressEvent(
        id: 1,
        fileName: 'file.txt',
        downloadedBytes: 0,
        totalBytes: 100,
        status: DownloadStatus.failed,
        error: 'Network error',
      );
      expect(event.error, 'Network error');
    });
  });

  group('DownloadService.getStatistics', () {
    late DownloadService service;

    setUp(() {
      service = DownloadService();
      service.dispose();
    });

    test('returns map with expected keys', () {
      final stats = service.getStatistics();
      expect(stats.containsKey('total'), isTrue);
      expect(stats.containsKey('downloading'), isTrue);
      expect(stats.containsKey('completed'), isTrue);
      expect(stats.containsKey('failed'), isTrue);
      expect(stats.containsKey('paused'), isTrue);
      expect(stats.containsKey('waiting'), isTrue);
    });

    test('empty service returns all zeros', () {
      final stats = service.getStatistics();
      expect(stats['total'], 0);
      expect(stats['downloading'], 0);
      expect(stats['completed'], 0);
      expect(stats['failed'], 0);
      expect(stats['paused'], 0);
      expect(stats['waiting'], 0);
    });

    test('total equals sum of all status counts', () {
      final stats = service.getStatistics();
      final sum = stats['downloading']! +
          stats['completed']! +
          stats['failed']! +
          stats['paused']! +
          stats['waiting']!;
      expect(stats['total'], sum);
    });
  });

  group('DownloadService.activeDownloadCount', () {
    late DownloadService service;

    setUp(() {
      service = DownloadService();
      service.dispose();
    });

    test('empty service returns 0', () {
      expect(service.activeDownloadCount, 0);
    });

    test('equals downloading count in statistics', () {
      final stats = service.getStatistics();
      expect(service.activeDownloadCount, stats['downloading']);
    });
  });
}
