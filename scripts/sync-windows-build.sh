#!/usr/bin/env bash
# Sincroniza agente-local → C:\build\pdv-agente (WSL ou Git Bash)
# Uso: npm run sync:windows-build
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_ROOT="${BUILD_ROOT:-/mnt/c/build/pdv-agente}"
FRONT_ROOT="${FRONT_ROOT:-$(dirname "$AGENT_ROOT")/margin-engine-front}"
SYNC_FRONT="${SYNC_FRONT:-1}"
FRONT_BUILD_ENV="${FRONT_BUILD_ENV:-production}"
WIN_BUILD_SCRIPTS="$AGENT_ROOT/build/windows"

mkdir -p "$BUILD_ROOT/dist/app" "$BUILD_ROOT/output"

echo "==> Build root: $BUILD_ROOT"

echo "==> Verificando alinhamento de versão release..."
node "$AGENT_ROOT/scripts/check-release-alignment.js"

echo "==> Sincronizando versão do instalador..."
node "$AGENT_ROOT/scripts/sync-installer-version.js" "$BUILD_ROOT/pdv-agente-installer.iss" 2>/dev/null || \
  node "$AGENT_ROOT/scripts/sync-installer-version.js"

echo "==> Gerando ícone do instalador..."
node "$AGENT_ROOT/scripts/build-installer-icon.js"

RSYNC_EXCLUDES=(
  --exclude node_modules
  --exclude '/data'
  --exclude daemon
  --exclude .env
  --exclude '*.pfx'
  --exclude '*.p12'
  --exclude '*.pem'
  --exclude '*.key'
  --exclude test
  --exclude homolog-acbrlib
  --exclude .git
  --exclude .ai
  --exclude .github
  --exclude '/tmp'
  --exclude '/dist'
  --exclude '/.cursor'
  --exclude 'C:\ProgramData'
  --exclude frontend-dist
  # pastas desativadas localmente (node_modules.off tem symlinks que o ISCC não lê)
  --exclude '*.off'
  --exclude '*.log'
  --exclude 'RESULTADO-*.md'
  # cert/log/notas/pdf locais — Schemas XSD VÃO no payload (fonte: repo)
  --exclude 'acbrlib/data/cert'
  --exclude 'acbrlib/data/log'
  --exclude 'acbrlib/data/notas'
  --exclude 'acbrlib/data/pdf'
  # Schemas: cópia dedicada abaixo (rsync+--delete no DrvFS/9p falha em ISSDSF/1.00 etc.)
  --exclude 'acbrlib/data/Schemas'
)

echo "==> Sincronizando agente → $BUILD_ROOT/dist/app"
rsync -a --delete "${RSYNC_EXCLUDES[@]}" "$AGENT_ROOT/" "$BUILD_ROOT/dist/app/"

# --exclude preserva o destino no rsync. Remova resíduos de builds anteriores
# explicitamente, sem tocar em node_modules, dados ou configuração do caixa.
APP_DEST="$(realpath -m "$BUILD_ROOT/dist/app")"
for stale in tmp dist .cursor; do
  target="$(realpath -m "$APP_DEST/$stale")"
  if [[ "$target" != "$APP_DEST/$stale" ]]; then
    echo "ERRO: caminho temporário fora do build — $target" >&2
    exit 1
  fi
  if [[ -e "$target" ]]; then
    echo "==> Removendo resíduo do build: $stale"
    rm -rf -- "$target"
  fi
done

# Certificados locais podem ter sido copiados por versões antigas do sync.
# Nunca devem entrar no payload distribuído. Não tocar no repo de origem.
while IFS= read -r -d '' secret; do
  target="$(realpath -m "$secret")"
  if [[ "$target" != "$APP_DEST/"* ]]; then
    echo "ERRO: certificado fora do build — $target" >&2
    exit 1
  fi
  rm -f -- "$secret"
done < <(find "$APP_DEST" -path "$APP_DEST/node_modules" -prune -o -type f \
  \( -iname '*.pfx' -o -iname '*.p12' -o -iname '*.pem' -o -iname '*.key' \) -print0)

echo "==> Copiando scripts de build Windows"
cp "$AGENT_ROOT/pdv-agente-installer.iss" "$BUILD_ROOT/pdv-agente-installer.iss"
cp "$AGENT_ROOT/LICENSE.txt" "$BUILD_ROOT/LICENSE.txt"
for f in prepare-build.ps1 compile-installer.ps1 validate-build.ps1 deploy-to-installed.ps1 sign-installer.ps1 LEIA-ME.md; do
  if [[ -f "$WIN_BUILD_SCRIPTS/$f" ]]; then
    cp "$WIN_BUILD_SCRIPTS/$f" "$BUILD_ROOT/$f"
  fi
done
cp "$AGENT_ROOT/docs/INSTALADOR-WINDOWS.md" "$BUILD_ROOT/LEIA-ME-INSTALADOR.md"
mkdir -p "$BUILD_ROOT/assets"
cp "$AGENT_ROOT/assets/margin-engine.ico" "$BUILD_ROOT/assets/margin-engine.ico"

if [[ "$SYNC_FRONT" == "1" ]]; then
  if [[ "${FRONT_REBUILD:-1}" == "1" && -f "$AGENT_ROOT/scripts/build-frontend-dist.sh" ]]; then
    echo "==> Build frontend-dist ($FRONT_BUILD_ENV)"
    FRONT_ROOT="$FRONT_ROOT" TARGET="$AGENT_ROOT/frontend-dist" \
      bash "$AGENT_ROOT/scripts/build-frontend-dist.sh" "$FRONT_BUILD_ENV"
  fi
  if [[ -f "$AGENT_ROOT/frontend-dist/index.html" ]]; then
    echo "==> Copiando frontend-dist → dist/app/frontend-dist"
    mkdir -p "$BUILD_ROOT/dist/app/frontend-dist"
    rsync -a --delete --exclude '*.br' --exclude '*.gz' "$AGENT_ROOT/frontend-dist/" "$BUILD_ROOT/dist/app/frontend-dist/"
  elif [[ -f "$FRONT_ROOT/dist/index.html" ]]; then
    echo "==> Copiando frontend-dist ← $FRONT_ROOT/dist"
    mkdir -p "$BUILD_ROOT/dist/app/frontend-dist"
    rsync -a --delete --exclude '*.br' --exclude '*.gz' "$FRONT_ROOT/dist/" "$BUILD_ROOT/dist/app/frontend-dist/"
  else
    echo "AVISO: frontend-dist não atualizado"
  fi
else
  echo "AVISO: SYNC_FRONT=0"
fi

echo "==> Gerando manifest.json (SHA-256, agente + frontend-dist)..."
(cd "$AGENT_ROOT" && npm run manifest)
cp "$AGENT_ROOT/manifest.json" "$BUILD_ROOT/dist/app/manifest.json"

# ── Validações obrigatórias ───────────────────────────────────────────────────
FAIL=0
check() {
  if [[ ! -e "$1" ]]; then
    echo "ERRO: ausente — $2"
    echo "       $1"
    FAIL=1
  else
    echo "OK — $2"
  fi
}

check "$BUILD_ROOT/dist/app/acbrlib/lib/ACBrNFe64.dll" "ACBrNFe64.dll"
check "$BUILD_ROOT/dist/app/acbrlib/lib/ACBrNFSe64.dll" "ACBrNFSe64.dll (NFS-e)"
check "$BUILD_ROOT/dist/app/posprinter/lib/ACBrPosPrinter64.dll" "ACBrPosPrinter64.dll"
if ! grep -q '"koffi"' "$BUILD_ROOT/dist/app/package.json"; then
  echo "ERRO: package.json sem koffi (ACBr PosPrinter FFI)"
  FAIL=1
else
  echo "OK — koffi declarado no package.json"
fi
check "$BUILD_ROOT/dist/app/print/printerBootstrap.js" "printerBootstrap (auto-detect)"
check "$BUILD_ROOT/dist/app/fiscal/nfse/nfseLib.js" "fiscal/nfse/nfseLib.js"

# Schemas: fonte canônica = repo (NFe + NFSe). Sempre re-sincroniza para o payload.
# Evita rsync --delete no DrvFS: mkstemp em subpastas (ex.: NFSe/ISSDSF/1.00) falha com ENOENT.
# cp -a após rm -rf também falha se o dest residualar no 9p — usa Python copytree.
SCHEMA_SRC="$AGENT_ROOT/acbrlib/data/Schemas"
SCHEMA_DIR="$BUILD_ROOT/dist/app/acbrlib/data/Schemas"
if [[ -d "$SCHEMA_SRC" ]]; then
  echo "==> Sincronizando schemas XSD (NFe+NFSe) do repo → dist/app"
  mkdir -p "$(dirname "$SCHEMA_DIR")"
  # DrvFS/NTFS: case-insensitive — repo Linux pode ter ISSDSF + IssDSF.
  # Cópia arquivo-a-arquivo mergeia colisões no mesmo destino físico.
  python3 - "$SCHEMA_SRC" "$SCHEMA_DIR" <<'PY'
import os, shutil, sys

src, dst = sys.argv[1], sys.argv[2]


def wipe(path: str) -> None:
    if not os.path.exists(path):
        return
    shutil.rmtree(path, ignore_errors=True)
    if not os.path.exists(path):
        return
    for root, dirs, files in os.walk(path, topdown=False):
        for f in files:
            try:
                os.remove(os.path.join(root, f))
            except OSError:
                pass
        for d in dirs:
            try:
                os.rmdir(os.path.join(root, d))
            except OSError:
                pass
    try:
        os.rmdir(path)
    except OSError:
        pass


def resolve_ci(parent: str, name: str) -> str:
    """Retorna path existente com mesmo nome (ignore case) ou parent/name."""
    if not os.path.isdir(parent):
        return os.path.join(parent, name)
    want = name.casefold()
    try:
        for entry in os.listdir(parent):
            if entry.casefold() == want:
                return os.path.join(parent, entry)
    except OSError:
        pass
    return os.path.join(parent, name)


def ensure_dir(path: str) -> str:
    """Cria path; se colisão de case, reutiliza o diretório existente."""
    parent, name = os.path.split(path.rstrip(os.sep))
    if not parent:
        parent = os.sep
    resolved = resolve_ci(parent, name) if name else path
    os.makedirs(resolved, exist_ok=True)
    return resolved


wipe(dst)
os.makedirs(dst, exist_ok=True)
copied = 0
for root, dirs, files in os.walk(src):
    rel = os.path.relpath(root, src)
    cur_dst = dst if rel == "." else ensure_dir(os.path.join(dst, rel))
    # Re-resolve cada segmento (walk pode visitar IssDSF depois de ISSDSF)
    if rel != ".":
        parts = rel.split(os.sep)
        cur = dst
        for part in parts:
            cur = ensure_dir(os.path.join(cur, part))
        cur_dst = cur
    for name in files:
        sfile = os.path.join(root, name)
        dfile = resolve_ci(cur_dst, name)
        shutil.copy2(sfile, dfile)
        copied += 1
print(f"schemas copiados ({copied} arquivos) → {dst}")
PY
else
  echo "ERRO: ausente no repo — $SCHEMA_SRC"
  FAIL=1
fi
SCHEMA_COUNT="$(find "$SCHEMA_DIR" -name '*.xsd' 2>/dev/null | wc -l | tr -d ' ')"
if [[ "${SCHEMA_COUNT:-0}" -lt 10 ]]; then
  echo "ERRO: acbrlib/data/Schemas incompleto ($SCHEMA_COUNT .xsd)"
  FAIL=1
else
  echo "OK — schemas XSD: $SCHEMA_COUNT"
fi

NFSE_DST="$SCHEMA_DIR/NFSe"
NFSE_XSD="$(find "$NFSE_DST" -name '*.xsd' 2>/dev/null | wc -l | tr -d ' ')"
if [[ "${NFSE_XSD:-0}" -lt 50 ]]; then
  echo "ERRO: schemas NFS-e incompletos ($NFSE_XSD .xsd) — esperado >= 50"
  FAIL=1
else
  echo "OK — schemas NFS-e: $NFSE_XSD"
fi

# Pacote npm declarado (node_modules completo vem no prepare-build.ps1 / npm ci)
if grep -q '"@projetoacbr/acbrlib-nfse-node"' "$BUILD_ROOT/dist/app/package.json" 2>/dev/null; then
  echo "OK — package.json declara @projetoacbr/acbrlib-nfse-node"
else
  echo "ERRO: package.json sem @projetoacbr/acbrlib-nfse-node"
  FAIL=1
fi

if [[ -f "$BUILD_ROOT/dist/app/frontend-dist/index.html" ]]; then
  echo "OK — frontend-dist"
else
  echo "AVISO: frontend-dist/index.html ausente"
fi

if [[ -f "$BUILD_ROOT/dist/node/node.exe" ]]; then
  echo "OK — Node portátil"
else
  echo "AVISO: dist/node/node.exe ausente — extraia Node x64 em dist/node/"
fi

if [[ "$FAIL" -ne 0 ]]; then
  exit 1
fi

VERSION="$(node -p "require('$BUILD_ROOT/dist/app/package.json').version")"
echo ""
echo "======================================================"
echo "  Sync concluído — v$VERSION"
echo "======================================================"
echo "Próximo passo (PowerShell em C:\\build\\pdv-agente):"
echo "  .\\validate-build.ps1"
echo "  .\\prepare-build.ps1 -Compile"
echo "======================================================"
