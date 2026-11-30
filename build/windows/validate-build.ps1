# Validacao somente leitura - nao roda npm
# Uso: cd C:\build\pdv-agente && .\validate-build.ps1
#Requires -Version 5.1
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$App = Join-Path $Root "dist\app"

$checks = @(
    @{ Path = "dist\node\node.exe"; Hint = "Node portatil" },
    @{ Path = "dist\app\package.json"; Hint = "App sincronizado" },
    @{ Path = "dist\app\index.js"; Hint = "index.js" },
    @{ Path = "dist\app\apiProxy.js"; Hint = "api-proxy (login :9100)" },
    @{ Path = "dist\app\acbrlib\lib\ACBrNFe64.dll"; Hint = "ACBrLib NFe" },
    @{ Path = "dist\app\acbrlib\lib\ACBrNFSe64.dll"; Hint = "ACBrLib NFS-e" },
    @{ Path = "dist\app\fiscal\nfse\nfseLib.js"; Hint = "Modulo NFS-e (nfseLib)" },
    @{ Path = "dist\app\posprinter\lib\ACBrPosPrinter64.dll"; Hint = "ACBr PosPrinter" },
    @{ Path = "dist\app\print\printerBootstrap.js"; Hint = "printerBootstrap" },
    @{ Path = "dist\app\print\winProcessKill.js"; Hint = "winProcessKill (RAW Win32)" },
    @{ Path = "dist\app\print\acbrPosWorkerPool.js"; Hint = "PosPrinter worker pool" },
    @{ Path = "dist\app\print\workers\acbrPosWorker.js"; Hint = "PosPrinter worker" },
    @{ Path = "dist\app\config\printEnvSchema.js"; Hint = "printEnvSchema SSOT" },
    @{ Path = "dist\app\runtime\physicalResourceLock.js"; Hint = "physicalResourceLock" },
    @{ Path = "dist\app\acbrlib\data\Schemas"; Hint = "Pasta Schemas" },
    @{ Path = "dist\app\acbrlib\data\Schemas\NFSe"; Hint = "Schemas NFS-e" },
    @{ Path = "dist\app\frontend-dist\index.html"; Hint = "PDV offline" },
    @{ Path = "dist\app\frontend-dist\api-backend.json"; Hint = "api-backend.json" },
    @{ Path = "dist\app\scripts\installer-bootstrap.js"; Hint = "installer-bootstrap" },
    @{ Path = "dist\app\scripts\installerSpeed.js"; Hint = "installerSpeed (install rapido)" },
    @{ Path = "dist\app\scripts\assert-installer-payload.js"; Hint = "assert-installer-payload" },
    @{ Path = "dist\app\scripts\validate-native-deps.js"; Hint = "Probe dos addons nativos" },
    @{ Path = "dist\app\node_modules\better-sqlite3\build\Release\better_sqlite3.node"; Hint = "better-sqlite3 nativo (rode prepare-build.ps1 sem -SkipNpm)" },
    @{ Path = "dist\app\node_modules\koffi\package.json"; Hint = "koffi (ACBr PosPrinter FFI - prepare-build.ps1)" },
    @{ Path = "dist\app\node_modules\koffi\build\koffi\win32_x64\koffi.node"; Hint = "koffi.node win32_x64 (sem VS Build Tools)" },
    @{ Path = "dist\app\node_modules\@projetoacbr\acbrlib-nfse-node\package.json"; Hint = "@projetoacbr/acbrlib-nfse-node (npm ci)" },
    @{ Path = "dist\app\assets\margin-engine.ico"; Hint = "Icone instalador" },
    @{ Path = "sign-installer.ps1"; Hint = "Assinatura opcional" },
    @{ Path = "pdv-agente-installer.iss"; Hint = "Script Inno Setup" },
    @{ Path = "prepare-build.ps1"; Hint = "prepare-build.ps1" },
    @{ Path = "compile-installer.ps1"; Hint = "compile-installer.ps1" },
    @{ Path = "LEIA-ME.md"; Hint = "LEIA-ME.md" }
)

$fail = 0
foreach ($c in $checks) {
    $full = Join-Path $Root $c.Path
    if (Test-Path $full) {
        Write-Host "[OK] $($c.Hint) - $($c.Path)"
    } else {
        Write-Host "[FALHA] $($c.Hint) - $($c.Path)"
        $fail++
    }
}

$pkgVersion = (Get-Content (Join-Path $App "package.json") -Raw | ConvertFrom-Json).version
$issVersion = Select-String -Path (Join-Path $Root "pdv-agente-installer.iss") -Pattern '^#define MyAppVersion "([^"]+)"' | Select-Object -First 1
if ($issVersion -and $issVersion.Matches[0].Groups[1].Value -eq $pkgVersion) {
    Write-Host "[OK] Versao do agente e script Windows - $pkgVersion"
} else {
    Write-Host "[FALHA] Versao do agente e script Windows divergente"
    $fail++
}
$stampPath = Join-Path $App "BUILD_STAMP.json"
if (Test-Path $stampPath) {
    $stampVersion = (Get-Content $stampPath -Raw | ConvertFrom-Json).version
    if ($stampVersion -eq $pkgVersion) { Write-Host "[OK] BUILD_STAMP - $stampVersion" }
    else { Write-Host "[FALHA] BUILD_STAMP divergente - $stampVersion"; $fail++ }
}

# O staging não pode distribuir certificados privados copiados de um PC local.
$appFull = [IO.Path]::GetFullPath($App).TrimEnd('\')
$nodeModulesPrefix = (Join-Path $appFull 'node_modules') + '\'
$secretFiles = @(Get-ChildItem -LiteralPath $App -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object {
        $_.FullName -notlike ($nodeModulesPrefix + '*') -and
        ($_.Name -match '\.(pfx|p12|pem|key)$' -or $_.Name -eq '.env')
    })
if ($secretFiles.Count -eq 0) { Write-Host "[OK] Staging sem certificados privados/.env" }
else { Write-Host "[FALHA] Staging contem $($secretFiles.Count) arquivo(s) privado(s)"; $fail++ }

Push-Location $App
try {
    & (Join-Path $Root 'dist\node\node.exe') (Join-Path $App 'scripts\validate-native-deps.js')
    if ($LASTEXITCODE -eq 0) { Write-Host "[OK] Addons nativos carregam no Node portatil" }
    else { Write-Host "[FALHA] Addons nativos nao carregam no Node portatil"; $fail++ }
} finally {
    Pop-Location
}

$xsd = @(Get-ChildItem (Join-Path $App "acbrlib\data\Schemas") -Filter "*.xsd" -Recurse -File -ErrorAction SilentlyContinue).Count
if ($xsd -ge 10) {
    Write-Host "[OK] Schemas XSD - $xsd arquivo(s)"
} else {
    Write-Host "[FALHA] Schemas XSD - $xsd (esperado >= 10)"
    $fail++
}

$nfseXsd = @(Get-ChildItem (Join-Path $App "acbrlib\data\Schemas\NFSe") -Filter "*.xsd" -Recurse -File -ErrorAction SilentlyContinue).Count
if ($nfseXsd -ge 50) {
    Write-Host "[OK] Schemas NFS-e - $nfseXsd arquivo(s)"
} else {
    Write-Host "[FALHA] Schemas NFS-e - $nfseXsd (esperado >= 50)"
    $fail++
}

$indexHtml = Join-Path $App "frontend-dist\index.html"
$bundlePath = $null
if (Test-Path $indexHtml) {
    $entry = Select-String -Path $indexHtml -Pattern 'src="/assets/(index-[^"]+\.js)"' | Select-Object -First 1
    if ($entry -and $entry.Matches.Count -gt 0) {
        $bundlePath = Join-Path $App ("frontend-dist\assets\" + $entry.Matches[0].Groups[1].Value)
    }
}
if (-not $bundlePath) {
    $bundlePath = (Get-ChildItem (Join-Path $App "frontend-dist\assets\index-*.js") -File -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
}
if ($bundlePath -and (Test-Path $bundlePath) -and (Select-String -Path $bundlePath -Pattern "api-proxy" -Quiet)) {
    Write-Host "[OK] Frontend bundle - usa /api-proxy em :9100 ($([IO.Path]::GetFileName($bundlePath)))"
} else {
    Write-Host "[FALHA] Frontend bundle - api-proxy nao encontrado no JS"
    $fail++
}

$iss = Join-Path $Root "pdv-agente-installer.iss"
if (Test-Path $iss) {
    $issText = Get-Content $iss -Raw
    if ($issText -match "Compression=lzma2/fast") {
        Write-Host "[OK] Inno Compression=lzma2/fast"
    } else {
        Write-Host "[FALHA] Inno sem lzma2/fast"
        $fail++
    }
    # Só linha Source: copiando os XSD soltos; Excludes e InstallDelete citam a pasta de propósito.
    if ($issText -match '(?m)^\s*Source:\s*"[^"]*acbrlib\\data\\Schemas') {
        Write-Host "[FALHA] .iss duplica Schemas XSD"
        $fail++
    } else {
        Write-Host "[OK] Schemas XSD sem linha duplicada no .iss"
    }
}


if ($fail -gt 0) {
    Write-Error "$fail verificacao(oes) falharam - rode sync:windows-build antes de compilar"
}
Write-Host ""
Write-Host "Build pronto para prepare-build.ps1"
