/// RSS 分页状态机 - 对应原项目 RssPaginationState.kt
///
/// 解决两类竞态：
/// 1. 并发：refresh / loadMore 进行中时再发起请求会被拒绝（InProgress）
/// 2. 过期响应：每个请求带 requestId，响应回来时若已被后续请求取代则整体丢弃
library;

/// 失败时的重试目标
enum RssRetryTarget { refresh, nextPage }

/// 刷新动作
sealed class RssRefreshAction {}

/// 已有请求在进行中，本次应被忽略
class RssRefreshInProgress extends RssRefreshAction {}

/// 可发起的刷新请求
class RssRefreshRequest extends RssRefreshAction {
  final int page;
  final int requestId;

  RssRefreshRequest(this.page, this.requestId);
}

/// 下一页动作
sealed class RssNextPageAction {}

/// 已有请求在进行中
class RssNextPageInProgress extends RssNextPageAction {}

/// 没有下一页了
class RssNextPageNoMore extends RssNextPageAction {
  final int resultId;

  RssNextPageNoMore(this.resultId);
}

/// 可发起的下一页请求
class RssNextPageRequest extends RssNextPageAction {
  final int page;
  final String url;
  final int requestId;

  RssNextPageRequest(this.page, this.url, this.requestId);
}

class RssPaginationState {
  int _requestSequence = 0;
  int? _activeRequestId;

  bool isLoading = false;
  int page = 1;
  String? nextPageUrl;
  RssRetryTarget? retryTarget;

  bool get hasNextPage => nextPageUrl != null && nextPageUrl!.isNotEmpty;

  RssRefreshAction startRefresh() {
    if (isLoading) return RssRefreshInProgress();
    isLoading = true;
    page = 1;
    nextPageUrl = null;
    return RssRefreshRequest(page, _startRequest());
  }

  bool completeRefresh(RssRefreshRequest request, String? nextUrl) {
    if (!isActive(request.requestId)) return false;
    nextPageUrl = _normalize(nextUrl);
    _finishRequest();
    return true;
  }

  RssNextPageAction startNextPage() {
    if (isLoading) return RssNextPageInProgress();
    final pageUrl = _normalize(nextPageUrl);
    if (pageUrl == null) return RssNextPageNoMore(_requestSequence);
    isLoading = true;
    return RssNextPageRequest(page + 1, pageUrl, _startRequest());
  }

  bool completeNextPage(RssNextPageRequest request, String? nextUrl) {
    if (!isActive(request.requestId)) return false;
    page = request.page;
    nextPageUrl = _normalize(nextUrl);
    _finishRequest();
    return true;
  }

  bool failRefresh(RssRefreshRequest request) {
    if (!isActive(request.requestId)) return false;
    _finishRequest(RssRetryTarget.refresh);
    return true;
  }

  bool failNextPage(RssNextPageRequest request) {
    if (!isActive(request.requestId)) return false;
    _finishRequest(RssRetryTarget.nextPage);
    return true;
  }

  /// 该 requestId 是否仍代表最新一次请求
  bool isActive(int requestId) => _activeRequestId == requestId;

  bool isLatestResult(int resultId) => _requestSequence == resultId;

  int _startRequest() {
    _requestSequence += 1;
    _activeRequestId = _requestSequence;
    return _requestSequence;
  }

  void _finishRequest([RssRetryTarget? target]) {
    _activeRequestId = null;
    isLoading = false;
    retryTarget = target;
  }

  static String? _normalize(String? url) =>
      (url == null || url.isEmpty) ? null : url;
}
