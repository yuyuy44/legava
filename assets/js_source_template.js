// JS 单文件书源模板（对应原项目 assets/js_source_template.js 的最小可用版）
// 保存时引擎执行本文件，取顶层 config 对象生成书源；规则由下方函数在运行时提供。
var config = {
  bookSourceUrl: "https://example.com",
  bookSourceName: "示例 JS 书源",
  bookSourceGroup: "",
  enabled: true,
  enabledExplore: false,
  bookSourceType: 0,
  lastUpdateTime: 0,
};

function search(keyword, page) {
  return [];
}

function getBookInfo(book) {
  return book;
}

function getChapters(book) {
  return [];
}

function getContent(chapter) {
  return "";
}
