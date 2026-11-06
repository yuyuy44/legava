/// 统一的 JS `cache` 绑定
///
/// 上游 `bindings["cache"] = CacheManager`，任何脚本作用域都能调用
/// `put / get / putMemory / getFromMemory / deleteMemory / delete /
/// getFile / putFile`。本端历史上四处各写一份，方法数从 4 到 7 不等，
/// 发现页作用域甚至根本没有 `cache` 对象 —— 书源在规则里能用的写法，
/// 换到发现页就 `cache.xxx is not a function`。
///
/// 这里集中成一份脚本；所有 Dart 桥都按「参数列表」读取（args[0] 是 key），
/// 故 JS 侧一律用散参调用。
library;

/// 注入全局 `cache` 对象
const String cacheObjectScript = '''
  var cache = {
    get: function(key, onlyDisk) {
      return cacheGet(key, onlyDisk === true);
    },
    put: function(key, value, saveTime) {
      return cachePut(key, value, saveTime || 0);
    },
    getFile: function(key) {
      return cacheGetFile(key);
    },
    putFile: function(key, value, saveTime) {
      return cachePutFile(key, value, saveTime || 0);
    },
    delete: function(key) {
      return cacheDelete(key);
    },
    getFromMemory: function(key) {
      return cacheGetFromMemory(key);
    },
    putMemory: function(key, value) {
      return cachePutMemory(key, value);
    },
    deleteMemory: function(key) {
      return cacheDeleteMemory(key);
    }
  };
''';
