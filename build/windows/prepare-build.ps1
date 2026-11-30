# Prepara C:\build\pdv-agente antes de compilar o instalador Inno Setup
# Uso (PowerShell):
#   cd C:\build\pdv-agente
#   .\prepare-build.ps1
#   .\prepare-build.ps1 -Compile
#Requires -Version 5.1
param(
    [switch]$Compile,
    [switch]$SkipNpm
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$App = Join-Path $Root "dist\app"
$Node = Join-Path $Root "dist\node"
$Iss = Join-Path $Root "pdv-agente-installer.iss"
$OutputDir = Join-Path $Root "output"

function Assert-Path([string]$Path, [string]$Hint) {
    if (-not (Test-Path $Path)) {
        Write-Error "Ausente: $Path`n$Hint"
    }
}

function Count-Xsd([string]$Dir) {
    if (-not (Test-Path $Dir)) { return 0 }
    return @(Get-ChildItem -Path $Dir -Filter "*.xsd" -Recurse -File -ErrorAction SilentlyContinue).Count
}

Write-Host ""
Write-Host "======================================================"
Write-Host "  PDV Margin Engine - Preparar build Windows"
Write-Host "======================================================"
Write-Host ""

Assert-Path $App "Sincronize o repo: npm run sync:windows-build (WSL) ou .\scripts\sync-windows-build.ps1"
Assert-Path (Join-Path $Node "node.exe") "Copie Node.js portatil x64 para dist\node\ (ou extraia node.zip)"
# npm.cmd usa o Node portatil para o CLI, mas scripts de instalacao do npm
# resolvem `node` pelo PATH. Sem isto podem pegar outro Node do Windows e
# compilar addons nativos para um ABI diferente do runtime distribuido.
$env:Path = "$Node;$env:Path"
$nodePortatil = & (Join-Path $Node "node.exe") --version
$nodeScripts = & node --version
if ($nodeScripts -ne $nodePortatil) {
    throw "Node de npm scripts ($nodeScripts) difere do portatil ($nodePortatil)"
}
Write-Host "[OK] npm scripts usam Node portatil $nodePortatil"
Assert-Path (Join-Path $App "acbrlib\lib\ACBrNFe64.dll") "DLL fiscal em dist\app\acbrlib\lib\"
Assert-Path (Join-Path $App "acbrlib\lib\ACBrNFSe64.dll") "DLL NFS-e em dist\app\acbrlib\lib\ACBrNFSe64.dll"
Assert-Path (Join-Path $App "posprinter\lib\ACBrPosPrinter64.dll") "DLL impressora em dist\app\posprinter\lib\"
Assert-Path (Join-Path $App "print\printerBootstrap.js") "printerBootstrap ausente - rode sync:windows-build"
Assert-Path (Join-Path $App "fiscal\nfse\nfseLib.js") "modulo NFS-e ausente - rode sync:windows-build"
Assert-Path (Join-Path $App "assets\margin-engine.ico") "Icone assets\margin-engine.ico - rode node scripts/build-installer-icon.js"
Assert-Path $Iss "Execute sync - copia pdv-agente-installer.iss para esta pasta"

$schemaCount = Count-Xsd (Join-Path $App "acbrlib\data\Schemas")
if ($schemaCount -lt 10) {
    Write-Error "Schemas XSD insuficientes ($schemaCount) em dist\app\acbrlib\data\Schemas - rode sync:windows-build"
}
Write-Host "[OK] Schemas XSD: $schemaCount arquivo(s)"

$nfseSchemaCount = Count-Xsd (Join-Path $App "acbrlib\data\Schemas\NFSe")
if ($nfseSchemaCount -lt 50) {
    Write-Error "Schemas NFS-e insuficientes ($nfseSchemaCount) em dist\app\acbrlib\data\Schemas\NFSe - rode sync:windows-build"
}
Write-Host "[OK] Schemas NFS-e: $nfseSchemaCount arquivo(s)"

$pkg = Get-Content (Join-Path $App "package.json") -Raw | ConvertFrom-Json
$versionScript = Join-Path $App "scripts\sync-installer-version.js"
if (Test-Path $versionScript) {
    & node $versionScript $Iss
}
$issText = Get-Content $Iss -Raw
$expectedDefine = '#define MyAppVersion "' + $pkg.version + '"'
if ($issText -notmatch [regex]::Escape($expectedDefine)) {
    Write-Warning "MyAppVersion no .iss desatualizado - package.json = $($pkg.version)"
    Write-Host "      Ajuste manualmente ou rode sync para copiar o .iss do repo"
}

$frontIndex = Join-Path $App "frontend-dist\index.html"
if (Test-Path $frontIndex) {
    Write-Host "[OK] frontend-dist - PDV offline + /api-proxy em :9100"
} else {
    Write-Error "frontend-dist ausente - rode sync:windows-build com build do margin-engine-front"
}

if (-not $SkipNpm) {
    Push-Location $App
    Write-Host "==> npm ci --omit=dev"
    & (Join-Path $Node "npm.cmd") ci --omit=dev
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    Write-Host "==> npm rebuild better-sqlite3"
    & (Join-Path $Node "npm.cmd") rebuild better-sqlite3
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $koffi = Join-Path $App "node_modules\koffi\package.json"
    if (-not (Test-Path $koffi)) {
        Write-Error "koffi ausente apos npm ci - ACBr PosPrinter nao carrega (prebuild Windows)"
    }
    $koffiNode = Join-Path $App "node_modules\koffi\build\koffi\win32_x64\koffi.node"
    if (-not (Test-Path $koffiNode)) {
        Write-Error "koffi.node win32_x64 ausente - npm ci incompleto; PosPrinter cai no fallback native"
    }
    Write-Host '[OK] koffi + win32_x64/koffi.node (FFI PosPrinter sem VS Build Tools)'
    Pop-Location
} else {
    $sqlite = Join-Path $App "node_modules\better-sqlite3\build\Release\better_sqlite3.node"
    if (-not (Test-Path $sqlite)) {
        Write-Error "node_modules nativo ausente - execute prepare-build.ps1 sem -SkipNpm antes de compilar"
    }
}

$frontDir = Join-Path $App "frontend-dist"
if (Test-Path $frontDir) {
    Get-ChildItem -Path $frontDir -Recurse -Include *.br,*.gz -File -ErrorAction SilentlyContinue |
        Remove-Item -Force
    Write-Host "[OK] frontend-dist sem .br/.gz"
}

$speedJs = Join-Path $App "scripts\installerSpeed.js"
Assert-Path $speedJs "scripts/installerSpeed.js - sync incompleto; o bootstrap do .exe quebra"

Push-Location $App
Write-Host "==> npm run manifest (payload final, sem .br/.gz)"
& (Join-Path $Node "npm.cmd") run manifest
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

@{
    version = $pkg.version
    builtAt = (Get-Date).ToUniversalTime().ToString("o")
    installerAppId = "C7E3A1D2-4F5B-4E6A-9D0C-1B2A3C4D5E6F"
    installDir = "Margin Engine"
} | ConvertTo-Json | Set-Content -Encoding UTF8 (Join-Path $App "BUILD_STAMP.json")

Write-Host "==> assert-installer-payload"
& (Join-Path $Node "node.exe") (Join-Path $App "scripts\assert-installer-payload.js") $App
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "==> pack vendor bundles (node_modules + schemas → ZIP)"
& (Join-Path $Node "node.exe") (Join-Path $App "scripts\installer-payload-bundle.js") pack $App
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Assert-Path (Join-Path $App "vendor\node_modules.zip") "vendor\node_modules.zip apos pack"
Assert-Path (Join-Path $App "vendor\schemas.zip") "vendor\schemas.zip apos pack"
$nmZip = Get-Item (Join-Path $App "vendor\node_modules.zip")
$schZip = Get-Item (Join-Path $App "vendor\schemas.zip")
if ($nmZip.Length -lt 1MB) { Write-Error "node_modules.zip suspeito ($($nmZip.Length) bytes)" }
if ($schZip.Length -lt 100KB) { Write-Error "schemas.zip suspeito ($($schZip.Length) bytes)" }
Write-Host ("[OK] vendor bundles: nm={0:N1} MB schemas={1:N1} MB" -f ($nmZip.Length/1MB), ($schZip.Length/1MB))

# Round-trip: extract em pasta temp e assert natives (qualidade extrema do payload).
$probe = Join-Path $env:TEMP ("me-bundle-probe-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $probe | Out-Null
$probeVendor = Join-Path $probe "vendor"
New-Item -ItemType Directory -Force -Path $probeVendor | Out-Null
try {
    Copy-Item -Path (Join-Path $App "vendor\*") -Destination $probeVendor -Force
    Copy-Item (Join-Path $App "package.json") $probe -Force
    if (-not (Test-Path (Join-Path $probeVendor "node_modules.zip"))) {
        Write-Error "probe: vendor/node_modules.zip nao copiado"
    }
    if (-not (Test-Path (Join-Path $probeVendor "schemas.zip"))) {
        Write-Error "probe: vendor/schemas.zip nao copiado"
    }
    & (Join-Path $Node "node.exe") (Join-Path $App "scripts\installer-payload-bundle.js") ensure $probe
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $sqlite = Join-Path $probe "node_modules\better-sqlite3\build\Release\better_sqlite3.node"
    $koffi = Join-Path $probe "node_modules\koffi\build\koffi\win32_x64\koffi.node"
    if (-not (Test-Path $sqlite)) { Write-Error "probe extract: better_sqlite3.node ausente" }
    if (-not (Test-Path $koffi)) { Write-Error "probe extract: koffi.node ausente" }
    $schemaNfe = Join-Path $probe "acbrlib\data\Schemas\NFe"
    if (-not (Test-Path $schemaNfe)) { Write-Error "probe extract: Schemas/NFe ausente" }
    $xsdCount = @(Get-ChildItem -Path (Join-Path $probe "acbrlib\data\Schemas") -Filter "*.xsd" -Recurse -File -ErrorAction SilentlyContinue).Count
    if ($xsdCount -lt 60) { Write-Error "probe extract: poucos XSD ($xsdCount)" }
    Write-Host "[OK] round-trip extract do bundle (sqlite+koffi+schemas=$xsdCount)"
} finally {
    $probeFull = [IO.Path]::GetFullPath($probe).TrimEnd('\')
    $tempFull = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')
    if (-not $probeFull.StartsWith($tempFull + '\', [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($probeFull) -notmatch '^me-bundle-probe-[0-9a-f]{32}$') {
        throw "Caminho temporario invalido para limpeza: $probeFull"
    }
    if (Test-Path -LiteralPath $probeFull) {
        $probeItem = Get-Item -LiteralPath $probeFull -Force
        if ($probeItem.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Caminho temporario e um link: $probeFull"
        }
        Remove-Item -LiteralPath $probeFull -Recurse -Force
    }
}
if (-not $SkipNpm) {
    Write-Host "==> npm run predeploy"
    & (Join-Path $Node "npm.cmd") run predeploy
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "predeploy reportou avisos - revise antes de distribuir o .exe"
    }
}
Pop-Location

$inno = @(
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles}\Inno Setup 6\ISCC.exe",
    "${env:LOCALAPPDATA}\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1

Write-Host ""
Write-Host "======================================================"
Write-Host "  Preparacao concluida (v$($pkg.version))"
Write-Host "======================================================"

if ($Compile) {
    if (-not $inno) {
        Write-Error "Inno Setup 6 (ISCC.exe) nao encontrado"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    Write-Host "==> Compilando instalador..."
    & $inno $Iss
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $exe = Join-Path $OutputDir "Margin-Engine-Setup-$($pkg.version).exe"
    if (-not (Test-Path $exe)) {
        $legacy = Join-Path $OutputDir "PDV-Agente-Setup-$($pkg.version).exe"
        if (Test-Path $legacy) { $exe = $legacy }
    }
    if (Test-Path $exe) {
        Write-Host ""
        Write-Host "OK - $exe"
        $signScript = Join-Path $Root "sign-installer.ps1"
        if (Test-Path $signScript) {
            & $signScript -ExePath $exe
        }
    }
} elseif ($inno) {
    Write-Host "  Compilar:"
    Write-Host "    .\prepare-build.ps1 -Compile"
    Write-Host "  ou:"
    Write-Host ('    & "{0}" "{1}"' -f $inno, $Iss)
    Write-Host ("  Saida: output\Margin-Engine-Setup-{0}.exe" -f $pkg.version)
} else {
    Write-Host "  Inno Setup 6 nao encontrado - instale ou abra pdv-agente-installer.iss no IDE"
}
Write-Host ""
