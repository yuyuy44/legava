// 批量向 assets/i18n/*.json 追加「自动备份设置」所需的 i18n 键
// 用法: node tools/i18n_add_auto_backup_keys.cjs
const fs = require('fs');
const path = require('path');

const i18nDir = path.join(__dirname, '..', 'assets', 'i18n');

const translations = {
  zh: {
    auto_backup_t: '自动备份',
    auto_backup_s: '每天首次打开应用时按间隔自动备份',
    auto_backup_interval_t: '自动备份间隔',
    auto_backup_interval_s: '多少天备份一次（至少 1 天）',
    auto_backup_webdav_t: '自动备份同时上传 WebDAV',
    auto_backup_webdav_s: '关闭则自动备份只写本地',
  },
  en: {
    auto_backup_t: 'Auto backup',
    auto_backup_s: 'Backs up automatically at the configured interval',
    auto_backup_interval_t: 'Backup interval',
    auto_backup_interval_s: 'Days between backups (at least 1)',
    auto_backup_webdav_t: 'Also upload to WebDAV',
    auto_backup_webdav_s: 'When off, auto backup writes local only',
  },
};

for (const locale of ['es', 'ja', 'pt', 'vi', 'zh_HK', 'zh_TW']) {
  translations[locale] = translations.en;
}
const zhTW = {
  auto_backup_t: '自動備份',
  auto_backup_s: '每天首次打開應用時按間隔自動備份',
  auto_backup_interval_t: '自動備份間隔',
  auto_backup_interval_s: '多少天備份一次（至少 1 天）',
  auto_backup_webdav_t: '自動備份同時上傳 WebDAV',
  auto_backup_webdav_s: '關閉則自動備份只寫本地',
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
