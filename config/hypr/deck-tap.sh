#!/bin/sh
# tap-Super -> deck. Called from the SUPER+SUPER_L release bind.
# Gate: _G.superCombo in the config VM (set true by the Super+<key> mirror binds,
# cleared on bare Super press). hyprctl eval emits no configreloaded -> no shell re-stomp.
if [ -z "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
    export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    export HYPRLAND_INSTANCE_SIGNATURE="$(ls "$XDG_RUNTIME_DIR/hypr/" 2>/dev/null | head -1)"
fi
[ -n "$HYPRLAND_INSTANCE_SIGNATURE" ] && exec hyprctl eval 'if not _G.superCombo then hl.dispatch(hl.dsp.global("shell:altar")) end'
