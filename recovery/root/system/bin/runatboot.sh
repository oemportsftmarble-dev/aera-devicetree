#!/system/bin/sh
#
# Runs on recovery startup (AERA calls /system/bin/runatboot.sh).
#

LOGF=/tmp/recovery.log

LOGMSG() {
    echo "I:$@" >> $LOGF
}

has_touch_input() {
    for absf in /sys/class/input/input*/capabilities/abs; do
        [ -r "$absf" ] || continue
        if awk '
            {
                n = split($0, a, /[ \t]+/)
                if (n < 1) next
                h = tolower(a[n])
                if (length(h) >= 14 && index("2367abef", substr(h, length(h) - 13, 1)) > 0)
                    found = 1
            }
            END { exit(found ? 0 : 1) }
        ' "$absf" 2>/dev/null; then
            return 0
        fi
    done
    return 1
}

reset_touch() {
    local found=0
    for node in /sys/devices/platform/goodix_ts*; do
        [ -d "$node" ] || continue
        found=1
        [ -w "$node/reset" ] || continue
        if [ -r "$node/irq_info" ] && grep -q "state:disabled" "$node/irq_info" 2>/dev/null; then
            LOGMSG "Resetting Goodix touchscreen ($node, IRQ disabled)..."
            [ -w "$node/irq_info" ] && echo 1 > "$node/irq_info" 2>/dev/null
            echo 1 > "$node/reset" 2>/dev/null
        elif ! has_touch_input; then
            LOGMSG "Resetting Goodix touchscreen ($node, no touch input)..."
            [ -w "$node/irq_info" ] && echo 1 > "$node/irq_info" 2>/dev/null
            echo 1 > "$node/reset" 2>/dev/null
        else
            LOGMSG "Goodix touchscreen ($node) healthy; skipping reset..."
        fi
    done
    if [ "$found" -eq 0 ]; then
        LOGMSG "Goodix touchscreen sysfs not present; skipping reset..."
    fi
}

unmount_firmware_after_adsp() {
    grep -q " /firmware " /proc/mounts 2>/dev/null || return 0
    for svc in wpa_supplicant aera-wlan-service agm-service; do
        if [ "$(getprop "init.svc.${svc}" 2>/dev/null)" = "running" ]; then
            return 0
        fi
    done

    local tries=0 adsp="" candidate=""
    for candidate in /sys/class/remoteproc/remoteproc*; do
        [ -r "${candidate}/name" ] || continue
        case "$(cat "${candidate}/name" 2>/dev/null)" in
            *adsp*)
                adsp="${candidate}"
                break
                ;;
        esac
    done

    if [ -n "$adsp" ] && [ -r "${adsp}/state" ]; then
        while [ "$tries" -lt 20 ]; do
            grep -qx "running" "${adsp}/state" 2>/dev/null && break
            usleep 100000 2>/dev/null || sleep 0.1 2>/dev/null || sleep 1
            tries=$((tries + 1))
        done
    else
        while [ "$tries" -lt 20 ]; do
            [ -d /sys/class/power_supply/battery ] && break
            usleep 100000 2>/dev/null || sleep 0.1 2>/dev/null || sleep 1
            tries=$((tries + 1))
        done
    fi

    if grep -q " /vendor/firmware_mnt " /proc/mounts 2>/dev/null; then
        umount /vendor/firmware_mnt 2>/dev/null || true
    fi
    umount /firmware 2>/dev/null || true
}

load_global() {
    [ -e /config/usb_gadget/g1/strings/0x409/product ] && \
        echo "POCO F5" > /config/usb_gadget/g1/strings/0x409/product
    resetprop ro.aera.device_model "POCO F5" 2>/dev/null
    resetprop ro.product.model "POCO F5" 2>/dev/null
    LOGMSG "runatboot: POCO F5 (global) props set"
}

load_cn() {
    [ -e /config/usb_gadget/g1/strings/0x409/product ] && \
        echo "Redmi Note 12 Turbo" > /config/usb_gadget/g1/strings/0x409/product
    resetprop ro.aera.device_model "Redmi Note 12 Turbo" 2>/dev/null
    resetprop ro.product.model "Redmi Note 12 Turbo" 2>/dev/null
    LOGMSG "runatboot: Redmi Note 12 Turbo (CN) props set"
}

SCRIPT_NAME="$(basename "$0")"

LOGMSG "---$SCRIPT_NAME start---"

region=$(getprop ro.boot.hwc)
LOGMSG "runatboot: detected region: ${region:-unknown}"

case "$region" in
    CN) load_cn ;;
    *)  load_global ;;
esac

reset_touch
unmount_firmware_after_adsp

LOGMSG "---$SCRIPT_NAME end---"
exit 0
