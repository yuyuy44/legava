//! 解压（gzip / zlib / raw deflate / brotli）
//!
//! 只做**解压**，不做压缩——项目里没有需要压缩上传的场景。
//!
//! 为什么要下沉：`brotli` 是 vendored 纯 Dart 实现（third_party/brotli），
//! `archive` 的 gzip/zlib 也是纯 Dart。书源动辄几百 KB 到几 MB 的响应，
//! 在 iOS 上纯 Dart 解压是肉眼可见的卡顿。
//!
//! **不改变解压时机**：HTTP 层仍然原样回字节（番茄系书源自己读
//! `Content-Encoding` 再套 GZIPInputStream），由 Dart 侧在明确需要时调用
//! 这里——见 `helpers/http/decompress_interceptor.dart` 与
//! `helpers/js_packages.dart` 的 `_decodeSyncBody`。

use std::io::Read;
use std::os::raw::c_char;

use crate::{cstr, write_out, ERR_BAD_OPTIONS, ERR_NULL_PTR, ERR_REQUEST, OK};

/// 解压输出上限：防止压缩炸弹把进程打爆（256MB 足够任何书源响应）
const MAX_OUTPUT: u64 = 256 * 1024 * 1024;

/// 解压字节流。
///
/// - `kind`：`gzip` / `zlib` / `deflate`（裸 deflate）/ `br`
/// - `out_ptr` / `out_len`：输出明文，用完必须 [`crate::legava_bytes_free`]
///
/// 返回 0 成功，负数失败（解压失败会写 last_error，便于定位是哪种流）。
#[no_mangle]
pub unsafe extern "C" fn legava_decompress(
    ptr: *const u8,
    len: usize,
    kind: *const c_char,
    out_ptr: *mut *mut u8,
    out_len: *mut usize,
) -> i32 {
    if ptr.is_null() || out_ptr.is_null() || out_len.is_null() {
        return ERR_NULL_PTR;
    }
    *out_ptr = std::ptr::null_mut();
    *out_len = 0;

    let kind = match cstr(kind) {
        Some(s) => s.trim().to_ascii_lowercase(),
        None => return ERR_BAD_OPTIONS,
    };
    let input = std::slice::from_raw_parts(ptr, len);

    let result = match kind.as_str() {
        "gzip" => run(flate2::read::GzDecoder::new(input)),
        "zlib" => run(flate2::read::ZlibDecoder::new(input)),
        "deflate" => run(flate2::read::DeflateDecoder::new(input)),
        "br" | "brotli" => {
            run(brotli_decompressor::Decompressor::new(input, 8192))
        }
        _ => {
            crate::set_last_error(&format!("不支持的压缩算法: {kind}"));
            return ERR_BAD_OPTIONS;
        }
    };

    match result {
        Ok(bytes) => {
            write_out(out_ptr, out_len, bytes);
            OK
        }
        Err(e) => {
            crate::set_last_error(&format!("{kind} 解压失败: {e}"));
            ERR_REQUEST
        }
    }
}

fn run<R: Read>(reader: R) -> Result<Vec<u8>, std::io::Error> {
    let mut out = Vec::new();
    reader.take(MAX_OUTPUT).read_to_end(&mut out)?;
    Ok(out)
}
