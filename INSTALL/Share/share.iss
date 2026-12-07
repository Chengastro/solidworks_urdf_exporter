#define Dir "..\..\SW2URDF\bin\Share"
#define Name "SW2URDF-2024-x64-Share"
#define Label "SolidWorks To URDF (community inertia fix)"
#define Ver GetFileVersion(SourcePath + Dir + "\SW2URDF.dll")
#define Hash GetSHA256OfFile(SourcePath + Dir + "\SW2URDF.dll")
[Setup]
AppId={{E43E85A9-071D-430A-91B2-84B7AB923170}
AppName=SolidWorks To URDF
AppVerName={#Label} {#Ver}
AppVersion={#Ver}
VersionInfoVersion={#Ver}
DefaultDirName={code:DefaultFolder}
InfoBeforeFile=share-info.txt
UsePreviousAppDir=yes
DisableDirPage=auto
DisableProgramGroupPage=yes
UninstallLogMode=append
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
OutputDir=..\outputs
OutputBaseFilename={#Name}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=no
RestartApplications=no
AlwaysShowDirOnReadyPage=yes
[Files]
Source: "{code:ToolsDll}"; DestDir: "{app}"; Flags: external ignoreversion; ExternalSize: 22000
Source: "..\..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "share\使用说明.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "share\licenses\*.txt"; DestDir: "{app}\licenses"; Flags: ignoreversion
Source: "{#Dir}\CsvHelper.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Dir}\log4net.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Dir}\MathNet.Numerics.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Dir}\SW2URDF.png"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Dir}\images\*.png"; DestDir: "{app}\images"; Flags: ignoreversion
Source: "{#Dir}\SW2URDF.dll"; DestDir: "{app}"; Flags: ignoreversion; AfterInstall: RegisterNew
[UninstallRun]
Filename: "{win}\Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe"; Parameters: """{app}\SW2URDF.dll"" /unregister"; Flags: runhidden; RunOnceId: "RemoveSW2URDF"; Check: FreshInstall
[Code]
const
  UninstallRoot = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\';
  Original = '{E43E85A9-071D-430A-91B2-84B7AB923170}_is1';
  Guid = '{65C9FC17-6A74-45A3-8F84-55185900275D}';
  Key = 'SOFTWARE\Classes\CLSID\' + Guid + '\InprocServer32';
  Startup = 'Software\SolidWorks\AddInsStartup\' + Guid;
var
  Existing, HadStartup, RemovedOld, RegisteredNew: Boolean;
  OldStartup: Cardinal;
  DllPath, OldHash: String;

function SolidWorksFolder: String;
begin
  if not RegQueryStringValue(HKLM64,'SOFTWARE\SolidWorks\SOLIDWORKS 2024\Setup','SolidWorks Folder',Result) then
    Result := '';
end;

function DefaultFolder(param: String): String;
begin
  Result := SolidWorksFolder;
  if Result = '' then Result := ExpandConstant('{autopf}');
  Result := AddBackslash(Result)+'URDFExporter';
end;

function ToolsDll(param: String): String;
begin
  Result := AddBackslash(SolidWorksFolder)+'solidworkstools.dll';
end;

function ClosedSW: Boolean;
var locator, svc, processes: Variant;
begin
  locator := CreateOleObject('WbemScripting.SWbemLocator');
  svc := locator.ConnectServer('.', 'root\CIMV2');
  processes := svc.ExecQuery('SELECT ProcessId FROM Win32_Process WHERE Name="SLDWORKS.exe"');
  Result := processes.Count = 0;
end;

function CurrentDll: String;
begin
  Result := '';
  if RegQueryStringValue(HKLM64,Key,'CodeBase',Result) then begin
    if CompareText(Copy(Result,1,8),'file:///') = 0 then Delete(Result,1,8);
    StringChangeEx(Result,'/','\',True);
    StringChangeEx(Result,'%20',' ',True);
  end;
end;

function RegAsm(remove: Boolean): Boolean;
var args: String; code: Integer;
begin
  args := '"' + DllPath + '"';
  if remove then args := args + ' /unregister' else args := args + ' /codebase';
  Result := Exec(ExpandConstant('{win}\Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe'),
                 args,ExtractFileDir(DllPath),SW_HIDE,ewWaitUntilTerminated,code);
  Result := Result and (code = 0);
end;

function FreshInstall: Boolean;
begin
  { The upstream uninstall log already unregisters the DLL at this same path. }
  Result := not Existing;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var folder, active, ver, cls, asmName: String;
    versions: TArrayOfString;
begin
  Result := '';
  if not ClosedSW then begin
    Result := 'Save your work and close SOLIDWORKS first.'; exit;
  end;
  if RegKeyExists(HKLM64,UninstallRoot+'SW2URDF-Inertia-2024-x64_is1') then begin
    Result := 'Uninstall the separate Inertia Fix edition before continuing.'; exit;
  end;
  if (SolidWorksFolder = '') or not FileExists(ToolsDll('')) then begin
    Result := 'SOLIDWORKS 2024 x64 and its solidworkstools.dll are required.'; exit;
  end;
  DllPath := ExpandConstant('{app}\SW2URDF.dll');
  Existing := RegKeyExists(HKLM64,UninstallRoot+Original);
  if Existing then begin
    if not RegQueryStringValue(HKLM64,UninstallRoot+Original,'InstallLocation',folder)
       or (CompareText(AddBackslash(folder)+'SW2URDF.dll',DllPath) <> 0) then begin
      Result := 'Select the existing SolidWorks To URDF installation directory.'; exit;
    end;
  end;
  if RegKeyExists(HKCU,'Software\Classes\CLSID\'+Guid+'\InprocServer32') then begin
    Result := 'A per-user COM registration would override this installation. Resolve it first.'; exit;
  end;
  active := CurrentDll;
  if (active <> '') and ((CompareText(active,DllPath) <> 0) or not Existing) then begin
    Result := 'Another SW2URDF registration was found at '+active+'. No changes were made.'; exit;
  end;
  if (active <> '') and not FileExists(DllPath) then begin
    Result := 'The registered DLL is missing. Repair the previous installation first.'; exit;
  end;
  if FileExists(DllPath) then begin
    OldHash := GetSHA256OfFile(DllPath);
    if not Existing or (active = '')
       or not GetVersionNumbersString(DllPath,ver)
       or not RegQueryStringValue(HKLM64,Key,'Class',cls)
       or (CompareText(cls,'SW2URDF.SW.SwAddin') <> 0)
       or not RegQueryStringValue(HKLM64,Key,'Assembly',asmName)
       or (Pos('SW2URDF, Version='+ver+',',asmName) <> 1)
       or not RegGetSubkeyNames(HKLM64,Key,versions)
       or (GetArrayLength(versions) <> 1)
       or not RegKeyExists(HKLM64,Key+'\'+ver) then begin
      Result := 'The existing installation could not be matched to a single registered SW2URDF version. Uninstall it before retrying.'; exit;
    end;
    if CompareText(OldHash,'{#Hash}') <> 0 then begin
      if SuppressibleMsgBox('Replace the installed SW2URDF '+ver+' with {#Ver}?'+#13#10+
        DllPath+#13#10+'Continue only if you trust this installed copy and have kept its installer for rollback.',
        mbConfirmation,MB_YESNO or MB_DEFBUTTON2,IDNO) <> IDYES then begin
        Result := 'Replacement was not confirmed. No files have been changed.'; exit;
      end;
    end;
  end;
  HadStartup := RegQueryDWordValue(HKCU,Startup,'',OldStartup);
end;

procedure RestoreStartup;
begin
  if HadStartup then RegWriteDWordValue(HKCU,Startup,'',OldStartup);
end;

procedure CurStepChanged(step: TSetupStep);
begin
  if (step = ssInstall) and (CurrentDll <> '') then begin
    if (CompareText(CurrentDll,DllPath) <> 0) or (CompareText(GetSHA256OfFile(DllPath),OldHash) <> 0) then
      RaiseException('The previous installation changed during setup. Restart setup.');
    if not RegAsm(True) then RaiseException('Could not unregister the previous SW2URDF.');
    RemovedOld := True;
    if CurrentDll <> '' then RaiseException('An additional SW2URDF registration exists.');
  end;
end;

procedure RegisterNew;
var versions: TArrayOfString; assembly: String;
begin
  if CompareText(GetSHA256OfFile(DllPath),'{#Hash}') <> 0 then
    RaiseException('The installed binary failed verification.');
  if not RegAsm(False) then RaiseException('SW2URDF registration failed.');
  RestoreStartup;
  if (CompareText(CurrentDll,DllPath) <> 0)
     or not RegQueryStringValue(HKLM64,Key,'Assembly',assembly)
     or (Pos('Version={#Ver},',assembly) = 0)
     or not RegKeyExists(HKLM64,'SOFTWARE\SolidWorks\Addins\'+Guid)
     or not RegGetSubkeyNames(HKLM64,Key,versions)
     or (GetArrayLength(versions) <> 1)
     or not RegKeyExists(HKLM64,Key+'\{#Ver}') then
    RaiseException('The active SW2URDF registration could not be verified. Reinstall your previous exporter.');
  RegisteredNew := True;
end;

procedure DeinitializeSetup;
begin
  if RemovedOld and not RegisteredNew then begin
    if FileExists(DllPath) and (CompareText(GetSHA256OfFile(DllPath),OldHash) = 0) then
      RegAsm(False);
    RestoreStartup;
    MsgBox('Upgrade incomplete. If needed, reinstall your previous exporter.',mbError,MB_OK);
  end;
end;

function InitializeUninstall: Boolean;
begin
  Result := ClosedSW;
  if not Result then MsgBox('Close SOLIDWORKS first.',mbError,MB_OK);
end;
