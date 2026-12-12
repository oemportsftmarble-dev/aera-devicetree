#!/system/bin/sh

SCRIPT_NAME="$(basename "$0")"

LOGMSG() {
    echo "I:$@" >> /tmp/recovery.log
}

MARKER="/persist/AERA/.format_cleanup_marker"

[ -f "$MARKER" ] || exit 0

LOGMSG "---$SCRIPT_NAME start---"

LOGMSG "Checking if recovery is in a post-format state..."

mount /data

if ! grep -q " /data " /proc/mounts; then
    LOGMSG "/data is not mounted so keeping the post-format cleanup marker in place..."
    LOGMSG "---$SCRIPT_NAME end---"
    exit 0
fi

if [ -e /data/system/users/0.xml ]; then
    LOGMSG "/data already seems initialised so removing the post-format cleanup marker..."
    rm -f "$MARKER"
    LOGMSG "---$SCRIPT_NAME end---"
    exit 0
fi

umount /sdcard
umount -l /sdcard

LOGMSG "Cleaning up temporary folders/files in /data before the initial Android boot..."
# Keep /data/media: after a format, users often copy ROM zips or other files
# to internal storage before rebooting, and those must survive this cleanup.
for entry in /data/*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    case "$entry" in
        /data/media) LOGMSG "Keeping $entry (internal storage)" ;;
        *) rm -rf "$entry" ;;
    esac
done

LOGMSG "Removing the post-format marker..."
rm -f "$MARKER"
sync

LOGMSG "Post-format cleanup complete"
LOGMSG "This should prevent Android storage preparation / mount issues"

LOGMSG "---$SCRIPT_NAME end---"
