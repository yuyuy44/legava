/// JS 引擎全局能力补齐脚本
///
/// 本项目使用 QuickJS-ng，与书源实际运行环境（Android 上的 Rhino /
/// 新版 QuickJS）相比缺少少量全局对象。缺失时书源脚本会直接抛
/// `xxx is not defined` 而中断，故在此补齐。
///
/// 实测缺失项仅 `Intl` 与 `structuredClone`
///（BigInt/Proxy/Promise/Map/Set/WeakMap/Reflect 等均可用）。
library;

/// 全局能力补齐脚本（幂等，可重复求值）
const String kJsPolyfillSource = r'''
(function () {
  // ---------- structuredClone ----------
  if (typeof structuredClone !== 'function') {
    var _clone = function (v, seen) {
      if (v === null || typeof v !== 'object') return v;
      if (seen.has(v)) return seen.get(v);
      var out, i;
      if (v instanceof Date) return new Date(v.getTime());
      if (v instanceof RegExp) return new RegExp(v.source, v.flags);
      if (Array.isArray(v)) {
        out = [];
        seen.set(v, out);
        for (i = 0; i < v.length; i++) out[i] = _clone(v[i], seen);
        return out;
      }
      if (typeof Map === 'function' && v instanceof Map) {
        out = new Map();
        seen.set(v, out);
        v.forEach(function (val, key) {
          out.set(_clone(key, seen), _clone(val, seen));
        });
        return out;
      }
      if (typeof Set === 'function' && v instanceof Set) {
        out = new Set();
        seen.set(v, out);
        v.forEach(function (val) { out.add(_clone(val, seen)); });
        return out;
      }
      if (typeof ArrayBuffer === 'function' && v instanceof ArrayBuffer) {
        return v.slice(0);
      }
      out = {};
      seen.set(v, out);
      for (i in v) {
        if (Object.prototype.hasOwnProperty.call(v, i)) {
          out[i] = _clone(v[i], seen);
        }
      }
      return out;
    };
    globalThis.structuredClone = function (v) {
      return _clone(v, new WeakMap());
    };
  }

  // ---------- Intl ----------
  // 仅实现书源最常用的 DateTimeFormat / NumberFormat 子集：
  // 完整的国际化数据（时区名、本地化月份名等）无法在此补齐。
  if (typeof Intl === 'undefined') {
    var _pad = function (n, w) {
      var s = String(n);
      while (s.length < w) s = '0' + s;
      return s;
    };

    var DateTimeFormat = function (locale, options) {
      this.locale = locale || 'en-US';
      this._opts = options || {};
    };
    DateTimeFormat.prototype._parts = function (date) {
      var d = (date instanceof Date) ? date : new Date(date);
      var o = this._opts;
      var y = d.getFullYear();
      var mo = _pad(d.getMonth() + 1, 2);
      var da = _pad(d.getDate(), 2);
      var h = _pad(d.getHours(), 2);
      var mi = _pad(d.getMinutes(), 2);
      var se = _pad(d.getSeconds(), 2);
      var hasDate = !!(o.dateStyle || o.year || o.month || o.day);
      var hasTime = !!(o.timeStyle || o.hour || o.minute || o.second);
      if (hasDate && hasTime) return y + '-' + mo + '-' + da + ' ' + h + ':' + mi + ':' + se;
      if (hasTime) return h + ':' + mi + ':' + se;
      return y + '-' + mo + '-' + da;
    };
    DateTimeFormat.prototype.format = function (date) {
      return this._parts(date);
    };
    DateTimeFormat.prototype.formatToParts = function (date) {
      return [{ type: 'literal', value: this._parts(date) }];
    };
    DateTimeFormat.prototype.resolvedOptions = function () {
      return { locale: this.locale };
    };

    var NumberFormat = function (locale, options) {
      this.locale = locale || 'en-US';
      this._opts = options || {};
    };
    NumberFormat.prototype.format = function (n) {
      var o = this._opts;
      var min = o.minimumFractionDigits || 0;
      var max = (o.maximumFractionDigits == null)
          ? Math.max(min, 3)
          : o.maximumFractionDigits;
      var s = Number(n).toFixed(max);
      if (o.useGrouping !== false) {
        var parts = s.split('.');
        parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ',');
        s = parts.join('.');
      }
      return s;
    };
    NumberFormat.prototype.formatToParts = function (n) {
      return [{ type: 'literal', value: this.format(n) }];
    };
    NumberFormat.prototype.resolvedOptions = function () {
      return { locale: this.locale };
    };

    globalThis.Intl = {
      DateTimeFormat: DateTimeFormat,
      NumberFormat: NumberFormat
    };
  }
})();
''';
