local scripts_dir = os.getenv("HOME") .. "/.config/hypr/scripts"
local cursor = "layan-white-cursors"

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd DISPLAY HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE && systemctl --user stop hyprland-session.target && systemctl --user start hyprland-session.target")
    hl.exec_cmd("hyprctl setcursor " .. cursor .. " 24")
    hl.exec_cmd(scripts_dir .. "/startup.sh & " .. scripts_dir .. "/polkit.sh")
    hl.exec_cmd("hyprsunset & nm-applet & copyq & bitwarden-desktop &")
    hl.exec_cmd("zotero", { workspace = "10" })
end)
