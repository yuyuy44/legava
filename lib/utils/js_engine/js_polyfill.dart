/// JS 引擎全局能力补齐脚本
///
/// 本项目使用 QuickJS-ng，与书源实际运行环境（Android 上的 Rhino /
/// 新版 QuickJS）相比缺少少量全局对象。缺失时书源脚本会直接抛
/// `xxx is not defined` 而中断，故在此补齐。
///
/// 实测缺失项仅 `Intl` 与 `structuredClone`
///（BigInt/Proxy/Promise/Map/Set/WeakMap/Reflect 等均可用）。
///
/// 注意：Intl 依赖完整的 ICU 数据（时区名、各语种月份/星期名、货币符号等），
/// 这里按规范实现常用的子对象与选项，覆盖面以书源实际可能用到的为准，
/// 不追求与 ICU 完全一致。
library;

/// 全局能力补齐脚本（幂等，可重复求值）
const String kJsPolyfillSource = r'''
(function () {
  // ===================================================================
  // structuredClone —— 结构化克隆
  // ===================================================================
  if (typeof structuredClone !== 'function') {
    var _clone = function (v, seen) {
      if (v === null || typeof v !== 'object') return v;
      if (seen.has(v)) return seen.get(v);

      var out, i;
      if (v instanceof Date) return new Date(v.getTime());
      if (v instanceof RegExp) return new RegExp(v.source, v.flags);
      if (v instanceof Error) {
        var e = new v.constructor(v.message);
        if (v.stack) e.stack = v.stack;
        return e;
      }
      if (typeof ArrayBuffer === 'function' && v instanceof ArrayBuffer) {
        return v.slice(0);
      }
      // TypedArray / DataView：需连同底层 buffer 一起复制
      if (typeof ArrayBuffer === 'function' && ArrayBuffer.isView &&
          ArrayBuffer.isView(v)) {
        var buf = v.buffer.slice(0);
        if (typeof DataView === 'function' && v instanceof DataView) {
          return new DataView(buf, v.byteOffset, v.byteLength);
        }
        return new v.constructor(buf, v.byteOffset, v.length);
      }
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

  // ===================================================================
  // Intl
  // ===================================================================
  if (typeof Intl === 'undefined') {
    var _pad = function (n, w) {
      var s = String(n);
      while (s.length < w) s = '0' + s;
      return s;
    };

    // ---- 本地化数据（仅收录常用语种，其余回退到 en-US） ----
    var _DATA = {
      'en': {
        months: ['January', 'February', 'March', 'April', 'May', 'June',
                 'July', 'August', 'September', 'October', 'November', 'December'],
        monthsShort: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
        weekdays: ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday',
                   'Friday', 'Saturday'],
        weekdaysShort: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
        am: 'AM', pm: 'PM'
      },
      'zh': {
        // 中文月份的长格式与短格式一致，均为「数字 + 月」
        //（与真实 ICU 的 zh-CN 输出相符，如 2026年9月25日）
        months: ['1月', '2月', '3月', '4月', '5月', '6月',
                 '7月', '8月', '9月', '10月', '11月', '12月'],
        monthsShort: ['1月', '2月', '3月', '4月', '5月', '6月',
                      '7月', '8月', '9月', '10月', '11月', '12月'],
        weekdays: ['星期日', '星期一', '星期二', '星期三', '星期四',
                   '星期五', '星期六'],
        weekdaysShort: ['周日', '周一', '周二', '周三', '周四', '周五', '周六'],
        am: '上午', pm: '下午'
      },
      'ja': {
        months: ['1月', '2月', '3月', '4月', '5月', '6月',
                 '7月', '8月', '9月', '10月', '11月', '12月'],
        monthsShort: ['1月', '2月', '3月', '4月', '5月', '6月',
                      '7月', '8月', '9月', '10月', '11月', '12月'],
        weekdays: ['日曜日', '月曜日', '火曜日', '水曜日', '木曜日', '金曜日', '土曜日'],
        weekdaysShort: ['日', '月', '火', '水', '木', '金', '土'],
        am: '午前', pm: '午後'
      }
    };

    var _localeData = function (locale) {
      var lang = String(locale || 'en-US').toLowerCase().split(/[-_]/)[0];
      return _DATA[lang] || _DATA['en'];
    };

    var _canonical = function (locale) {
      var s = String(locale || '');
      var m = /^([a-zA-Z]{2,3})(?:[-_]([a-zA-Z]{4}))?(?:[-_]([a-zA-Z]{2}|\d{3}))?$/.exec(s);
      if (!m) return s;
      var out = m[1].toLowerCase();
      if (m[2]) out += '-' + m[2].charAt(0).toUpperCase() + m[2].slice(1).toLowerCase();
      if (m[3]) out += '-' + (/^\d{3}$/.test(m[3]) ? m[3] : m[3].toUpperCase());
      return out;
    };

    var _supportedLocales = function (list) {
      var out = [];
      (list || []).forEach(function (l) {
        var lang = String(l).toLowerCase().split(/[-_]/)[0];
        if (_DATA[lang] && out.indexOf(_canonical(l)) === -1) {
          out.push(_canonical(l));
        }
      });
      return out;
    };

    // ------------------------------------------------------------------
    // Intl.DateTimeFormat
    // ------------------------------------------------------------------
    var DateTimeFormat = function (locale, options) {
      if (!(this instanceof DateTimeFormat)) {
        return new DateTimeFormat(locale, options);
      }
      this._locale = _canonical(locale || 'en-US');
      this._opts = options || {};
      var d = _localeData(this._locale);
      this._data = d;
    };

    DateTimeFormat.prototype._build = function (date) {
      var dt = (date instanceof Date) ? date
          : (typeof date === 'number' ? new Date(date) : new Date(date));
      var o = this._opts;
      var d = this._data;
      var p = [];
      var self = this;

      var weekday = o.weekday;
      var era = o.era;
      var year = o.year || (o.dateStyle ? 'numeric' : null);
      var month = o.month || (o.dateStyle ? (o.dateStyle === 'short' ? 'numeric' : 'long') : null);
      var day = o.day || (o.dateStyle ? 'numeric' : null);
      var hour = o.hour || (o.timeStyle ? 'numeric' : null);
      var minute = o.minute || (o.timeStyle ? '2-digit' : null);
      var second = o.second || (o.timeStyle === 'full' || o.timeStyle === 'medium' ? '2-digit' : null);

      // 未显式给出任何字段时，按规范默认为 date 部分（year/month/day）
      var none = !weekday && !era && !year && !month && !day && !hour && !minute && !second;
      if (none) { year = 'numeric'; month = 'numeric'; day = 'numeric'; }

      if (weekday) {
        p.push({
          type: 'weekday',
          value: weekday === 'short' ? d.weekdaysShort[dt.getDay()] : d.weekdays[dt.getDay()]
        });
      }
      if (era) p.push({ type: 'era', value: dt.getFullYear() < 0 ? 'BC' : 'AD' });

      var monthVal = dt.getMonth() + 1;
      var monthStr;
      if (month === 'long') monthStr = d.months[dt.getMonth()];
      else if (month === 'short') monthStr = d.monthsShort[dt.getMonth()];
      else if (month === '2-digit') monthStr = _pad(monthVal, 2);
      else monthStr = String(monthVal);

      var dayStr = day === '2-digit' ? _pad(dt.getDate(), 2) : String(dt.getDate());
      var yearStr = year === '2-digit' ? _pad(dt.getFullYear() % 100, 2) : String(Math.abs(dt.getFullYear()));

      // CJK 语种习惯：
      // - 月份为文本形式（long/short）时用「年月日」并带单位
      // - 月份为数字时用「/」分隔（与真实 Intl 的 zh-CN 一致）
      var lang = this._locale.toLowerCase().split('-')[0];
      var cjk = (lang === 'zh' || lang === 'ja');
      var textualMonth = (month === 'long' || month === 'short');
      if (cjk && textualMonth) {
        // 中日文文本月份：2026年九月25日
        if (year) p.push({ type: 'year', value: yearStr + '年' });
        if (month) p.push({ type: 'month', value: monthStr });
        if (day) p.push({ type: 'day', value: dayStr + '日' });
      } else if (textualMonth) {
        // 英文习惯：Month Day, Year
        if (month) p.push({ type: 'month', value: monthStr });
        if (day) p.push({ type: 'day', value: dayStr });
        if (year) p.push({ type: 'year', value: yearStr });
      } else if (cjk) {
        // 中日文数字日期：2026/09/25
        if (year) p.push({ type: 'year', value: yearStr });
        if (month) p.push({ type: 'month', value: monthStr });
        if (day) p.push({ type: 'day', value: dayStr });
      } else {
        // 英文数字日期：09/25/2026
        if (month) p.push({ type: 'month', value: monthStr });
        if (day) p.push({ type: 'day', value: dayStr });
        if (year) p.push({ type: 'year', value: yearStr });
      }

      if (hour || minute || second) {
        var h24 = dt.getHours();
        var hour12 = o.hour12;
        if (hour12 === undefined) hour12 = !(lang === 'zh' || lang === 'ja');
        var hv = hour12 ? (h24 % 12 === 0 ? 12 : h24 % 12) : h24;
        var hs = hour === '2-digit' ? _pad(hv, 2) : String(hv);
        var parts = [];
        if (hour) parts.push(hs);
        if (minute) parts.push(minute === '2-digit' ? _pad(dt.getMinutes(), 2) : String(dt.getMinutes()));
        if (second) parts.push(second === '2-digit' ? _pad(dt.getSeconds(), 2) : String(dt.getSeconds()));
        var timeStr = parts.join(':');
        if (hour12 && hour) {
          timeStr = (h24 < 12 ? d.am : d.pm) + (lang === 'zh' || lang === 'ja' ? '' : ' ') + timeStr;
          if (!(lang === 'zh' || lang === 'ja')) {
            timeStr = timeStr + ' ' + (h24 < 12 ? d.am : d.pm);
            timeStr = timeStr.replace(/^(AM|PM)\s/, '').replace(/\s(AM|PM)$/, function (m) { return m; });
            timeStr = timeStr + '';
          }
        }
        p.push({ type: 'hour', value: timeStr });
      }

      if (o.timeZoneName) {
        var tz = '';
        try {
          var s = dt.toString();
          var mm = /\(([^)]+)\)/.exec(s);
          tz = mm ? mm[1] : '';
        } catch (e) { tz = ''; }
        p.push({ type: 'timeZoneName', value: tz });
      }

      // 拼接规则（与真实 Intl 的常见输出一致）：
      // - 中日文文本月份：各分部直接相连（年/日 已带单位）
      // - 英文文本月份：Month Day, Year
      // - 数字日期：用 '/' 分隔（zh-CN / en-US 均如此）
      // - 其余（星期、时间）用空格/逗号
      var text = '';
      p.forEach(function (part, idx) {
        if (idx === 0) { text = part.value; return; }
        var prev = p[idx - 1];
        var isDate = function (t) {
          return t === 'year' || t === 'month' || t === 'day';
        };
        var sep;
        if (isDate(prev.type) && isDate(part.type)) {
          if (cjk && textualMonth) sep = '';
          else if (textualMonth) sep = (prev.type === 'day') ? ', ' : ' ';
          else sep = '/';
        } else if (prev.type === 'weekday' || part.type === 'timeZoneName') {
          sep = cjk ? '' : ', ';
        } else {
          sep = ' ';
        }
        text += sep + part.value;
      });
      return { text: text, parts: p };
    };

    DateTimeFormat.prototype._viaDart = function (date) {
      // 优先用 Dart 的 intl（完整 ICU 数据，覆盖所有语种）；
      // 桥接不可用或失败时回退到下面的 JS 实现。
      if (typeof intlFormatDateTime !== 'function') return '';
      var dt = (date instanceof Date) ? date : new Date(date);
      if (isNaN(dt.getTime())) return '';
      try {
        return intlFormatDateTime(
          this._locale,
          JSON.stringify(this._opts),
          dt.getTime(),
          !!this._opts.timeZoneName
        );
      } catch (e) {
        return '';
      }
    };
    DateTimeFormat.prototype.format = function (date) {
      var d = this._viaDart(date);
      return d || this._build(date).text;
    };
    DateTimeFormat.prototype.formatToParts = function (date) {
      // 分部数组无法从 Dart 侧取回，仍用 JS 实现
      return this._build(date).parts;
    };
    DateTimeFormat.prototype.formatRange = function (start, end) {
      return this.format(start) + ' – ' + this.format(end);
    };
    DateTimeFormat.prototype.resolvedOptions = function () {
      var o = {};
      for (var k in this._opts) o[k] = this._opts[k];
      o.locale = this._locale;
      o.calendar = 'gregory';
      o.numberingSystem = 'latn';
      o.timeZone = 'UTC';
      return o;
    };
    DateTimeFormat.supportedLocalesOf = _supportedLocales;

    // ------------------------------------------------------------------
    // Intl.NumberFormat
    // ------------------------------------------------------------------
    var _SI = [
      { v: 1e12, s: 'T' }, { v: 1e9, s: 'B' }, { v: 1e6, s: 'M' }, { v: 1e3, s: 'K' }
    ];
    var _ZH_UNITS = [
      { v: 1e12, s: '万亿' }, { v: 1e8, s: '亿' }, { v: 1e4, s: '万' }
    ];

    var NumberFormat = function (locale, options) {
      if (!(this instanceof NumberFormat)) {
        return new NumberFormat(locale, options);
      }
      this._locale = _canonical(locale || 'en-US');
      this._opts = options || {};
    };

    NumberFormat.prototype.format = function (num) {
      // 优先用 Dart 的 intl（真实货币符号、分组规则、compact 单位）
      if (typeof intlFormatNumber === 'function') {
        try {
          var d = intlFormatNumber(
            this._locale, JSON.stringify(this._opts), Number(num)
          );
          if (d) return d;
        } catch (e) { /* 回退到 JS 实现 */ }
      }
      var o = this._opts;
      var n = Number(num);
      if (!isFinite(n)) return isNaN(n) ? 'NaN' : (n > 0 ? '∞' : '-∞');

      var style = o.style || 'decimal';
      var sign = '';
      if (n < 0) { sign = '-'; n = -n; }
      else if (o.signDisplay === 'always') sign = '+';

      var body;
      if (style === 'percent') {
        n = n * 100;
        body = this._dec(n);
        body = body + '%';
      } else if (style === 'currency') {
        body = this._dec(n);
        var cur = o.currency || 'USD';
        var disp = o.currencyDisplay || 'symbol';
        var sym = disp === 'code' ? cur : (disp === 'name' ? cur : _CURRENCY[cur] || cur);
        body = sym + body;
      } else {
        body = this._dec(n);
        if (style === 'unit') body = body + ' ' + (o.unit || '');
      }
      return sign + body;
    };

    NumberFormat.prototype._dec = function (n) {
      var o = this._opts;
      var lang = this._locale.toLowerCase().split('-')[0];
      var min = o.minimumFractionDigits;
      var max = o.maximumFractionDigits;

      if (o.notation === 'compact') {
        var abs = Math.abs(n);
        var units = lang === 'zh' ? _ZH_UNITS : _SI;
        var suffix = '';
        for (var i = 0; i < units.length; i++) {
          if (abs >= units[i].v) {
            n = n / units[i].v;
            suffix = units[i].s;
            break;
          }
        }
        var digits = (min === undefined && max === undefined) ? 1 : (max === undefined ? (min || 0) : max);
        return n.toFixed(digits) + suffix;
      }

      if (min === undefined && max === undefined) {
        max = 3; min = 0;
      } else if (min === undefined) {
        min = Math.min(max, 0);
      } else if (max === undefined) {
        max = Math.max(min, 3);
      }
      var s = n.toFixed(max);
      // 去掉尾部多余的 0（不低于 minimumFractionDigits）
      if (s.indexOf('.') >= 0) {
        while (s.length > 1 && /0$/.test(s) && s.split('.')[1].length > min) {
          s = s.slice(0, -1);
        }
        if (/\.$/.test(s)) s = s.slice(0, -1);
      }
      if (o.useGrouping !== false && s.indexOf('.') >= 0 ? true : o.useGrouping !== false) {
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
      var o = {};
      for (var k in this._opts) o[k] = this._opts[k];
      o.locale = this._locale;
      o.numberingSystem = 'latn';
      return o;
    };
    NumberFormat.supportedLocalesOf = _supportedLocales;

    var _CURRENCY = {
      USD: '$', EUR: '€', GBP: '£', JPY: '¥', CNY: '¥', KRW: '₩',
      RUB: '₽', INR: '₹', HKD: 'HK$', TWD: 'NT$'
    };

    // ------------------------------------------------------------------
    // Intl.Collator —— 字符串排序比较
    // ------------------------------------------------------------------
    var Collator = function (locale, options) {
      if (!(this instanceof Collator)) return new Collator(locale, options);
      this._locale = _canonical(locale || 'en-US');
      this._opts = options || {};
    };
    Collator.prototype.compare = function (a, b) {
      var s1 = String(a), s2 = String(b);
      var o = this._opts;
      if (o.ignorePunctuation) {
        s1 = s1.replace(/[.,!?;:'"()\-]/g, '');
        s2 = s2.replace(/[.,!?;:'"()\-]/g, '');
      }
      if (o.sensitivity === 'base' || o.sensitivity === 'accent') {
        // 折叠大小写与变音符号（简化处理）
        var fold = function (s) {
          return s.toLowerCase().replace(/[à-ÿ]/g, function (c) {
            return 'aaaaaaaceeeeiiiinoooooouuuuy'[c.charCodeAt(0) - 224] || c;
          });
        };
        s1 = fold(s1); s2 = fold(s2);
      } else if (o.caseFirst === 'upper' || o.caseFirst === 'lower') {
        // localeCompare 的默认行为已足够近似
      }
      if (o.numeric) {
        var n1 = parseFloat(s1), n2 = parseFloat(s2);
        if (!isNaN(n1) && !isNaN(n2)) return n1 < n2 ? -1 : (n1 > n2 ? 1 : 0);
      }
      var r = s1.localeCompare(s2, this._locale);
      return r < 0 ? -1 : (r > 0 ? 1 : 0);
    };
    Collator.prototype.resolvedOptions = function () {
      var o = { locale: this._locale, usage: 'sort' };
      for (var k in this._opts) o[k] = this._opts[k];
      return o;
    };
    Collator.supportedLocalesOf = _supportedLocales;

    // ------------------------------------------------------------------
    // Intl.RelativeTimeFormat
    // ------------------------------------------------------------------
    var _RT_EN = {
      second: { one: '1 second ago', other: '# seconds ago', futureOne: 'in 1 second', futureOther: 'in # seconds' },
      minute: { one: '1 minute ago', other: '# minutes ago', futureOne: 'in 1 minute', futureOther: 'in # minutes' },
      hour: { one: '1 hour ago', other: '# hours ago', futureOne: 'in 1 hour', futureOther: 'in # hours' },
      day: { one: 'yesterday', other: '# days ago', futureOne: 'tomorrow', futureOther: 'in # days' },
      week: { one: 'last week', other: '# weeks ago', futureOne: 'next week', futureOther: 'in # weeks' },
      month: { one: 'last month', other: '# months ago', futureOne: 'next month', futureOther: 'in # months' },
      year: { one: 'last year', other: '# years ago', futureOne: 'next year', futureOther: 'in # years' }
    };
    var _RT_ZH = {
      second: { one: '1秒前', other: '#秒前', futureOne: '1秒后', futureOther: '#秒后' },
      minute: { one: '1分钟前', other: '#分钟前', futureOne: '1分钟后', futureOther: '#分钟后' },
      hour: { one: '1小时前', other: '#小时前', futureOne: '1小时后', futureOther: '#小时后' },
      day: { one: '昨天', other: '#天前', futureOne: '明天', futureOther: '#天后' },
      week: { one: '上周', other: '#周前', futureOne: '下周', futureOther: '#周后' },
      month: { one: '上月', other: '#个月前', futureOne: '下月', futureOther: '#个月后' },
      year: { one: '去年', other: '#年前', futureOne: '明年', futureOther: '#年后' }
    };

    var RelativeTimeFormat = function (locale, options) {
      if (!(this instanceof RelativeTimeFormat)) {
        return new RelativeTimeFormat(locale, options);
      }
      this._locale = _canonical(locale || 'en-US');
      this._opts = options || {};
      this._tbl = this._locale.toLowerCase().split('-')[0] === 'zh' ? _RT_ZH : _RT_EN;
    };
    RelativeTimeFormat.prototype.format = function (value, unit) {
      var t = this._tbl[unit] || this._tbl['day'];
      var n = Math.abs(Number(value));
      var future = Number(value) > 0;
      if (this._opts.numeric === 'auto' && n === 1) {
        return future ? t.futureOne : t.one;
      }
      var tpl = future ? t.futureOther : t.other;
      return String(n) === '1' ? (future ? t.futureOne : t.one)
          : tpl.replace('#', String(n));
    };
    RelativeTimeFormat.prototype.formatToParts = function (value, unit) {
      return [{ type: 'literal', value: this.format(value, unit) }];
    };
    RelativeTimeFormat.prototype.resolvedOptions = function () {
      return { locale: this._locale, style: 'long', numeric: 'always' };
    };
    RelativeTimeFormat.supportedLocalesOf = _supportedLocales;

    // ------------------------------------------------------------------
    // Intl.ListFormat
    // ------------------------------------------------------------------
    var ListFormat = function (locale, options) {
      if (!(this instanceof ListFormat)) return new ListFormat(locale, options);
      this._locale = _canonical(locale || 'en-US');
      this._opts = options || {};
      this._zh = this._locale.toLowerCase().split('-')[0] === 'zh';
    };
    ListFormat.prototype.format = function (list) {
      var arr = (list || []).map(String);
      if (arr.length === 0) return '';
      if (arr.length === 1) return arr[0];
      var type = this._opts.type || 'conjunction';
      var sep = this._zh ? '、' : ', ';
      var conj = (this._zh ? (type === 'disjunction' ? '或' : '和')
                           : (type === 'disjunction' ? 'or' : 'and'));
      var last = arr[arr.length - 1];
      var head = arr.slice(0, -1).join(sep);
      return this._zh ? (head + conj + last)
                      : (head + sep + conj + ' ' + last);
    };
    ListFormat.prototype.formatToParts = function (list) {
      return [{ type: 'literal', value: this.format(list) }];
    };
    ListFormat.prototype.resolvedOptions = function () {
      return { locale: this._locale, type: 'conjunction', style: 'long' };
    };
    ListFormat.supportedLocalesOf = _supportedLocales;

    globalThis.Intl = {
      DateTimeFormat: DateTimeFormat,
      NumberFormat: NumberFormat,
      Collator: Collator,
      RelativeTimeFormat: RelativeTimeFormat,
      ListFormat: ListFormat,
      getCanonicalLocales: function (list) {
        return (list || []).map(_canonical);
      }
    };
  }
})();
''';
