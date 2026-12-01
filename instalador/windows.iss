; Instalador de Windows (Inno Setup 6). Lo usa el workflow de GitHub Actions:
;   iscc /DVersion=1.0.0 instalador\windows.iss
#ifndef Version
  #define Version "1.0.0"
#endif

[Setup]
AppId={{6F1B7C1E-3A8D-4C55-9A0E-5D2B8E7C4A11}
AppName=Gestor de Licencias
AppVersion={#Version}
AppPublisher=Mariano Fernández
DefaultDirName={autopf}\Gestor de Licencias
DefaultGroupName=Gestor de Licencias
DisableProgramGroupPage=yes
OutputDir=..\build\instalador
OutputBaseFilename=GestorLicencias-{#Version}-windows-instalador
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequiredOverridesAllowed=dialog
UninstallDisplayIcon={app}\gestor_licencias.exe
SetupIconFile=..\windows\runner\resources\app_icon.ico

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "escritorio"; Description: "Crear un acceso directo en el escritorio"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Gestor de Licencias"; Filename: "{app}\gestor_licencias.exe"
Name: "{autodesktop}\Gestor de Licencias"; Filename: "{app}\gestor_licencias.exe"; Tasks: escritorio

[Run]
Filename: "{app}\gestor_licencias.exe"; Description: "Abrir Gestor de Licencias"; Flags: nowait postinstall skipifsilent
