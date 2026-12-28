#!/bin/bash

pkill -x rofi
exec systemctl --user restart quickshell.service
