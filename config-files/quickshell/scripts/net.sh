#!/bin/sh
# Prints   iface|ping_ms   for the bar. Empty iface = no default route
# (offline), ping_ms = -1 when nothing answered, or - when pings are blocked
# but the internet works (some campus and hotel Wi-Fi).
#
# Kept cheap for battery: every 2 s it only checks whether the route changed,
# by reading /proc/net/route with shell builtins. It pings every 10 s, or right
# away when the connection changes, so the Wi-Fi radio gets to sleep in between.
# Override the ping target with PING_HOST.
PING_HOST=${PING_HOST:-1.1.1.1}
TICK=2      # seconds between route checks
FULL=5      # ping every FULL ticks (10 s)

# Interface and gateway of the lowest-metric default route -> R.
# The gateway is only there so that switching networks counts as a change.
route_now() {
    R= _best=
    while read -r _if _dst _gw _fl _rc _use _met _mask _rest; do
        [ "$_dst" = 00000000 ] && [ "$_mask" = 00000000 ] || continue
        [ $(( 0x$_fl & 1 )) -eq 1 ] || continue          # RTF_UP
        if [ -z "$_best" ] || [ "$_met" -lt "$_best" ]; then
            _best=$_met R="$_if $_gw"
        fi
    done < /proc/net/route
}

last= n=0
while :; do
    route_now
    if [ "$R" != "$last" ] || [ "$n" -le 0 ]; then
        last=$R n=$FULL
        ms=-1
        if [ -n "$R" ]; then
            # iputils: -W is the reply timeout in seconds
            ms=$(ping -n -c 1 -W 1 "$PING_HOST" 2>/dev/null | sed -n 's/.*time=\([0-9.]*\).*/\1/p')
            [ -z "$ms" ] && nc -z -w 1 "$PING_HOST" 443 2>/dev/null && ms=-
        fi
        printf '%s|%s\n' "${R%% *}" "${ms:--1}" || exit 0   # bar reloaded: stop
    fi
    n=$((n - 1))
    sleep "$TICK"
done
