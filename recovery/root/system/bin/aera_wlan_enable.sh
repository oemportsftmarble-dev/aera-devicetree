#!/system/bin/sh

# Cold boot wifi fix (5.10 + 6.6 AOSP/HyperOS)
kmsg() { echo "<6>aera-wlan: $*" > /dev/kmsg; }

WLAN_PERSIST_MNT=/mnt/wlan_persist
WLAN_VDLKM_MNT=/tmp/wlan_vendor_dlkm
WLAN_SDLKM_MNT=/tmp/wlan_system_dlkm
PERSIST_MOUNTED=0
VDLKM_MOUNTED=0
SDLKM_MOUNTED=0

cleanup_wlan_mounts() {
    if [ "$PERSIST_MOUNTED" -eq 1 ]; then
        umount "$WLAN_PERSIST_MNT" 2>/dev/null
        rmdir "$WLAN_PERSIST_MNT" 2>/dev/null
        PERSIST_MOUNTED=0
    fi
    if [ "$VDLKM_MOUNTED" -eq 1 ]; then
        umount "$WLAN_VDLKM_MNT" 2>/dev/null
        rmdir "$WLAN_VDLKM_MNT" 2>/dev/null
        VDLKM_MOUNTED=0
    fi
    if [ "$SDLKM_MOUNTED" -eq 1 ]; then
        umount "$WLAN_SDLKM_MNT" 2>/dev/null
        rmdir "$WLAN_SDLKM_MNT" 2>/dev/null
        SDLKM_MOUNTED=0
    fi
}

trap cleanup_wlan_mounts EXIT
trap 'cleanup_wlan_mounts; exit 129' HUP
trap 'cleanup_wlan_mounts; exit 130' INT
trap 'cleanup_wlan_mounts; exit 143' TERM

copy_wlan_mac() {
    local src="$1"
    [ -f "$src" ] || return 1
    mkdir -p /etc/firmware/wlan/qca_cld/qca6490 /vendor/firmware/wlan/qca_cld/qca6490 2>/dev/null
    cp -f "$src" /etc/firmware/wlan/qca_cld/qca6490/wlan_mac.bin 2>/dev/null
    cp -f "$src" /vendor/firmware/wlan/qca_cld/qca6490/wlan_mac.bin 2>/dev/null
    return 0
}

stage_wlan_mac() {
    if [ -f /etc/firmware/wlan/qca_cld/qca6490/wlan_mac.bin ] && \
       [ -f /vendor/firmware/wlan/qca_cld/qca6490/wlan_mac.bin ]; then
        return 0
    fi
    for src in /persist/qca6490/wlan_mac.bin /persist/wlan_mac.bin; do
        if copy_wlan_mac "$src"; then
            return 0
        fi
    done
    if ! grep -q " /persist " /proc/mounts 2>/dev/null; then
        mkdir -p "$WLAN_PERSIST_MNT" 2>/dev/null
        if mount -t ext4 -o ro,noload /dev/block/bootdevice/by-name/persist "$WLAN_PERSIST_MNT" 2>/dev/null ||
           mount -t ext4 -o ro /dev/block/bootdevice/by-name/persist "$WLAN_PERSIST_MNT" 2>/dev/null; then
            PERSIST_MOUNTED=1
            for src in "${WLAN_PERSIST_MNT}/qca6490/wlan_mac.bin" "${WLAN_PERSIST_MNT}/wlan_mac.bin"; do
                copy_wlan_mac "$src" && break
            done
            umount "$WLAN_PERSIST_MNT" 2>/dev/null
            rmdir "$WLAN_PERSIST_MNT" 2>/dev/null
            PERSIST_MOUNTED=0
        else
            rmdir "$WLAN_PERSIST_MNT" 2>/dev/null
        fi
    fi
}

mod_loaded() {
    local mname
    mname=$(echo "$1" | tr '-' '_')
    grep -q "^${mname} " /proc/modules 2>/dev/null
}

wlan_stack_loaded() {
    mod_loaded cnss2 || return 1
    mod_loaded qca_cld3_qca6490 || mod_loaded qca_cld3_qca6750 || mod_loaded qca_cld3_wlan
}

mount_dlkm_ro() {
    local part="$1"
    local mnt="$2"
    local slot dev
    slot=$(getprop ro.boot.slot_suffix 2>/dev/null)
    mkdir -p "$mnt" 2>/dev/null
    for dev in "/dev/block/mapper/${part}${slot}" "/dev/block/mapper/${part}"; do
        [ -b "$dev" ] || continue
        if mount -t erofs -o ro "$dev" "$mnt" 2>/dev/null ||
           mount -t ext4 -o ro,noload "$dev" "$mnt" 2>/dev/null ||
           mount -o ro "$dev" "$mnt" 2>/dev/null; then
            return 0
        fi
    done
    rmdir "$mnt" 2>/dev/null
    return 1
}

find_wlan_ko() {
    local mod_under mod_dash dir found
    mod_under=$(echo "$1" | tr '-' '_')
    mod_dash=$(echo "$1" | tr '_' '-')
    shift
    for dir in "$@"; do
        [ -d "$dir" ] || continue
        if [ -f "${dir}/${mod_under}.ko" ]; then
            echo "${dir}/${mod_under}.ko"
            return 0
        fi
        if [ -f "${dir}/${mod_dash}.ko" ]; then
            echo "${dir}/${mod_dash}.ko"
            return 0
        fi
        found=$(find "$dir" -maxdepth 6 -type f \( -name "${mod_under}.ko" -o -name "${mod_dash}.ko" \) 2>/dev/null | head -n 1)
        if [ -n "$found" ] && [ -f "$found" ]; then
            echo "$found"
            return 0
        fi
    done
    return 1
}

load_wlan_pass() {
    local mod ko loaded_any=0
    for mod in \
        rfkill cfg80211 mac80211 libarc4 \
        cnss_prealloc cnss_utils mi_cnss_statistic cnss_nl \
        cnss_plat_ipc_qmi_svc wlan_firmware_service cnss2 \
        qca_cld3_qca6490 qca_cld3_qca6750 qca_cld3_wlan; do
        mod_loaded "$mod" && continue
        ko=$(find_wlan_ko "$mod" "$@")
        if [ -n "$ko" ]; then
            if insmod "$ko" 2>/dev/null; then
                kmsg "loaded ${mod} from ${ko}"
                loaded_any=1
            fi
        fi
    done
    [ "$loaded_any" -eq 1 ]
}

load_missing_wlan_modules() {
    wlan_stack_loaded && return 0

    local kver
    kver=$(uname -r 2>/dev/null)
    load_wlan_pass \
        /tmp/post_decrypt_modules \
        ${kver:+"/lib/modules/${kver}"} /lib/modules \
        ${kver:+"/tmp/vendor_dlkm/lib/modules/${kver}"} /tmp/vendor_dlkm/lib/modules || true

    if ! wlan_stack_loaded; then
        if ! grep -q " /system_dlkm " /proc/mounts 2>/dev/null && mount_dlkm_ro system_dlkm "$WLAN_SDLKM_MNT"; then
            SDLKM_MOUNTED=1
        fi
        if ! grep -q " /vendor_dlkm " /proc/mounts 2>/dev/null && mount_dlkm_ro vendor_dlkm "$WLAN_VDLKM_MNT"; then
            VDLKM_MOUNTED=1
        fi
        load_wlan_pass \
            /tmp/post_decrypt_modules \
            ${kver:+"/system_dlkm/lib/modules/${kver}"} /system_dlkm/lib/modules \
            ${kver:+"${WLAN_SDLKM_MNT}/lib/modules/${kver}"} "${WLAN_SDLKM_MNT}/lib/modules" \
            ${kver:+"/vendor_dlkm/lib/modules/${kver}"} /vendor_dlkm/lib/modules \
            ${kver:+"${WLAN_VDLKM_MNT}/lib/modules/${kver}"} "${WLAN_VDLKM_MNT}/lib/modules" \
            ${kver:+"/lib/modules/${kver}"} /lib/modules || true
        # Release temporary dynamic partition mounts immediately before waiting on wlan0.
        cleanup_wlan_mounts
    fi

    if [ -w /sys/kernel/cnss/fs_ready ]; then
        echo 1 > /sys/kernel/cnss/fs_ready 2>/dev/null
    fi
}

stage_wlan_mac
load_missing_wlan_modules

tries=0
while [ ! -e /dev/wlan ] && [ ! -r /sys/class/wlan/wlan/dev ] && [ "$tries" -lt 30 ]; do
    tries=$((tries + 1))
    usleep 100000 2>/dev/null || sleep 0.1 2>/dev/null || sleep 1
done

if [ ! -e /dev/wlan ]; then
    devname="$(cat /sys/class/wlan/wlan/dev 2>/dev/null)"
    if [ -n "${devname}" ]; then
        mknod /dev/wlan c "${devname%%:*}" "${devname##*:}" 2>/dev/null
        chmod 0660 /dev/wlan 2>/dev/null
    fi
fi

if [ -e /dev/wlan ]; then
    kmsg "asserting /dev/wlan ON"
    echo ON > /dev/wlan 2>/dev/null
else
    kmsg "/dev/wlan missing after module pass"
fi

# Wait up to 30 seconds for the host driver to register wlan0. This runs here
# rather than as an init "wait" so init is never blocked.
tries=0
while [ ! -e /sys/class/net/wlan0 ] && [ "$tries" -lt 300 ]; do
    tries=$((tries + 1))
    sleep 0.1
done

if [ -e /sys/class/net/wlan0 ]; then
    kmsg "wlan0 up, starting wpa_supplicant"
else
    kmsg "wlan0 did not appear after 30s, starting wpa_supplicant anyway"
fi
setprop ctl.start wpa_supplicant
setprop sys.aera.wlan.up 0
