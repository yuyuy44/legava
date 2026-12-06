import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/association/association_import_helper.dart';

void main() {
  test('detectType 按上游顺序识别导入类型', () {
    expect(
      AssociationImportHelper.detectType(const {'type': 'highlightRule'}),
      'highlightRule',
    );
    expect(
      AssociationImportHelper.detectType(const {'book_source_url': 'u'}),
      'bookSource',
    );
    expect(
      AssociationImportHelper.detectType(const {'sourceUrl': 'u'}),
      'rssSource',
    );
    expect(
      AssociationImportHelper.detectType(const {
        'pattern': 'p',
        'style': 's',
        'uuid': 'u',
      }),
      'highlightRule',
    );
    expect(
      AssociationImportHelper.detectType(const {'pattern': 'p', 'style': 's'}),
      isNull,
    );
    expect(
      AssociationImportHelper.detectType(const {'pattern': 'p'}),
      'replaceRule',
    );
    expect(
      AssociationImportHelper.detectType(const {'theme_name': 't'}),
      'theme',
    );
    expect(
      AssociationImportHelper.detectType(const {'show_rule': 's'}),
      'dictRule',
    );
    expect(
      AssociationImportHelper.detectType(const {'name': 'n', 'rule': 'r'}),
      'txtRule',
    );
    expect(
      AssociationImportHelper.detectType(const {'cron': 'c', 'script': 's'}),
      'autoTask',
    );
    expect(
      AssociationImportHelper.detectType(const {'name': 'n', 'url': 'u'}),
      'httpTTS',
    );
    expect(
      AssociationImportHelper.detectType(const {'name': 'n', 'author': 'a'}),
      'bookshelf',
    );
    expect(AssociationImportHelper.detectType(const {'x': 1}), isNull);
  });
}
