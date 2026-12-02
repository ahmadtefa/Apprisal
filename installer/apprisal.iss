; Apprisal - Windows installer. The app is local-first: nothing else is bundled.
#define AppName "Apprisal"
#define AppVersion "0.1.0"

[Setup]
AppId={{8E2C1B77-4F2A-4A0E-9C3B-2D6A5B1C7E10}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Apprisal
DefaultDirName={autopf}\Apprisal
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=Apprisal-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayName={#AppName}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: checkedonce

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\apprisal.exe"
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\apprisal.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\apprisal.exe"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
