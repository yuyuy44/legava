// 批量向 assets/i18n/*.json 追加「标题字体/字重/行距」所需的 i18n 键
// 用法: node tools/i18n_add_title_typography_keys.cjs
// 与 i18n_add_read_aloud_keys.cjs 相同：文本行插入，保持原有键序与换行，diff 最小。
const fs = require('fs');
const path = require('path');

const i18nDir = path.join(__dirname, '..', 'assets', 'i18n');

const translations = {
  zh: {
    follow_text_font: '跟随正文字体',
    title_font: '标题字体',
    title_font_weight: '标题字重',
    title_font_weight_follow: '跟随文字',
    title_line_spacing: '标题行距',
  },
  en: {
    follow_text_font: 'Follow text font',
    title_font: 'Title font',
    title_font_weight: 'Title font weight',
    title_font_weight_follow: 'Follow text',
    title_line_spacing: 'Title line spacing',
  },
};

for (const locale of ['es', 'ja', 'pt', 'vi', 'zh_HK', 'zh_TW']) {
  translations[locale] = translations.en;
}
const zhTW = {
  follow_text_font: '跟隨正文字體',
  title_font: '標題字體',
  title_font_weight: '標題字重',
  title_font_weight_follow: '跟隨文字',
  title_line_spacing: '標題行距',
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
