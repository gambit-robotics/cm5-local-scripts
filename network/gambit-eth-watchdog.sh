#!/usr/bin/env bash
# Moves traffic to Wi-Fi when a wired link stalls silently (the link stays up but nothing passes; seen on UR-17's
# USB 5G adapter, Dec 2026): pings the gateway through IFACE, and after FAILS misses in a row switches the adapter
# off at the USB level, so its default route goes and Wi-Fi carries traffic, then back on after a hold.
set -u
IFACE=${IFACE:-eth1}
INTERVAL=${INTERVAL:-10}
FAILS=${FAILS:-3}
HOLD_MIN=${HOLD_MIN:-30}
HOLD_MAX=${HOLD_MAX:-600}

parked="" # the adapter's authorized file while it is switched off
trap '[ -n "$parked" ] && echo 1 >"$parked"' EXIT
trap 'exit 0' TERM INT

misses=0
need=$FAILS # 1 right after a hold: a link that comes back still stalled goes straight back to Wi-Fi
hold=$HOLD_MIN
while sleep "$INTERVAL"; do
    gw=$(ip -4 route show default dev "$IFACE" 2>/dev/null | awk '{print $3; exit}')
    if [ -z "$gw" ]; then # unplugged, or not up yet: nothing to check
        misses=0
        continue
    fi
    if ping -I "$IFACE" -c 1 -W 2 -q "$gw" >/dev/null 2>&1; then
        misses=0
        need=$FAILS
        hold=$HOLD_MIN
        continue
    fi
    misses=$((misses + 1))
    [ "$misses" -lt "$need" ] && continue

    stats=$(cd "/sys/class/net/$IFACE/statistics" && grep -H . rx_packets tx_packets rx_errors tx_errors rx_dropped | tr '\n' ' ')
    echo "$IFACE: gateway $gw missed $misses pings in a row; moving traffic to Wi-Fi for ${hold}s ($stats)"
    auth=/sys/bus/usb/devices/$(basename "$(readlink -f "/sys/class/net/$IFACE/device/..")")/authorized
    if [ -w "$auth" ]; then
        # Off and on re-enumerates the adapter; NetworkManager reconnects it.
        parked=$auth
        echo 0 >"$auth"
        sleep "$hold"
        echo 1 >"$auth"
        parked=""
    else
        nmcli device disconnect "$IFACE" >/dev/null
        sleep "$hold"
        nmcli device connect "$IFACE" >/dev/null
    fi
    echo "$IFACE: back on"
    misses=0
    need=1
    hold=$((hold * 2 > HOLD_MAX ? HOLD_MAX : hold * 2))
done
