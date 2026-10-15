// 批量向 assets/i18n/*.json 追加「鼠标滚轮速度」所需的 i18n 键
// 用法: node tools/i18n_add_mouse_wheel_speed_keys.cjs
const fs = require('fs');
const path = require('path');

const i18nDir = path.join(__dirname, '..', 'assets', 'i18n');

const translations = {
  zh: {
    mouse_wheel_scroll_speed: '滚轮滚动速度',
    mouse_wheel_scroll_speed_summary: '滚动阅读模式下，滚轮每次滚动的距离',
  },
  en: {
    mouse_wheel_scroll_speed: 'Wheel scroll speed',
    mouse_wheel_scroll_speed_summary:
      'Distance scrolled per wheel notch in scroll reading mode',
  },
};

for (const locale of ['es', 'ja', 'pt', 'vi', 'zh_HK', 'zh_TW']) {
  translations[locale] = translations.en;
}
const zhTW = {
  mouse_wheel_scroll_speed: '滾輪滾動速度',
  mouse_wheel_scroll_speed_summary: '滾動閱讀模式下，滾輪每次滾動的距離',
};
translations.zh_HK = zhTW;
translations.zh_TW = zhTW;

const keyLineRe = /^ {2}"([^"]+)":/;

for (const file of fs.readdirSync(i18nDir).filter((f) => f.endsWith('.json'))) {
  const locale = file.replace(/\.json$/, '');
  const dict = translations[locale];
  if (!dict) continue;

  const filePath = path.join(i18nDir, file);
  const raw = fs.readFileSync(filePath, 'utf8');
  const lines = raw.split('\n');
  const existingKeys = new Set();
  for (const line of lines) {
    const m = keyLineRe.exec(line);
    if (m) existingKeys.add(m[1]);
  }

  const pending = Object.entries(dict).filter(([k]) => !existingKeys.has(k));
  if (pending.length === 0) {
    console.log(`${file}: 无需补齐`);
    continue;
  }

  const insertLine = (key, value) => {
    let anchorIdx = -1;
    for (let i = 0; i < lines.length; i++) {
      const m = keyLineRe.exec(lines[i]);
      if (m && m[1] > key) {
        anchorIdx = i;
        break;
      }
    }
    const entry = '  ' + JSON.stringify(key) + ': ' + JSON.stringify(value) + ',';
    if (anchorIdx >= 0) {
      lines.splice(anchorIdx, 0, entry);
      return;
    }
    let closeIdx = -1;
    for (let i = lines.length - 1; i >= 0; i--) {
      if (lines[i].trim() === '}') {
        closeIdx = i;
        break;
      }
    }
    if (closeIdx < 0) throw new Error(`${file}: 找不到结尾 }`);
    const last = lines[closeIdx - 1];
    if (last !== undefined && !last.trimEnd().endsWith(',')) {
      lines[closeIdx - 1] = last.trimEnd() + ',';
    }
    lines.splice(closeIdx, 0, entry);
  };

  for (const [key, value] of pending) insertLine(key, value);
  fs.writeFileSync(filePath, lines.join('\n'), 'utf8');
  console.log(`${file}: 补齐 ${pending.length} 键`);
}
console.log('done');
