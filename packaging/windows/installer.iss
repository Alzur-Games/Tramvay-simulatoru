; Tramvay Problemi — Windows quraşdırıcısı (Inno Setup 6)
; GitHub Actions (.github/workflows/windows-installer.yml) tərəfindən yığılır:
;   iscc /DAppVersion=1.0.1 /DSrcDir=<exe və pck olan qovluq> installer.iss

#ifndef AppVersion
  #define AppVersion "1.3.1"
#endif
; /DLite=1 — Yüngül versiya (daxili/zəif videokartlar). Eyni AppId: biri digərinin üstünə quraşdırılır.
#ifdef Lite
  #define Variant " (Yüngül)"
  #define FileTag "windows-yungul-setup"
#else
  #define Variant ""
  #define FileTag "windows-setup"
#endif
#ifndef SrcDir
  #define SrcDir "game"
#endif

[Setup]
AppId={{7C3E2A61-5B9D-4E0F-9A7B-2F1D8C6E4A30}
AppName=Tramvay Problemi
AppVersion={#AppVersion}
AppVerName=Tramvay Problemi{#Variant} {#AppVersion}
AppPublisher=Alzur-Games
AppPublisherURL=https://alzur-games.github.io/Tramvay-simulatoru/
AppSupportURL=https://github.com/Alzur-Games/Tramvay-simulatoru/issues
AppUpdatesURL=https://github.com/Alzur-Games/Tramvay-simulatoru/releases
DefaultDirName={autopf}\Tramvay Problemi
DefaultGroupName=Tramvay Problemi
DisableProgramGroupPage=yes
LicenseFile=..\..\LICENSE
OutputDir=..\..\builds\release
OutputBaseFilename=TramvayProblemi-v{#AppVersion}-{#FileTag}
SetupIconFile=..\..\trolley-simulator\icon.ico
UninstallDisplayIcon={app}\TramvayProblemi.exe
UninstallDisplayName=Tramvay Problemi{#Variant}
Compression=lzma2/max
SolidCompression=yes
LZMANumBlockThreads=4
DiskSpanning=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
WizardStyle=modern

[Languages]
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SrcDir}\TramvayProblemi.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SrcDir}\TramvayProblemi.pck"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion

[Icons]
Name: "{group}\Tramvay Problemi"; Filename: "{app}\TramvayProblemi.exe"; WorkingDir: "{app}"
Name: "{group}\{cm:UninstallProgram,Tramvay Problemi}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Tramvay Problemi"; Filename: "{app}\TramvayProblemi.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\TramvayProblemi.exe"; Description: "{cm:LaunchProgram,Tramvay Problemi}"; Flags: nowait postinstall skipifsilent
