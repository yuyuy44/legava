/// 应用识别的内部 URL scheme。
///
/// `legado://` / `yuedu://` 是生态兼容协议，不可删除；`legava://` 是本项目
/// 自有协议。所有判断必须三兄弟一起处理，统一在此收口。
library;

const Set<String> kInternalSchemes = {'legado', 'yuedu', 'legava'};

/// scheme 比较统一按小写处理，避免 `LEGADO://` 之类的输入漏判。
bool isInternalScheme(String? scheme) =>
    scheme != null && kInternalSchemes.contains(scheme.toLowerCase());
