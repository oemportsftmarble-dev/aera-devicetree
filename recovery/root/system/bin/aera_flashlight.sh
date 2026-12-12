#!/system/bin/sh

DIR="/tmp/flashlight"
STATE_FILE="$DIR/brightness"
MAX_FILE="$DIR/max_brightness"

TORCH_MA=40
LAST=0

set_torch() {
    for node in /sys/class/leds/led:torch_0/brightness /sys/class/leds/led:torch_3/brightness; do
        [ -e "$node" ] && echo "$1" > "$node" 2>/dev/null
    done
}

set_switch() {
    for node in /sys/class/leds/led:switch_0/brightness; do
        [ -e "$node" ] && echo "$1" > "$node" 2>/dev/null
    done
}

apply_state() {
    STATE=""
    IFS= read -r STATE < "$STATE_FILE" 2>/dev/null

    case "$STATE" in
        1|[1-9]*)
            if [ "$LAST" != "1" ]; then
                set_torch "$TORCH_MA"
                set_switch 1
                LAST=1
            fi
            ;;
        *)
            if [ "$LAST" != "0" ]; then
                set_switch 0
                set_torch 0
                LAST=0
            fi
            ;;
    esac
}

# Handle event callbacks from inotifyd, which runs PROG as a bare path with
# arguments: aera_flashlight.sh <events> <file>. A string such as
# "$0 --event" would be treated as a single, nonexistent program name.
if [ "$#" -ge 2 ] && [ "${2%%:*}" = "$STATE_FILE" ]; then
    [ -f "$DIR/.last" ] && IFS= read -r LAST < "$DIR/.last" 2>/dev/null
    apply_state
    echo "$LAST" > "$DIR/.last"
    exit 0
fi

rm -rf "$DIR"
mkdir -p "$DIR"

echo 1 > "$MAX_FILE"
echo 0 > "$STATE_FILE"
echo 0 > "$DIR/.last"
chmod 666 "$MAX_FILE" "$STATE_FILE"

set_switch 0
set_torch 0

if command -v inotifyd >/dev/null 2>&1; then
    exec inotifyd "$0" "$STATE_FILE:w"
fi

# Fallback if inotifyd is absent
while true; do
    apply_state
    sleep 1
done
