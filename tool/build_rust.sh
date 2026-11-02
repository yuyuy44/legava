#!/usr/bin/env bash
# 构建 Rust 同步 HTTP 库（macOS，供 iOS 使用）
#
# 用法：在项目根目录执行（iOS 构建只能在 macOS 上进行）
#   bash tool/build_rust.sh
#
# 产物：
#   ios/Rust/liblegava_http.a      （device 静态库，arm64）
#   ios/Rust/liblegava_http_sim.a  （simulator 静态库，arm64）
#   ios/Rust/legava_http.h         （头文件，供 Xcode 检查符号用；
#                                   实际符号由 dart:ffi 按名查找）
#   ios/Flutter/Rust.xcconfig      （链接参数，自动被工程引入）
#
# 注意：device 与 simulator 都是 arm64，**不能** lipo 成同一个 fat 库
# （lipo 会报 "have the same architectures"）。这里保留两个 thin 库，
# 由 Rust.xcconfig 按 SDK 选择。
#
# Xcode 集成**不需要手工操作**：
#   ios/Flutter/Debug.xcconfig / Release.xcconfig 里有一行
#   `#include? "Rust.xcconfig"`——文件存在才引入。所以：
#   - 跑过本脚本 → 自动带上 `-force_load liblegava_http.a`，符号可用
#   - 没跑过     → 不引入，编译照常通过，RustLib 回落到纯 Dart 实现
#   不需要改 project.pbxproj，也不需要在 Xcode 里手点 Link Binary。

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

DEVICE=aarch64-apple-ios
SIM=aarch64-apple-ios-sim

echo "==> 安装 iOS 编译目标"
rustup target add "$DEVICE"
rustup target add "$SIM"

echo "==> 构建 device ($DEVICE)"
cargo build --release --manifest-path rust/legava_http/Cargo.toml --target "$DEVICE"

echo "==> 构建 simulator ($SIM)"
cargo build --release --manifest-path rust/legava_http/Cargo.toml --target "$SIM"

mkdir -p ios/Rust
DEV_LIB="rust/legava_http/target/$DEVICE/release/liblegava_http.a"
SIM_LIB="rust/legava_http/target/$SIM/release/liblegava_http.a"

if [ ! -f "$DEV_LIB" ] || [ ! -f "$SIM_LIB" ]; then
  echo "未找到静态库产物" >&2
  exit 1
fi

echo "==> 输出 device / simulator 静态库"
# device 和 simulator 的 arm64 是不同平台，lipo 不能合并；
# 保留两个 thin 库，交给 xcconfig 按 SDK 选择。
cp "$DEV_LIB" ios/Rust/liblegava_http.a
cp "$SIM_LIB" ios/Rust/liblegava_http_sim.a
lipo -info ios/Rust/liblegava_http.a
lipo -info ios/Rust/liblegava_http_sim.a

echo "==> 生成头文件"
cat > ios/Rust/legava_http.h <<'EOF'
#ifndef LEGAVA_HTTP_H
#define LEGAVA_HTTP_H
#include <stdint.h>

/* 同步 HTTP 请求。返回 0 成功，负数为错误码。 */
int32_t legava_http_request(const char *url,
                            const char *method,
                            const char *headers,
                            const uint8_t *body,
                            uintptr_t body_len,
                            int32_t *out_status,
                            uint8_t **out_body,
                            uintptr_t *out_body_len,
                            uint8_t **out_headers,
                            uintptr_t *out_headers_len);

/* 释放 legava_http_request 分配的缓冲 */
void legava_bytes_free(uint8_t *ptr, uintptr_t len);
#endif
EOF

# 生成链接配置。
#
# 为什么写到 xcconfig 而不是让人去 Xcode 里手点：
# Debug/Release.xcconfig 里有 `#include? "Rust.xcconfig"`——**文件存在才引入**，
# 所以没跑过本脚本的机器照常能编译（RustLib 会回落到纯 Dart 实现），
# 跑过之后自动带上链接参数，不需要改 project.pbxproj。
#
# 必须用 -force_load 而不是 -llegava_http：
# 静态库里没有被显式引用的 object 会被链接器丢弃，而 dart:ffi 是运行时
# 按符号名查找，链接器看不到任何引用，不加 -force_load 整个库会被丢掉，
# 表现为「编译通过但符号找不到」。
cat > ios/Flutter/Rust.xcconfig <<'EOF'
// 由 tool/build_rust.sh 生成，不要手改（已被 gitignore）
//
// device 与 simulator 都是 arm64，不能 lipo 成同一个 fat 库；
// 按 SDK 选择对应的 thin 库。
LEGAVA_RUST_LIB = $(SRCROOT)/Rust/liblegava_http.a
LEGAVA_RUST_LIB[sdk=iphonesimulator*] = $(SRCROOT)/Rust/liblegava_http_sim.a
OTHER_LDFLAGS = $(inherited) -force_load $(LEGAVA_RUST_LIB)
EOF

echo "==> 产物: ios/Rust/liblegava_http.a（device）"
echo "==> 产物: ios/Rust/liblegava_http_sim.a（simulator）"
echo "==> 链接配置: ios/Flutter/Rust.xcconfig（由 Debug/Release.xcconfig 用 #include? 引入）"
echo "==> 完成"
