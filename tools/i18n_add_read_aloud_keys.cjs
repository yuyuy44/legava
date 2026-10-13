// 批量向 assets/i18n/*.json 追加朗读增强所需的 i18n 键
// 用法: node tools/i18n_add_read_aloud_keys.cjs
// 说明: 采用「文本行插入」而非整体 JSON 重新序列化——i18n 文件为 CRLF 且历史上
// 有少量 LF 行，整体重写会产生整文件 diff。这里按字母序找到插入点，原样保留其余行。
const fs = require('fs');
const path = require('path');

const i18nDir = path.join(__dirname, '..', 'assets', 'i18n');

// 各语言翻译。上游 values-ja/es/pt/vi 未翻译这些字符串（回退英文），此处同样给英文。
const translations = {
  zh: {
    read_aloud_follow_manual_page: '手动翻页时跟随朗读',
    read_aloud_follow_manual_page_summary:
      '朗读期间手动翻页后，从新页面重新开始朗读；关闭时继续朗读原位置',
    read_aloud_start: '首次朗读起始设置',
    read_aloud_start_page: '页首开始朗读',
    read_aloud_start_sentence: '句首开始朗读',
    read_aloud_timer_chapter: '正在朗读（还剩 %d 章）',
    sleep_timer_by_chapter: '按章节',
    sleep_timer_by_time: '按分钟',
    sleep_timer_chapter_hint: '自定义章节数',
    sleep_timer_chapter_short: '%d章',
    sleep_timer_chapters: '%d 章',
    sleep_timer_custom: '自定义',
    sleep_timer_minute_hint: '自定义分钟',
    sleep_timer_minute_short: '%d分',
    sleep_timer_off: '关闭定时',
    sleep_timer_range_hint: '请输入 1 到 %d 之间的数值',
    sleep_timer_status_none: '未设置',
    sleep_timer_status_time: '%d 分钟后停止',
    sleep_timer_title: '停止设置',
  },
  en: {
    read_aloud_follow_manual_page: 'Follow manual page turns',
    read_aloud_follow_manual_page_summary:
      'Restart speaking from the newly displayed page after a manual page turn; when disabled, speaking continues from its original position',
    read_aloud_start: 'Start reading aloud at',
    read_aloud_start_page: 'Start of page',
    read_aloud_start_sentence: 'Start of sentence',
    read_aloud_timer_chapter: 'Speaking (%d chapters left)',
    sleep_timer_by_chapter: 'Chapters',
    sleep_timer_by_time: 'Minutes',
    sleep_timer_chapter_hint: 'Custom chapters',
    sleep_timer_chapter_short: '%d ch',
    sleep_timer_chapters: '%d chapters',
    sleep_timer_custom: 'Custom',
    sleep_timer_minute_hint: 'Custom minutes',
    sleep_timer_minute_short: '%dm',
    sleep_timer_off: 'Turn off',
    sleep_timer_range_hint: 'Enter a value from 1 to %d',
    sleep_timer_status_none: 'Not set',
    sleep_timer_status_time: 'Stop in %d min',
    sleep_timer_title: 'Sleep timer',
  },
};

// es/ja/pt/vi/zh_HK/zh_TW：优先沿用 en（上游这些语言同样未翻译新文案）
for (const locale of ['es', 'ja', 'pt', 'vi', 'zh_HK', 'zh_TW']) {
  translations[locale] = translations.en;
}
// 繁体（zh_HK / zh_TW）使用繁体措辞
const zhTW = {
  read_aloud_follow_manual_page: '手動翻頁時跟隨朗讀',
  read_aloud_follow_manual_page_summary:
    '朗讀期間手動翻頁後，從新頁面重新開始朗讀；關閉時繼續朗讀原位置',
  read_aloud_start: '首次朗讀起始設定',
  read_aloud_start_page: '頁首開始朗讀',
  read_aloud_start_sentence: '句首開始朗讀',
  read_aloud_timer_chapter: '正在朗讀（還剩 %d 章）',
  sleep_timer_by_chapter: '按章節',
  sleep_timer_by_time: '按分鐘',
  sleep_timer_chapter_hint: '自訂章節數',
  sleep_timer_chapter_short: '%d章',
  sleep_timer_chapters: '%d 章',
  sleep_timer_custom: '自訂',
  sleep_timer_minute_hint: '自訂分鐘',
  sleep_timer_minute_short: '%d分',
  sleep_timer_off: '關閉定時',
  sleep_timer_range_hint: '請輸入 1 到 %d 之間的數值',
  sleep_timer_status_none: '未設定',
  sleep_timer_status_time: '%d 分鐘後停止',
  sleep_timer_title: '停止設定',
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

  // 按字母序逐键插入：每次插入后重建行表，前一个插入的键成为后续键的候选锚点，
  // 保证新键彼此之间也保持字母序。
  const insertLine = (key, value) => {
    // 找第一个字典序大于 key 的已有键行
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
    // 排在最尾：插在结尾 '}' 行前，并保证前一个键行带逗号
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
