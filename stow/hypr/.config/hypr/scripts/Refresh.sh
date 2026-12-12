#!/bin/bash

_ps=(
    rofi
    waybar
)
for _prs in "${_ps[@]}"; do
    if pidof "${_prs}" &> /dev/null; then
        pkill "${_prs}"
    fi
done

sleep 0.1
swaync-client --reload-config
swaync-client --reload-css
waybar &

sleep 1
hyprctl reload

exit 0
