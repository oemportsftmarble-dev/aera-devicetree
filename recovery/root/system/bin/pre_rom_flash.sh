#!/system/bin/sh

SCRIPT_NAME="$(basename "$0")"

LOGMSG() {
    echo "I:$@" >> /tmp/recovery.log
}

LOGMSG "---$SCRIPT_NAME start---"

LOGMSG "Stopping active audio/wlan services and releasing mounts..."
SERVICES="aera-audio-bootstrap agm-service agm-ipc agm-fallback dspservice audioadsprpcd pd-mapper aera-wlan-service wpa_supplicant"
for svc in $SERVICES; do
    setprop ctl.stop "$svc" 2>/dev/null
done

tries=0
while [ "$tries" -lt 20 ]; do
    still_running=0
    for svc in $SERVICES; do
        state="$(getprop "init.svc.${svc}" 2>/dev/null)"
        if [ "$state" = "running" ] || [ "$state" = "stopping" ]; then
            still_running=1
            break
        fi
    done
    [ "$still_running" -eq 0 ] && break
    usleep 100000 2>/dev/null || sleep 0.1 2>/dev/null || sleep 1
    tries=$((tries + 1))
done
setprop sys.aera.audio.ready 0 2>/dev/null

for mnt in \
    /vendor/firmware_mnt \
    /vendor/firmware \
    /firmware \
    /vendor/dsp \
    /mnt/vendor/persist/audio \
    /vendor/etc/acdbdata \
    /vendor/etc/backend_conf.xml \
    /vendor/etc/card-defs.xml \
    /vendor/etc/usecaseKvManager.xml \
    /vendor/etc/seccomp_policy/vendor.qti.hardware.dsp.policy \
    /vendor/etc/audio \
    /vendor/lib/rfsa/adsp \
    /system/aera-audio-vendor \
    /system/aera-audio-system-lib64 \
    /mnt/aera-stock/vendor_dlkm \
    /mnt/aera-stock/vendor \
    /mnt/aera-stock/system \
    /mnt/aera-stock/odm \
    /tmp/aera_vendor_dlkm \
    /tmp/aera_system_dlkm \
    /tmp/aera_vendor \
    /tmp/aera_odm; do
    if grep -q " ${mnt} " /proc/mounts 2>/dev/null; then
        umount "$mnt" 2>/dev/null || umount -l "$mnt" 2>/dev/null
    fi
done
rm -rf /mnt/aera-stock/.audio-lock 2>/dev/null

LOGMSG "Resetting SPL date to prevent anti-rollback protection..."
resetprop ro.build.version.security_patch 2023-12-31

D="/metadata/ota"
METADATA_MOUNTED_BY_US=0

if ! grep -q " /metadata " /proc/mounts 2>/dev/null; then
    if mount /metadata 2>/dev/null; then
        METADATA_MOUNTED_BY_US=1
    fi
fi

LOGMSG "Checking for stale OTA metadata which may block ROM install..."
if [ -d "$D" ]; then
    LOGMSG "Wiping $D..."
    rm -rf "$D" 2>/dev/null
fi

if [ "$METADATA_MOUNTED_BY_US" -eq 1 ]; then
    umount /metadata 2>/dev/null || umount -l /metadata 2>/dev/null
fi

rm -f /tmp/aera_backup.img /tmp/aera_backup.img.tmp /tmp/aera_backup.img.ok

if [ -s /tmp/aera-partition-preservation/recovery.img ]; then
    LOGMSG "AERA built-in recovery backup already present; skipping redundant dd backup..."
else
    LOGMSG "Detecting active boot slot..."
    slot="$(getprop ro.boot.slot_suffix)"
    if [ -z "$slot" ]; then
        LOGMSG "Unable to detect active boot slot; skipping recovery backup..."
    else
        LOGMSG "Active boot slot: $slot"

        rec_dev=""
        if [ -e "/dev/block/bootdevice/by-name/recovery${slot}" ]; then
            rec_dev="/dev/block/bootdevice/by-name/recovery${slot}"
        elif [ -e "/dev/block/by-name/recovery${slot}" ]; then
            rec_dev="/dev/block/by-name/recovery${slot}"
        fi

        if [ -n "$rec_dev" ]; then
            LOGMSG "Backing up AERA recovery before ROM overwrite..."
            if dd if="$rec_dev" of="/tmp/aera_backup.img.tmp" bs=1M 2>/dev/null && [ -s /tmp/aera_backup.img.tmp ]; then
                magic="$(dd if=/tmp/aera_backup.img.tmp bs=8 count=1 2>/dev/null)"
                part_sz="$(blockdev --getsize64 "$rec_dev" 2>/dev/null || true)"
                img_sz="$(wc -c < /tmp/aera_backup.img.tmp 2>/dev/null | tr -d '[:space:]')"
                size_ok=1
                if [ -n "$part_sz" ] && [ -n "$img_sz" ]; then
                    if [ "$part_sz" -gt 0 ] 2>/dev/null && [ "$img_sz" -ne "$part_sz" ] 2>/dev/null; then
                        size_ok=0
                    fi
                fi
                if [ "$magic" = "ANDROID!" ] && [ "$size_ok" -eq 1 ]; then
                    mv -f /tmp/aera_backup.img.tmp /tmp/aera_backup.img
                    touch /tmp/aera_backup.img.ok
                    sync
                    LOGMSG "AERA recovery backup completed and verified"
                else
                    LOGMSG "AERA recovery backup failed integrity check; discarding..."
                    rm -f /tmp/aera_backup.img.tmp /tmp/aera_backup.img /tmp/aera_backup.img.ok
                fi
            else
                LOGMSG "Failed to back up AERA recovery; discarding partial image..."
                rm -f /tmp/aera_backup.img.tmp /tmp/aera_backup.img /tmp/aera_backup.img.ok
            fi
        else
            LOGMSG "Recovery partition not found; skipping backup..."
        fi
    fi
fi

LOGMSG "---$SCRIPT_NAME end---"
