#!/bin/bash
# Appele chaque minute par launchd : note la minute si le Mac est sur le Wi-Fi 42Paris.
SSID_42="${WIFI42_SSID:-42Paris}"   # reseau a suivre (modifiable)
DIR="${WIFI42_DIR:-$(cd "$(dirname "$0")" && pwd)}"
LOG="$DIR/wifi42.log"
ssid=$(/usr/sbin/networksetup -getairportnetwork en0 2>/dev/null | sed 's/^Current Wi-Fi Network: //')
if [ "$ssid" = "$SSID_42" ]; then
	date "+%Y-%m-%d %H:%M" >> "$LOG"
fi
