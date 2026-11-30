local scripts_dir = os.getenv("HOME") .. "/.config/hypr/scripts"
local cursor = "layan-white-cursors"

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd DISPLAY HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE && systemctl --user stop hyprland-session.target && systemctl --user start hyprland-session.target")
    hl.exec_cmd("hyprctl setcursor " .. cursor .. " 24")
    hl.exec_cmd(scripts_dir .. "/startup.sh & " .. scripts_dir .. "/polkit.sh")
    hl.exec_cmd(
        "waybar & hyprsunset & nm-applet & copyq & bitwarden-desktop & "
            .. "mkdir -p \"${XDG_STATE_HOME:-$HOME/.local/state}/ags\" && "
            .. "ags run /home/dzack/.config/ags/control-panel >> \"${XDG_STATE_HOME:-$HOME/.local/state}/ags/control-panel.log\" 2>&1 & "
            .. "{ timeout 30 sh -c 'until ags list | grep -qx ags; do sleep 0.2; done' "
            .. "&& ags run /home/dzack/.config/ags/window-ram/app.tsx >> \"${XDG_STATE_HOME:-$HOME/.local/state}/ags/window-ram.log\" 2>&1 "
            .. "|| notify-send -u critical 'window-ram not started' 'control-panel did not register within 30 s'; }"
    )
    hl.exec_cmd("zotero", { workspace = "10" })
end)
