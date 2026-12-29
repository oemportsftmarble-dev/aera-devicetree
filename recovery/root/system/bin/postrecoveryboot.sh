#!/system/bin/sh
#
# Post-recovery-boot hook for POCO F5 / Redmi Note 12 Turbo (marble).
# Ensures touchscreen (across stock, AOSP, and ported 5.10/6.6 ROMs),
# PM8350C flashlight (leds-qti-flash), and OLED backlight are operational.
#

MODE="${1:-}"
LOGF=/tmp/recovery.log
DLKM_MNT=/tmp/aera_vendor_dlkm
SYS_DLKM_MNT=/tmp/aera_system_dlkm
VENDOR_MNT=/tmp/aera_vendor
ODM_MNT=/tmp/aera_odm
DLKM_MOUNTED=0
SYS_DLKM_MOUNTED=0
VENDOR_MOUNTED=0
ODM_MOUNTED=0

cleanup_mounts() {
    if [ "$DLKM_MOUNTED" -eq 1 ]; then
        umount "$DLKM_MNT" 2>/dev/null
        rmdir "$DLKM_MNT" 2>/dev/null
        DLKM_MOUNTED=0
    elif [ "$DLKM_MOUNTED" -eq 2 ]; then
        umount /vendor_dlkm 2>/dev/null
        DLKM_MOUNTED=0
    fi
    if [ "$SYS_DLKM_MOUNTED" -eq 1 ]; then
        umount "$SYS_DLKM_MNT" 2>/dev/null
        rmdir "$SYS_DLKM_MNT" 2>/dev/null
        SYS_DLKM_MOUNTED=0
    fi
    if [ "$VENDOR_MOUNTED" -eq 1 ]; then
        umount "$VENDOR_MNT" 2>/dev/null
        rmdir "$VENDOR_MNT" 2>/dev/null
        VENDOR_MOUNTED=0
    fi
    if [ "$ODM_MOUNTED" -eq 1 ]; then
        umount "$ODM_MNT" 2>/dev/null
        rmdir "$ODM_MNT" 2>/dev/null
        ODM_MOUNTED=0
    fi
}

trap cleanup_mounts EXIT
trap 'cleanup_mounts; exit 129' HUP
trap 'cleanup_mounts; exit 130' INT
trap 'cleanup_mounts; exit 143' TERM

canonical_mod_name() {
    local name
    name=$(basename "$1")
    name="${name%.ko}"
    echo "$name" | tr '-' '_'
}

mod_is_loaded() {
    local mname
    mname=$(canonical_mod_name "$1")
    grep -q "^${mname} " /proc/modules 2>/dev/null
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

wait_for_touch_input() {
    local max_tries="${1:-25}"
    local tries=0
    while [ "$tries" -lt "$max_tries" ]; do
        if has_touch_input; then
            return 0
        fi
        usleep 200000 2>/dev/null || sleep 0.2 2>/dev/null || sleep 1
        tries=$((tries + 1))
    done
    return 1
}

mount_logical_ro() {
    local name="$1"
    local mnt="$2"
    local slot
    slot=$(getprop ro.boot.slot_suffix 2>/dev/null)
    mkdir -p "$mnt" 2>/dev/null
    for dev in \
        "/dev/block/mapper/${name}${slot}" \
        "/dev/block/mapper/${name}"; do
        [ -b "$dev" ] || continue
        if mount -t erofs -o ro "$dev" "$mnt" 2>/dev/null ||
           mount -t ext4 -o ro,noload "$dev" "$mnt" 2>/dev/null ||
           mount -o ro "$dev" "$mnt" 2>/dev/null; then
            return 0
        fi
    done
    return 1
}

mount_rom_sources() {
    if [ "$DLKM_MOUNTED" -eq 0 ]; then
        if grep -q " /vendor_dlkm " /proc/mounts 2>/dev/null ||
           { [ -d /vendor_dlkm/lib/modules ] && [ -n "$(ls -A /vendor_dlkm/lib/modules 2>/dev/null)" ]; }; then
            :
        elif mount_logical_ro vendor_dlkm "$DLKM_MNT"; then
            DLKM_MOUNTED=1
        elif mount /vendor_dlkm 2>/dev/null; then
            DLKM_MOUNTED=2
        fi
    fi

    if [ "$SYS_DLKM_MOUNTED" -eq 0 ]; then
        if grep -q " /system_dlkm " /proc/mounts 2>/dev/null ||
           { [ -d /system_dlkm/lib/modules ] && [ -n "$(ls -A /system_dlkm/lib/modules 2>/dev/null)" ]; }; then
            :
        elif mount_logical_ro system_dlkm "$SYS_DLKM_MNT"; then
            SYS_DLKM_MOUNTED=1
        fi
    fi

    if [ "$VENDOR_MOUNTED" -eq 0 ]; then
        if grep -q " /vendor " /proc/mounts 2>/dev/null; then
            :
        elif mount_logical_ro vendor "$VENDOR_MNT"; then
            VENDOR_MOUNTED=1
        fi
    fi

    if [ "$ODM_MOUNTED" -eq 0 ]; then
        if grep -q " /odm " /proc/mounts 2>/dev/null; then
            :
        elif mount_logical_ro odm "$ODM_MNT"; then
            ODM_MOUNTED=1
        fi
    fi
}

# Copy missing touch firmware files into ramdisk /vendor/firmware/ so firmware
# stays accessible in RAM after temporary ROM mounts are torn down.
stage_touch_firmware_to_ram() {
    mkdir -p /vendor/firmware 2>/dev/null
    for fwdir in \
        "${VENDOR_MNT}/firmware" \
        "${VENDOR_MNT}/firmware/tp" \
        "${VENDOR_MNT}/etc/firmware" \
        "${ODM_MNT}/firmware" \
        "${ODM_MNT}/firmware/tp" \
        "${ODM_MNT}/etc/firmware"; do
        [ -d "$fwdir" ] || continue
        for item in "$fwdir"/*; do
            [ -f "$item" ] || continue
            base=$(basename "$item")
            case "$base" in
                *goodix*|*focal*|*fts*|tp_*|*_tp*|*touch*|*gt99*|*9916*|*novatek*|*nt36*|*synap*|*berlin*|*himax*|*ilitek*|*aw8697*)
                    [ -e "/vendor/firmware/${base}" ] || cp -f "$item" "/vendor/firmware/${base}" 2>/dev/null
                    ;;
            esac
        done
    done

    for root in "${VENDOR_MNT}/firmware" "${VENDOR_MNT}/etc/firmware" "${ODM_MNT}/firmware" "${ODM_MNT}/etc/firmware"; do
        [ -d "$root" ] || continue
        for sub in "$root"/*; do
            [ -d "$sub" ] || continue
            for item in "$sub"/*.bin "$sub"/*.cfg "$sub"/*.img "$sub"/*.fw; do
                [ -f "$item" ] || continue
                base=$(basename "$item")
                case "$base" in
                    *goodix*|*focal*|*fts*|tp_*|*_tp*|*touch*|*gt99*|*9916*|*novatek*|*nt36*|*synap*|*berlin*|*himax*|*ilitek*|*aw8697*)
                        [ -e "/vendor/firmware/${base}" ] || cp -f "$item" "/vendor/firmware/${base}" 2>/dev/null
                        ;;
                esac
            done
        done
    done
}

is_excluded_ko() {
    case "$1" in
        *3626*|*_fp*|*fod*|*health*|*usb*|*ps2*|*dummy*|*hid*|*key*|*audio*)
            return 0
            ;;
    esac
    return 1
}

is_touch_ko() {
    local b="$1"
    if is_excluded_ko "$b"; then
        return 1
    fi
    case "$b" in
        goodix*.ko|focaltech*.ko|fts_touch*.ko|oplus_bsp_tp*.ko|*gt99*.ko|*9916*.ko|*berlin*.ko|*touch*.ko)
            return 0
            ;;
    esac
    return 1
}

collect_module_roots() {
    local kver seen="|" base
    kver=$(uname -r 2>/dev/null)
    for base in \
        ${kver:+"/vendor_dlkm/lib/modules/${kver}"} \
        "/vendor_dlkm/lib/modules" \
        ${kver:+"${DLKM_MNT}/lib/modules/${kver}"} \
        "${DLKM_MNT}/lib/modules" \
        ${kver:+"/system_dlkm/lib/modules/${kver}"} \
        "/system_dlkm/lib/modules" \
        ${kver:+"${SYS_DLKM_MNT}/lib/modules/${kver}"} \
        "${SYS_DLKM_MNT}/lib/modules" \
        ${kver:+"/vendor/lib/modules/${kver}"} \
        "/vendor/lib/modules" \
        ${kver:+"${VENDOR_MNT}/lib/modules/${kver}"} \
        "${VENDOR_MNT}/lib/modules" \
        ${kver:+"/odm/lib/modules/${kver}"} \
        "/odm/lib/modules" \
        ${kver:+"${ODM_MNT}/lib/modules/${kver}"} \
        "${ODM_MNT}/lib/modules" \
        ${kver:+"/lib/modules/${kver}"} \
        "/lib/modules"; do
        [ -d "$base" ] || continue
        case "$seen" in
            *"|${base}|"*) continue ;;
        esac
        seen="${seen}${base}|"
        echo "$base"
    done
}

find_modprobe_dir() {
    local cur="$1"
    local depth=0
    while [ "$depth" -lt 6 ] && [ -n "$cur" ] && [ "$cur" != "/" ]; do
        if [ -f "${cur}/modules.dep" ]; then
            echo "$cur"
            return 0
        fi
        cur=$(dirname "$cur")
        depth=$((depth + 1))
    done
    return 1
}

find_rom_module() {
    local mod_under mod_dash root found
    mod_under=$(echo "$1" | tr '-' '_')
    mod_dash=$(echo "$1" | tr '_' '-')
    for root in $(collect_module_roots); do
        if [ -f "${root}/${mod_under}.ko" ]; then
            echo "${root}/${mod_under}.ko"
            return 0
        fi
        if [ -f "${root}/${mod_dash}.ko" ]; then
            echo "${root}/${mod_dash}.ko"
            return 0
        fi
        found=$(find "$root" -maxdepth 6 -type f \( -name "${mod_under}.ko" -o -name "${mod_dash}.ko" \) 2>/dev/null | head -n 1)
        if [ -n "$found" ] && [ -f "$found" ]; then
            echo "$found"
            return 0
        fi
    done
    return 1
}

load_rom_module() {
    local mod_name="$1"
    local ko=""

    if mod_is_loaded "$mod_name"; then
        return 0
    fi

    ko=$(find_rom_module "$mod_name")
    if [ -z "$ko" ]; then
        mount_rom_sources
        ko=$(find_rom_module "$mod_name")
    fi

    if [ -n "$ko" ]; then
        local dir mpdir modprobe_bin=""
        dir=$(dirname "$ko")
        mpdir=$(find_modprobe_dir "$dir" || true)
        if [ -x /system/bin/modprobe ]; then
            modprobe_bin="/system/bin/modprobe"
        elif command -v modprobe >/dev/null 2>&1; then
            modprobe_bin="modprobe"
        fi
        if [ -n "$mpdir" ] && [ -n "$modprobe_bin" ]; then
            if "$modprobe_bin" -d "$mpdir" "$mod_name" 2>/dev/null; then
                echo "I:postrecoveryboot: modprobed ${mod_name} from ${mpdir}" >> "$LOGF"
                return 0
            fi
        fi
        if insmod "$ko" 2>/dev/null; then
            echo "I:postrecoveryboot: loaded ${ko}" >> "$LOGF"
            return 0
        fi
    fi
    return 1
}

try_load_exact_ko() {
    local ko_path="$1"
    local unload_first="${2:-0}"
    local mname dir mpdir modprobe_bin=""

    [ -f "$ko_path" ] || return 1
    mname=$(canonical_mod_name "$ko_path")
    dir=$(dirname "$ko_path")
    mpdir=$(find_modprobe_dir "$dir" || true)

    if [ "$unload_first" = "1" ] && mod_is_loaded "$mname"; then
        if rmmod "$mname" 2>/dev/null; then
            echo "I:postrecoveryboot: unloaded ${mname} before reloading ${ko_path}" >> "$LOGF"
        else
            echo "W:postrecoveryboot: failed to unload ${mname}" >> "$LOGF"
        fi
    fi

    if insmod "$ko_path" 2>/dev/null; then
        echo "I:postrecoveryboot: insmod ${ko_path}" >> "$LOGF"
        return 0
    fi

    if [ -x /system/bin/modprobe ]; then
        modprobe_bin="/system/bin/modprobe"
    elif command -v modprobe >/dev/null 2>&1; then
        modprobe_bin="modprobe"
    fi
    if [ -n "$mpdir" ] && [ -n "$modprobe_bin" ]; then
        "$modprobe_bin" -d "$mpdir" "$mname" 2>/dev/null || true
        if mod_is_loaded "$mname"; then
            echo "I:postrecoveryboot: modprobed ${mname} from ${mpdir}" >> "$LOGF"
            return 0
        fi
        if insmod "$ko_path" 2>/dev/null; then
            echo "I:postrecoveryboot: insmod ${ko_path}" >> "$LOGF"
            return 0
        fi
    fi
    return 1
}

collect_all_kos() {
    local root seen="|" ko
    for root in $(collect_module_roots); do
        for ko in $(find "$root" -maxdepth 6 -type f -name "*.ko" 2>/dev/null); do
            [ -f "$ko" ] || continue
            case "$seen" in
                *"|${ko}|"*) continue ;;
            esac
            seen="${seen}${ko}|"
            echo "$ko"
        done
    done
}

collect_touch_kos() {
    local ko
    for ko in $(collect_all_kos); do
        if is_touch_ko "$(basename "$ko")"; then
            echo "$ko"
        fi
    done
}

is_touch_dt_candidate() {
    local dev_name="$1"
    local compat="$2"
    case "$dev_name" in
        spi0.*)
            return 0
            ;;
    esac
    case "$compat" in
        *goodix*|*gt99*|*9916*|*berlin*|*touch*|*focal*|*fts*|*novatek*|*nt36*|*synap*|*oplus*|*himax*|*ilitek*|*chipone*|*st,*)
            return 0
            ;;
    esac
    return 1
}

try_bind_unbound_touch_by_dt() {
    local dev dev_name compat ko bname all_kos
    all_kos=$(collect_all_kos)

    for dev in /sys/bus/spi/devices/* /sys/bus/i2c/devices/*; do
        [ -e "$dev" ] || continue
        [ ! -e "${dev}/driver" ] || continue
        [ -r "${dev}/of_node/compatible" ] || continue
        dev_name=$(basename "$dev")

        for compat in $(tr '\000' '\n' < "${dev}/of_node/compatible" 2>/dev/null); do
            [ -n "$compat" ] || continue
            is_touch_dt_candidate "$dev_name" "$compat" || continue

            for ko in $all_kos; do
                [ -f "$ko" ] || continue
                bname=$(basename "$ko")
                is_excluded_ko "$bname" && continue
                if tr '\000' '\n' < "$ko" 2>/dev/null | grep -Fqx "$compat"; then
                    echo "I:postrecoveryboot: matched DT ${compat} (${dev_name}) -> ${ko}" >> "$LOGF"
                    if try_load_exact_ko "$ko" 1; then
                        if wait_for_touch_input 15; then
                            echo "I:postrecoveryboot: touch input ready via DT match (${compat} -> ${ko})" >> "$LOGF"
                            return 0
                        fi
                    fi
                fi
            done
        done
    done
    return 1
}

dump_touch_diagnostics() {
    echo "W:postrecoveryboot: touch input still missing; dumping diagnostics" >> "$LOGF"
    for dev in /sys/bus/spi/devices/*; do
        [ -e "$dev" ] || continue
        local drv="UNBOUND" compat=""
        [ -e "${dev}/driver" ] && drv=$(basename "$(readlink -f "${dev}/driver" 2>/dev/null)")
        [ -r "${dev}/of_node/compatible" ] && compat=$(tr '\000' ',' < "${dev}/of_node/compatible" 2>/dev/null)
        echo "I:postrecoveryboot: diag spi $(basename "$dev") drv=${drv} compat=${compat}" >> "$LOGF"
    done
    grep -iE "touch|tp|goodix|gt99|9916|berlin|fts|focal|nt36|synap|qts|xiaomi|panel" /proc/modules 2>/dev/null | while read -r line; do
        echo "I:postrecoveryboot: diag mod ${line}" >> "$LOGF"
    done
}

reload_touch() {
    local force_reload="$1"
    local touch_kos=""
    local seen_paths=""
    local ko bname mname

    mount_rom_sources
    stage_touch_firmware_to_ram

    for dep in panel_event_notifier xiaomi_touch qts; do
        load_rom_module "$dep" >/dev/null 2>&1 || true
    done

    # Phase A: Match unbound SPI/I2C DT compatible strings directly to exact .ko files.
    if [ "$force_reload" != "1" ] && ! has_touch_input; then
        if try_bind_unbound_touch_by_dt; then
            return 0
        fi
    fi

    # Phase B: Fallback clean unload & reload across all distinct touch .ko paths.
    touch_kos=$(collect_touch_kos)
    if [ -z "$touch_kos" ]; then
        echo "W:postrecoveryboot: no touch .ko found; skipping reload" >> "$LOGF"
        dump_touch_diagnostics
        return 1
    fi

    if [ "$force_reload" = "1" ]; then
        rmmod goodix_ts 2>/dev/null
        rmmod goodix_core 2>/dev/null
    fi

    for ko in $touch_kos; do
        case "$seen_paths" in
            *"|${ko}|"*) continue ;;
        esac
        seen_paths="${seen_paths}|${ko}|"

        bname=$(basename "$ko")
        mname=$(canonical_mod_name "$bname")
        [ "$mname" = "xiaomi_touch" ] && continue

        if try_load_exact_ko "$ko" 1; then
            if wait_for_touch_input 25; then
                echo "I:postrecoveryboot: touch input ready (${ko})" >> "$LOGF"
                return 0
            fi
        fi
    done

    if ! has_touch_input; then
        dump_touch_diagnostics
    fi
    return 0
}

# 1. Recover touchscreen if no touch input is registered or Goodix IRQ is stuck disabled
force_goodix_reload=0
for f in /sys/devices/platform/goodix_ts*/irq_info; do
    [ -r "$f" ] || continue
    if grep -q "state:disabled" "$f" 2>/dev/null; then
        echo "I:postrecoveryboot: Goodix IRQ disabled, re-probing touch" >> "$LOGF"
        force_goodix_reload=1
    fi
    break
done

if ! has_touch_input || [ "$force_goodix_reload" -eq 1 ]; then
    reload_touch "$force_goodix_reload"
fi

if [ "$MODE" = "--touch-only" ]; then
    exit 0
fi

# 2. Ensure PM8350C flashlight driver is loaded on modular 6.6 kernels
if [ ! -e /sys/class/leds/led:torch_0/brightness ]; then
    load_rom_module leds-qti-flash >/dev/null 2>&1 || true
fi

# 3. Ensure OLED backlight is not left at 0 after early DRM bring-up
BL=/sys/class/backlight/panel0-backlight/brightness
if [ -r "$BL" ] && [ -w "$BL" ]; then
    cur_bl=$(cat "$BL" 2>/dev/null)
    if [ "${cur_bl:-0}" -eq 0 ] 2>/dev/null; then
        echo 420 > "$BL" 2>/dev/null
    fi
fi

exit 0
