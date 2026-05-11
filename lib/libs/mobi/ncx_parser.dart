import 'package:xml/xml.dart';

import 'entities/ncx.dart';
import 'entities/toc.dart';

/// NCX解析器
///
/// 对应原项目: lib/mobi/MobiBook.kt中的getNCX()和processNCX()方法
///
/// 负责解析MOBI文件中的NCX（Navigation Control eXtension）格式
class NcxParser {
  /// 解析NCX数据
  ///
  /// [ncxData] NCX记录的字节数据
  /// 返回NCX条目列表
  static List<NCX> parseNcx(List<int> ncxData) {
    try {
      // 将字节数据转换为字符串
      final xmlString = String.fromCharCodes(ncxData);

      // 解析XML
      final document = XmlDocument.parse(xmlString);

      // 查找ncx根元素
      final ncxElement = document.findAllElements('ncx').firstOrNull;
      if (ncxElement == null) {
        return [];
      }

      // 查找navMap
      final navMap = ncxElement.findAllElements('navMap').firstOrNull;
      if (navMap == null) {
        return [];
      }

      // 递归解析navPoint
      return _parseNavPoints(navMap);
    } catch (e) {
      // 解析失败返回空列表
      return [];
    }
  }

  /// 递归解析navPoint元素
  static List<NCX> _parseNavPoints(XmlElement parent) {
    final items = <NCX>[];
    var index = 0;

    for (final navPoint in parent.findElements('navPoint')) {
      // final id = navPoint.getAttribute('id') ?? '';
      // final playOrder = int.tryParse(navPoint.getAttribute('playOrder') ?? '0') ?? 0;

      // 提取label
      final labelElement = navPoint.findElements('navLabel').firstOrNull;
      final labelText =
          labelElement?.findElements('text').firstOrNull?.innerText ?? '';

      // 提取content src
      final contentElement = navPoint.findElements('content').firstOrNull;
      final src = contentElement?.getAttribute('src') ?? '';

      // 从src中提取offset
      int? offset;
      if (src.contains('filepos:')) {
        final fileposStr = src.split('filepos:').last;
        offset = int.tryParse(fileposStr.replaceAll(RegExp(r'[^0-9]'), ''));
      }

      // 递归解析子项
      List<NCX>? children;
      final childNavPoints = navPoint.findElements('navPoint');
      if (childNavPoints.isNotEmpty) {
        children = _parseNavPoints(navPoint);
      }

      items.add(
        NCX(
          index: index++,
          label: labelText,
          offset: offset,
          pos: null, // KF6不使用pos
          headingLevel: 0,
          parent: null,
          firstChild: children?.isNotEmpty == true ? 1 : null,
          children: children,
        ),
      );
    }

    return items;
  }

  /// 将NCX列表转换为TOC树
  static List<TOC> ncxToToc(List<NCX> ncxList) {
    TOC fmap(NCX item) {
      final href = item.offset != null
          ? 'filepos:${item.offset.toString().padLeft(10, '0')}'
          : '';

      return TOC(
        label: item.label,
        href: href,
        subitems: item.children?.map(fmap).toList(),
      );
    }

    return ncxList.map(fmap).toList();
  }

  @override
  String toString() {
    return 'NcxParser()';
  }
}
