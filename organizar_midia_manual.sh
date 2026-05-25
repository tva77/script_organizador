#!/usr/bin/env bash
# organizar_midia_manual.sh
# Organiza fotos e vídeos existentes em subdiretórios no padrão ano/mes
# usando a data EXIF (DateTimeOriginal ou CreateDate).
# Se não houver EXIF, usa a data de modificação do arquivo como fallback.
#
# Uso:
#   ./organizar_midia_manual.sh /caminho/para/pasta
#   ./organizar_midia_manual.sh /caminho/para/pasta --dry-run   # apenas simula, não move
#
# Otimizado para volumes de rede: lê EXIF em lote (1 chamada) e
# exclui subdiretórios de destino do find.
#
# Dependência: exiftool  (instalar com: brew install exiftool)

set -euo pipefail

SUPPORTED_EXTS="jpg|jpeg|heic|png|gif|tiff|raw|cr2|nef|arw|dng|mp4|mov|avi|mkv|m4v|3gp|mts|m2ts"
DRY_RUN=false
MOVED=0
SKIPPED=0
FALLBACK=0
EXIF_CACHE="/tmp/exif_cache_$$.csv"

# ── argumentos ──────────────────────────────────────────────────────────────
if [[ $# -lt 1 ]]; then
    echo "Uso: $0 <pasta> [--dry-run]"
    exit 1
fi

TARGET_DIR="${1%/}"

if [[ ! -d "$TARGET_DIR" ]]; then
    echo "Erro: '$TARGET_DIR' não é um diretório válido." >&2
    exit 1
fi

if [[ "${2:-}" == "--dry-run" ]]; then
    DRY_RUN=true
    echo "[DRY-RUN] Nenhum arquivo será movido."
fi

# ── verifica exiftool ────────────────────────────────────────────────────────
if ! command -v exiftool &>/dev/null; then
    echo "Erro: exiftool não encontrado. Instale com: brew install exiftool" >&2
    exit 1
fi

# ── limpeza do cache ao sair (inclusive em erros) ────────────────────────────
trap 'rm -f "$EXIF_CACHE"' EXIT

echo "Processando: $TARGET_DIR"

# ── fase 1: leitura EXIF em lote (1 chamada de rede) ────────────────────────
# O find filtra apenas arquivos fora de YYYY/MM; o exiftool lê só esses arquivos
echo "Lendo metadados EXIF em lote..."
find "$TARGET_DIR" -type f \
    -not -path "$TARGET_DIR/[0-9][0-9][0-9][0-9]/[0-9][0-9]/*" \
    -print0 \
    | xargs -0 exiftool -csv -DateTimeOriginal -CreateDate > "$EXIF_CACHE" 2>/dev/null || true
echo "──────────────────────────────────────────"

# ── função: busca data no CSV local para um caminho de arquivo ───────────────
lookup_exif_date() {
    local filepath="$1"
    awk -F',' -v path="$filepath" '
        NR > 1 {
            f = $1; gsub(/^"|"$/, "", f)
            if (f == path) {
                d2 = $2; gsub(/^"|"$/, "", d2)
                d3 = $3; gsub(/^"|"$/, "", d3)
                if (d2 != "" && d2 != "0000:00:00 00:00:00") { print d2; exit }
                if (d3 != "" && d3 != "0000:00:00 00:00:00") { print d3; exit }
            }
        }
    ' "$EXIF_CACHE"
}

# ── fase 2: mover arquivos com base no cache local ───────────────────────────
while IFS= read -r -d '' file; do
    # ignora arquivos Apple Double (resource fork)
    if [[ "$(basename "$file")" == ._* ]]; then
        continue
    fi

    # verifica extensão (case-insensitive)
    ext="${file##*.}"
    ext_lower=$(echo "$ext" | tr '[:upper:]' '[:lower:]')
    if ! echo "$ext_lower" | grep -qiE "^($SUPPORTED_EXTS)$"; then
        continue
    fi

    # lookup no CSV local (sem chamada de rede)
    exif_date=$(lookup_exif_date "$file")

    if [[ -n "$exif_date" ]]; then
        # formato EXIF: "YYYY:MM:DD HH:MM:SS"
        year="${exif_date:0:4}"
        month="${exif_date:5:2}"
    else
        # fallback: data de modificação do arquivo
        mod_date=$(stat -f "%Sm" -t "%Y %m" "$file" 2>/dev/null || \
                   date -r "$file" "+%Y %m" 2>/dev/null || true)
        year="${mod_date%% *}"
        month="${mod_date##* }"
        ((FALLBACK++)) || true
        echo "  [FALLBACK] $(basename "$file") → $year/$month"
    fi

    # valida ano e mês extraídos
    if ! [[ "$year" =~ ^[0-9]{4}$ && "$month" =~ ^(0[1-9]|1[0-2])$ ]]; then
        echo "  [IGNORADO] $(basename "$file") — data inválida: '$exif_date'"
        ((SKIPPED++)) || true
        continue
    fi

    dest_dir="$TARGET_DIR/$year/$month"
    dest_file="$dest_dir/$(basename "$file")"

    # evita sobrescrever arquivo de mesmo nome
    if [[ -e "$dest_file" && "$dest_file" != "$file" ]]; then
        base="${dest_file%.*}"
        ext_part="${dest_file##*.}"
        counter=1
        while [[ -e "${base}_${counter}.${ext_part}" ]]; do
            ((counter++))
        done
        dest_file="${base}_${counter}.${ext_part}"
    fi

    # não move se já está no destino correto
    if [[ "$(dirname "$file")" == "$dest_dir" ]]; then
        ((SKIPPED++)) || true
        continue
    fi

    echo "  $(basename "$file")  →  $year/$month/"

    if [[ "$DRY_RUN" == false ]]; then
        mkdir -p "$dest_dir"
        mv -n "$file" "$dest_file"
    fi

    ((MOVED++)) || true

# find exclui subdiretórios no padrão YYYY/MM para não re-varrer destinos já criados
done < <(find "$TARGET_DIR" -type f \
    -not -path "$TARGET_DIR/[0-9][0-9][0-9][0-9]/[0-9][0-9]/*" \
    -print0)

# ── resumo ───────────────────────────────────────────────────────────────────
echo "──────────────────────────────────────────"
echo "Movidos  : $MOVED"
echo "Ignorados: $SKIPPED (já no lugar certo ou sem data válida)"
echo "Fallback : $FALLBACK (usou data de modificação)"
if [[ "$DRY_RUN" == true ]]; then
    echo "(simulação — nenhum arquivo foi alterado)"
fi
