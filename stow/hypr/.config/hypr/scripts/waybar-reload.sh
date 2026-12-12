#!/bin/bash

case "$1" in
    --reload)
        pkill -x waybar
        sleep 0.1
        waybar &
        ;;
    --toggle)
        if ! pkill -x waybar; then
            waybar &
        fi
        ;;
    *) exit 2 ;;
esac

sleep 0.5
hyprctl reload
