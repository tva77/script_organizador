# Script Organizador de Fotos e Vídeos

Organiza fotos e vídeos em subdiretórios no padrão `ano/mes` (ex: `2025/12`) usando a data EXIF de criação.

## Dependência

```bash
brew install exiftool
```

---

## 1. organizar_midia_manual.sh — organização retroativa

Processa uma pasta **já existente**, movendo os arquivos para subdiretórios `ano/mes`.

```bash
# tornar executável (apenas na primeira vez)
chmod +x organizar_midia_manual.sh

# simular sem mover nada
./organizar_midia_manual.sh /Volumes/Fotos --dry-run

# executar de verdade
./organizar_midia_manual.sh /Volumes/Fotos
```

**Lógica de data:**
1. Usa `DateTimeOriginal` do EXIF (data real da captura).
2. Se não houver, usa `CreateDate` do EXIF.
3. Se não houver nenhum, usa a **data de modificação** do arquivo como fallback.

---

## 2. organizar_midia.applescript — Folder Action automática

Monitora uma pasta e organiza **automaticamente** cada foto/vídeo adicionado.

### Instalação

1. Compile o script:
   ```bash
   osacompile -o ~/Library/Scripts/Folder\ Action\ Scripts/organizar_midia.scpt \
       organizar_midia.applescript
   ```
2. Abra **Configuração de Ações de Pasta** (`/Applications/AppleScript/Folder Actions Setup.app`).
3. Habilite Folder Actions e associe o script à pasta desejada.

---

## Extensões suportadas

| Tipo   | Extensões                                          |
|--------|----------------------------------------------------|
| Fotos  | jpg, jpeg, heic, png, gif, tiff, raw, cr2, nef, arw, dng |
| Vídeos | mp4, mov, avi, mkv, m4v, 3gp, mts, m2ts           |
