/// JS fetch polyfill 源码
///
/// 背景：`quickjs_engine` 的 `enableFetch()` 内部会执行
/// `rootBundle.loadString('packages/flutter_js/assets/js/fetch.js')`，
/// 硬编码引用了已被移除的 flutter_js 包，启用即抛异常。
///
/// 但其 XHR 能力（`enableXhr()`）是本包自带且可用的，缺的只是这段
/// 基于 XMLHttpRequest 的 fetch 实现。故在此内联该 polyfill，
/// 由 JsEngineManager 在注册桥接后自行 evaluate，
/// 从而在移除 flutter_js 的前提下保留 fetch 能力（与切换前一致）。
///
/// 来源：flutter_js 0.8.7 `assets/js/fetch.js`（MIT），原样保留。
library;

const String fetchPolyfillJs = r'''
function fetch(url, options) {
	options = options || {};
	return new Promise( (resolve, reject) => {
		const request = new XMLHttpRequest();
		const keys = [];
		const all = [];
		const headers = {};

		const response = () => ({
			ok: (request.status/100|0) == 2,		// 200-299
			statusText: request.statusText,
			status: request.status,
			url: request.responseURL,
			text: () => Promise.resolve(request.responseText),
			json: () => {
				// TODO: review this handle because it may discard \n from json attributes
				try {
					// console.log('RESPONSE TEXT IN FETCH: ' + request.responseText);
					return Promise.resolve(JSON.parse(request.responseText));
				} catch (e) {
					// console.log('ERROR on fetch parsing JSON: ' + e.message);
					return Promise.resolve(request.responseText);
				}
			},
			blob: () => Promise.resolve(new Blob([request.response])),
			clone: response,
			headers: {
				keys: () => keys,
				entries: () => all,
				get: n => headers[n.toLowerCase()],
				has: n => n.toLowerCase() in headers
			}
		});

		request.open(options.method || 'get', url, true);

		request.onload = () => {
			request.getAllResponseHeaders().replace(/^(.*?):[^\S\n]*([\s\S]*?)$/gm, (m, key, value) => {
				keys.push(key = key.toLowerCase());
				all.push([key, value]);
				headers[key] = headers[key] ? `${headers[key]},${value}` : value;
			});
			resolve(response());
		};

		request.onerror = reject;

		request.withCredentials = options.credentials=='include';

		if (options.headers) {
			if (options.headers.constructor.name == 'Object') {
				for (const i in options.headers) {
					request.setRequestHeader(i, options.headers[i]);
				}
			} else { // if it is some Headers pollyfill, the way to iterate is through for of
				for (const header of options.headers) {
					request.setRequestHeader(header[0], header[1]);
				}
			}
		}

		request.send(options.body || null);
	});
}
''';
