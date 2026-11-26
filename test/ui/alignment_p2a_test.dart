import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P2-A 护栏：关于页评分入口、公众号入口的空值保护
void main() {
  test('关于页有评分入口且无发邮件入口', () {
    final src = File('lib/ui/about/about_activity.dart').readAsStringSync();
    expect(src.contains("title: 'scoring'.getString(context)"), isTrue);
    expect(src.contains('_scoringUrl'), isTrue);
    // 发邮件入口已移除
    expect(src.contains("title: 'mail'.getString(context)"), isFalse);
    expect(src.contains('mailto:'), isFalse);
  });

  test('公众号为空时不渲染入口', () {
    final src = File('lib/ui/about/about_activity.dart').readAsStringSync();
    expect(src.contains("static const String _officialAccount = '';"), isTrue);
    expect(src.contains('if (_officialAccount.isNotEmpty)'), isTrue);

    final welcome = File('lib/ui/welcome/welcome_activity.dart')
        .readAsStringSync();
    expect(
      welcome.contains("AppI18n.t('official_account').isNotEmpty"),
      isTrue,
      reason: '欢迎页公众号为空时仍渲染可点击区域',
    );
  });

  test('8 语言公众号文案为空、评分文案存在', () {
    for (final lang in ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi']) {
      final s = File('assets/i18n/$lang.json').readAsStringSync();
      expect(
        s.contains('"official_account": ""'),
        isTrue,
        reason: '$lang 公众号文案未置空',
      );
      expect(s.contains('"scoring"'), isTrue, reason: '$lang 缺评分文案');
    }
  });
}
