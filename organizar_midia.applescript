-- Folder Action: organiza fotos e vídeos em subdiretórios ano/mes
-- baseado na data EXIF de criação do arquivo.
-- Instalar em: ~/Library/Scripts/Folder Action Scripts/
-- Extensões suportadas: jpg, jpeg, heic, png, gif, tiff, raw, cr2, nef, arw,
--                       mp4, mov, avi, mkv, m4v, 3gp

property supported_extensions : {"jpg", "jpeg", "heic", "png", "gif", "tiff", "raw", ¬
    "cr2", "nef", "arw", "dng", "mp4", "mov", "avi", "mkv", "m4v", "3gp", "mts", "m2ts"}

on adding folder items to this_folder after receiving these_items
    repeat with this_item in these_items
        set item_info to info for this_item
        set item_ext to (name extension of item_info) as string

        -- processa apenas extensões suportadas
        if item_ext is in supported_extensions then
            set item_posix to POSIX path of this_item
            set folder_posix to POSIX path of this_folder

            -- tenta obter data EXIF via exiftool; cai para data de criação do arquivo se falhar
            set exif_date to get_exif_date(item_posix)

            if exif_date is "" then
                -- fallback: usa data de criação reportada pelo Finder
                set creation_date to creation date of item_info
                set year_str to text -4 thru -1 of ("0000" & (year of creation_date as string))
                set month_num to month of creation_date as integer
                set month_str to text -2 thru -1 of ("00" & (month_num as string))
            else
                -- exif_date vem no formato YYYY:MM:DD HH:MM:SS
                set year_str to text 1 thru 4 of exif_date
                set month_str to text 6 thru 7 of exif_date
            end if

            set dest_subdir to folder_posix & year_str & "/" & month_str & "/"

            -- cria o subdiretório se não existir e move o arquivo
            do shell script "mkdir -p " & quoted form of dest_subdir & ¬
                " && mv -n " & quoted form of item_posix & ¬
                " " & quoted form of dest_subdir
        end if
    end repeat
end adding folder items to

-- Retorna a data original EXIF (DateTimeOriginal) via exiftool, ou "" se não disponível
on get_exif_date(posix_path)
    try
        set exif_output to do shell script ¬
            "/usr/local/bin/exiftool -DateTimeOriginal -s3 " & quoted form of posix_path & " 2>/dev/null"
        if exif_output is "" then
            -- tenta CreateDate como alternativa
            set exif_output to do shell script ¬
                "/usr/local/bin/exiftool -CreateDate -s3 " & quoted form of posix_path & " 2>/dev/null"
        end if
        return exif_output
    on error
        return ""
    end try
end get_exif_date
