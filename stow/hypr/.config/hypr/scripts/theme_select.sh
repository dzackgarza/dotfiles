#!/bin/bash

scrDir="$HOME/.config/hypr/scripts"
assetsDir="$HOME/.config/hypr/assets"
themeFile="$HOME/.config/hypr/.cache/.theme"

PICS=($(ls "${assetsDir}" | grep -E ".jpg$|.jpeg$|.png$|.gif$"))

rofi_command2="rofi -show -dmenu -config ~/.config/rofi/themes/rofi-theme-select.rasi"

menu() {
  for i in "${!PICS[@]}"; do
    if [[ -z $(echo "${PICS[$i]}" | grep .gif$) ]]; then
      printf "$(echo "${PICS[$i]}" | cut -d. -f1)\x00icon\x1f${assetsDir}/${PICS[$i]}\n"
    else
      printf "${PICS[$i]}\n"
    fi
  done
}

theme=$(menu | ${rofi_command2})

if [[ -z $theme ]]; then
  exit 0
fi

pic_index=-1
for i in "${!PICS[@]}"; do
  filename=$(basename "${PICS[$i]}")
  if [[ "$filename" == "$theme"* ]]; then
    pic_index=$i
    break
  fi
done

if [[ $pic_index -ne -1 ]]; then
    notify-send -i "${assetsDir}/${PICS[$pic_index]}" "Changing to $theme" -t 1500
else
    echo "Image not found."
    exit 1
fi

echo "$theme" > "$themeFile"

"$scrDir/Wallpaper.sh" &> /dev/null

hyprTheme="$HOME/.config/hypr/confs/themes/${theme}.conf"
ln -sf "$hyprTheme" "$HOME/.config/hypr/confs/decoration.conf"

rofiTheme="$HOME/.config/rofi/colors/${theme}.rasi"
ln -sf "$rofiTheme" "$HOME/.config/rofi/themes/rofi-colors.rasi"

declare -A TINTY_SCHEME=(
    [Catppuccin]="catppuccin-mocha"
    [Everforest]="everforest-dark-medium"
    [Gruvbox]="gruvbox-dark-medium"
    [TokyoNight]="tokyo-night-dark"
    [Neon]="tokyo-night-storm"
)
tinty apply "base16-${TINTY_SCHEME[$theme]}"

waybarTheme="$HOME/.config/waybar/colors/${theme}.css"
ln -sf "$waybarTheme" "$HOME/.config/waybar/style/theme.css"

swayncTheme="$HOME/.config/swaync/colors/${theme}.css"
[[ -n "$(command -v swaync)" ]] && ln -sf "$swayncTheme" "$HOME/.config/swaync/colors.css"

case "$theme" in
    Catppuccin)
        vscodeTheme="Catppuccin Mocha"
        kvTheme="Catppuccin"
        ;;
    Everforest)
        vscodeTheme="Everforest Dark"
        kvTheme="Everforest"
        ;;
    Gruvbox)
        vscodeTheme="Gruvbox Dark Soft"
        kvTheme="Gruvbox"
        ;;
    Neon)
        vscodeTheme="Neon Dark Theme"
        kvTheme="Nordic-Darker"
        ;;
    TokyoNight)
        vscodeTheme="Tokyo Storm Gogh"
        kvTheme="TokyoNight"
        ;;
    *)
        echo "Warning: Unknown theme selected. No changes applied."
        exit 1
        ;;
esac

crudini --set "$HOME/.config/Kvantum/kvantum.kvconfig" General theme "${kvTheme}"

settingsFile="$HOME/.config/Code/User/settings.json"

if [[ ! -f "$settingsFile" ]]; then
    echo "[ ERROR ] VS Code settings file not found at $settingsFile"
else
    sed -i "s|\"workbench.colorTheme\": \".*\"|\"workbench.colorTheme\": \"$vscodeTheme\"|" "$settingsFile"
fi

"$scrDir/Refresh.sh" &> /dev/null
