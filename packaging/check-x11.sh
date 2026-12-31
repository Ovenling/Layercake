#!/usr/bin/env bash
# Exercise egui and its rendering worker with a private display and profile.
set -euo pipefail
work=$(mktemp -d)
cleanup() {
    if [[ -n ${app:-} ]]; then kill "$app" 2>/dev/null || :; wait "$app" 2>/dev/null || :; fi
    if [[ -n ${server:-} ]]; then kill "$server" 2>/dev/null || :; wait "$server" 2>/dev/null || :; fi
    rm -rf -- "$work"
}
trap cleanup EXIT
export HOME="$work" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" TMPDIR="$work/tmp"
export XDG_RUNTIME_DIR="$work/run" XDG_STATE_HOME="$work/state" XDG_DATA_HOME="$work/data"
mkdir -m 700 "$XDG_RUNTIME_DIR" "$TMPDIR"
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY EGL_PLATFORM DBUS_SESSION_BUS_ADDRESS
export XDG_SESSION_TYPE=x11 LIBGL_ALWAYS_SOFTWARE=1
if [[ -n ${LAYERCAKE_MESA_LIB:-} ]]; then
    export LD_LIBRARY_PATH="$LAYERCAKE_MESA_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi
Xvfb -displayfd 3 -nolisten tcp -screen 0 1600x1100x24 3>"$work/display" >"$work/xvfb.log" 2>&1 &
server=$!
for _ in {1..100}; do
    [[ ! -s $work/display ]] || break
    kill -0 "$server" 2>/dev/null || break
    sleep .1
done
[[ $(<"$work/display") =~ ^[0-9]+$ ]] || { cat "$work/xvfb.log" >&2; exit 1; }
DISPLAY=:$(<"$work/display")
export DISPLAY
preview=("${1:?Preview executable}" "${2:?Lua composition}" --backend software --width 960 --height 540 --fps 60 --duration 120)
"${preview[@]}" >"$work/app.log" 2>&1 &
app=$!
for _ in {1..250}; do
    kill -0 "$app" 2>/dev/null || break
    # WM_CLASS remains readable even in a build sandbox with a C locale.
    if xwininfo -root -tree 2>/dev/null | grep -E '"ing[.]ovenl[.]layercake".*[0-9]{3,}x[0-9]{3,}'; then
        sleep 1
        kill -0 "$app" 2>/dev/null || break
        # A title alone can come from a window with a dead render worker.
        # A successful screenshot requires a delivered composition frame.
        timeout 60 "${preview[@]}" --screenshot "$work/preview.png"
        [[ $(od -An -tx1 -N8 "$work/preview.png" | tr -d '[:space:]') == 89504e470d0a1a0a ]]
        test "$(stat -c %s "$work/preview.png")" -gt 1000
        exit 0
    fi
    sleep .1
done
cat "$work/app.log" >&2
xwininfo -root -tree >&2 || :
echo "Expected an X11 application window" >&2
exit 1
