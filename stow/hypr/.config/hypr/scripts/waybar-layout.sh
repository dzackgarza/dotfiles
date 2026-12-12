#!/bin/bash
set -euo pipefail

bar="$HOME/.config/waybar"
rofi="$HOME/.config/rofi"

if pkill -x rofi; then
    exit 0
fi

layout=$(find "$bar/configs" -maxdepth 1 -type f -printf '%f\n' | sort |
    rofi -dmenu -config "$rofi/themes/rofi-waybar.rasi")
[[ -n $layout ]] || exit 0

position_menu() {
    sed -i -e "s/location:.*/location: $2;/" \
        -e "s/x-offset:.*/x-offset: $3px;/" \
        -e "s/y-offset:.*/y-offset: $4px;/" "$1"
}

menu="$rofi/menu/menu.rasi"
clipboard="$rofi/themes/rofi-clipboard.rasi"
case "$layout" in
    dual-tone-top|rounded-top)
        position_menu "$menu" northWest 15 15
        position_menu "$clipboard" northWest 15 15
        sed -i 's/anchor:.*/anchor: northWest;/' "$clipboard"
        ;;
    *-top)
        position_menu "$menu" northWest 15 15
        position_menu "$clipboard" northEast -15 15
        sed -i 's/anchor:.*/anchor: northeast;/' "$clipboard"
        ;;
    *-bottom)
        position_menu "$menu" southWest 15 -15
        position_menu "$clipboard" southeast -15 -15
        sed -i 's/anchor:.*/anchor: southeast;/' "$clipboard"
        ;;
    *-left)
        position_menu "$menu" northWest 15 20
        sed -i -e 's/location:.*/location: center;/' -e 's/anchor:.*/anchor: center;/' "$clipboard"
        ;;
esac

ln -sf "$bar/configs/$layout" "$bar/config"
ln -sf "$bar/style/$layout.css" "$bar/style.css"
exec "$HOME/.config/hypr/scripts/waybar-reload.sh" --reload
