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
; Default remains per-machine (admin); the command-line override allows
; per-user installs (e.g. /CURRENTUSER) without elevation when needed.
PrivilegesRequiredOverridesAllowed=commandline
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
  WebView2InstallerUrl = 'https://go.microsoft.com/fwlink/?linkid=2124701';
  WebView2HelpUrl = 'https://developer.microsoft.com/microsoft-edge/webview2/';

var
  DownloadPage: TDownloadWizardPage;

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

{ The ~295 MB runtime installer is fetched at install time (official
  CreateDownloadPage pattern, with progress UI) instead of being embedded:
  fwlink 2124701 serves the full WebView2 standalone runtime, and most
  Windows 11 systems already ship WebView2, so the download only happens
  when it is actually missing. }
procedure InitializeWizard;
begin
  DownloadPage := CreateDownloadPage(SetupMessage(msgWizardPreparing),
    SetupMessage(msgPreparingDesc), nil);
  DownloadPage.ShowBaseNameInsteadOfUrl := True;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Error: String;
begin
  if (CurPageID = wpReady) and (not WebView2Installed) then
  begin
    DownloadPage.Clear;
    DownloadPage.Add(WebView2InstallerUrl, 'MicrosoftEdgeWebview2Setup.exe', '');
    DownloadPage.Show;
    try
      try
        DownloadPage.Download; // downloads into the temp dir
        Log('WebView2 runtime installer downloaded');
        Result := True;
      except
        if DownloadPage.AbortedByUser then
          Log('WebView2 download aborted by user.')
        else
        begin
          Error := Format('%s: %s', [DownloadPage.LastBaseNameOrUrl, GetExceptionMessage]);
          SuppressibleMsgBox(AddPeriod(Error), mbCriticalError, MB_OK, IDOK);
        end;
        Result := False;
      end;
    finally
      DownloadPage.Hide;
    end;
  end else
    Result := True;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  InstallerFile: String;
begin
  if CurStep <> ssPostInstall then
    Exit;
  if WebView2Installed then
  begin
    Log('WebView2 Runtime already installed, skipping installer');
    Exit;
  end;
  InstallerFile := ExpandConstant('{tmp}\MicrosoftEdgeWebview2Setup.exe');
  if not FileExists(InstallerFile) then
  begin
    Log('WebView2 installer not present in {tmp}, skipping execution');
    Exit;
  end;
  Log('Running WebView2 runtime installer silently');
  Exec(InstallerFile, '/silent /install', '', SW_SHOW, ewWaitUntilTerminated, ResultCode);
  Log(Format('WebView2 installer exit code: %d', [ResultCode]));
  if ResultCode <> 0 then
    MsgBox('The WebView2 Runtime installer returned an error (' + IntToStr(ResultCode) + ').' + #13#10 +
      'Please install it manually from:' + #13#10 + WebView2HelpUrl, mbError, MB_OK);
end;
