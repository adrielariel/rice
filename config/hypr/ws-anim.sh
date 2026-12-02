#!/bin/sh
# Re-assert the ML4W workspace-switch animation after the glyph shell's post-reload re-apply
# (Theme.workspaces() -> speed 5 / standard / wsAnim).
# hyprctl eval sends no configreloaded, so the shell does not re-stomp after this.
sleep 3
if [ -z "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
    export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    export HYPRLAND_INSTANCE_SIGNATURE="$(ls "$XDG_RUNTIME_DIR/hypr/" 2>/dev/null | head -1)"
fi
[ -n "$HYPRLAND_INSTANCE_SIGNATURE" ] && exec hyprctl eval 'hl.animation({ leaf = "workspaces", enabled = true, speed = 1.5, bezier = "menu_decel", style = "slidefade 90%" })'
