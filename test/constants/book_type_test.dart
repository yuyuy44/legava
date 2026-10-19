import 'package:test/test.dart';
import 'package:legava/constants/book_type.dart';
import '../helpers/i18n_test_helper.dart';

void main() {
  setUpAll(initTestI18n);

  group('BookType', () {
    test('type constants have correct values', () {
      expect(BookType.video, 4);
      expect(BookType.text, 8);
      expect(BookType.updateError, 16);
      expect(BookType.audio, 32);
      expect(BookType.image, 64);
      expect(BookType.webFile, 128);
      expect(BookType.local, 256);
      expect(BookType.archive, 512);
      expect(BookType.notShelf, 1024);
    });

    test('allBookType is combination of source types', () {
      expect(
        BookType.allBookType,
        BookType.video | BookType.text | BookType.image | BookType.audio | BookType.webFile,
      );
      expect(BookType.allBookType, 4 | 8 | 64 | 32 | 128);
    });

    test('allBookTypeLocal includes local', () {
      expect(BookType.allBookTypeLocal, BookType.allBookType | BookType.local);
    });

    test('hasType checks bit flag', () {
      const type = BookType.text | BookType.local;
      expect(BookType.hasType(type, BookType.text), true);
      expect(BookType.hasType(type, BookType.local), true);
      expect(BookType.hasType(type, BookType.audio), false);
    });

    test('addType adds bit flag', () {
      expect(BookType.addType(BookType.text, BookType.local), BookType.text | BookType.local);
    });

    test('removeType removes bit flag', () {
      const type = BookType.text | BookType.local;
      expect(BookType.removeType(type, BookType.local), BookType.text);
      expect(BookType.removeType(type, BookType.audio), type); // removing non-existent flag
    });

    test('getTypeName returns correct names', () {
      expect(BookType.getTypeName(BookType.video), '视频');
      expect(BookType.getTypeName(BookType.text), '文本');
      expect(BookType.getTypeName(BookType.audio), '音频');
      expect(BookType.getTypeName(BookType.image), '图片');
      expect(BookType.getTypeName(BookType.local), '本地');
      expect(BookType.getTypeName(BookType.updateError), '更新失败');
      expect(BookType.getTypeName(BookType.webFile), '网络文件');
      expect(BookType.getTypeName(BookType.archive), '压缩包');
      expect(BookType.getTypeName(BookType.notShelf), '临时书籍');
      expect(BookType.getTypeName(999), '未知类型');
    });

    test('localTag constant', () {
      expect(BookType.localTag, 'loc_book');
    });

    test('webDavTag constant', () {
      expect(BookType.webDavTag, 'webDav::');
    });

    test('addType and removeType are inverse operations', () {
      const original = BookType.text;
      final added = BookType.addType(original, BookType.audio);
      final removed = BookType.removeType(added, BookType.audio);
      expect(removed, original);
    });
  });
}
