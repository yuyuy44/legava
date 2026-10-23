; Inno Setup 安装脚本（新阅 Legava）
;
; 用于把 flutter build windows 的产物打包为可执行的安装程序。
; 安装向导为简体中文，用户可在安装过程中自定义安装路径。
;
; 用法（arch 为 x64 或 arm64）：
;   iscc windows\installer.iss /DArch=x64 /DMyAppVersion=1.0.0
;
; 产物：dist\legava-<arch>-setup.exe

#ifndef Arch
  #define Arch "x64"
#endif
#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

#define MyAppName "新阅"
; 目录一律使用英文名：避免中文路径的编码/兼容问题，
; 也与 AppPaths 的数据根目录（legava）保持一致。
#define MyDirName "legava"
#define MyAppExeName "legava.exe"
#define MyAppPublisher "legava"
#define MyAppURL "https://github.com/yuyuy44/legava"

[Setup]
AppId={{8F1B2C3D-4E5A-6B7C-8D9E-0F1A2B3C4D5E}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}/releases
; 默认装在 Program Files，用户可在向导中修改（即"可自定义安装路径"）
DefaultDirName={autopf}\{#MyDirName}
DefaultGroupName={#MyDirName}
DisableProgramGroupPage=yes
DisableDirPage=no
; 始终显示安装路径页，确保用户能改路径
AlwaysShowDirOnReadyPage=yes
OutputDir=dist
OutputBaseFilename=legava-{#Arch}-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
WizardResizable=yes
UninstallDisplayName={#MyAppName} {#MyAppVersion}
PrivilegesRequiredOverridesAllowed=dialog
; 仅允许安装到对应架构
#if Arch == "arm64"
  ArchitecturesAllowed=arm64
  ArchitecturesInstallIn64BitMode=arm64
#else
  ArchitecturesAllowed=x64compatible
  ArchitecturesInstallIn64BitMode=x64compatible
#endif

; 语言：默认简体中文，但语言文件可能不存在（Inno Setup 6.7.1 自带的
; Languages 目录中并无 ChineseSimplified.isl），此时由 CI 下载；
; 下载失败则回退英文，故这里用参数传入而非写死。
#ifndef LangName
  #define LangName "chinesesimplified"
#endif
#ifndef LangFile
  #define LangFile "compiler:Default.isl"
#endif

[Languages]
Name: "{#LangName}"; MessagesFile: {#LangFile}

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务:"; Flags: unchecked

[Files]
Source: "build\windows\{#Arch}\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\卸载 {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

; URL Protocol 注册：让系统把 legava:// 链接交给本应用处理。
;
; 对应 android/app/src/main/AndroidManifest.xml 的 <data android:scheme="legava"/>
; 与 ios/Runner/Info.plist 的 CFBundleURLSchemes。
; Windows 侧的链接由 app_links 插件接收（已编译进 windows/generated_plugins.cmake）。
;
; legava:// 为本协议所有者，无条件注册；legado:// 与 yuedu:// 见下方条件注册。
[Registry]
Root: HKCR; Subkey: "legava"; ValueType: string; ValueName: ""; ValueData: "URL:legava Protocol"; Flags: uninsdeletekey
Root: HKCR; Subkey: "legava"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""; Flags: uninsdeletekey
Root: HKCR; Subkey: "legava\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExeName},0"; Flags: uninsdeletekey
Root: HKCR; Subkey: "legava\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExeName}"" ""%1"""; Flags: uninsdeletekey

; legado:// 与 yuedu:// 是阅读器生态的存量导入协议。为避免抢注同机可能存在的
; 其它阅读器，仅在系统尚未有人占用时才注册；一旦被占用则完全跳过，
; 卸载时自然也不会删除不属于自己的项（uninsdeletekey 只对实际写入的项生效）。
Root: HKCR; Subkey: "legado"; ValueType: string; ValueName: ""; ValueData: "URL:legado Protocol"; Flags: uninsdeletekey; Check: SchemeIsFree('legado')
Root: HKCR; Subkey: "legado"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""; Flags: uninsdeletekey; Check: SchemeIsFree('legado')
Root: HKCR; Subkey: "legado\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExeName},0"; Flags: uninsdeletekey; Check: SchemeIsFree('legado')
Root: HKCR; Subkey: "legado\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExeName}"" ""%1"""; Flags: uninsdeletekey; Check: SchemeIsFree('legado')
Root: HKCR; Subkey: "yuedu"; ValueType: string; ValueName: ""; ValueData: "URL:yuedu Protocol"; Flags: uninsdeletekey; Check: SchemeIsFree('yuedu')
Root: HKCR; Subkey: "yuedu"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""; Flags: uninsdeletekey; Check: SchemeIsFree('yuedu')
Root: HKCR; Subkey: "yuedu\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExeName},0"; Flags: uninsdeletekey; Check: SchemeIsFree('yuedu')
Root: HKCR; Subkey: "yuedu\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExeName}"" ""%1"""; Flags: uninsdeletekey; Check: SchemeIsFree('yuedu')

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "立即运行 {#MyAppName}"; Flags: nowait postinstall skipifsilent

[Code]
{ 方案是否被其它程序占用：占用则跳过注册，避免抢走第三方阅读器的协议 }
function SchemeIsFree(const Scheme: String): Boolean;
begin
  Result := not RegKeyExists(HKEY_CLASSES_ROOT, Scheme);
end;
