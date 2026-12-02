#!/bin/bash
# xfreerdp3 /action-script hook (passed by BarWidget.launchRemoteDesktop when
# the RDP Super key switch is on "Host").
#
# xfreerdp3 first runs `rdp-action.sh key` and intercepts every key
# combination printed. When one is pressed it runs `rdp-action.sh key <combo>`;
# printing "key-local" keeps the keys from reaching the remote machine.
#
# Shift+Escape -- the same release hotkey gliff uses -- flips Hyprland's
# no_shortcuts_inhibit property on the focused (RDP) window. While it's set,
# Hyprland ignores xfreerdp3's keyboard grab for its own bindings, so Super
# and every Omarchy shortcut work over the session; pressing it again hands
# Super back to the remote machine.

# xfreerdp3 also asks `rdp-action.sh xevent` for the X events to forward and
# aborts the whole connection if that prints nothing ("[ActionScript] No data
# returned"). Answer with a name no real X event has, so it never calls back.
if [[ ${1:-} == xevent ]]; then
  [[ -z ${2:-} ]] && echo "UplinkNoXEvents"
  exit 0
fi

[[ ${1:-} == key ]] || exit 0

if [[ -z ${2:-} ]]; then
  echo "Shift+Escape"
  exit 0
fi

# FreeRDP lowercases the combination before calling back ("shift+escape",
# xf_keyboard.c) even though it matched the registered list case-insensitively.
[[ ${2,,} == "shift+escape" ]] || exit 0
echo "key-local"

addr=$(hyprctl activewindow -j 2>/dev/null | jq -r '.address // empty')
[[ $addr =~ ^0x[0-9a-fA-F]+$ ]] || exit 0

if [[ $(hyprctl getprop "address:$addr" no_shortcuts_inhibit 2>/dev/null) == true ]]; then
  value=0 message="Super key → remote desktop"
else
  value=1 message="Super key → Omarchy"
fi

hyprctl dispatch "hl.dsp.window.set_prop({ prop = \"no_shortcuts_inhibit\", value = \"$value\", window = \"address:$addr\" })" >/dev/null
"${OMARCHY_PATH:-/usr/share/omarchy}/bin/omarchy-notification-send" --app-name Uplink "$message" "Shift+Esc to switch back" >/dev/null 2>&1 &
exit 0
