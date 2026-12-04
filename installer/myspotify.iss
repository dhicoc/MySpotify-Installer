; MySpotify Windows installer script (Inno Setup 6)
; Packages the unmodified portable payload produced by the workflow
; into a standard Windows installer with Start Menu shortcuts,
; an uninstaller and automatic WebView2 runtime installation.
;
; Version comes from the build pipeline: ISCC /DMyAppVersion=x.y.z

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

[Setup]
AppId={{472E67AA-87A8-4A33-906B-86D4EF009911}
AppName=MySpotify
AppVersion={#MyAppVersion}
AppVerName=MySpotify {#MyAppVersion}
AppPublisher=margbug01
AppPublisherURL=https://github.com/margbug01/MySpotify
AppSupportURL=https://github.com/margbug01/MySpotify/issues
; Reinstalling a newer build over an old one replaces files in place
UsePreviousAppDir=yes
DefaultDirName={autopf}\MySpotify
DefaultGroupName=MySpotify
DisableProgramGroupPage=yes
LicenseFile=..\build\app\LICENSE
SetupIconFile=..\build\app\icon.ico
UninstallDisplayIcon={app}\MySpotify.exe
OutputDir=dist
OutputBaseFilename=MySpotify-{#MyAppVersion}-windows-x64-setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
MinVersion=10.0
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
VersionInfoVersion={#MyAppVersion}
VersionInfoDescription=MySpotify installer
VersionInfoProductName=MySpotify
VersionInfoProductVersion={#MyAppVersion}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
; 官方发行的 Inno Setup 自带非官方语言包；若目标环境的
; Languages 目录没有中文文件，预处理器会跳过这一行，仅保留英文界面。
#ifexist "compiler:Languages\ChineseSimplified.isl"
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"
#endif

[Tasks]
Name: "desktopicon"; \
    Description: "{cm:CreateDesktopIcon}"; \
    GroupDescription: "{cm:AdditionalIcons}"; \
    Flags: unchecked

[Files]
Source: "..\build\app\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\MySpotify"; Filename: "{app}\MySpotify.exe"
Name: "{autodesktop}\MySpotify"; Filename: "{app}\MySpotify.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\MySpotify.exe"; \
    Description: "{cm:LaunchProgram,MySpotify}"; \
    Flags: nowait postinstall skipifsilent

[Code]
const
  WebView2ClientId = '{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';
  WebView2BootstrapperUrl = 'https://go.microsoft.com/fwlink/?linkid=2124701';
  WebView2HelpUrl = 'https://developer.microsoft.com/microsoft-edge/webview2/';

function EdgeUpdatePv(Root: Integer; SubKey: String): String;
var
  Pv: String;
begin
  Result := '';
  if RegQueryStringValue(Root, SubKey + '\' + WebView2ClientId, 'pv', Pv) then
    if Pv <> '' then
      Result := Pv;
end;

{ Detect the WebView2 Runtime the same way the official detection guidance
  describes: an EdgeUpdate Clients key with a non-empty "pv" value. }
function WebView2Installed: Boolean;
var
  Pv: String;
begin
  Pv := EdgeUpdatePv(HKLM, 'SOFTWARE\Microsoft\EdgeUpdate\Clients');
  if Pv = '' then
    Pv := EdgeUpdatePv(HKLM, 'SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients');
  if Pv = '' then
    Pv := EdgeUpdatePv(HKCU, 'SOFTWARE\Microsoft\EdgeUpdate\Clients');
  Result := Pv <> '';
end;

function DownloadProgressCallback(const Url: String; const Downloaded, Total: Int64;
  const ProgressText: String): Boolean;
begin
  Result := True; { keep downloading }
end;

{ The runtime installer is fetched at install time instead of being embedded:
  fwlink 2124701 serves the ~295 MB standalone WebView2 runtime, which would
  bloat this ~5 MB installer if bundled. Most Windows 11 systems already ship
  WebView2, so the download only happens when it is actually missing. }
procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  BootstrapperFile: String;
begin
  if CurStep <> ssPostInstall then
    Exit;
  if WebView2Installed then
  begin
    Log('WebView2 Runtime already installed, skipping bootstrapper');
    Exit;
  end;
  BootstrapperFile := ExpandConstant('{tmp}\MicrosoftEdgeWebview2Setup.exe');
  try
    Log('WebView2 Runtime not found, downloading Microsoft Evergreen installer');
    DownloadTemporaryFile(WebView2BootstrapperUrl, 'MicrosoftEdgeWebview2Setup.exe', '',
      @DownloadProgressCallback);
  except
    Log('WebView2 download failed: ' + GetExceptionMessage);
    MsgBox('Failed to download the WebView2 Runtime installer.' #13#10
      'MySpotify needs the WebView2 Runtime to run. Please install it manually from:' #13#10
      WebView2HelpUrl, mbError, MB_OK);
    Exit;
  end;
  Log('Running WebView2 installer silently');
  Exec(BootstrapperFile, '/silent /install', '', SW_SHOW, ewWaitUntilTerminated, ResultCode);
  Log(Format('WebView2 installer exit code: %d', [ResultCode]));
  if ResultCode <> 0 then
    MsgBox('The WebView2 Runtime installer returned an error (' + IntToStr(ResultCode) + ').' #13#10
      'Please install it manually from:' #13#10 WebView2HelpUrl, mbError, MB_OK);
end;
