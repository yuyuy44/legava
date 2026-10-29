//! 简繁转换（OpenCC 词典与规则，由 hanconv 提供）
//!
//! 原本用 `flutter_open_chinese_convert`，但那个插件只声明了
//! Android / iOS / Web 三个平台——Windows 上调用直接
//! `MissingPluginException`，只能回落到项目自带的逐字对照表
//! （`ChineseUtils._simplifiedToTraditional`），精度明显更低：
//!
//! - 逐字表只做单字映射，`头发` → `頭發`（正确应为 `頭髮`）这类词组转换做不到；
//! - 而且同步路径与异步路径用的不是同一套实现，同一段文本换个入口结果不同。
//!
//! 改成 hanconv（OpenCC 的 `STPhrases` / `STCharacters` / `TSPhrases` /
//! `TSCharacters` 等词典）之后，三端同一份实现，同步异步也一致。

use std::os::raw::c_char;

use crate::{cstr, write_out, ERR_BAD_OPTIONS, ERR_NULL_PTR, OK};

/// 简繁转换。
///
/// - `kind`：`s2t` / `t2s` / `s2tw` / `tw2s` / `s2twp` / `tw2sp` /
///   `s2hk` / `hk2s` / `t2tw` / `tw2t` / `t2hk` / `hk2t` / `t2jp` / `jp2t`
/// - `out_ptr` / `out_len`：输出 UTF-8 字节，用完必须 [`crate::legava_bytes_free`]
///
/// 返回 0 成功，负数失败（未知 kind / 非 UTF-8 输入）。
#[no_mangle]
pub unsafe extern "C" fn legava_convert_chinese(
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

    let text = match std::str::from_utf8(std::slice::from_raw_parts(ptr, len)) {
        Ok(s) => s,
        Err(_) => return ERR_BAD_OPTIONS,
    };

    // 空串直接返回，省掉词典遍历
    if text.is_empty() {
        return OK;
    }

    let converted = match kind.as_str() {
        "s2t" => hanconv::s2t(text),
        "t2s" => hanconv::t2s(text),
        "s2tw" => hanconv::s2tw(text),
        "tw2s" => hanconv::tw2s(text),
        "s2twp" => hanconv::s2twp(text),
        "tw2sp" => hanconv::tw2sp(text),
        "s2hk" => hanconv::s2hk(text),
        "hk2s" => hanconv::hk2s(text),
        "t2tw" => hanconv::t2tw(text),
        "tw2t" => hanconv::tw2t(text),
        "t2hk" => hanconv::t2hk(text),
        "hk2t" => hanconv::hk2t(text),
        "t2jp" => hanconv::t2jp(text),
        "jp2t" => hanconv::jp2t(text),
        _ => {
            crate::set_last_error(&format!("不支持的转换类型: {kind}"));
            return ERR_BAD_OPTIONS;
        }
    };

    write_out(out_ptr, out_len, converted.into_bytes());
    OK
}
