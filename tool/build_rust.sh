#!/usr/bin/env bash
# 构建 Rust 同步 HTTP 库（macOS，供 iOS 使用）
#
# 用法：在项目根目录执行
#   bash tool/build_rust.sh
#
# 产物：
#   ios/Rust/liblegava_http.a   （device + simulator 合并的 fat 库）
#   ios/Rust/legava_http.h      （供 Xcode 检查符号用，实际由 dart:ffi 直接取）
#
# Xcode 集成（只需做一次）：
#   1. 打开 ios/Runner.xcworkspace
#   2. Runner target → Build Phases → Link Binary With Libraries
#      → 添加 ios/Rust/liblegava_http.a
#   3. Build Settings → Library Search Paths 添加 $(SRCROOT)/Rust
#   4. 若链接时报缺少系统库，在 Link Binary 里再加：
#      libresolv.9.tbd、Security.framework、Foundation.framework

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

echo "==> 合并为 fat 库"
lipo -create "$DEV_LIB" "$SIM_LIB" -output ios/Rust/liblegava_http.a
lipo -info ios/Rust/liblegava_http.a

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

echo "==> 产物: ios/Rust/liblegava_http.a"
echo "==> 完成。请在 Xcode 中按脚本顶部注释链接该静态库。"
