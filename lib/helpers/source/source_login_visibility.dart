/// 对齐上游 `!source.loginUrl.isNullOrBlank()`：纯空白也算没配置登录。
bool hasLoginConfig(String? loginUrl) =>
    loginUrl != null && loginUrl.trim().isNotEmpty;
