// GENERATED CODE - DO NOT MODIFY BY HAND


part of 'flex_child_style.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FlexChildStyle _$FlexChildStyleFromJson(Map<String, dynamic> json) =>
    FlexChildStyle(
      // 书源常把数值/布尔写成字符串（"0.25"、"false"），
      // 走宽松解析，避免 `type 'String' is not a subtype of type 'bool?'`。
      layoutFlexGrow:
          FlexChildStyle.asDouble(json['layout_flexGrow']) ?? 0.0,
      layoutFlexShrink:
          FlexChildStyle.asDouble(json['layout_flexShrink']) ?? 1.0,
      layoutAlignSelf:
          FlexChildStyle.asString(json['layout_alignSelf']) ?? 'auto',
      layoutFlexBasisPercent:
          FlexChildStyle.asDouble(json['layout_flexBasisPercent']) ?? -1.0,
      layoutWrapBefore:
          FlexChildStyle.asBool(json['layout_wrapBefore']) ?? false,
      layoutJustifySelf:
          FlexChildStyle.asString(json['layout_justifySelf']) ?? 'auto',
    );

Map<String, dynamic> _$FlexChildStyleToJson(FlexChildStyle instance) =>
    <String, dynamic>{
      'layout_flexGrow': instance.layoutFlexGrow,
      'layout_flexShrink': instance.layoutFlexShrink,
      'layout_alignSelf': instance.layoutAlignSelf,
      'layout_flexBasisPercent': instance.layoutFlexBasisPercent,
      'layout_wrapBefore': instance.layoutWrapBefore,
      'layout_justifySelf': instance.layoutJustifySelf,
    };
