//! 跨平台同步 HTTP（供 Flutter 通过 dart:ffi 调用）
//!
//! 书源规则大量依赖「同步 HTTP」语义（原项目 Rhino 用 runBlocking 实现），
//! 而 Dart 的 HTTP 栈是异步的。这里用 Rust 的 `ureq`（同步客户端 + rustls）
//! 提供一份三端通用的实现，避免为 Windows / iOS / Android 各写一套原生代码。
//!
//! 所有导出函数均为 C ABI，且不 unwind（panic = "abort"）。

use std::ffi::CStr;
use std::os::raw::c_char;
use std::slice;

// 返回码
const OK: i32 = 0;
const ERR_NULL_PTR: i32 = -1;
const ERR_INVALID_UTF8: i32 = -2;
const ERR_REQUEST: i32 = -3;
const ERR_READ_BODY: i32 = -4;
const ERR_EMPTY_URL: i32 = -5;

/// 同步发起一次 HTTP 请求
///
/// # 参数
/// - `url`：请求地址（UTF-8）
/// - `method`：GET / POST / PUT / DELETE / HEAD，为空则按 GET
/// - `headers`：请求头，格式 `Key: Value`，多个用 `\n` 分隔；可为空
/// - `body_ptr` / `body_len`：请求体字节；`body_ptr` 为空或 `body_len` 为 0 时无 body
/// - `out_status`：接收 HTTP 状态码
/// - `out_body` / `out_body_len`：接收响应体字节；用完后必须调用
///   [`legava_bytes_free`] 释放
/// - `out_headers` / `out_headers_len`：接收响应头（`Key: Value\n` 格式）；
///   同样需要 [`legava_bytes_free`] 释放
///
/// # 返回
/// 0 表示成功，负数为错误码。
#[no_mangle]
pub unsafe extern "C" fn legava_http_request(
    url: *const c_char,
    method: *const c_char,
    headers: *const c_char,
    body_ptr: *const u8,
    body_len: usize,
    out_status: *mut i32,
    out_body: *mut *mut u8,
    out_body_len: *mut usize,
    out_headers: *mut *mut u8,
    out_headers_len: *mut usize,
) -> i32 {
    if url.is_null()
        || out_status.is_null()
        || out_body.is_null()
        || out_body_len.is_null()
        || out_headers.is_null()
        || out_headers_len.is_null()
    {
        return ERR_NULL_PTR;
    }

    let url = match CStr::from_ptr(url).to_str() {
        Ok(s) if !s.is_empty() => s,
        Ok(_) => return ERR_EMPTY_URL,
        Err(_) => return ERR_INVALID_UTF8,
    };

    let method = if method.is_null() {
        "GET"
    } else {
        match CStr::from_ptr(method).to_str() {
            Ok(s) => s,
            Err(_) => return ERR_INVALID_UTF8,
        }
    };

    // 构造请求
    let mut req = match method.to_uppercase().as_str() {
        "POST" => ureq::post(url),
        "PUT" => ureq::put(url),
        "DELETE" => ureq::delete(url),
        "HEAD" => ureq::head(url),
        _ => ureq::get(url),
    };

    // 请求头：`Key: Value\nKey2: Value2`
    if !headers.is_null() {
        match CStr::from_ptr(headers).to_str() {
            Ok(raw) => {
                for line in raw.split('\n') {
                    if let Some(idx) = line.find(':') {
                        let key = line[..idx].trim();
                        let value = line[idx + 1..].trim();
                        if !key.is_empty() {
                            req = req.set(key, value);
                        }
                    }
                }
            }
            Err(_) => return ERR_INVALID_UTF8,
        }
    }

    // 请求体
    let body: Option<&[u8]> = if body_ptr.is_null() || body_len == 0 {
        None
    } else {
        Some(slice::from_raw_parts(body_ptr, body_len))
    };

    // 同步发送（阻塞直到响应返回）
    let resp = match body {
        Some(bytes) => req.send_bytes(bytes),
        None => req.call(),
    };

    match resp {
        Ok(response) => {
            let status = response.status() as i32;

            // 必须先读响应头：into_string() 会消耗 response
            let mut header_text = String::new();
            for name in response.headers_names() {
                if let Some(value) = response.header(&name) {
                    header_text.push_str(&name);
                    header_text.push_str(": ");
                    header_text.push_str(value);
                    header_text.push('\n');
                }
            }

            match response.into_string() {
                Ok(text) => {
                    // 响应体
                    let mut body_boxed = text.into_bytes().into_boxed_slice();
                    let body_len = body_boxed.len();
                    *out_body = Box::into_raw(body_boxed) as *mut u8;
                    *out_body_len = body_len;

                    // 响应头
                    let mut header_boxed = header_text.into_bytes().into_boxed_slice();
                    let header_len = header_boxed.len();
                    *out_headers = Box::into_raw(header_boxed) as *mut u8;
                    *out_headers_len = header_len;

                    *out_status = status;
                    OK
                }
                Err(_) => ERR_READ_BODY,
            }
        }
        Err(_) => ERR_REQUEST,
    }
}

/// 释放 [`legava_http_request`] 分配的响应体缓冲
#[no_mangle]
pub unsafe extern "C" fn legava_bytes_free(ptr: *mut u8, len: usize) {
    if ptr.is_null() {
        return;
    }
    let slice = slice::from_raw_parts_mut(ptr, len);
    let _ = Box::from_raw(slice as *mut [u8]);
}
