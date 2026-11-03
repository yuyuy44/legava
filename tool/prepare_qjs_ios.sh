#!/usr/bin/env bash
# 准备 flutter_qjs_next 的 iOS 原生源码（macOS / iOS 构建前执行）
#
# 背景：
#   flutter_qjs_next 的 podspec 用 `prepare_command = 'sh ../cxx/prebuild.sh'`
#   生成 ios/cxx（ffi.cpp + quickjs 源码），但 Flutter 通过 `:path` 方式引入
#   pod，CocoaPods 对本地路径 pod 不保证执行 prepare_command。缺少 ios/cxx
#   时 pod 只编译 ObjC 壳，Dart 的 DynamicLibrary.process() 在运行时找不到
#   jsNewRuntime，报：
#     Failed to lookup symbol 'jsNewRuntime'
#
#   这里手动执行一次上游的 prebuild.sh，效果与 prepare_command 相同。
#
# 另外生成 ios/Flutter/Qjs.xcconfig，用 -u 保留 dart:ffi 动态查找的符号：
#   pod 以静态 framework 链接，没有任何代码静态引用 ffi.o；不强制加载时
#   链接器会整块丢弃，release 的 -dead_strip 还会再删一遍。
#
# 用法（在 legava/ 目录）：
#   flutter pub get
#   bash tool/prepare_qjs_ios.sh
#   cd ios && pod install
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PKG_ROOT="$(dart tool/package_root.dart flutter_qjs_next)"
PKG_IOS="$PKG_ROOT/ios"

if [ ! -f "$PKG_IOS/cxx/ffi.cpp" ]; then
  echo "==> 生成 flutter_qjs_next ios/cxx（等价于 podspec 的 prepare_command）"
  (
    cd "$PKG_IOS"
    sh ../cxx/prebuild.sh
  )
fi

for f in cxx/ffi.cpp cxx/ffi.h cxx/quickjs.c; do
  if [ ! -f "$PKG_IOS/$f" ]; then
    echo "::error::$PKG_IOS/$f 不存在，flutter_qjs_next 原生源码未生成" >&2
    exit 1
  fi
done
echo "OK: $PKG_IOS/cxx"

# 收集 ffi.cpp 里所有 DLLEXPORT 的 js* 函数。
#
# 只给 jsNewRuntime 加 -u 不够：它只能保证 ffi.o 被链接器加载，release 的
# -dead_strip 仍会删掉 ffi.o 内其它没有被原生代码引用的函数，Dart 后续
# lookup jsThrow / jsEXCEPTION / jsEval … 时会再次报 "Failed to lookup symbol"。
# 和 tool/build_rust.sh 的做法一致：对每个导出符号加 -Wl,-u,_符号。
QJS_SYMBOLS="$(
  sed -nE \
    's/.*DLLEXPORT[^;{(]*[^A-Za-z0-9_](js[A-Za-z0-9_]+)[[:space:]]*\(.*/\1/p' \
    "$PKG_IOS/cxx/ffi.cpp" | sort -u
)"
if [ -z "$QJS_SYMBOLS" ]; then
  echo "::error::未能从 $PKG_IOS/cxx/ffi.cpp 提取 js* 导出符号" >&2
  exit 1
fi
if ! echo "$QJS_SYMBOLS" | grep -qx 'jsNewRuntime'; then
  echo "::error::ffi.cpp 里没有 jsNewRuntime" >&2
  exit 1
fi

EXPORT_FLAGS=""
for sym in $QJS_SYMBOLS; do
  EXPORT_FLAGS="$EXPORT_FLAGS -Wl,-u,_$sym"
done

mkdir -p ios/Flutter
cat > ios/Flutter/Qjs.xcconfig <<EOF
// 由 tool/prepare_qjs_ios.sh 生成，请勿手改（已被 .gitignore 忽略）。
//
// flutter_qjs_next 的 Dart FFI 通过 DynamicLibrary.process() 在主可执行文件
// 里查找 js* 符号。pod 是静态 framework，没有任何静态引用指向 ffi.o，
// 链接器默认会丢弃它；release 的 -dead_strip 也会删除无人引用的函数。
// 对 ffi.cpp 的每个导出符号加 -u，强制加载并保留所有 Dart 可能查找的函数。
OTHER_LDFLAGS = \$(inherited)$EXPORT_FLAGS
EOF

echo "==> 已生成 ios/Flutter/Qjs.xcconfig"
