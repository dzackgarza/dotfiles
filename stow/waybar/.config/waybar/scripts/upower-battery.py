#!/usr/bin/env python3
import subprocess
import json
import sys

def get_battery_info():
    try:
        paths = subprocess.check_output(['upower', '-e'], text=True).strip().split('\n')
        bat_path = next((p for p in paths if 'battery' in p and 'DisplayDevice' not in p), None)
        
        if not bat_path:
            return None
            
        output = subprocess.check_output(['upower', '-i', bat_path], text=True)
        
        data = {}
        for line in output.split('\n'):
            line = line.strip()
            if ':' in line:
                key, val = line.split(':', 1)
                data[key.strip()] = val.strip()
                
        return data
    except Exception:
        return None

def main():
    info = get_battery_info()
    if not info:
        print(json.dumps({"text": "No Battery", "class": "error"}))
        return

    state = info.get('state', 'unknown')
    
    percentage_str = info.get('percentage', '0%').replace('%', '')
    try:
        capacity = float(percentage_str)
    except ValueError:
        capacity = 0

    energy_rate = info.get('energy-rate', '0 W').replace(' W', '')
    try:
        power = float(energy_rate)
    except ValueError:
        power = 0.0

    time_str = ""
    if state == 'charging' and 'time to full' in info:
        time_str = info['time to full']
    elif state == 'discharging' and 'time to empty' in info:
        time_str = info['time to empty']
        
    formatted_time = ""
    if time_str:
        if 'minutes' in time_str:
            mins = float(time_str.split()[0])
            formatted_time = f"{int(mins)}min"
        elif 'hours' in time_str:
            hrs = float(time_str.split()[0])
            h = int(hrs)
            m = int((hrs - h) * 60)
            if m > 0:
                formatted_time = f"{h}h {m}min"
            else:
                formatted_time = f"{h}h"

    icons = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    icon_idx = min(int(capacity / 10), 10)
    icon = icons[icon_idx]

    if state == 'charging':
        icon = ""
    elif state == 'fully-charged' or (state == 'unknown' and capacity > 95):
        icon = "󱘖"

    text = f"{icon} {int(capacity)}%"
    
    css_class = state
    if capacity <= 15:
        css_class += " critical"
    elif capacity <= 30:
        css_class += " warning"
    elif capacity >= 95:
        css_class += " good"

    tooltip = f"State: {state.capitalize()}"
    if formatted_time:
        tooltip += f"\nTime: {formatted_time}"
    if True:
        tooltip += f"\nPower: {power:.2f}W"

    out = {
        "text": text,
        "tooltip": tooltip,
        "class": css_class,
        "percentage": int(capacity)
    }
    
    print(json.dumps(out))

if __name__ == "__main__":
    main()
