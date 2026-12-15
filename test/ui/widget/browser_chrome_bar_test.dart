import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 浏览器式 WebView 底栏接线护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('共用底栏具备地址栏、导航、刷新/停止与浏览器菜单', () {
    final source = read('lib/ui/widget/browser/browser_chrome_bar.dart');
    expect(source.contains('class BrowserChromeBar'), isTrue);
    expect(source.contains('TextEditingController'), isTrue);
    expect(source.contains('TextInputType.url'), isTrue);
    expect(source.contains('Icons.arrow_back'), isTrue);
    expect(source.contains('Icons.arrow_forward'), isTrue);
    expect(source.contains('Icons.refresh'), isTrue);
    expect(source.contains('Icons.close'), isTrue);
    expect(source.contains('Icons.history'), isTrue);
    expect(source.contains("value: 'history'"), isFalse);
    expect(source.contains("value: 'copy'"), isTrue);
    expect(source.contains("value: 'share'"), isTrue);
    expect(source.contains("value: 'external'"), isTrue);
  });

  test('底栏背景铺到底并按安全区抬高按钮', () {
    final source = read('lib/ui/widget/browser/browser_chrome_bar.dart');
    expect(
      source.contains('DisplaySafety.bottomContentInsetOf(context)'),
      isTrue,
    );
    expect(source.contains('SafeArea('), isFalse);
    expect(source.contains('height: 52'), isTrue);
  });

  test('WebView 验证页也接入统一底栏', () {
    final source = read('lib/ui/browser/web_view_activity.dart');
    expect(source.contains('BrowserChromeBar('), isTrue);
    expect(source.contains('_buildNavToolbar'), isFalse);
    expect(source.contains('onUrlSubmitted: _navigateTo'), isTrue);
    expect(source.contains('ValueNotifier<double> _progress'), isTrue);
    expect(source.contains('progress: _progress'), isTrue);
    expect(source.contains('setState(() => _progress'), isFalse);
    final updateStart = source.indexOf('Future<void> _updateNavState()');
    final updateEnd = source.indexOf('Future<void> _goForward()', updateStart);
    final update = source.substring(updateStart, updateEnd);
    expect(update.contains('canGoBack()'), isTrue);
    expect(update.contains('canGoForward()'), isTrue);

    final navStart = source.indexOf('Future<void> _goForward()');
    final navEnd = source.indexOf('Future<void> _showHistory(', navStart);
    final nav = source.substring(navStart, navEnd);
    expect(nav.contains('canGoBack()'), isFalse);
    expect(nav.contains('canGoForward()'), isFalse);
    expect(nav.contains('_updateNavState()'), isTrue);
  });

  test('底栏更多菜单可切换移动/桌面网站', () {
    final source = read('lib/ui/widget/browser/browser_chrome_bar.dart');
    expect(source.contains("case 'siteMode':"), isTrue);
    expect(source.contains("AppConfig.instance.browserMobileSite"), isTrue);
    expect(source.contains("'desktop_site'"), isTrue);
    expect(source.contains("'mobile_site'"), isTrue);
    expect(source.contains('onUserAgentModeChanged'), isTrue);
    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('bool get browserMobileSite'), isTrue);
    expect(config.contains('String get browserUserAgent'), isTrue);
    for (final lang in ['en', 'es', 'ja', 'pt', 'vi', 'zh', 'zh_HK', 'zh_TW']) {
      final json = read('assets/i18n/$lang.json');
      expect(json.contains('"mobile_site"'), isTrue, reason: lang);
      expect(json.contains('"desktop_site"'), isTrue, reason: lang);
    }
  });

  test('通用浏览器页接入共用底栏并有真实进度与停止', () {
    final source = read('lib/ui/browser/browser_page.dart');
    expect(source.contains('BrowserChromeBar('), isTrue);
    expect(source.contains('onProgress: (progress)'), isTrue);
    expect(source.contains('stopLoading()'), isTrue);
    expect(
      source.contains('userAgent: AppConfig.instance.browserUserAgent'),
      isTrue,
    );
    expect(source.contains('cookieStore.getCookie(initialUrl)'), isTrue);
    expect(source.contains('static String _resolveInput'), isTrue);
    expect(source.contains('AppConfig.instance.searchEngineUrl'), isTrue);
  });

  test('单 URL 订阅源页用地址栏替换旧状态栏', () {
    final source = read('lib/ui/rss/read/rss_single_url_page.dart');
    expect(source.contains('BrowserChromeBar('), isTrue);
    expect(source.contains('_statusBarText'), isFalse);
    expect(source.contains('onUrlSubmitted: _navigateTo'), isTrue);
    expect(source.contains('getHeaderMap()'), isTrue);
  });

  test('RSS 正文页与书源半屏 WebView 使用同一底栏', () {
    final article = read('lib/ui/rss/read/read_rss_activity.dart');
    expect(article.contains('BrowserChromeBar('), isTrue);
    expect(article.contains('_buildNavToolbar'), isFalse);
    expect(article.contains('onUrlSubmitted: _navigateTo'), isTrue);
    expect(
      article.contains('onUserAgentModeChanged: (_)'),
      isTrue,
      reason: 'RSS 正文页也必须让底栏 UA 菜单生效',
    );
    expect(article.contains('AppConfig.instance.browserUserAgent'), isTrue);

    final sheet = read('lib/ui/widget/dialog/bottom_web_view_sheet.dart');
    expect(sheet.contains('BrowserChromeBar('), isTrue);
    expect(sheet.contains('_handleNavigationRequest'), isTrue);
    expect(sheet.contains('isInternalScheme(scheme)'), isTrue);
    expect(
      sheet.contains('_currentUrl.isNotEmpty ? _currentUrl : widget.url'),
      isTrue,
    );
  });
}
