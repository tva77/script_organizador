#!/usr/bin/env bash
# split_pasta.sh
# Move arquivos de uma pasta plana para subpastas de N arquivos cada.
# Útil para quebrar pastas com milhares de arquivos antes de processar com exiftool.
#
# Uso:
#   ./split_pasta.sh /caminho/para/pasta [tamanho_do_lote]
#   ./split_pasta.sh /caminho/para/pasta 100 --dry-run
#
# Padrão: lotes de 100 arquivos → subpasta_001, subpasta_002, ...

set -uo pipefail

BATCH_SIZE=100
DRY_RUN=false
SUBDIR_PREFIX="lote"
MOVED=0
LOTE=0

# ── argumentos ──────────────────────────────────────────────────────────────
if [[ $# -lt 1 ]]; then
    echo "Uso: $0 <pasta> [tamanho_lote] [--dry-run]"
    exit 1
fi

TARGET_DIR="${1%/}"

if [[ ! -d "$TARGET_DIR" ]]; then
    echo "Erro: '$TARGET_DIR' não é um diretório válido." >&2
    exit 1
fi

for arg in "${@:2}"; do
    if [[ "$arg" == "--dry-run" ]]; then
        DRY_RUN=true
    elif [[ "$arg" =~ ^[0-9]+$ ]]; then
        BATCH_SIZE="$arg"
    fi
done

if [[ "$DRY_RUN" == true ]]; then
    echo "[DRY-RUN] Nenhum arquivo será movido."
fi

echo "Pasta   : $TARGET_DIR"
echo "Lote    : $BATCH_SIZE arquivos por subpasta"
echo "──────────────────────────────────────────"

COUNT=0
LOTE=1
CURRENT_DEST=""

while IFS= read -r -d '' file; do
    # ignora subdiretórios já criados por este script
    if [[ "$(dirname "$file")" != "$TARGET_DIR" ]]; then
        continue
    fi

    # ignora arquivos Apple Double (resource fork)
    if [[ "$(basename "$file")" == ._* ]]; then
        continue
    fi

    if (( COUNT % BATCH_SIZE == 0 )); then
        LOTE_STR=$(printf "%03d" "$LOTE")
        CURRENT_DEST="$TARGET_DIR/${SUBDIR_PREFIX}_${LOTE_STR}"
        echo "  → $CURRENT_DEST"
        if [[ "$DRY_RUN" == false ]]; then
            mkdir -p "$CURRENT_DEST"
        fi
        ((LOTE++)) || true
    fi

    if [[ "$DRY_RUN" == false ]]; then
        mv -n "$file" "$CURRENT_DEST/" 2>/dev/null || true
    fi

    ((COUNT++)) || true
    ((MOVED++)) || true

done < <(find "$TARGET_DIR" -maxdepth 1 -type f -print0)

echo "──────────────────────────────────────────"
echo "Arquivos movidos : $MOVED"
echo "Subpastas criadas: $(( LOTE - 1 ))"
if [[ "$DRY_RUN" == true ]]; then
    echo "(simulação — nenhum arquivo foi alterado)"
fi
