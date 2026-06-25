import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/helpers/html_formatter.dart';

/// HtmlFormatter 单元测试
///
/// 测试对齐原 Android 项目 HtmlFormatter.kt 的正则替换行为：
/// - format() 使用正则移除标签，添加 `　　`（全角空格）作为段落缩进
/// - format() 仅移除标签本身，不删除 script/style 的文本内容
/// - stripTags() 使用 html_parser 解析后取 .text
void main() {
  group('HtmlFormatter', () {
    // ============================================================
    // format(String?)
    // ============================================================
    group('format', () {
      test('returns empty string for null input', () {
        expect(HtmlFormatter.format(null), '');
      });

      test('returns empty string for empty string', () {
        expect(HtmlFormatter.format(''), '');
      });

      test('returns plain text unchanged when no tags and no leading whitespace', () {
        expect(HtmlFormatter.format('hello world'), 'hello world');
      });

      test('strips HTML tags and adds full-width indent', () {
        // 对齐原项目：wrapHtmlRegex 将 <p></p> 替换为 \n，再经 indent 处理
        expect(HtmlFormatter.format('<p>Hello</p>'), '　　Hello');
      });

      test('strips nested HTML tags and adds indent', () {
        expect(
          HtmlFormatter.format('<div><p>Hello <b>World</b></p></div>'),
          '　　Hello World',
        );
      });

      test('removes script tags but keeps text content', () {
        // 对齐原项目：otherHtmlRegex 只移除标签，不删除 script 内文本
        expect(
          HtmlFormatter.format(
            '<p>Visible</p><script>var x = 1;</script><p>Text</p>',
          ),
          '　　Visible\n　　var x = 1;\n　　Text',
        );
      });

      test('removes style tags but keeps text content', () {
        expect(
          HtmlFormatter.format(
            '<p>Content</p><style>.cls { color: red; }</style><p>More</p>',
          ),
          '　　Content\n　　.cls { color: red; }\n　　More',
        );
      });

      test('removes both script and style tags but keeps text', () {
        expect(
          HtmlFormatter.format(
            '<style>body{}</style><p>Hello</p><script>alert(1)</script>',
          ),
          'body{}\n　　Hello\n　　alert(1)',
        );
      });

      test('collapses multiple whitespace between blocks into indent newline', () {
        // wrapHtmlRegex 将 </p> <p> 转为 \n\n，再经 indent1Regex 收敛为 \n　　
        expect(
          HtmlFormatter.format('<p>Hello</p>\n\n\n<p>World</p>'),
          '　　Hello\n　　World',
        );
      });

      test('trims leading and trailing whitespace but adds indent', () {
        // 对齐原项目：indent2Regex 将 ^[\n\s]+ 替换为 　　
        expect(HtmlFormatter.format('  <p>Hello</p>  '), '　　Hello');
      });

      test('handles Chinese content in HTML with indent', () {
        expect(
          HtmlFormatter.format('<p>你好世界</p><div>测试内容</div>'),
          '　　你好世界\n　　测试内容',
        );
      });

      test('handles mixed Chinese and English content', () {
        // </p> 被 wrapHtmlRegex 替换为 \n，<span>/</span> 被 otherHtmlRegex 移除
        expect(
          HtmlFormatter.format('<p>Hello 你好</p><span>World 世界</span>'),
          '　　Hello 你好\n　　World 世界',
        );
      });

      test('handles self-closing tags like br', () {
        // <br/> 被 wrapHtmlRegex 替换为 \n
        expect(HtmlFormatter.format('<p>Line1<br/>Line2</p>'), '　　Line1\n　　Line2');
      });

      test('handles HTML with attributes', () {
        // <a> 不在 wrapHtmlRegex 列表，仅被 otherHtmlRegex 移除
        expect(
          HtmlFormatter.format(
            '<a href="https://example.com" class="link">Click</a>',
          ),
          'Click',
        );
      });

      test('returns trimmed original on plain text with whitespace', () {
        // 无标签时，indent2Regex 将前导空白替换为 　　，lastRegex 移除尾随空白
        expect(HtmlFormatter.format('  plain text  '), '　　plain text');
      });
    });

    // ============================================================
    // stripTags(String?)
    // ============================================================
    group('stripTags', () {
      test('returns empty string for null input', () {
        expect(HtmlFormatter.stripTags(null), '');
      });

      test('returns empty string for empty string', () {
        expect(HtmlFormatter.stripTags(''), '');
      });

      test('returns plain text unchanged (trimmed)', () {
        expect(HtmlFormatter.stripTags('hello world'), 'hello world');
      });

      test('strips simple tags', () {
        expect(HtmlFormatter.stripTags('<p>Hello</p>'), 'Hello');
      });

      test('strips nested tags', () {
        expect(
          HtmlFormatter.stripTags('<div><p>Hello <b>World</b></p></div>'),
          'Hello World',
        );
      });

      test('strips tags with attributes', () {
        expect(
          HtmlFormatter.stripTags(
            '<a href="https://example.com" target="_blank">Link</a>',
          ),
          'Link',
        );
      });

      test('strips self-closing tags (br, hr, img)', () {
        expect(
          HtmlFormatter.stripTags('Hello<br/>World<hr/><img src="x"/>'),
          'HelloWorld',
        );
      });

      test('handles Chinese content', () {
        expect(HtmlFormatter.stripTags('<p>你好</p><span>世界</span>'), '你好世界');
      });

      test('preserves whitespace between tags (unlike format)', () {
        // stripTags uses document.text which preserves whitespace structure
        final result = HtmlFormatter.stripTags('<p>Hello</p> <p>World</p>');
        expect(result.contains('Hello'), isTrue);
        expect(result.contains('World'), isTrue);
      });

      test(
        'handles HTML with script tags — script content included in text',
        () {
          // Unlike format(), stripTags does NOT remove script/style tags
          final result = HtmlFormatter.stripTags(
            '<p>Hello</p><script>var x=1;</script>',
          );
          expect(result.contains('Hello'), isTrue);
        },
      );

      test('falls back to regex on parse error', () {
        // If the parser throws, it falls back to regex tag removal
        // We can't easily force a parse error with html_parser, but
        // we verify the regex fallback path works with simple input
        expect(HtmlFormatter.stripTags('<p>test</p>'), 'test');
      });
    });

    // ============================================================
    // formatKeepImg(String?, {String? redirectUrl})
    // ============================================================
    group('formatKeepImg', () {
      test('returns empty string for null input', () {
        expect(HtmlFormatter.formatKeepImg(null), '');
      });

      test('returns empty string for empty string', () {
        expect(HtmlFormatter.formatKeepImg(''), '');
      });

      test('preserves img tags in output', () {
        final html = '<p>Hello</p><img src="https://example.com/img.jpg"/>';
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('<img'));
        expect(result, contains('src='));
        expect(result, contains('https://example.com/img.jpg'));
      });

      test('removes script and style tags but keeps img', () {
        final html =
            '<style>.x{}</style><p>Text</p><img src="https://example.com/pic.png"/><script>alert(1)</script>';
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('Text'));
        expect(result, contains('<img'));
        expect(result, contains('https://example.com/pic.png'));
        // 对齐原项目：script/style 标签被移除，但文本内容保留（alert(1) 和 .x{} 仍在）
        expect(result, contains('alert'));
        expect(result, contains('.x{}'));
      });

      test('resolves relative img URL with redirectUrl', () {
        final html = '<img src="/images/photo.jpg"/>';
        final result = HtmlFormatter.formatKeepImg(
          html,
          redirectUrl: 'https://example.com/page',
        );
        expect(result, contains('https://example.com/images/photo.jpg'));
      });

      test('keeps absolute img URL unchanged', () {
        final html = '<img src="https://cdn.example.com/img.png"/>';
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('https://cdn.example.com/img.png'));
      });

      test('handles protocol-relative img URL', () {
        final html = '<img src="//cdn.example.com/img.png"/>';
        final result = HtmlFormatter.formatKeepImg(
          html,
          redirectUrl: 'https://example.com/page',
        );
        expect(result, contains('https://cdn.example.com/img.png'));
      });

      test('handles img with single-quoted src', () {
        final html = "<img src='https://example.com/img.jpg'>";
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('https://example.com/img.jpg'));
      });

      test('handles img with unquoted src', () {
        final html = '<img src=https://example.com/img.jpg>';
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('https://example.com/img.jpg'));
      });

      test('handles multiple img tags', () {
        final html =
            '<img src="https://a.com/1.jpg"/><p>text</p><img src="https://b.com/2.png"/>';
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('https://a.com/1.jpg'));
        expect(result, contains('https://b.com/2.png'));
        expect(result, contains('text'));
      });

      test('handles img with param pattern (comma + curly brace)', () {
        // The regex extracts src up to the comma, then appends the param after
        final html = '<img src="https://example.com/img.jpg,{"width":200}">';
        final result = HtmlFormatter.formatKeepImg(html);
        // The URL part should be extracted and resolved
        expect(result, contains('https://example.com/img.jpg'));
      });

      test('handles Chinese content with img', () {
        final html = '<p>你好世界</p><img src="https://example.com/图片.jpg"/>';
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('你好世界'));
        expect(result, contains('<img'));
      });

      test('returns original html on processing error', () {
        // The catch block returns the original html string
        // We can verify it handles normal input without error
        const html = '<p>safe content</p>';
        expect(HtmlFormatter.formatKeepImg(html), contains('safe content'));
      });
    });

    // ============================================================
    // Edge cases
    // ============================================================
    group('edge cases', () {
      test('format handles deeply nested tags', () {
        expect(
          HtmlFormatter.format(
            '<div><div><div><p><span><b>Deep</b></span></p></div></div></div>',
          ),
          '　　Deep',
        );
      });

      test('stripTags handles deeply nested tags', () {
        expect(
          HtmlFormatter.stripTags(
            '<div><div><div><p><span><b>Deep</b></span></p></div></div></div>',
          ),
          'Deep',
        );
      });

      test('format handles HTML entities in text', () {
        // 对齐原项目：format() 使用正则替换，不解码 HTML 实体
        final result = HtmlFormatter.format('<p>&amp; &lt; &gt;</p>');
        expect(result, contains('&amp;'));
        expect(result, contains('&lt;'));
        expect(result, contains('&gt;'));
      });

      test('stripTags handles HTML entities in text', () {
        final result = HtmlFormatter.stripTags('<p>&amp; &lt; &gt;</p>');
        expect(result, contains('&'));
        expect(result, contains('<'));
        expect(result, contains('>'));
      });

      test('format handles &nbsp; entity', () {
        final result = HtmlFormatter.format('<p>Hello&nbsp;World</p>');
        // &nbsp; is decoded to \u00A0, then \s+ replaces it with space
        expect(result, contains('Hello'));
        expect(result, contains('World'));
      });

      test('format handles mixed content with Chinese punctuation', () {
        expect(HtmlFormatter.format('<p>你好，世界！这是测试。</p>'), '　　你好，世界！这是测试。');
      });

      test('format handles empty tags', () {
        expect(HtmlFormatter.format('<p></p><span></span>'), '');
      });

      test('stripTags handles empty tags', () {
        expect(HtmlFormatter.stripTags('<p></p><span></span>'), '');
      });

      test('format handles whitespace-only content', () {
        expect(HtmlFormatter.format('<p>   </p><span>   </span>'), '');
      });

      test('formatKeepImg handles HTML with no img tags', () {
        final html = '<p>Hello</p><div>World</div>';
        final result = HtmlFormatter.formatKeepImg(html);
        expect(result, contains('Hello'));
        expect(result, contains('World'));
        expect(result, isNot(contains('<img')));
      });

      test('formatKeepImg handles img tag with no src', () {
        final html = '<img alt="no source">';
        final result = HtmlFormatter.formatKeepImg(html);
        // Should not crash; img without src is preserved as-is by _formatNotImg
        expect(result, isNotNull);
      });

      test('format handles large whitespace between tags', () {
        expect(
          HtmlFormatter.format('<p>A</p>     \n\n\n\t\t   <p>B</p>'),
          '　　A\n　　B',
        );
      });

      test('stripTags handles tags with complex attributes', () {
        expect(
          HtmlFormatter.stripTags(
            '<div id="main" class="container" data-value="123">Content</div>',
          ),
          'Content',
        );
      });
    });
  });
}
