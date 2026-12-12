#!/bin/bash
volume=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@) || exit 1
if [[ $volume == *'[MUTED]'* ]]; then
    echo yes
else
    echo no
fi
