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
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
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

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "立即运行 {#MyAppName}"; Flags: nowait postinstall skipifsilent
