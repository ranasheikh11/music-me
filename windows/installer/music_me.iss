; Inno Setup script for the Music Me installer.
; Built by CI:  iscc /DAppVersion=1.0.7 /DSourceDir=<Release folder> /DOutDir=<where> music_me.iss
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutDir
  #define OutDir "..\..\build"
#endif

#define AppName "Music Me"
#define AppExe  "music_me.exe"

[Setup]
; Never change this id: it is how Windows knows a new setup is an update of the same app.
AppId={{6C1D3D0A-4B7E-4F6A-9E52-5B0C7A2F8E31}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Music Me
AppPublisherURL=https://ranasheikh11.github.io/music-me/
AppSupportURL=https://ranasheikh11.github.io/music-me/
AppUpdatesURL=https://ranasheikh11.github.io/music-me/#download
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
SetupIconFile=..\runner\resources\app_icon.ico
OutputDir={#OutDir}
OutputBaseFilename=MusicMe-Windows-Setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Installs just for you, no administrator prompt. The wizard still lets people pick "all users".
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; Update in place: close a running copy first, then start it again.
CloseApplications=yes
RestartApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Start {#AppName}"; Flags: nowait postinstall skipifsilent
