#!/usr/bin/env bash

set -o noclobber -o noglob -o nounset -o pipefail
IFS=$'\n'

FILE_PATH="${1}"
PV_WIDTH="${2}"
PV_HEIGHT="${3}"
IMAGE_CACHE_PATH="${4}"
PV_IMAGE_ENABLED="${5}"

FILE_EXTENSION="${FILE_PATH##*.}"
FILE_EXTENSION_LOWER="$(printf "%s" "${FILE_EXTENSION}" | tr '[:upper:]' '[:lower:]')"
FILE_NAME="$(basename "${FILE_PATH}")"
FILE_NAME_LOWER="$(printf "%s" "${FILE_NAME}" | tr '[:upper:]' '[:lower:]')"

HIGHLIGHT_SIZE_MAX=262143
HIGHLIGHT_TABWIDTH=${HIGHLIGHT_TABWIDTH:-8}
HIGHLIGHT_STYLE=${HIGHLIGHT_STYLE:-pablo}
TINTY_THEME=$(tinty current 2>/dev/null | sed 's/^base16-//')
HIGHLIGHT_THEME=${HIGHLIGHT_THEME:-"base16/${TINTY_THEME:-monokai}"}
HIGHLIGHT_OPTIONS="--replace-tabs=${HIGHLIGHT_TABWIDTH} --style=${HIGHLIGHT_STYLE} ${HIGHLIGHT_OPTIONS:-}"
PYGMENTIZE_STYLE=${PYGMENTIZE_STYLE:-autumn}
OPENSCAD_IMGSIZE=${RNGR_OPENSCAD_IMGSIZE:-1000,1000}
OPENSCAD_COLORSCHEME=${RNGR_OPENSCAD_COLORSCHEME:-Tomorrow Night}

preview_code() {
    highlight --out-format=xterm256 --syntax="$1" --style="$HIGHLIGHT_THEME" -- "$FILE_PATH" && exit 5
}

handle_extension() {
    case "${FILE_NAME_LOWER}" in
        justfile)
            preview_code shellscript
            ;;
        uv.lock|pdm.lock|poetry.lock)
            preview_code toml
            ;;
    esac

    case "${FILE_EXTENSION_LOWER}" in
        a|ace|alz|arc|arj|bz|bz2|cab|cpio|deb|gz|jar|lha|lz|lzh|lzma|lzo|\
        rpm|rz|t7z|tar|tbz|tbz2|tgz|tlz|txz|tZ|tzo|war|xpi|xz|Z|zip)
            atool --list -- "${FILE_PATH}" && exit 5
            bsdtar --list --file "${FILE_PATH}" && exit 5
            exit 1;;
        rar)
            unrar lt -p- -- "${FILE_PATH}" && exit 5
            exit 1;;
        7z)
            7z l -p -- "${FILE_PATH}" && exit 5
            exit 1;;

        pdf)
            pdftotext -l 10 -nopgbrk -q -- "${FILE_PATH}" - | \
              fmt -w "${PV_WIDTH}" && exit 5
            mutool draw -F txt -i -- "${FILE_PATH}" 1-10 | \
              fmt -w "${PV_WIDTH}" && exit 5
            exiftool "${FILE_PATH}" && exit 5
            exit 1;;

        torrent)
            transmission-show -- "${FILE_PATH}" && exit 5
            exit 1;;

        odt|ods|odp|sxw)
            odt2txt "${FILE_PATH}" && exit 5
            pandoc -s -t markdown -- "${FILE_PATH}" && exit 5
            exit 1;;

        xlsx)
            xlsx2csv -- "${FILE_PATH}" && exit 5
            exit 1;;

        htm|html|xhtml)
            w3m -dump "${FILE_PATH}" && exit 5
            lynx -dump -- "${FILE_PATH}" && exit 5
            elinks -dump "${FILE_PATH}" && exit 5
            pandoc -s -t markdown -- "${FILE_PATH}" && exit 5
            ;;

        json)
            preview_code json
            ;;

        js|jsx|mjs|cjs|ts|tsx)
            preview_code tsx
            ;;

        md)
            preview_code markdown
            ;;

        yml|yaml)
            preview_code yaml
            ;;

        py|py3|pyi|pyw|sage)
            preview_code python
            ;;

        jl)
            preview_code julia
            ;;

        g|gd|gi|gap)
            pygmentize -f terminal256 -O style=monokai -l gap -- "${FILE_PATH}" && exit 5
            ;;

        toml)
            preview_code toml
            ;;

        sh|bash|zsh)
            preview_code shellscript
            ;;

        ipynb)
            jupyter nbconvert --to html --stdout "${FILE_PATH}" | w3m -dump -T text/html && exit 5
            ;;

        db|sqlite|sqlite3)
            echo "=== Database Info ==="
            sqlite3 "${FILE_PATH}" "SELECT 'Tables: ' || COUNT(*) FROM sqlite_master WHERE type='table';"
            echo -e "\n=== Tables ==="
            for table in $(sqlite3 "${FILE_PATH}" "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name;"); do
                count=$(sqlite3 "${FILE_PATH}" "SELECT COUNT(*) FROM \"$table\";")
                echo "$table: $count rows"
            done
            echo -e "\n=== Schema ==="
            sqlite3 "${FILE_PATH}" ".schema"
            exit 5
            ;;

        npy)
            python3 -c "
import numpy as np
import sys
try:
    arr = np.load('${FILE_PATH}')
    print('=== NumPy Array Info ===')
    print(f'Shape: {arr.shape}')
    print(f'Data type: {arr.dtype}')
    print(f'Size: {arr.size} elements')
    print(f'Memory usage: {arr.nbytes} bytes')
    if arr.ndim <= 2 and arr.size <= 1000:
        print('\\n=== Array Contents ===')
        print(arr)
    elif arr.size <= 20:
        print('\\n=== Array Contents ===')
        print(arr)
    else:
        print('\\n=== Sample Data ===')
        print('First few elements:', arr.flat[:10])
except Exception as e:
    print(f'Error loading .npy file: {e}')
" && exit 5
            ;;

        dff|dsf|wv|wvc)
            mediainfo "${FILE_PATH}" && exit 5
            exiftool "${FILE_PATH}" && exit 5
            ;;
    esac
}

handle_image() {
    local DEFAULT_SIZE="1920x1080"

    local mimetype="${1}"
    case "${mimetype}" in

        image/*)
            local orientation
            orientation="$( identify -format '%[EXIF:Orientation]\n' -- "${FILE_PATH}" )"
            if [[ -n "$orientation" && "$orientation" != 1 ]]; then
                convert -- "${FILE_PATH}" -auto-orient "${IMAGE_CACHE_PATH}" && exit 6
            fi

            exit 7;;

        application/font*|application/*opentype)
            preview_png="/tmp/$(basename "${IMAGE_CACHE_PATH%.*}").png"
            if fontimage -o "${preview_png}" \
                         --pixelsize "120" \
                         --fontname \
                         --pixelsize "80" \
                         --text "  ABCDEFGHIJKLMNOPQRSTUVWXYZ  " \
                         --text "  abcdefghijklmnopqrstuvwxyz  " \
                         --text "  0123456789.:,;(*!?') ff fl fi ffi ffl  " \
                         --text "  The quick brown fox jumps over the lazy dog.  " \
                         "${FILE_PATH}";
            then
                convert -- "${preview_png}" "${IMAGE_CACHE_PATH}" \
                    && rm "${preview_png}" \
                    && exit 6
            else
                exit 1
            fi
            ;;

    esac

}

handle_mime() {
    local mimetype="${1}"
    case "${mimetype}" in
        text/rtf|*msword)
            catdoc -- "${FILE_PATH}" && exit 5
            exit 1;;

        *wordprocessingml.document|*/epub+zip|*/x-fictionbook+xml)
            pandoc -s -t markdown -- "${FILE_PATH}" && exit 5
            exit 1;;

        *ms-excel)
            xls2csv -- "${FILE_PATH}" && exit 5
            exit 1;;

        text/* | */xml)
            if [[ "$( stat --printf='%s' -- "${FILE_PATH}" )" -gt "${HIGHLIGHT_SIZE_MAX}" ]]; then
                exit 2
            fi
            bat --color=always --style="plain" -- "${FILE_PATH}" && exit 5
            exit 2;;

        image/vnd.djvu)
            djvutxt "${FILE_PATH}" | fmt -w "${PV_WIDTH}" && exit 5
            exiftool "${FILE_PATH}" && exit 5
            exit 1;;

        image/*)
            exit 7;;

        video/* | audio/*)
            mediainfo "${FILE_PATH}" && exit 5
            exiftool "${FILE_PATH}" && exit 5
            exit 1;;
    esac
}

handle_fallback() {
    echo '----- File Type Classification -----' && file --dereference --brief -- "${FILE_PATH}" && exit 5
    exit 1
}

MIMETYPE="$( file --dereference --brief --mime-type -- "${FILE_PATH}" )"
if [[ "${PV_IMAGE_ENABLED}" == 'True' ]]; then
    handle_image "${MIMETYPE}"
fi
handle_extension
handle_mime "${MIMETYPE}"
handle_fallback

exit 1
