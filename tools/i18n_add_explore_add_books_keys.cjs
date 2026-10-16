// 批量向 assets/i18n/*.json 追加「发现页批量加入书架」所需的 i18n 键
// 用法: node tools/i18n_add_explore_add_books_keys.cjs
const fs = require('fs');
const path = require('path');

const i18nDir = path.join(__dirname, '..', 'assets', 'i18n');

const translations = {
  zh: {
    add_loaded_books_to_bookshelf: '加入书架',
    add_loaded_books_to_bookshelf_message: '把已加载的 %d 本书加入书架？',
    no_loaded_books_to_add: '没有可加入书架的书籍',
    add_loaded_books_result: '已加入 %1$d 本，跳过 %2$d 本',
  },
  en: {
    add_loaded_books_to_bookshelf: 'Add to bookshelf',
    add_loaded_books_to_bookshelf_message: 'Add the %d loaded books to the bookshelf?',
    no_loaded_books_to_add: 'No loaded books to add',
    add_loaded_books_result: 'Added %1$d, skipped %2$d',
  },
};

for (const locale of ['es', 'ja', 'pt', 'vi', 'zh_HK', 'zh_TW']) {
  translations[locale] = translations.en;
}
const zhTW = {
  add_loaded_books_to_bookshelf: '加入書架',
  add_loaded_books_to_bookshelf_message: '把已載入的 %d 本書加入書架？',
  no_loaded_books_to_add: '沒有可加入書架的書籍',
  add_loaded_books_result: '已加入 %1$d 本，跳過 %2$d 本',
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
