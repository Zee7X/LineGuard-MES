; LineGuard MES — Windows installer (Inno Setup 6).
; Built by windows/installer/package.ps1 in CI; parameters are passed with /D on the ISCC command line.
;   AppVersion  e.g. 0.2.2
;   Variant     windows | windows-localdemo
;   SourceDir   Flutter Release folder (exe + DLLs + data)
;   ServerDir   optional: extracted backend demo package, bundled into the local-demo installer

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef Variant
  #define Variant "windows"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif

#if Variant == "windows-localdemo"
  #define AppName "LineGuard MES Local Demo"
  #define AppId "{{6B1E7C2A-4F3D-4B8E-9A51-2D7C0F4E9B13}"
  #define OutputName "LineGuard-MES-LocalDemo-Setup"
#else
  #define AppName "LineGuard MES"
  #define AppId "{{3D9A5F18-7C2E-4E61-B0A4-8F15C6D2E7A9}"
  #define OutputName "LineGuard-MES-Setup"
#endif

[Setup]
AppId={#AppId}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Rizick
AppPublisherURL=https://github.com/Zee7X/LineGuard-MES
AppSupportURL=https://github.com/Zee7X/LineGuard-MES/issues
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
; Per-user install by default (no admin rights needed on shop-floor PCs); admins can choose "all users".
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputBaseFilename={#OutputName}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\lineguard_mes.exe
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
#ifdef ServerDir
Source: "{#ServerDir}\*"; DestDir: "{app}\server"; Flags: ignoreversion recursesubdirs createallsubdirs
#endif

#ifdef ServerDir
[Dirs]
; The demo server keeps its SQLite file, keys and logs next to run-demo.cmd.
Name: "{app}\server"; Permissions: users-modify
#endif

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\lineguard_mes.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\lineguard_mes.exe"; Tasks: desktopicon
#ifdef ServerDir
Name: "{autoprograms}\LineGuard Local Server"; Filename: "{app}\server\run-demo.cmd"; WorkingDir: "{app}\server"
Name: "{autodesktop}\LineGuard Local Server"; Filename: "{app}\server\run-demo.cmd"; WorkingDir: "{app}\server"; Tasks: desktopicon
#endif

[Run]
#ifdef ServerDir
Filename: "{app}\server\run-demo.cmd"; WorkingDir: "{app}\server"; Description: "Start LineGuard Local Server (start this first)"; Flags: nowait postinstall skipifsilent shellexec
#endif
Filename: "{app}\lineguard_mes.exe"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

#ifdef ServerDir
[UninstallDelete]
; Demo data created at runtime (SQLite file, generated JWT key, key ring, logs).
Type: filesandordirs; Name: "{app}\server"
#endif
