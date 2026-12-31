/// 偏好设置键名常量
///
/// 对应原项目: io.legado.app.constant.PreferKey
///
/// 包含所有应用配置项的键名定义
class PreferKey {
  // ==================== 段落阅读模式（上游 2026/10/30 新增）====================

  /// 主开关：整段/整图作为独立读屏焦点，对所有书籍生效
  static const String paragraphReadMode = 'paragraphReadMode';

  /// 显示段落阅读控制按钮（上一章 / 播放暂停 / 下一章）
  static const String paragraphReadControls = 'paragraphReadControls';

  /// 显示段落阅读进度
  static const String paragraphReadProgress = 'paragraphReadProgress';

  /// 适配特殊样式（`<usehtml>` 富文本段净化时原样保留），上游默认 true
  static const String adaptSpecialStyle = 'adaptSpecialStyle';

  /// 阅读底部菜单显示备忘入口，上游默认 false
  static const String showBookMemo = 'showBookMemo';

  /// 朗读悬浮控件贴靠左右边缘（对应上游 PreferKey.readAloudControlsDock）
  static const String readAloudControlsDock = 'readAloudControlsDock';

  /// 朗读悬浮控件自动隐藏的滚动阈值（每页=100，默认 100，范围 10..500）
  static const String readAloudControlsThreshold = 'readAloudControlsThreshold';

  /// 边距面板使用大号调节控件（对应上游 PreferKey.readPaddingLargeControls，默认 false）
  ///
  /// 上游通过「长按分区按钮」切换；本端没有分区按钮，改为长按分区标题切换，
  /// 效果是滑块的 −/+ 步进按钮从 24 放大到 36。
  static const String readPaddingLargeControls = 'readPaddingLargeControls';

  /// 编辑器主题跟随应用日夜（对应上游 PreferKey.editTemeAuto，默认 false）
  ///
  /// 上游键名拼写如此（`Teme`），照搬以保持备份互通。
  static const String editTemeAuto = 'editTemeAuto';

  /// 音频缓存目录（对应上游 PreferKey.audioCacheTreeUri）
  ///
  /// 上游是 Android SAF treeUri；本端用普通绝对路径（见 AudioCacheManager），
  /// 备份会自动带上该键，跨端恢复时需校验路径可用性。
  static const String audioCacheTreeUri = 'audioCacheTreeUri';

  /// 全局跳过片头秒数（对应上游 PreferKey.audioSkipOpenCredits，默认 0）
  static const String audioSkipOpenCredits = 'audioSkipOpenCredits';

  /// 全局跳过片尾秒数（对应上游 PreferKey.audioSkipCloseCredits，默认 0）
  static const String audioSkipCloseCredits = 'audioSkipCloseCredits';

  /// 阅读页溢出菜单的分区与顺序（JSON 字符串）
  static const String readerMenuConfig = 'readerMenuConfig';

  // ==================== 系统相关 ====================
  static const String language = 'language';

  /// 我的页面移入「更多」的入口集合（对应上游 PreferKey.myMoreItems）
  static const String myMoreItems = 'myMoreItems';
  static const String fontScale = 'fontScale';
  static const String customWelcome = 'customWelcome';
  static const String welcomeImage = 'welcomeImagePath';
  static const String welcomeImageDark = 'welcomeImagePathDark';
  static const String welcomeShowText = 'welcomeShowText';
  static const String welcomeShowTextDark = 'welcomeShowTextDark';
  static const String welcomeShowIcon = 'welcomeShowIcon';
  static const String welcomeShowIconDark = 'welcomeShowIconDark';

  // ==================== 主题相关 ====================
  static const String themeMode = 'themeMode';
  static const String cPrimary = 'colorPrimary';
  static const String cAccent = 'colorAccent';
  static const String cBackground = 'colorBackground';
  static const String cBBackground = 'colorBottomBackground';
  static const String bgImage = 'backgroundImage';
  static const String bgImageBlurring = 'backgroundImageBlurring';
  static const String cNPrimary = 'colorPrimaryNight';
  static const String cNAccent = 'colorAccentNight';
  static const String cNBackground = 'colorBackgroundNight';
  static const String cNBBackground = 'colorBottomBackgroundNight';
  static const String bgImageN = 'backgroundImageNight';
  static const String bgImageNBlurring = 'backgroundImageNightBlurring';

  // ==================== 网络相关 ====================
  static const String userAgent = 'userAgent';
  static const String browserMobileSite = 'browserMobileSite';

  /// 是否允许不安全的 HTTPS 连接（信任任意证书）
  ///
  /// 对应原项目 unsafeTrustManager。默认开启是因为书源生态中存在大量
  /// 自签名/过期证书的站点；关闭后这类书源将无法访问。
  static const String allowInsecureHttps = 'allowInsecureHttps';
  // （已移除）cronet / antiAlias：对应的设置在 Flutter 端永不生效
  // （Cronet 无实现、抗锯齿无人读取），已连同 UI 开关一并删除。
  static const String bitmapCacheSize = 'bitmapCacheSize';
  static const String imageRetainNum = 'imageRetainNum';
  static const String preDownloadNum = 'preDownloadNum';
  static const String mangaPreDownloadNum = 'mangaPreDownloadNum';
  static const String loadCoverOnlyWifi = 'loadCoverOnlyWifi';

  // ==================== 书架相关 ====================
  static const String showUnread = 'showUnread';
  static const String bookGroupStyle = 'bookGroupStyle';
  static const String useDefaultCover = 'useDefaultCover';
  static const String defaultCover = 'defaultCover';
  static const String defaultCoverDark = 'defaultCoverDark';
  static const String coverShowName = 'coverShowName';
  static const String coverShowAuthor = 'coverShowAuthor';
  static const String coverShowNameN = 'coverShowNameN';
  static const String coverShowAuthorN = 'coverShowAuthorN';

  /// 阅读记录统计卡片背景图（日/夜，对应上游 readRecordCover / Dark）
  static const String readRecordCover = 'readRecordCover';
  static const String readRecordCoverDark = 'readRecordCoverDark';

  /// 默认书名样式（对齐原项目 pref_config_cover_font.xml）
  static const String coverHorizontal = 'coverHorizontal';
  static const String coverTitleAdaptive = 'coverTitleAdaptive';
  static const String coverFont = 'coverFont';
  static const String coverCustomFontSize = 'coverCustomFontSize';
  static const String coverTitleLargeSize = 'coverTitleLargeSize';
  static const String coverTitleSmallSize = 'coverTitleSmallSize';
  static const String coverAuthorLargeSize = 'coverAuthorLargeSize';
  static const String coverAuthorSmallSize = 'coverAuthorSmallSize';
  static const String welcomeShowTime = 'welcomeShowTime';

  /// 我的页两个服务开关（对应上游 pref_main.xml）
  static const String autoTaskService = 'autoTaskService';
  static const String mcpService = 'mcpService';
  static const String bookshelfLayout = 'bookshelfLayout';
  static const String bookshelfSort = 'bookshelfSort';

  /// 书架阅读进度/最近阅读/统计/书名布局/边距（上游 PreferKey 24-29）
  /// 本端业务已接通但此前用裸字符串，这里补齐常量防止漂移。
  /// showBookshelfReadProgress 上游旧布尔键由三档 mode 覆盖（mode==0 隐藏）。
  static const String showBookshelfReadProgress = 'showBookshelfReadProgress';
  static const String bookshelfReadProgressMode = 'bookshelfReadProgressMode';
  static const String showBookshelfRecentReading = 'showBookshelfRecentReading';
  static const String showBookshelfStats = 'showBookshelfStats';
  static const String showBooknameLayout = 'showBooknameLayout';
  static const String bookshelfMargin = 'bookshelfMargin';

  /// 订阅源管理布局样式（Flutter 优化：原项目无此功能，仅列表布局）
  /// 0 - 网格视图（grid，默认）
  /// 1 - 列表视图（list）
  static const String rssSourceLayout = 'rssSourceLayout';
  static const String showBookshelfFastScroller = 'showBookshelfFastScroller';
  static const String autoRefresh = 'auto_refresh';

  /// 只更新在读的书（对应原项目 PreferKey.onlyUpdateRead）
  ///
  /// 上游把它作为 autoRefresh（打开软件时自动更新书籍）的**子选项**：
  /// 仅在 autoRefresh 开启时才在设置页显示。
  static const String onlyUpdateRead = 'onlyUpdateRead';

  /// 自动检查软件更新（对应原项目 PreferKey.autoUpdateVariant）
  ///
  /// 上游语义：每天（24 小时）自动检查一次 GitHub 上的新版本并弹更新提示。
  /// 注意名字里的 Variant 容易误解为「测试版变体」，但上游调用的是稳定版
  /// check()，测试版走另一处手动检查。
  static const String autoUpdateVariant = 'autoUpdateVariant';

  /// 校验详情是否显示完整异常堆栈（本端增强，默认关闭）
  ///
  /// 原项目的校验错误用 `NoStackTraceException`，界面只有一句分组名拼接，
  /// 从不产生堆栈。本端默认与之对齐（只显示消息），需要排查时再打开。
  static const String checkDetailFullMessage = 'checkDetailFullMessage';

  /// 导入书源时是否应用替换规则（对应原项目 PreferKey.importReplaceSource）
  ///
  /// 默认 false（上游 `getPrefBoolean(PreferKey.importReplaceSource, false)`）。
  static const String importReplaceSource = 'importReplaceSource';

  /// 双指长按预览替换效果（对应原项目 PreferKey.twoFingerReplacePreview）
  ///
  /// 默认 false（上游 `getPrefBoolean(PreferKey.twoFingerReplacePreview, false)`）。
  /// 开启后在阅读界面双指长按，可对比「原文 / 应用替换规则后」的内容。
  static const String twoFingerReplacePreview = 'twoFingerReplacePreview';

  /// 上次检查软件更新的时间（毫秒）
  ///
  /// 对应原项目 LocalConfig.lastCheckUpdate：用于实现「每 24 小时最多检查一次」。
  /// 这里放在 AppConfig（SharedPreferences）而非 LocalConfig，
  /// 因为只是个时间戳，不需要单独的本地配置结构。
  static const String lastCheckUpdate = 'lastCheckUpdate';
  static const String defaultToRead = 'defaultToRead';
  static const String showLastUpdateTime = 'showLastUpdateTime';
  static const String showWaitUpCount = 'showWaitUpCount';
  static const String showAddToShelfAlert = 'showAddToShelfAlert';
  static const String openBookInfoByClickTitle = 'openBookInfoByClickTitle';
  static const String defaultHomePage = 'defaultHomePage';

  // ==================== 阅读器点击动作 ====================
  static const String clickActionTL = 'clickActionTopLeft';
  static const String clickActionTC = 'clickActionTopCenter';
  static const String clickActionTR = 'clickActionTopRight';
  static const String clickActionML = 'clickActionMiddleLeft';
  static const String clickActionMC = 'clickActionMiddleCenter';
  static const String clickActionMR = 'clickActionMiddleRight';
  static const String clickActionBL = 'clickActionBottomLeft';
  static const String clickActionBC = 'clickActionBottomCenter';
  static const String clickActionBR = 'clickActionBottomRight';

  // ==================== 阅读器显示 ====================
  static const String hideStatusBar = 'hideStatusBar';
  static const String hideNavigationBar = 'hideNavigationBar';
  static const String barElevation = 'barElevation';
  static const String paddingDisplayCutouts = 'paddingDisplayCutouts';

  /// 底部栏高度模式（0=自动 1=紧凑 2=标准 3=舒适）——本端增强
  static const String bottomBarHeight = 'bottomBarHeight';

  /// 底部栏自定义高度（无极调节）；<=0 表示自动
  static const String bottomBarHeightValue = 'bottomBarHeightValue';

  /// 底部栏图标大小（<=0 表示默认 24）
  static const String bottomBarIconSize = 'bottomBarIconSize';
  static const String readBodyToLh = 'readBodyToLh';
  static const String useZhLayout = 'useZhLayout';
  static const String textFullJustify = 'textFullJustify';
  static const String textBottomJustify = 'textBottomJustify';

  /// 段首标点悬挂（对应原项目 PreferKey.hangingPunctuation）
  static const String hangingPunctuation = 'hangingPunctuation';

  /// 标点挤压模式（对应原项目 PreferKey.punctuationCompress）
  static const String punctuationCompress = 'punctuationCompress';

  /// 上次使用的正文标注样式（JSON），对应原项目 PreferKey.highlightLastStyle
  static const String highlightLastStyle = 'highlightLastStyle';

  /// 下拉切换书签开关，对应原项目 PreferKey.pullToToggleBookmark
  static const String pullToToggleBookmark = 'pullToToggleBookmark';

  /// 下拉书签阈值（0 = 默认），对应原项目 PreferKey.pullBookmarkDistance
  static const String pullBookmarkDistance = 'pullBookmarkDistance';
  static const String showReadTitleAddition = 'showReadTitleAddition';
  static const String readBarStyleFollowPage = 'readBarStyleFollowPage';
  static const String disableClickScroll = 'disableClickScroll';
  static const String pageTouchSlop = 'pageTouchSlop';

  /// 正文边缘点击阈值（0-399，对齐上游 PreferKey.n）
  static const String pageTouchClick = 'n';
  static const String noAnimScrollPage = 'noAnimScrollPage';
  static const String progressBarBehavior = 'progressBarBehavior';
  static const String optimizeRender = 'optimizeRender';

  // ==================== 字体相关 ====================
  static const String fontFolder = 'fontFolder';
  static const String systemTypefaces = 'system_typefaces';

  // ==================== TTS朗读 ====================
  static const String readAloudByPage = 'readAloudByPage';
  static const String systemSpeechPunctuation = 'systemSpeechPunctuation';
  static const String externalDictDirectLaunch = 'externalDictDirectLaunch';
  static const String externalDictApp = 'externalDictApp';
  static const String qualityVisual = 'qualityVisual';
  static const String coverRotation = 'coverRotation';
  static const String tabletFoldOptimization = 'tabletFoldOptimization';
  static const String settingsTwoPane = 'settingsTwoPane';
  static const String simulationCancelOnReverse = 'simulationCancelOnReverse';
  static const String ttsEngine = 'appTtsEngine';
  static const String httpTTSId = 'httpTTSId';
  static const String ttsFollowSys = 'ttsFollowSys';
  static const String ttsSpeechRate = 'ttsSpeechRate';
  static const String ttsTimer = 'ttsTimer';
  static const String streamReadAloudAudio = 'streamReadAloudAudio';

  /// 首次朗读起始位置（对应原项目 PreferKey.readAloudStart）
  /// 取值 "sentence"（默认，句首）或 "page"（页首）
  static const String readAloudStart = 'readAloudStart';

  /// 手动翻页时跟随朗读（对应原项目 PreferKey.readAloudFollowManualPage）
  /// 开启后手动翻页会从新显示的页重新起读；关闭则朗读保持原位继续
  static const String readAloudFollowManualPage = 'readAloudFollowManualPage';

  /// 定时停止偏好章节计时（对应原项目 PreferKey.sleepTimerPreferChapter）
  /// 定时对话框里最后一次选的是「按章节」时为 true，用于 addTimer 的步进方向
  static const String sleepTimerPreferChapter = 'sleepTimerPreferChapter';

  /// 定时对话框上次自定义的分钟数（对应原项目 PreferKey.lastSleepTimer）
  static const String lastSleepTimer = 'lastSleepTimer';

  /// 定时对话框上次自定义的章节数（对应原项目 PreferKey.lastSleepChapter）
  static const String lastSleepChapter = 'lastSleepChapter';
  static const String pauseReadAloudWhilePhoneCalls =
      'pauseReadAloudWhilePhoneCalls';
  static const String readAloudByMediaButton = 'readAloudByMediaButton';
  static const String mediaButtonPerNext = 'mediaButtonPerNext';
  static const String mediaButtonOnExit = 'mediaButtonOnExit';
  static const String systemMediaControlCompatibilityChange =
      'systemMediaControlCompatibilityChange';
  static const String contentSelectSpeakMod = 'contentReadAloudMod';

  // ==================== 按键控制 ====================
  static const String prevKeys = 'prevKeyCodes';
  static const String nextKeys = 'nextKeyCodes';
  static const String volumeKeyPage = 'volumeKeyPage';
  static const String volumeKeyPageOnPlay = 'volumeKeyPageOnPlay';
  static const String mouseWheelPage = 'mouseWheelPage';

  /// 鼠标滚轮滚动速度（对应原项目 PreferKey.mouseWheelScrollSpeed）
  ///
  /// 仅在滚动阅读模式下生效：每次滚动的像素距离 = 滚轮增量 × 速度/2。
  static const String mouseWheelScrollSpeed = 'mouseWheelScrollSpeed';
  static const String keyPageOnLongPress = 'keyPageOnLongPress';

  // ==================== 自动阅读 ====================
  static const String autoReadSpeed = 'autoReadSpeed';
  static const String keepLight = 'keep_light';

  // ==================== 搜索相关 ====================
  static const String precisionSearch = 'precisionSearch';

  /// 搜索结果标识读过的书籍（对应原项目 PreferKey.showSearchReadRecord）
  static const String showSearchReadRecord = 'showSearchReadRecord';

  /// 是否显示搜索/输入历史记录
  static const String showSearchHistory = 'showSearchHistory';

  /// 是否记录搜索/输入历史（默认 true）
  static const String recordSearchHistory = 'recordSearchHistory';

  /// 搜索结果过滤词（对应原项目 PreferKey.searchResultFilter）
  ///
  /// 一行一个词，命中书名/作者/分类即剔除该条结果。
  static const String searchResultFilter = 'searchResultFilter';
  static const String showDiscovery = 'showDiscovery';
  static const String showRss = 'showRss';
  static const String enableReview = 'enableReview';
  static const String searchScope = 'searchScope';
  static const String searchGroup = 'searchGroup';

  /// 全文搜索配置（对应上游 PreferKey.contentSearchScope/Replace/Regex）
  static const String contentSearchScope = 'contentSearchScope';
  static const String contentSearchReplace = 'contentSearchReplace';
  static const String contentSearchRegex = 'contentSearchRegex';

  // ==================== 书籍导入导出 ====================
  static const String bookExportFileName = 'bookExportFileName';
  static const String bookImportFileName = 'bookImportFileName';
  static const String episodeExportFileName = 'episodeExportFileName';
  static const String exportCharset = 'exportCharset';
  static const String exportUseReplace = 'exportUseReplace';
  static const String exportNoChapterName = 'exportNoChapterName';
  static const String exportType = 'exportType';
  static const String exportPictureFile = 'exportPictureFile';
  static const String enableCustomExport = 'enableCustomExport';
  static const String importKeepName = 'importKeepName';
  static const String importKeepGroup = 'importKeepGroup';
  static const String importKeepEnable = 'importKeepEnable';

  /// 导入时显示注释（对应上游 PreferKey.importShowComment）
  static const String importShowComment = 'importShowComment';

  /// 记住上次导入分组（对应上游 PreferKey.importRememberGroup 等三项）
  static const String importRememberGroup = 'importRememberGroup';
  static const String importLastGroup = 'importLastGroup';
  static const String importLastGroupAdd = 'importLastGroupAdd';
  static const String localBookImportSort = 'localBookImportSort';
  static const String defaultBookTreeUri = 'defaultBookTreeUri';

  // ==================== 换源相关 ====================
  static const String changeSourceCheckAuthor = 'changeSourceCheckAuthor';
  static const String changeSourceLoadToc = 'changeSourceLoadToc';
  static const String changeSourceLoadInfo = 'changeSourceLoadInfo';
  static const String changeSourceLoadWordCount = 'changeSourceLoadWordCount';
  static const String autoChangeSource = 'autoChangeSource';
  static const String batchChangeSourceDelay = 'batchChangeSourceDelay';
  static const String changeSourceSortRespondTime =
      'changeSourceSortRespondTime';
  static const String changeSourceWordCountFilterMode =
      'changeSourceWordCountFilterMode';
  static const String changeSourceWordCountFilterMin =
      'changeSourceWordCountFilterMin';
  static const String changeSourceWordCountFilterMax =
      'changeSourceWordCountFilterMax';

  // ==================== 书源展示/导航 ====================
  /// 书源列表显示校验状态（对应上游 PreferKey.showSourceCheckStatus）
  static const String showSourceCheckStatus = 'showSourceCheckStatus';

  /// 书源列表显示书架书籍数（对应上游 PreferKey.showSourceBookshelfCount）
  static const String showSourceBookshelfCount = 'showSourceBookshelfCount';

  /// 阻止书源 URL 导航（对应上游 PreferKey.blockSourceNavigation）
  static const String blockSourceNavigation = 'blockSourceNavigation';

  // ==================== 中文转换 ====================
  static const String chineseConverterType = 'chineseConverterType';

  // ==================== 替换净化 ====================
  static const String replaceEnableDefault = 'replaceEnableDefault';
  static const String tocUiUseReplace = 'tocUiUseReplace';
  static const String deleteBookOriginal = 'deleteBookOriginal';

  // ==================== 备份恢复 ====================
  static const String backupPath = 'backupUri';
  static const String autoBackup = 'autoBackup';

  /// 自动备份同时上传 WebDAV（对应原项目 PreferKey.autoBackupWebDav）
  static const String autoBackupWebDav = 'autoBackupWebDav';

  /// 自动备份间隔天数（对应原项目 PreferKey.autoBackupIntervalDays）
  static const String autoBackupIntervalDays = 'autoBackupIntervalDays';

  /// 备份范围：'local' 仅本地，'local_webdav' 本地+WebDav（对应原项目 PreferKey.backupScope）
  static const String backupScope = 'backupScope';

  /// 高亮唤起方式（对应原项目 PreferKey.highlightActionTrigger）
  ///
  /// click / longPress / doubleTap / off，默认 click。
  static const String highlightActionTrigger = 'highlightActionTrigger';
  static const String restoreIgnore = 'restoreIgnore';
  static const String exportToWebDav = 'webDavCacheBackup';
  static const String onlyLatestBackup = 'onlyLatestBackup';
  static const String autoCheckNewBackup = 'autoCheckNewBackup';
  static const String shrinkDatabase = 'shrinkDatabase';

  /// 备份内容选择（对应上游 PreferKey.backupContent）
  static const String backupContent = 'backupContent';

  // ==================== WebDAV同步 ====================
  static const String webDavUrl = 'web_dav_url';
  static const String webDavAccount = 'web_dav_account';
  static const String webDavPassword = 'web_dav_password';
  static const String webDavDir = 'webDavDir';
  static const String webDavDeviceName = 'webDavDeviceName';

  /// 恢复缺失的本地书（对应上游 pref_config_backup.xml webDavBookAutoRestore）
  static const String webDavBookAutoRestore = 'webDavBookAutoRestore';

  /// WebDAV 保留份数（对应上游 PreferKey.webDavBackupKeepCount）
  static const String webDavBackupKeepCount = 'webDavBackupKeepCount';

  /// 导入本地书后自动上传（对应上游 PreferKey.webDavBookAutoUpload）
  static const String webDavBookAutoUpload = 'webDavBookAutoUpload';

  /// 当前启用的底栏图集名（空串 = 默认图标）
  static const String bottomBarSkin = 'bottomBarSkin';

  /// 自定义 Hosts（对应上游 pref_config_other.xml / PreferKey.customHosts）
  static const String customHosts = 'customHosts';
  static const String syncBookProgress = 'syncBookProgress';
  static const String syncBookProgressPlus = 'syncBookProgressPlus';

  // ==================== Web服务 ====================
  static const String remoteServerId = 'remoteServerId';
  static const String webService = 'webService';
  static const String webPort = 'webPort';
  static const String webServiceWakeLock = 'webServiceWakeLock';

  /// MCP 服务端口（对应原项目 PreferKey.mcpPort，默认 1236）
  static const String mcpPort = 'mcpPort';

  // ==================== Web/MCP 访问令牌 ====================
  /// Web 与 MCP 访问令牌（对应原项目 PreferKey.jsSourceApiToken）
  static const String jsSourceApiToken = 'jsSourceApiToken';

  /// 是否启用访问令牌保护（对应原项目 PreferKey.jsSourceApiTokenRequired，默认 true）
  static const String jsSourceApiTokenRequired = 'jsSourceApiTokenRequired';

  // ==================== 漫画阅读 ====================
  static const String comicStyleSelect = 'comicStyleSelect';
  static const String readStyleSelect = 'readStyleSelect';
  static const String mangaAutoPageSpeed = 'mangaAutoPageSpeed';
  static const String mangaFooterConfig = 'mangaFooterConfig';
  static const String enableMangaHorizontalScroll =
      'enableMangaHorizontalScroll';
  static const String hideMangaTitle = 'hideMangaTitle';
  static const String mangaColorFilter = 'mangaColorFilter';
  static const String enableMangaEInk = 'enableMangaEInk';
  static const String mangaEInkThreshold = 'mangaEInkThreshold';
  static const String disableHorizontalPageSnap = 'disableHorizontalPageSnap';
  static const String enableMangaGray = 'enableMangaGray';
  static const String showMangaUi = 'showMangaUi';
  static const String disableMangaScale = 'disableMangaScale';
  static const String disableMangaPageAnim = 'disableMangaPageAnim';
  static const String doublePageHorizontal = 'doubleHorizontalPage';
  static const String previewImageByClick = 'previewImageByClick';

  // ==================== 亮度调节 ====================
  static const String brightness = 'brightness';
  static const String nightBrightness = 'nightBrightness';
  static const String showBrightnessView = 'showBrightnessView';
  static const String brightnessVwPos = 'brightnessVwPos';
  static const String brightnessAuto = 'brightnessAuto';
  static const String brightnessVwPosLeft = 'brightnessVwPosLeft';

  // ==================== 屏幕方向 ====================
  static const String screenOrientation = 'screenOrientation';

  // ==================== 日志和调试 ====================
  static const String recordLog = 'recordLog';
  static const String cleanCache = 'cleanCache';
  static const String clearWebViewData = 'clearWebViewData';
  static const String recordHeapDump = 'recordHeapDump';

  // ==================== 其他配置 ====================
  static const String saveTabPosition = 'saveTabPosition';
  static const String threadCount = 'threadCount';
  static const String launcherIcon = 'launcherIcon';
  static const String textSelectAble = 'selectText';
  static const String shareLayout = 'shareLayout';
  static const String autoClearExpired = 'autoClearExpired';
  static const String readUrlOpenInBrowser = 'readUrlInBrowser';
  static const String checkSource = 'checkSource';
  static const String uploadRule = 'uploadRule';
  static const String tocCountWords = 'tocCountWords';
  static const String enableReadRecord = 'enableReadRecord';

  /// RSS 阅读记录开关（对应上游 PreferKey.enableRssReadRecord）
  static const String enableRssReadRecord = 'enableRssReadRecord';

  /// 阅读记录页是否显示秒数（超过 1 小时的时长省略秒）
  static const String readRecordShowSeconds = 'readRecordShowSeconds';

  /// 阅读记录页布局：0=列表, 1=卡片
  static const String readRecordCardLayout = 'readRecordCardLayout';
  static const String ignoreAudioFocus = 'ignoreAudioFocus';
  static const String parallelExportBook = 'parallelExportBook';
  static const String sourceEditMaxLine = 'sourceEditMaxLine';
  static const String audioPlayWakeLock = 'audioPlayWakeLock';
  static const String readAloudWakeLock = 'readAloudWakeLock';
  static const String expandTextMenu = 'expandTextMenu';

  /// 文本选择菜单配置（对应原项目 PreferKey.textSelectMenuConfig）
  ///
  /// JSON 格式：{"bar":["replace","copy",...],"more":["dict","search",...]}
  /// 控制浮动条和「更多」分组中菜单项的顺序。
  static const String textSelectMenuConfig = 'textSelectMenuConfig';

  // ==================== 读 aloud 浮动控件 ====================

  /// 读 aloud 浮动控件 X 位置（屏幕比例 0~1，对应原项目 PreferKey.readAloudControlsX）
  static const String readAloudControlsX = 'readAloudControlsX';

  /// 读 aloud 浮动控件 Y 位置（屏幕比例 0~1，-1 表示底部，对应原项目 PreferKey.readAloudControlsY）
  static const String readAloudControlsY = 'readAloudControlsY';

  /// 读 aloud 浮动控件是否可拖动（对应原项目 PreferKey.readAloudControlsDrag）
  static const String readAloudControlsDrag = 'readAloudControlsDrag';

  /// 读 aloud 浮动控件背景透明度（0~100，对应原项目 PreferKey.readAloudControlsOpacity）
  static const String readAloudControlsOpacity = 'readAloudControlsOpacity';

  /// 读 aloud 浮动控件是否自动隐藏（对应原项目 PreferKey.readAloudControlsAutoHide）
  static const String readAloudControlsAutoHide = 'readAloudControlsAutoHide';

  /// 读 aloud 浮动控件大小（48~72，对应原项目 PreferKey.readAloudControlsSize）
  static const String readAloudControlsSize = 'readAloudControlsSize';

  /// 读 aloud 浮动控件宽度（85~432，对应原项目 PreferKey.readAloudControlsWidth）
  static const String readAloudControlsWidth = 'readAloudControlsWidth';

  /// 读 aloud 浮动控件显示暂停按钮（对应原项目 PreferKey.readAloudControlsPause）
  static const String readAloudControlsPause = 'readAloudControlsPause';

  /// 朗读时实时显示播放控件（A#25）
  static const String readAloudControlsRealtime = 'readAloudControlsRealtime';

  /// 脱跟随后的回位操作条（A#25）
  static const String readAloudControlsPosition = 'readAloudControlsPosition';

  // ==================== 读 aloud 段落间隔 ====================

  /// 段落间隔静音毫秒数（对应原项目 PreferKey.readAloudParagraphInterval）
  ///
  /// 0 表示不开启段落间隔静音。
  static const String readAloudParagraphInterval = 'readAloudParagraphInterval';

  static const String disableReturnKey = 'disableReturnKey';
  static const String updateToVariant = 'updateToVariant';
  // 本地密码已统一走 LocalConfig.password（备份加密同一存储），
  // 不再保留 AppConfig/localPassword 双存储（C10 修复）。

  /// 剪贴板监听导入（Flutter 新增功能，原项目无此功能）
  /// 实时检查剪贴板内容是否为书源/订阅源等链接（xxx.json），自动弹出导入窗口
  static const String clipboardImport = 'clipboardImport';

  /// 浏览器功能区的搜索引擎（Flutter 新增功能，原项目无此功能）
  /// 取值见 AppConfig.browserSearchEngine（默认 baidu）
  static const String browserSearchEngine = 'browserSearchEngine';

  /// 浏览器功能区的网址收藏（Flutter 新增功能，原项目无此功能）
  /// 以 JSON 数组字符串存储，元素为 {name, url}
  static const String browserBookmarks = 'browserBookmarks';

  /// 浏览器功能区的自定义搜索引擎 URL 模板（需含 %s 占位符）
  static const String customSearchEngineUrl = 'customSearchEngineUrl';

  /// 浏览器是否启用搜索引擎建议
  static const String browserSearchSuggestions = 'browserSearchSuggestions';

  /// 搜索引擎建议默认值迁移标记
  ///
  /// 旧版本默认关闭且写入过 false；加标记后一次性迁移为默认开启，
  /// 之后完全尊重用户在设置里的选择。
  static const String browserSearchSuggestionsMigrated =
      'browserSearchSuggestionsMigrated';

  /// 自定义搜索引擎建议 URL 模板（需含 %s 占位符）
  static const String browserSearchSuggestionUrl = 'browserSearchSuggestionUrl';

  /// 辅助按键展示行数（1-5，对应原项目 showBoardLine）
  static const String showBoardLine = 'showBoardLine';

  /// 浏览器功能区的打开方式（false=应用内 WebView，true=外部浏览器）
  static const String browserUseExternal = 'browserUseExternal';

  /// 浏览器页面搜索框位置（top=顶部，bottom=底部）
  static const String browserSearchBarPosition = 'browserSearchBarPosition';

  /// 视频播放设置（对应上游 PreferKey.videoSetting）
  static const String videoSetting = 'videoSetting';

  // ==================== AppConfig 配置 key 单一来源 ====================
  static const String bookMetadataSync = 'bookMetadataSync';
  static const String browserSearchHistory = 'browserSearchHistory';
  static const String changeSourcePinCurrentSource =
      'changeSourcePinCurrentSource';
  static const String clickImgWay = 'clickImgWay';
  static const String contentEditPlainText = 'contentEditPlainText';
  static const String coverKeepPunctuation = 'coverKeepPunctuation';
  static const String downloadPath = 'downloadPath';
  static const String editAutoComplete = 'editAutoComplete';
  static const String editAutoWrap = 'editAutoWrap';
  static const String editFontScale = 'editFontScale';
  static const String editTheme = 'editTheme';
  static const String editThemeDark = 'editThemeDark';
  static const String exportBookPath = 'exportBookPath';
  static const String importBookPath = 'importBookPath';
  static const String jsErrorDetail = 'jsErrorDetail';
  static const String longPressSelectParagraph = 'longPressSelectParagraph';
  static const String mangaLongClickSaveImage = 'mangaLongClickSaveImage';
  static const String mangaRightToLeft = 'mangaRightToLeft';
  static const String manualReplaceRule = 'manualReplaceRule';
  static const String readRecordFixedCard = 'readRecordFixedCard';
  static const String readRecordSimpleLayout = 'readRecordSimpleLayout';
  static const String readRecordUseDays = 'readRecordUseDays';
  static const String recordHttpLog = 'recordHttpLog';
  static const String showDiscoveryFastScroller = 'showDiscoveryFastScroller';
  static const String showExploreCategories = 'showExploreCategories';
  static const String showReadTitleChapterNameOnly =
      'showReadTitleChapterNameOnly';
  static const String tocFoldedVolumesPrefix = 'tocFoldedVolumes_';
}
