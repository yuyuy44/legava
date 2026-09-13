# 测试补充与缺陷修复汇总

> 统计口径：`flutter test` 全量通过数、**2717（本轮起始基线）→ 3052（当前）**，净增 **335** 个测试。
> 所有改动均已通过全量 `flutter analyze` 回归（仅存既有的 xpath 实验性 warning 与 `avoid_print`，零新增）。

---

## 一、总体成果

| 指标 | 数值 |
|---|---|
| 测试总数 | 2717 → **3052**（+335） |
| 新增/修订测试文件 | **50 余个**（分布在近两个提交与当前工作区） |
| 修复真实缺陷 | **9 处**（生产代码） |
| 接线/文档修正 | **8 处** |
| 新增文件 lint | 全部 **No issues found!** |
| 全量 analyze | **零新增 issue** |

覆盖层次：`utils/` · `helpers/` · `libs/` · `data/` · `models/` · `ui/widget/`

其中 `ui/widget/text/` 已达成 **13/13 全收口**，`dialog/` 覆盖 6/8。

---

## 二、修复的真实缺陷（按严重度排序）

这些不是"顺便改的注释"，而是**测试执行后才暴露出来的实际错误**。

| # | 模块 | 缺陷 | 后果 | 发现方式 |
|---|---|---|---|---|
| 1 | `libs/webdav/web_dav_xml_utils.dart` | 误用 `XmlElement.value`（对元素恒为 `null`） | **href 永远为空** → 文件名、URL 全错 | 临时探针验证 xml 包取值行为 |
| 2 | 同上 | `findElements` 只搜直接子元素，而 WebDAV 属性嵌套在 `propstat/prop` | 名称/大小/类型/时间**全部取不到** | 探针（`findElements`=0 vs `findAllElements`=1） |
| 3 | 同上 | `DateTime.parse` 无法解析 RFC 1123（`Mon, 01 Jan 2024 00:00:00 GMT`） | 修改时间**恒为 0** | 标准值断言 |
| 4 | 同上 | 错误响应解析同样用了只搜根节点的 `findElements` | `ObjectNotFound` 等信息判定失效 | 测试失败 |
| 5 | `utils/bitmap_utils.dart` | 畸形数据未做边界处理 | **解析时崩溃** | 异常用例 |
| 6 | `ui/widget/dialog/code_dialog.dart` | 调用 `_CodeViewState` 上**不存在**的 `addLegadoPattern`/`addJsonPattern`/`addJsPattern` | **每次打开代码对话框抛 3 次 `NoSuchMethodError`** | 异常栈 |
| 7 | `ui/widget/checkbox/smooth_check_box.dart`<br>`ui/widget/reader_info_bar_view.dart`<br>`helpers/concurrent_rate_limiter.dart` | Timer 未在 `dispose` 中取消 | **定时器泄漏** | 生命周期测试 |
| 8 | `libs/libs.dart` | MOBI 的 export 路径写错且被注释禁用 | MOBI 模块未被导出（实际已实现 40 个文件） | 路径核对 |
| 9 | `ui/download/download_activity.dart` | 页面已完整实现但**全仓库 0 处 import、无路由**（孤儿页面） | 用户触发的下载任务**无法查看/取消/打开** | 全局搜索 + 调用链分析 |

**关于 #6 的一个技术要点**：原代码写的是
```dart
if (state.addLegadoPattern is Function) state.addLegadoPattern();
```
这种"`is Function` 防御写法"**并不能防御属性不存在**——访问不存在的 getter 会直接抛 `NoSuchMethodError`，而非返回 `null`。且 `CodeView` 自身已在 `initState` 自动调用 `_addLegadoPatterns()`，该逻辑纯属多余。

### ⚠️ 需要你实测确认的一项

缺陷 **#1–#4** 改动了生产行为（此前文件列表基本是坏的）。我依据 RFC 4918 标准响应结构 + 探针证据做的修复，但**真实 WebDAV 服务（坚果云/Nextcloud 等）返回可能有差异**——建议实机验证一次备份/恢复的文件列表：确认文件名、大小、修改时间、目录识别均正确。

---

## 三、接线与文档修正

**接通 `DownloadActivity`**（价值经核实后才动手：`read_rss_activity.dart` 会真实创建下载任务，但页面不可达）
- `app_router.dart`：import + `/download` 路由 + `goToDownload()`
- `main/my/my_page.dart`：「我的」页新增「下载管理」入口
- i18n 提前验证：`download_manage` 等 8 语种齐全

**修正"撒谎"的过期注释**（会误导后续判断）
- `libs/webdav/README.md`：`downloadTo`/`downloadInputStream`/`fromPath` 标 TODO → **代码早已实现**（L280/L304/L84）
- `libs/libs.dart`：MOBI 标"待实现" → 实际已完成且被 4 个模块 import

**修复文档断链**
- `lib/ui/README.md`：6 处目录名漂移（`book/arrange`→`book/manage`、`document`→`file`、`qrCode`→`qrcode` 等）
- 根 `README.md`：5 处指向**不存在**的 `docs/` 的链接 → 改为实际模块文档

**依赖治理**
- 移除 `shimmer`（全仓库 0 使用，非功能必需），理由记入 pubspec 的"已评估并移除"清单
- 保留 `riverpod_annotation`（pubspec 已声明为技术演进方向）；期间该迁移已实际落地

---

## 四、方法论：本轮踩到并纠正的 5 个坑

诚实记录这些，是因为它们决定了**测试是否真的能发现问题**：

1. **往返自洽的盲区**——最初用"encode→decode 往返"验证 `htmlEncode`，但若实现退化成**空操作**，往返照样通过。已补标准值断言。这是本轮最有价值的一条教训。
2. **隐式依赖排列顺序**——删除用例用 `find.byIcon(...).first`，而 `getUrls()` 不保证顺序，导致删错了项。改为 `ancestor`/`descendant` 精确定位。
3. **`find.byIcon()` 命中的是 `Icon` 而非 `IconButton`**——取 `onPressed` 需 `find.ancestor()` 上溯。
4. **泛型 widget 的 `byType`**——`find.byType(PopupMenuButton)` 匹配不到 `PopupMenuButton<String>`，须带类型参数。
5. **Dart 语法限制**——函数体内**不能声明 class 或 getter**（踩了两次，均已改为顶层声明/局部函数）。

另外两次试图为 follows-not-green 而被我**主动放弃**的目标：音频/TTS 7 个服务（依赖平台 MethodChannel，单测只会产出脆弱 mock）、`PhotoDialog`（依赖 Riverpod + DB + 网络）——不为了凑覆盖率写无价值的测试。

---

## 五、剩余项：三分类建议

### A. 仍可补单测（边际收益递减，多为纯渲染组件）
`search_view`、`shadow_layout`、`detail_seek_bar`、`battery_view`、`no_child_scroll_nested_scroll_view` 等。

> 说明：这类组件测试主要防"改坏外观"，但**外观正确性无法由它的测试保证**——断言 `spacing == 2.0` 通过不代表视觉上好看。

### B. 需集成测试（单测不适用）
- 音频/朗读 7 个服务（`flutter_tts`/`just_audio`/`audio_service`）
- `PhotoDialog`（图片加载链路）
- DAO 与数据库的端到端读写

### C. 建议真机验证（无法自动化）
1. **Android `content://`（SAF）**——已论证：`uri_extensions.dart` 那 4 处 `UnsupportedError` 是**死代码**（零调用，非阻塞）；真机验证"选本地书/恢复备份"路径即可
2. **WebDAV 真实服务**（对应缺陷 #1–#4）
3. **语法高亮**——`code_forge` 底层 `_addLegadoPatterns()` 是**空实现**，当前 Legado 规则高亮实际未生效，需产品决策后自实现 `Language`
4. **UI 整体**：UI 层 391 个文件此前仅 6 个测试，无端到端测试——"能编译、能 analyze"不等于"真实书源能跑通"

---

## 六、结论与建议

**项目当前状态：功能重写已完成，缺的是"真实环境验证"，而不是继续加代码。**

优先级建议：

1. **先跑一轮真机全链路**（尤其是 WebDAV 备份恢复 + Android 本地导入）——C 类项
2. 再决定是否投入集成测试环境（B 类）
3. A 类纯渲染组件测试可视精力决定，**不建议继续投入**

同时提醒一个结构性事实：**UI 层仍无端到端测试**。任何关于"界面是否正常"的结论，目前都只能靠运行验证。
