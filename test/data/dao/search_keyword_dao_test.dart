import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/app_database_schema.dart'
    hide isNull, isNotNull, SearchKeyword;
import 'package:legado_flutter/data/dao/search_keyword_dao.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/entities/search_keyword.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  late AppDatabase db;
  late SearchKeywordDao dao;

  setUp(() {
    db = createTestDb();
    dao = SearchKeywordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // Helper to create a SearchKeyword with fixed lastUseTime for deterministic tests
  SearchKeyword mkKeyword({
    String word = 'test',
    int usage = 1,
    int lastUseTime = 1000,
  }) {
    return SearchKeyword(word: word, usage: usage, lastUseTime: lastUseTime);
  }

  // =========================================================================
  // all
  // =========================================================================
  group('all', () {
    test('returns empty list when no keywords exist', () async {
      final result = await dao.all;
      expect(result, isEmpty);
    });

    test('returns all inserted keywords', () async {
      final k1 = mkKeyword(word: 'dart', usage: 3, lastUseTime: 100);
      final k2 = mkKeyword(word: 'flutter', usage: 5, lastUseTime: 200);
      await dao.insertKeyword(keywordList: [k1, k2]);

      final result = await dao.all;
      expect(result.length, 2);
      expect(result.any((k) => k.word == 'dart'), isTrue);
      expect(result.any((k) => k.word == 'flutter'), isTrue);
    });
  });

  // =========================================================================
  // flowByUsage
  // =========================================================================
  group('flowByUsage', () {
    test('emits keywords ordered by usage descending', () async {
      final k1 = mkKeyword(word: 'low', usage: 1, lastUseTime: 300);
      final k2 = mkKeyword(word: 'high', usage: 10, lastUseTime: 100);
      final k3 = mkKeyword(word: 'mid', usage: 5, lastUseTime: 200);
      await dao.insertKeyword(keywordList: [k1, k2, k3]);

      final result = await dao.flowByUsage().first;
      expect(result.length, 3);
      expect(result[0].word, 'high');
      expect(result[1].word, 'mid');
      expect(result[2].word, 'low');
    });

    test('emits empty list when no keywords exist', () async {
      final result = await dao.flowByUsage().first;
      expect(result, isEmpty);
    });
  });

  // =========================================================================
  // flowByTime
  // =========================================================================
  group('flowByTime', () {
    test('emits keywords ordered by lastUseTime descending', () async {
      final k1 = mkKeyword(word: 'old', usage: 10, lastUseTime: 100);
      final k2 = mkKeyword(word: 'recent', usage: 1, lastUseTime: 900);
      final k3 = mkKeyword(word: 'middle', usage: 5, lastUseTime: 500);
      await dao.insertKeyword(keywordList: [k1, k2, k3]);

      final result = await dao.flowByTime().first;
      expect(result.length, 3);
      expect(result[0].word, 'recent');
      expect(result[1].word, 'middle');
      expect(result[2].word, 'old');
    });
  });

  // =========================================================================
  // flowSearch
  // =========================================================================
  group('flowSearch', () {
    test('returns keywords matching search key ordered by usage', () async {
      final k1 = mkKeyword(word: 'dart beginner', usage: 2, lastUseTime: 100);
      final k2 = mkKeyword(word: 'dart advanced', usage: 8, lastUseTime: 200);
      final k3 = mkKeyword(word: 'flutter', usage: 5, lastUseTime: 300);
      await dao.insertKeyword(keywordList: [k1, k2, k3]);

      final result = await dao.flowSearch('dart').first;
      expect(result.length, 2);
      expect(result[0].word, 'dart advanced');
      expect(result[1].word, 'dart beginner');
    });

    test('returns empty when no keywords match', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      final result = await dao.flowSearch('python').first;
      expect(result, isEmpty);
    });

    test('partial match works with substring', () async {
      final k1 = mkKeyword(word: 'javascript', usage: 3, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      final result = await dao.flowSearch('script').first;
      expect(result.length, 1);
      expect(result[0].word, 'javascript');
    });
  });

  // =========================================================================
  // get
  // =========================================================================
  group('get', () {
    test('returns keyword by exact word match', () async {
      final k1 = mkKeyword(word: 'dart', usage: 5, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      final result = await dao.get('dart');
      expect(result, isNotNull);
      expect(result!.word, 'dart');
      expect(result.usage, 5);
    });

    test('returns null when keyword not found', () async {
      final result = await dao.get('nonexistent');
      expect(result, isNull);
    });

    test('does not match partial word', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      final result = await dao.get('dar');
      expect(result, isNull);
    });
  });

  // =========================================================================
  // insertKeyword
  // =========================================================================
  group('insertKeyword', () {
    test('inserts a single keyword', () async {
      final k1 = mkKeyword(word: 'hello', usage: 2, lastUseTime: 500);
      await dao.insertKeyword(keyword: k1);

      final result = await dao.get('hello');
      expect(result, isNotNull);
      expect(result!.word, 'hello');
      expect(result.usage, 2);
      expect(result.lastUseTime, 500);
    });

    test('inserts a list of keywords', () async {
      final k1 = mkKeyword(word: 'a', usage: 1, lastUseTime: 100);
      final k2 = mkKeyword(word: 'b', usage: 2, lastUseTime: 200);
      await dao.insertKeyword(keywordList: [k1, k2]);

      final all = await dao.all;
      expect(all.length, 2);
    });

    test('replaces on conflict (same word)', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      final k2 = mkKeyword(word: 'dart', usage: 10, lastUseTime: 999);
      await dao.insertKeyword(keyword: k2);

      final result = await dao.get('dart');
      expect(result!.usage, 10);
      expect(result.lastUseTime, 999);
    });

    test('inserts both single and list when both provided', () async {
      final k1 = mkKeyword(word: 'single', usage: 1, lastUseTime: 100);
      final k2 = mkKeyword(word: 'list1', usage: 2, lastUseTime: 200);
      final k3 = mkKeyword(word: 'list2', usage: 3, lastUseTime: 300);
      await dao.insertKeyword(keyword: k1, keywordList: [k2, k3]);

      final all = await dao.all;
      expect(all.length, 3);
    });

    test('does nothing when both keyword and keywordList are null', () async {
      await dao.insertKeyword();
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('does nothing when keywordList is empty', () async {
      await dao.insertKeyword(keywordList: []);
      final all = await dao.all;
      expect(all, isEmpty);
    });
  });

  // =========================================================================
  // updateKeyword
  // =========================================================================
  group('updateKeyword', () {
    test('updates a single keyword', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      final updated = mkKeyword(word: 'dart', usage: 20, lastUseTime: 999);
      await dao.updateKeyword(keyword: updated);

      final result = await dao.get('dart');
      expect(result!.usage, 20);
      expect(result.lastUseTime, 999);
    });

    test('updates a list of keywords', () async {
      final k1 = mkKeyword(word: 'a', usage: 1, lastUseTime: 100);
      final k2 = mkKeyword(word: 'b', usage: 2, lastUseTime: 200);
      await dao.insertKeyword(keywordList: [k1, k2]);

      final u1 = mkKeyword(word: 'a', usage: 10, lastUseTime: 1000);
      final u2 = mkKeyword(word: 'b', usage: 20, lastUseTime: 2000);
      await dao.updateKeyword(keywordList: [u1, u2]);

      final r1 = await dao.get('a');
      final r2 = await dao.get('b');
      expect(r1!.usage, 10);
      expect(r2!.usage, 20);
    });

    test('update with null keyword and null keywordList does nothing', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      await dao.updateKeyword();

      final result = await dao.get('dart');
      expect(result, isNotNull);
      expect(result!.usage, 1);
    });
  });

  // =========================================================================
  // deleteKeyword
  // =========================================================================
  group('deleteKeyword', () {
    test('deletes a single keyword', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      await dao.deleteKeyword(keyword: k1);
      final result = await dao.get('dart');
      expect(result, isNull);
    });

    test('deletes a list of keywords', () async {
      final k1 = mkKeyword(word: 'a', usage: 1, lastUseTime: 100);
      final k2 = mkKeyword(word: 'b', usage: 2, lastUseTime: 200);
      final k3 = mkKeyword(word: 'c', usage: 3, lastUseTime: 300);
      await dao.insertKeyword(keywordList: [k1, k2, k3]);

      await dao.deleteKeyword(keywordList: [k1, k3]);
      final all = await dao.all;
      expect(all.length, 1);
      expect(all[0].word, 'b');
    });

    test('deletes both single and list when both provided', () async {
      final k1 = mkKeyword(word: 'a', usage: 1, lastUseTime: 100);
      final k2 = mkKeyword(word: 'b', usage: 2, lastUseTime: 200);
      final k3 = mkKeyword(word: 'c', usage: 3, lastUseTime: 300);
      await dao.insertKeyword(keywordList: [k1, k2, k3]);

      await dao.deleteKeyword(keyword: k1, keywordList: [k2]);
      final all = await dao.all;
      expect(all.length, 1);
      expect(all[0].word, 'c');
    });
  });

  // =========================================================================
  // deleteAll
  // =========================================================================
  group('deleteAll', () {
    test('removes all keywords', () async {
      final k1 = mkKeyword(word: 'a', usage: 1, lastUseTime: 100);
      final k2 = mkKeyword(word: 'b', usage: 2, lastUseTime: 200);
      await dao.insertKeyword(keywordList: [k1, k2]);

      await dao.deleteAll();
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('works on empty table without error', () async {
      await dao.deleteAll();
      final all = await dao.all;
      expect(all, isEmpty);
    });
  });

  // =========================================================================
  // deleteByWord
  // =========================================================================
  group('deleteByWord', () {
    test('deletes keyword by word string', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      final k2 = mkKeyword(word: 'flutter', usage: 2, lastUseTime: 200);
      await dao.insertKeyword(keywordList: [k1, k2]);

      await dao.deleteByWord('dart');
      final all = await dao.all;
      expect(all.length, 1);
      expect(all[0].word, 'flutter');
    });

    test('does nothing when word does not exist', () async {
      final k1 = mkKeyword(word: 'dart', usage: 1, lastUseTime: 100);
      await dao.insertKeyword(keyword: k1);

      await dao.deleteByWord('nonexistent');
      final all = await dao.all;
      expect(all.length, 1);
    });
  });
}
