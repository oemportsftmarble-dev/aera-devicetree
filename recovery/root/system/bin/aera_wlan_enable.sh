#!/system/bin/sh

# Cold boot wifi fix
kmsg() { echo "<6>aera-wlan: $*" > /dev/kmsg; }

if [ ! -e /dev/wlan ]; then
    devname="$(cat /sys/class/wlan/wlan/dev 2>/dev/null)"
    if [ -n "${devname}" ]; then
        mknod /dev/wlan c "${devname%%:*}" "${devname##*:}" 2>/dev/null
        chmod 0660 /dev/wlan 2>/dev/null
    fi
fi

kmsg "asserting /dev/wlan ON"
echo ON > /dev/wlan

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
