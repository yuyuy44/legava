// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'flex_child_style.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FlexChildStyle _$FlexChildStyleFromJson(Map<String, dynamic> json) =>
    FlexChildStyle(
      layoutFlexGrow: json['layout_flexGrow'] == null
          ? 0.0
          : FlexChildStyle.asDouble(json['layout_flexGrow']) ?? 0.0,
      layoutFlexShrink: json['layout_flexShrink'] == null
          ? 1.0
          : FlexChildStyle.asDouble(json['layout_flexShrink']) ?? 1.0,
      layoutAlignSelf: json['layout_alignSelf'] == null
          ? 'auto'
          : FlexChildStyle.asString(json['layout_alignSelf']) ?? 'auto',
      layoutFlexBasisPercent: json['layout_flexBasisPercent'] == null
          ? -1.0
          : FlexChildStyle.asDouble(json['layout_flexBasisPercent']) ?? -1.0,
      layoutWrapBefore: json['layout_wrapBefore'] == null
          ? false
          : FlexChildStyle.asBool(json['layout_wrapBefore']) ?? false,
      layoutJustifySelf: json['layout_justifySelf'] == null
          ? 'auto'
          : FlexChildStyle.asString(json['layout_justifySelf']) ?? 'auto',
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
