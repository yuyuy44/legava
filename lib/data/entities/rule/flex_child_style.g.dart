// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'flex_child_style.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FlexChildStyle _$FlexChildStyleFromJson(Map<String, dynamic> json) =>
    FlexChildStyle(
      layoutFlexGrow: (json['layout_flexGrow'] as num?)?.toDouble() ?? 0.0,
      layoutFlexShrink: (json['layout_flexShrink'] as num?)?.toDouble() ?? 1.0,
      layoutAlignSelf: json['layout_alignSelf'] as String? ?? 'auto',
      layoutFlexBasisPercent:
          (json['layout_flexBasisPercent'] as num?)?.toDouble() ?? -1.0,
      layoutWrapBefore: json['layout_wrapBefore'] as bool? ?? false,
    );

Map<String, dynamic> _$FlexChildStyleToJson(FlexChildStyle instance) =>
    <String, dynamic>{
      'layout_flexGrow': instance.layoutFlexGrow,
      'layout_flexShrink': instance.layoutFlexShrink,
      'layout_alignSelf': instance.layoutAlignSelf,
      'layout_flexBasisPercent': instance.layoutFlexBasisPercent,
      'layout_wrapBefore': instance.layoutWrapBefore,
    };
