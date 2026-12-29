#!/system/bin/sh

SCRIPT_NAME="$(basename "$0")"

LOGMSG() {
    echo "I:$@" >> /tmp/recovery.log
}

LOGMSG "---$SCRIPT_NAME start---"

if [ -s /tmp/aera_backup.img ] && [ -f /tmp/aera_backup.img.ok ]; then
	magic="$(dd if=/tmp/aera_backup.img bs=8 count=1 2>/dev/null)"
	if [ "$magic" = "ANDROID!" ]; then
		for slot in _a _b; do
			rec_dev=""
			if [ -e "/dev/block/bootdevice/by-name/recovery${slot}" ]; then
				rec_dev="/dev/block/bootdevice/by-name/recovery${slot}"
			elif [ -e "/dev/block/by-name/recovery${slot}" ]; then
				rec_dev="/dev/block/by-name/recovery${slot}"
			fi
			if [ -n "$rec_dev" ]; then
				LOGMSG "Restoring AERA to slot ${slot}..."
				blockdev --setrw "$rec_dev" 2>/dev/null
				if dd if="/tmp/aera_backup.img" of="$rec_dev" bs=1M; then
					sync
				else
					LOGMSG "Failed to flash to slot ${slot}..."
				fi
			else
				LOGMSG "Recovery partition not found for slot ${slot}, skipping restore..."
			fi
		done
	else
		LOGMSG "AERA recovery backup header invalid; skipping restore to avoid corruption..."
	fi
	rm -f /tmp/aera_backup.img /tmp/aera_backup.img.ok
elif [ -s /tmp/aera-partition-preservation/recovery.img ]; then
	LOGMSG "AERA built-in recovery preservation active; skipping fallback restore..."
	rm -f /tmp/aera_backup.img /tmp/aera_backup.img.ok
else
	LOGMSG "No verified fallback AERA recovery backup present"
	rm -f /tmp/aera_backup.img /tmp/aera_backup.img.ok
fi

# LOGMSG "Clearing previous DFE installation logs..."
# rm -rf /sdcard/neo_file_*

# LOGMSG "Setting instructions for next reboot..."
# echo "install /FFiles/DFE.zip" > /cache/recovery/openrecoveryscript

# LOGMSG "Preserving recovery.log before recovery reboot..."
LOGMSG "---$SCRIPT_NAME end---"
# mkdir -p /persist/AERA/logs
# cp /tmp/recovery.log "/persist/AERA/logs/dfe_recovery_$(date +"%Y%m%d_%H%M%S").log"

# reboot recovery
