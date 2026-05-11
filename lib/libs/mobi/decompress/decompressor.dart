/// 解压器接口
///
/// 对应原项目: lib/mobi/decompress/Decompressor.kt
///
/// 定义MOBI数据解压的标准接口
abstract class Decompressor {
  /// 解压数据
  ///
  /// [data] 压缩的字节数据
  /// 返回解压后的字节数据
  List<int> decompress(List<int> data);
}
