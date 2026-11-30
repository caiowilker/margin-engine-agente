; ============================================================
; Margin Engine — Instalador Enterprise (Inno Setup 6+)
;
; Assistente: Bem-vindo → Licença → Pasta → Instalação → Concluído
; Linguagem do produto: apenas "Margin Engine" (sem termos internos).
;
; Modos (mesmo executável):
;   Instalar   — padrão
;   Reparar    — /MODE=repair ou opção na tela de tarefas
;   Atualizar  — /MODE=update ou upgrade automático
;   Desinstalar — /MODE=uninstall
;
; Build: npm run sync:windows-build → prepare-build.ps1 -Compile
; Saída: output\Margin-Engine-Setup-<versão>.exe
; ============================================================

#define MyAppName "Margin Engine"
#define MyAppVersion "1.0.246"
#define MyAppPublisher "Margin Engine"
#define MyAppCompany "Margin Engine"
#define MyAppURL "https://marginengine.com.br"
#define MyAppCopyright "Copyright (C) 2026 Margin Engine. Todos os direitos reservados."
#define MyAppDescription "Agente local do Margin Engine para PDV, impressão e documentos fiscais."
#define MyInstallDir "Margin Engine"
#define MarginDataRoot "{commonappdata}\MarginEngine"
#define MyAppId "C7E3A1D2-4F5B-4E6A-9D0C-1B2A3C4D5E6F"

[Setup]
AppId={{{#MyAppId}}}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
AppCopyright={#MyAppCopyright}
VersionInfoCompany={#MyAppCompany}
VersionInfoDescription={#MyAppDescription}
VersionInfoProductName={#MyAppName}
VersionInfoProductVersion={#MyAppVersion}
VersionInfoVersion={#MyAppVersion}
VersionInfoCopyright={#MyAppCopyright}
VersionInfoTextVersion={#MyAppVersion}
DefaultDirName={autopf}\{#MyInstallDir}
UsePreviousAppDir=yes
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=no
OutputDir=output
OutputBaseFilename=Margin-Engine-Setup-{#MyAppVersion}
Compression=lzma2/fast
; Non-solid: extract/update bem mais rápido com milhares de arquivos (vs solid block).
SolidCompression=no
LZMAUseSeparateProcess=yes
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
PrivilegesRequired=admin
; Fecha processos que travam arquivos ao atualizar sobre instalação existente
CloseApplications=yes
CloseApplicationsFilter=*.exe,node.exe
RestartApplications=no
; Nunca pedir reboot do Windows — o serviço SCM sobe sozinho (start=auto + recovery).
RestartIfNeededByRun=no
AlwaysRestart=no
WizardStyle=modern
LicenseFile=LICENSE.txt
UninstallDisplayName={#MyAppName}
SetupIconFile=assets\margin-engine.ico
UninstallDisplayIcon={app}\app\assets\margin-engine.ico
ChangesEnvironment=no
MinVersion=10.0
DisableDirPage=no
DisableReadyPage=yes
ShowLanguageDialog=no
; Caixa: Setup.exe /VERYSILENT /MODE=update (sem wizard)

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "Criar atalho do Margin Engine na Área de Trabalho"; GroupDescription: "Atalhos:"; Flags: unchecked
Name: "repairmode"; Description: "Reparar instalação (serviço, atalhos, firewall e dependências)"; GroupDescription: "Manutenção:"; Flags: unchecked

[Files]
; nocompression em binários já compactados (node.exe, DLLs) — extract sem LZMA.
; frontend .br/.gz são para CDN; o agente serve o arquivo original.
; Schemas XSD + node_modules: vendor\*.zip (nocompression) — não milhares de creates no Inno.
; Excludes data\* = só app\data; Schemas excluídos explicitamente (vão no ZIP).
; PosPrinter/DLLs: sem skipifsourcedoesntexist — compile falha se o prepare-build não rodou.
Source: "dist\node\*"; DestDir: "{app}\node"; Flags: ignoreversion recursesubdirs createallsubdirs nocompression; Excludes: "CHANGELOG.md,README.md,install_tools.bat,node_modules\npm\docs\*,node_modules\npm\man\*"
Source: "dist\app\*"; DestDir: "{app}\app"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "*.off\*,node_modules\*,vendor\*,data\*,daemon\*,frontend-dist\*,templates\*,tmp\*,dist\*,.cursor\*,.env,*.pfx,*.p12,*.pem,*.key,homolog-acbrlib\*,test\*,.git\*,RESULTADO-*.md,*.log,*.db,*.db-shm,*.db-wal,acbrlib\lib\*,acbrlib\data\Schemas\*,posprinter\lib\*"
Source: "dist\app\vendor\node_modules.zip"; DestDir: "{app}\app\vendor"; Flags: ignoreversion nocompression
Source: "dist\app\vendor\node_modules.stamp"; DestDir: "{app}\app\vendor"; Flags: ignoreversion
Source: "dist\app\vendor\schemas.zip"; DestDir: "{app}\app\vendor"; Flags: ignoreversion nocompression
Source: "dist\app\vendor\schemas.stamp"; DestDir: "{app}\app\vendor"; Flags: ignoreversion
Source: "dist\app\acbrlib\lib\*"; DestDir: "{app}\app\acbrlib\lib"; Flags: ignoreversion recursesubdirs createallsubdirs nocompression
Source: "dist\app\posprinter\lib\*"; DestDir: "{app}\app\posprinter\lib"; Flags: ignoreversion recursesubdirs createallsubdirs nocompression
; INI padrão só se ainda não existir (não sobrescreve config do caixa):
Source: "dist\app\acbrlib\data\config\ACBrNFeServicos.ini"; DestDir: "{app}\app\acbrlib\data\config"; Flags: ignoreversion onlyifdoesntexist skipifsourcedoesntexist
Source: "dist\app\acbrlib\data\config\acbrlib.ini"; DestDir: "{app}\app\acbrlib\data\config"; Flags: ignoreversion onlyifdoesntexist skipifsourcedoesntexist
Source: "dist\app\data\acbrlib.ini"; DestDir: "{app}\app\data"; Flags: ignoreversion onlyifdoesntexist skipifsourcedoesntexist
Source: "dist\app\.env.example"; DestDir: "{app}\app"; DestName: ".env.example"; Flags: ignoreversion
Source: "dist\app\frontend-dist\*"; DestDir: "{app}\app\frontend-dist"; Flags: recursesubdirs createallsubdirs ignoreversion; Excludes: "*.br,*.gz"
Source: "dist\app\templates\*"; DestDir: "{app}\app\templates"; Flags: recursesubdirs createallsubdirs ignoreversion skipifsourcedoesntexist
Source: "LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "assets\margin-engine.ico"; DestDir: "{app}\app\assets"; Flags: ignoreversion

[Dirs]
Name: "{app}\app\data"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\cert"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\balanca"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\balanca\carga"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\balanca\manual"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Logs"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Config"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Backup"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Fiscal"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Fiscal\XML"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Fiscal\PDF"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Temp"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Cache"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\Diagnostics"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\storage"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\storage\produtos"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\spool"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\impressao"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\fila"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\data"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\acbr"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\acbr\xml"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\acbr\pdf"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\acbr\logs"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\acbr\config"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\acbr\ini"; Permissions: users-modify; Flags: uninsneveruninstall
Name: "{#MarginDataRoot}\acbr\backup"; Permissions: users-modify; Flags: uninsneveruninstall

[Icons]
Name: "{group}\Margin Engine"; Filename: "{app}\app\scripts\open-pdv.cmd"; WorkingDir: "{app}\app"; IconFilename: "{app}\app\assets\margin-engine.ico"; Comment: "Abrir Margin Engine em http://localhost:9100/"
Name: "{commondesktop}\Margin Engine"; Filename: "{app}\app\scripts\open-pdv.cmd"; WorkingDir: "{app}\app"; IconFilename: "{app}\app\assets\margin-engine.ico"; Comment: "Abrir Margin Engine em http://localhost:9100/"; Tasks: desktopicon

[Run]
Filename: "{app}\node\node.exe"; Parameters: """{app}\app\scripts\installer-bootstrap.js"" ""{app}\app"" --mode={code:GetBootstrapMode}{code:GetBootstrapFlags} --npm={app}\node\npm.cmd"; WorkingDir: "{app}\app"; Flags: runhidden waituntilterminated; StatusMsg: "Iniciando o Margin Engine..."

[UninstallRun]
Filename: "{app}\node\node.exe"; Parameters: """{app}\app\install-service.js"" --uninstall"; WorkingDir: "{app}\app"; Flags: runhidden waituntilterminated; RunOnceId: "RemoverServicoMarginEngine"

[UninstallDelete]
Type: filesandordirs; Name: "{app}\app\node_modules"
Type: filesandordirs; Name: "{app}\app\vendor"
Type: filesandordirs; Name: "{app}\app\acbrlib\data\Schemas"
Type: filesandordirs; Name: "{app}\app\daemon"

[Messages]
brazilianportuguese.WelcomeLabel2=Este assistente instala o **Margin Engine** no ponto de venda.%n%nO sistema conecta impressão, documentos fiscais e operação offline ao navegador do PDV.%n%nSe já existe uma instalação, seus dados (configurações, certificados, vendas e logs) serão preservados automaticamente.%n%nAo concluir, o serviço será instalado e iniciado — não é necessário abrir o Gerenciador de Serviços do Windows.%n%nAtualização silenciosa: execute o Setup com /VERYSILENT /MODE=update.
brazilianportuguese.FinishedLabel=O Margin Engine foi instalado neste computador.%n%nO serviço local foi configurado para iniciar automaticamente com o Windows (não é necessário reiniciar o PC).%n%nO sistema deve abrir em http://localhost:9100/%n%nUse o atalho **Margin Engine** (sempre localhost) para acessar o painel e ativar o terminal de caixa.
brazilianportuguese.FinishedRestartLabel=O Margin Engine foi atualizado. O serviço reinicia sozinho — não é necessário reiniciar o Windows. Se a porta 9100 não abrir, use Reparar no instalador.

[Code]
var
  BootstrapMode: String;
  UninstallKeepData: Boolean;
  InstalledVersion: String;

function GetModeParam: String;
begin
  Result := LowerCase(Trim(ExpandConstant('{param:MODE|}')));
end;

function IsExistingInstall: Boolean;
begin
  Result := RegKeyExists(HKLM,
    'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#MyAppId}_is1');
end;

{ CompareVersion não é built-in no Pascal Script — retorna -1/0/1 como ComparePackedVersion }
function ExtractVersionPart(const S: String; PartIndex: Integer): Integer;
var
  I, DotCount: Integer;
  Part: String;
begin
  I := 1;
  DotCount := 0;
  while I <= Length(S) do
  begin
    if (DotCount = PartIndex - 1) and (S[I] >= '0') and (S[I] <= '9') then
      Break;
    if S[I] = '.' then
      Inc(DotCount);
    Inc(I);
  end;
  Part := '';
  while (I <= Length(S)) and (S[I] >= '0') and (S[I] <= '9') do
  begin
    Part := Part + S[I];
    Inc(I);
  end;
  if Part = '' then
    Result := 0
  else
    Result := StrToIntDef(Part, 0);
end;

function CompareVersion(const Version1, Version2: String): Integer;
var
  I, N1, N2: Integer;
begin
  for I := 1 to 4 do
  begin
    N1 := ExtractVersionPart(Version1, I);
    N2 := ExtractVersionPart(Version2, I);
    if N1 < N2 then
    begin
      Result := -1;
      Exit;
    end;
    if N1 > N2 then
    begin
      Result := 1;
      Exit;
    end;
  end;
  Result := 0;
end;

function GetInstalledVersion: String;
begin
  Result := '';
  if RegQueryStringValue(HKLM,
    'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#MyAppId}_is1',
    'DisplayVersion', Result) then
    Exit;
  Result := '';
end;

function StopMarginEngineService: Boolean;
var
  ErrorCode: Integer;
  NodeExe: String;
  ScriptPath: String;
  AppDir: String;
begin
  { Best-effort: não bloqueia o wizard — bootstrap e CloseApplications completam a parada. }
  Result := True;
  if (BootstrapMode <> 'install') and (BootstrapMode <> 'update') and (BootstrapMode <> 'repair') then
    Exit;
  NodeExe := ExpandConstant('{app}\node\node.exe');
  ScriptPath := ExpandConstant('{app}\app\scripts\installer-service-control.js');
  AppDir := ExpandConstant('{app}\app');
  if (not FileExists(NodeExe)) or (not FileExists(ScriptPath)) then
    Exit;
  Exec(NodeExe, '"' + ScriptPath + '" stop-preinstall "' + AppDir + '"', AppDir,
    SW_HIDE, ewWaitUntilTerminated, ErrorCode);
end;

function InitializeSetup: Boolean;
var
  UninstallString: String;
  ErrorCode: Integer;
begin
  Result := True;
  BootstrapMode := GetModeParam;

  if BootstrapMode = 'uninstall' then
  begin
    if RegQueryStringValue(HKLM,
      'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#MyAppId}_is1',
      'UninstallString', UninstallString) then
    begin
      Exec(RemoveQuotes(UninstallString), '', '', SW_SHOW, ewWaitUntilTerminated, ErrorCode);
    end
    else
      MsgBox('Margin Engine não encontrado para desinstalação.', mbInformation, MB_OK);
    Result := False;
    Exit;
  end;

  if BootstrapMode = '' then
  begin
    if IsExistingInstall then
      BootstrapMode := 'update'
    else
      BootstrapMode := 'install';
  end;

  if (BootstrapMode = 'update') or (BootstrapMode = 'repair') then
  begin
    InstalledVersion := GetInstalledVersion;
    if (InstalledVersion <> '') and (CompareVersion('{#MyAppVersion}', InstalledVersion) < 0) then
    begin
      MsgBox(
        'Não é possível instalar uma versão anterior do Margin Engine.' + #13#10 + #13#10 +
        'Versão do instalador: {#MyAppVersion}' + #13#10 +
        'Versão instalada: ' + InstalledVersion + #13#10 + #13#10 +
        'Use o instalador da mesma versão (reparo) ou de uma versão mais recente (atualização).',
        mbError, MB_OK);
      Result := False;
      Exit;
    end;
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpFinished then
    Exit;
  if CurPageID = wpSelectTasks then
  begin
    if WizardIsTaskSelected('repairmode') then
      BootstrapMode := 'repair';
  end;
end;

function InitializeUninstall: Boolean;
begin
  Result := True;
  UninstallKeepData := True;
  if MsgBox(
    'Deseja manter os dados do caixa?' + #13#10 + #13#10 +
    'Inclui configurações, certificados, banco local, XML, backup, cache, imagens e logs.' + #13#10 + #13#10 +
    '**Sim** — remove apenas o programa, o serviço e os atalhos.' + #13#10 +
    '**Não** — apaga também a pasta de dados do Margin Engine.',
    mbConfirmation, MB_YESNO or MB_DEFBUTTON1) = IDYES then
    UninstallKeepData := True
  else
    UninstallKeepData := False;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataRoot: String;
begin
  if (CurUninstallStep = usPostUninstall) and (not UninstallKeepData) then
  begin
    DataRoot := ExpandConstant('{commonappdata}\MarginEngine');
    if DirExists(DataRoot) then
    begin
      if MsgBox(
        'Confirma apagar permanentemente os dados em:' + #13#10 + DataRoot + '?',
        mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      begin
        DelTree(DataRoot, True, True, True);
      end;
    end;
  end;
end;

function GetBootstrapMode(Param: String): String;
begin
  Result := BootstrapMode;
end;

function GetBootstrapFlags(Param: String): String;
begin
  { Sempre serviço+firewall. --open só em wizard interativo (não /SILENT|/VERYSILENT). }
  Result := ' --service --firewall';
  if not WizardSilent then
    Result := Result + ' --open';
  if WizardIsTaskSelected('desktopicon') then
    Result := Result + ' --desktop';
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  NeedsRestart := False;
  StopMarginEngineService;
end;

function ReadDiagnosticReport: String;
var
  ReportPath: String;
  Lines: TArrayOfString;
  I: Integer;
  ExitFailed: Boolean;
begin
  Result := '';
  ExitFailed := False;
  { Código de saída do bootstrap desta execução }
  ReportPath := ExpandConstant('{app}\app\data\install-bootstrap-exit.txt');
  if FileExists(ReportPath) then
  begin
    if LoadStringsFromFile(ReportPath, Lines) then
    begin
      if (GetArrayLength(Lines) > 0) and (Trim(Lines[0]) <> '0') then
      begin
        ExitFailed := True;
        Result := 'A configuração pós-instalação falhou (código ' + Trim(Lines[0]) + ').' + #13#10;
      end;
    end;
  end;
  { Falha desta execução — nunca misturar com relatório OK antigo do ProgramData. }
  ReportPath := ExpandConstant('{app}\app\data\install-bootstrap-error.txt');
  if FileExists(ReportPath) then
  begin
    if LoadStringsFromFile(ReportPath, Lines) then
    begin
      Result := 'Configuração pós-instalação incompleta:' + #13#10;
      for I := 0 to GetArrayLength(Lines) - 1 do
      begin
        if I > 0 then
          Result := Result + #13#10;
        Result := Result + Lines[I];
      end;
      Exit;
    end;
  end;
  if ExitFailed then
    Exit;
  ReportPath := ExpandConstant('{#MarginDataRoot}\Diagnostics\install-last-report.txt');
  if FileExists(ReportPath) then
  begin
    if LoadStringsFromFile(ReportPath, Lines) then
    begin
      for I := 0 to GetArrayLength(Lines) - 1 do
      begin
        if I > 0 then
          Result := Result + #13#10;
        Result := Result + Lines[I];
      end;
      Exit;
    end;
  end;
  ReportPath := ExpandConstant('{app}\app\data\install-last-report.txt');
  if FileExists(ReportPath) then
  begin
    if LoadStringsFromFile(ReportPath, Lines) then
    begin
      for I := 0 to GetArrayLength(Lines) - 1 do
      begin
        if I > 0 then
          Result := Result + #13#10;
        Result := Result + Lines[I];
      end;
      Exit;
    end;
  end;
  Result := '';
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Report: String;
begin
  if CurStep = ssDone then
  begin
    Report := ReadDiagnosticReport;
    if (Pos('ATENÇÃO', Report) > 0) or
       (Pos('incompleta', Report) > 0) or
       (Pos('Problemas encontrados', Report) > 0) or
       (Pos('pós-instalação falhou', Report) > 0) then
      MsgBox(Report, mbError, MB_OK);
  end;
end;

function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
var
  ModeLabel: String;
begin
  if BootstrapMode = 'repair' then
    ModeLabel := 'Reparar instalação existente'
  else if BootstrapMode = 'update' then
    ModeLabel := 'Atualizar Margin Engine (dados preservados)'
  else
    ModeLabel := 'Instalação nova';

  Result := '';
  if MemoDirInfo <> '' then
    Result := Result + MemoDirInfo + NewLine + NewLine;
  if MemoTasksInfo <> '' then
    Result := Result + MemoTasksInfo + NewLine + NewLine;

  Result := Result +
    'Modo: ' + ModeLabel + NewLine + NewLine +
    'Produto: Margin Engine {#MyAppVersion}' + NewLine +
    'Editor: {#MyAppPublisher}' + NewLine + NewLine +
    'Dados do caixa: ' + ExpandConstant('{commonappdata}\MarginEngine') +
    ' (preservados na atualização e desinstalação padrão)' + NewLine + NewLine +
    'Ao concluir: serviço instalado, firewall configurado, sistema aberto no navegador.';
end;
