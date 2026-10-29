//! 字符编码：探测与编解码（供 Dart 侧 `EncodingDetect` / `AppCharset` 调用）
//!
//! 为什么放在 Rust 里：
//!
//! - 三端原本各走一套探测实现（Android = juniversalchardet，iOS =
//!   `NSString.stringEncoding`，Windows **没有实现**，异常后被兜成 UTF-8），
//!   同一个 GBK 页面在三个平台识别结果不同。
//! - Dart 的 `charset` 包缺 Big5、EUC-KR 码表不全，项目为此手写了
//!   `big5_table.dart`（463 行）与 `euc_kr_table.dart`（1146 行）。
//! - `chardetng` / `encoding_rs` 是 Firefox 实际在用的探测器与解码器，
//!   覆盖全部 WHATWG 编码（GBK/GB18030/Big5/Shift_JIS/EUC-KR/windows-125x…）。
//!
//! 返回的编码名统一用 WHATWG label（`GBK` / `Big5` / `Shift_JIS` /
//! `windows-1252` / `UTF-8` …），可以直接喂回 [`legava_decode_bytes`]。

use std::cell::RefCell;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;

use encoding_rs::Encoding;

use crate::{write_out, ERR_BAD_OPTIONS, ERR_NULL_PTR, OK};

thread_local! {
    /// 上一次探测结果的编码名（指针归库所有，下次调用即失效）
    static DETECTED: RefCell<CString> = RefCell::new(CString::new("UTF-8").unwrap());
}

/// 取 WHATWG label 对应的编码；不认识的返回 None。
fn encoding_for(label: &str) -> Option<&'static Encoding> {
    Encoding::for_label(label.trim().as_bytes())
}

/// 探测字节流的字符编码。
///
/// - `ptr` / `len`：待检测字节（HTML 建议只传前 8KB，够用且快）
///
/// 返回 WHATWG label 的 C 字符串指针（如 `GBK`、`Big5`、`UTF-8`）。
/// 指针归库所有，**下次调用即失效**，调用方需立刻复制。
#[no_mangle]
pub unsafe extern "C" fn legava_detect_encoding(ptr: *const u8, len: usize) -> *const c_char {
    let label = if ptr.is_null() || len == 0 {
        "UTF-8".to_string()
    } else {
        let bytes = std::slice::from_raw_parts(ptr, len);
        let mut detector = chardetng::EncodingDetector::new();
        detector.feed(bytes, true);
        // tld=None：不按顶级域猜（书源站点国别五花八门，猜反而更差）
        // allow_utf8=true：合法 UTF-8 优先判 UTF-8
        detector.guess(None, true).name().to_string()
    };

    DETECTED.with(|slot| {
        if let Ok(c) = CString::new(label) {
            *slot.borrow_mut() = c;
        }
        slot.borrow().as_ptr()
    })
}

/// 把字节流从 `label` 编码解码成 UTF-8。
///
/// - `ptr` / `len`：原始字节
/// - `label`：编码名（WHATWG label，大小写不敏感；空则按 UTF-8）
/// - `out_ptr` / `out_len`：输出 UTF-8 字节，用完必须 [`crate::legava_bytes_free`]
///
/// 返回 0 成功，负数失败。BOM 会被 encoding_rs 自动识别并去掉。
#[no_mangle]
pub unsafe extern "C" fn legava_decode_bytes(
    ptr: *const u8,
    len: usize,
    label: *const c_char,
    out_ptr: *mut *mut u8,
    out_len: *mut usize,
) -> i32 {
    if out_ptr.is_null() || out_len.is_null() {
        return ERR_NULL_PTR;
    }
    *out_ptr = std::ptr::null_mut();
    *out_len = 0;
    if ptr.is_null() {
        return ERR_NULL_PTR;
    }

    let label = if label.is_null() {
        "UTF-8"
    } else {
        match CStr::from_ptr(label).to_str() {
            Ok(s) if !s.trim().is_empty() => s,
            Ok(_) => "UTF-8",
            Err(_) => return ERR_BAD_OPTIONS,
        }
    };

    let encoding = match encoding_for(label) {
        Some(e) => e,
        // 认不出的编码名：按 UTF-8 处理（与上游 Charset.forName 失败时的
        // 兜底一致，至少不会整篇乱码）
        None => encoding_rs::UTF_8,
    };

    let bytes = std::slice::from_raw_parts(ptr, len);
    let (cow, _actual, _had_errors) = encoding.decode(bytes);
    write_out(out_ptr, out_len, cow.into_owned().into_bytes());
    OK
}

/// 把 UTF-8 文本编码成 `label` 指定的编码（书源请求参数需要按站点编码）。
///
/// 返回 0 成功，负数失败。目标编码表示不了的字符会被替换成 HTML 数字实体
/// （encoding_rs 的行为，与浏览器一致）。
#[no_mangle]
pub unsafe extern "C" fn legava_encode_bytes(
    ptr: *const u8,
    len: usize,
    label: *const c_char,
    out_ptr: *mut *mut u8,
    out_len: *mut usize,
) -> i32 {
    if out_ptr.is_null() || out_len.is_null() {
        return ERR_NULL_PTR;
    }
    *out_ptr = std::ptr::null_mut();
    *out_len = 0;
    if ptr.is_null() {
        return ERR_NULL_PTR;
    }

    let label = if label.is_null() {
        "UTF-8"
    } else {
        match CStr::from_ptr(label).to_str() {
            Ok(s) if !s.trim().is_empty() => s,
            Ok(_) => "UTF-8",
            Err(_) => return ERR_BAD_OPTIONS,
        }
    };

    let encoding = match encoding_for(label) {
        Some(e) => e,
        None => encoding_rs::UTF_8,
    };

    let text = match std::str::from_utf8(std::slice::from_raw_parts(ptr, len)) {
        Ok(s) => s,
        Err(_) => return ERR_BAD_OPTIONS,
    };

    let (cow, _actual, _had_errors) = encoding.encode(text);
    write_out(out_ptr, out_len, cow.into_owned());
    OK
}

/// 该 label 是否有对应的编码实现（1 = 有，0 = 无）。
///
/// Dart 侧用它判断「这个编码 Rust 认不认」，认不出时回落到自带码表。
#[no_mangle]
pub unsafe extern "C" fn legava_encoding_supported(label: *const c_char) -> i32 {
    if label.is_null() {
        return 0;
    }
    match CStr::from_ptr(label).to_str() {
        Ok(s) if encoding_for(s).is_some() => 1,
        _ => 0,
    }
}
