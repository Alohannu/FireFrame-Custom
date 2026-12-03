#!/bin/bash
# Öffnet auf dem Fire TV Stick die Liste "Andere Bluetooth-Geräte".
#
# Warum ein Skript: Fire OS gibt die Einstellungs-Bildschirme nicht an Apps heraus
# (uiautomator: "null root node"), und eine normale App darf keine Tastendrücke
# an andere Apps senden. Nur die ADB-Shell darf das. Dieses Skript nutzt diesen Weg.
#
# Aufruf:  ./bluetooth-geraete.sh [IP]
#   IP    optional, Standard 192.168.0.200

set -u
IP="${1:-192.168.0.200}"
ADB="$HOME/Library/Android/sdk/platform-tools/adb"
[ -x "$ADB" ] || ADB="$(command -v adb)"
if [ -z "${ADB:-}" ] || [ ! -x "$ADB" ]; then
  echo "adb nicht gefunden. Installiere die Android Platform Tools." >&2
  exit 1
fi

TV="$IP:5555"
PKG="com.amazon.tv.settings.v2"
BT_CLS="$PKG/.tv.controllers_bluetooth_devices.ControllersAndBluetoothActivity"

tv() { "$ADB" -s "$TV" shell "$@" </dev/null 2>&1 | tr -d '\r'; }

# Verbinden, bis das Gerät als "device" gemeldet ist.
if ! "$ADB" devices | grep -q "^$TV[[:space:]]*device$"; then
  "$ADB" connect "$TV" >/dev/null 2>&1
  for _ in $(seq 1 10); do
    "$ADB" devices | grep -q "^$TV[[:space:]]*device$" && break
    sleep 1
  done
fi
if ! "$ADB" devices | grep -q "^$TV[[:space:]]*device$"; then
  echo "Stick nicht erreichbar unter $TV." >&2
  echo "Prüfe, ob er an ist und im selben WLAN wie der Mac." >&2
  exit 1
fi

# Die Seite öffnen. NEW_TASK|CLEAR_TOP sorgt für einen sauberen Startzustand,
# damit der Cursor oben auf der Liste beginnt.
tv "am start -n $BT_CLS -f 0x10008000" >/dev/null
sleep 5

# Gemessen: zwei Schritte nach unten führen auf "Andere Bluetooth-Geräte"
# (der dritte ändert nichts mehr, also ist das das Listenende).
tv "input keyevent KEYCODE_DPAD_DOWN"
sleep 1
tv "input keyevent KEYCODE_DPAD_DOWN"
sleep 1

echo "Der Cursor steht auf \"Andere Bluetooth-Geräte\". OK auf der Fernbedienung drücken."