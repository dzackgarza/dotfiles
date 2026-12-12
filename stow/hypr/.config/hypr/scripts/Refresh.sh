#!/bin/bash

pkill -x rofi
swaync-client --reload-config
swaync-client --reload-css
exec "$HOME/.config/hypr/scripts/waybar-reload.sh" --reload
