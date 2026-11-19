import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/rss/read/read_rss_view_model.dart';

/// RSS 正文样式注入（对应上游 ReadRssViewModel.clHtml）
void main() {
  group('clHtml', () {
    test('源样式插在正文自带 </style> 之后（优先级更高）', () {
      const content =
          '<html><head><style>p{color:red}</style></head><body><p>x</p></body></html>';
      final html = ReadRssViewModel.buildContentHtml(content, 'p{color:blue}');

      final bodyStyleEnd = html.indexOf('</style>');
      final sourceStyleIndex = html.indexOf('p{color:blue}');
      expect(sourceStyleIndex, greaterThan(bodyStyleEnd),
          reason: '源样式必须位于正文样式之后');
      expect(html, contains('<style>p{color:blue}</style>'));
      // 正文自身样式不能丢
      expect(html, contains('p{color:red}'));
    });

    test('无 </style> 时插到 </head> 前', () {
      const content = '<html><head><title>t</title></head><body>x</body></html>';
      final html = ReadRssViewModel.buildContentHtml(content, 'p{color:blue}');

      final styleIndex = html.indexOf('<style>p{color:blue}</style>');
      final headEndIndex = html.indexOf('</head>');
      expect(styleIndex, greaterThan(0));
      expect(styleIndex, lessThan(headEndIndex));
    });

    test('既无 </style> 也无 </head> 时置于开头', () {
      final html = ReadRssViewModel.buildContentHtml(
        '<div>正文</div>',
        'p{color:blue}',
      );
      expect(html.startsWith('<style>p{color:blue}</style>'), isTrue);
    });

    test('无源样式：正文已有样式则原样返回，否则注入默认样式', () {
      const withStyle =
          '<html><head><style>p{color:red}</style></head><body>x</body></html>';
      // 正文样式保留原样，不额外注入源样式；但视频点击脚本始终注入
      final result = ReadRssViewModel.buildContentHtml(withStyle, null);
      expect(result, contains(withStyle.substring(0, withStyle.indexOf('</body>'))));
      expect(result, contains('legadovideo://'));

      const withoutStyle = '<html><head></head><body>x</body></html>';
      final html = ReadRssViewModel.buildContentHtml(withoutStyle, '  ');
      expect(html, contains('img{max-width:100% !important'));
      expect(html, contains('</head>'));
    });
  });
}
