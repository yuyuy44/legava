import 'package:test/test.dart';
import 'package:legava_flutter/data/entities/book_group.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  setUpAll(initTestI18n);

  group('BookGroup', () {
    test('default constructor values', () {
      final group = BookGroup();
      expect(group.groupId, 1);
      expect(group.groupName, '');
      expect(group.cover, isNull);
      expect(group.order, 0);
      expect(group.enableRefresh, true);
      expect(group.show, true);
      expect(group.bookSort, -1);
    });

    test('custom constructor values', () {
      final group = BookGroup(
        groupId: 10,
        groupName: '测试分组',
        cover: 'https://example.com/cover.png',
        order: 5,
        enableRefresh: false,
        show: false,
        bookSort: 2,
      );
      expect(group.groupId, 10);
      expect(group.groupName, '测试分组');
      expect(group.cover, 'https://example.com/cover.png');
      expect(group.order, 5);
      expect(group.enableRefresh, false);
      expect(group.show, false);
      expect(group.bookSort, 2);
    });

    test('static id constants', () {
      expect(BookGroup.idRoot, -100);
      expect(BookGroup.idAll, -1);
      expect(BookGroup.idLocal, -2);
      expect(BookGroup.idAudio, -3);
      expect(BookGroup.idNetNone, -4);
      expect(BookGroup.idLocalNone, -5);
      expect(BookGroup.idError, -11);
    });

    test('getRealBookSort returns bookSort when >= 0', () {
      final group = BookGroup(bookSort: 3);
      expect(group.getRealBookSort(0), 3);
    });

    test('getRealBookSort returns default when bookSort < 0', () {
      final group = BookGroup(bookSort: -1);
      expect(group.getRealBookSort(5), 5);
    });

    test('isSpecialGroup returns true for negative groupId', () {
      expect(BookGroup(groupId: -1).isSpecialGroup(), true);
      expect(BookGroup(groupId: -100).isSpecialGroup(), true);
    });

    test('isSpecialGroup returns false for positive groupId', () {
      expect(BookGroup(groupId: 1).isSpecialGroup(), false);
      expect(BookGroup(groupId: 100).isSpecialGroup(), false);
    });

    test('getDisplayName returns groupName', () {
      final group = BookGroup(groupName: '我的分组');
      expect(group.getDisplayName(), '我的分组');
    });

    test('getManageName for idAll', () {
      final group = BookGroup(groupId: BookGroup.idAll, groupName: '全部');
      expect(group.getManageName(), contains('全部'));
      expect(group.getManageName(), contains('(全部)'));
    });

    test('getManageName for idAudio', () {
      final group = BookGroup(groupId: BookGroup.idAudio, groupName: '音频');
      expect(group.getManageName(), contains('音频'));
      expect(group.getManageName(), contains('(音频)'));
    });

    test('getManageName for idLocal', () {
      final group = BookGroup(groupId: BookGroup.idLocal, groupName: '本地');
      expect(group.getManageName(), contains('本地'));
      expect(group.getManageName(), contains('(本地)'));
    });

    test('getManageName for regular group', () {
      final group = BookGroup(groupId: 5, groupName: '自定义');
      expect(group.getManageName(), '自定义');
    });

    test('equality compares all fields', () {
      final group1 = BookGroup(groupId: 1, groupName: '测试', order: 0);
      final group2 = BookGroup(groupId: 1, groupName: '测试', order: 0);
      final group3 = BookGroup(groupId: 1, groupName: '不同', order: 0);
      expect(group1 == group2, true);
      expect(group1 == group3, false);
    });

    test('copyWith preserves values', () {
      final group = BookGroup(groupId: 1, groupName: '测试');
      final copied = group.copyWith(groupName: '新名称');
      expect(copied.groupId, 1);
      expect(copied.groupName, '新名称');
    });

    test('toJson fromJson round-trip', () {
      final group = BookGroup(
        groupId: 5,
        groupName: '测试分组',
        order: 3,
        enableRefresh: false,
      );
      final json = group.toJson();
      final restored = BookGroup.fromJson(json);
      expect(restored.groupId, group.groupId);
      expect(restored.groupName, group.groupName);
      expect(restored.order, group.order);
      expect(restored.enableRefresh, group.enableRefresh);
    });
  });
}
