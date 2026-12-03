#!/bin/bash
# Hält FireFrame auf dem Fire TV Stick am Leben.
#
# Warum: Fire OS schaltet den Accessibility-Dienst der App im Betrieb ab (die
# Einstellung verschwindet, nicht nur die Bindung). Danach überlagert FireFrame
# Amazons Startbildschirm nicht mehr. Amazons Launcher lässt sich nicht
# deaktivieren ("protected package", Priorität 950), also ist der Dienst der
# einzige Weg.
#
# Dieses Skript prüft regelmäßig und trägt den Dienst wieder ein, wenn er fehlt.
#
# Aufruf:
#   ./fireframe-waechter.sh              # einmal prüfen und reparieren
#   ./fireframe-waechter.sh --watch      # dauerhaft im Hintergrund prüfen
#   ./fireframe-waechter.sh --stop       # Hintergrundprüfung beenden
#   ./fireframe-waechter.sh --status     # nur anzeigen, nichts ändern

set -u

# Die IP des Sticks. Ueberschreibbar per Umgebungsvariable:
#   FIREFRAME_IP=192.168.1.50 ./fireframe-waechter.sh --check
IP="${FIREFRAME_IP:-192.168.0.200}"
PKG="com.fireframe.home"
SVC="$PKG/$PKG.HomeService"
INTERVAL=120                      # Sekunden zwischen zwei Prüfungen
# Under the user's own folder, not /tmp: /tmp is cleared on reboot and the log
# would be lost. The LaunchAgent keeps these across restarts.
STATE="$HOME/.fireframe-waechter"
PIDFILE="$STATE/waechter.pid"
LOGFILE="$STATE/waechter.log"

ADB="$HOME/Library/Android/sdk/platform-tools/adb"
[ -x "$ADB" ] || ADB="$(command -v adb 2>/dev/null || true)"
if [ -z "${ADB:-}" ] || [ ! -x "$ADB" ]; then
  echo "adb nicht gefunden. Installiere die Android Platform Tools." >&2
  exit 1
fi

TV="$IP:5555"
tv() { "$ADB" -s "$TV" shell "$@" </dev/null 2>&1 | tr -d '\r'; }

mkdir -p "$STATE" 2>/dev/null

connect() {
  "$ADB" devices | grep -q "^$TV[[:space:]]*device$" && return 0
  # A quick reachability check first: away from home this fails at once instead
  # of waiting through the retries below every single round.
  ping -c 1 -W 1000 "$IP" >/dev/null 2>&1 || return 1
  "$ADB" connect "$TV" >/dev/null 2>&1
  for _ in $(seq 1 5); do
    "$ADB" devices | grep -q "^$TV[[:space:]]*device$" && return 0
    sleep 2
  done
  return 1
}

# Gibt 0 zurück, wenn alles läuft, sonst 1.
healthy() {
  local svc bound
  svc="$(tv "settings get secure enabled_accessibility_services")"
  case "$svc" in *"$SVC"*) ;; *) return 1 ;; esac
  [ "$(tv "settings get secure accessibility_enabled")" = "1" ] || return 1
  # Eingetragen reicht nicht: der Dienst muss auch gebunden sein.
  bound="$(tv "dumpsys accessibility 2>/dev/null | grep -c 'FireFrame Home button'")"
  [ "${bound:-0}" -gt 0 ] || return 1
  return 0
}

repair() {
  echo "$(date '+%Y-%m-%d %H:%M:%S')  Dienst fehlt - wird neu eingetragen"
  tv "settings put secure enabled_accessibility_services $SVC"
  tv "settings put secure accessibility_enabled 1"
  tv "appops set $PKG REQUEST_INSTALL_PACKAGES allow"
  sleep 3
  # Die App einmal nach vorne holen, damit der Dienst sich verbindet.
  tv "am start -n $PKG/.MainActivity" >/dev/null
  sleep 4
  if healthy; then
    echo "$(date '+%Y-%m-%d %H:%M:%S')  repariert"
    return 0
  fi
  echo "$(date '+%Y-%m-%d %H:%M:%S')  immer noch nicht gebunden"
  return 1
}

status() {
  connect || { echo "Stick nicht erreichbar unter $TV."; return 1; }
  echo "Stick:        $TV"
  echo "Dienst:       $(tv "settings get secure enabled_accessibility_services")"
  echo "Aktiviert:    $(tv "settings get secure accessibility_enabled")"
  echo "Gebunden:     $(tv "dumpsys accessibility 2>/dev/null | grep -c 'FireFrame Home button'")"
  echo "Vordergrund:  $(tv "dumpsys activity activities 2>/dev/null | grep -m1 ResumedActivity" | sed 's/.*u0 //; s/ .*//')"
  if healthy; then echo "Zustand:      in Ordnung"; else echo "Zustand:      REPARATUR NOETIG"; fi
}

watch() {
  if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    echo "Läuft schon (PID $(cat "$PIDFILE"))."
    exit 0
  fi
  echo $$ > "$PIDFILE"
  echo "Überwache alle ${INTERVAL}s. Log: $LOGFILE"
  echo "Nur im Heimnetz aktiv: ist der Stick nicht erreichbar, wird pausiert."
  echo "Beenden mit: $0 --stop"
  # Away from home the stick simply isn't there. That is not an error, so the log
  # records each change of state once instead of every round. Starts at "unknown"
  # so the first round always says which state it found.
  local was_home=-1
  while true; do
    if connect; then
      [ "$was_home" != "1" ] && echo "$(date '+%Y-%m-%d %H:%M:%S')  Heimnetz erkannt - Überwachung läuft" >>"$LOGFILE"
      was_home=1
      healthy || repair >>"$LOGFILE" 2>&1
    else
      [ "$was_home" != "0" ] && echo "$(date '+%Y-%m-%d %H:%M:%S')  Stick nicht erreichbar - pausiert bis er wieder da ist" >>"$LOGFILE"
      was_home=0
    fi
    sleep "$INTERVAL"
  done
}

stop() {
  if [ -f "$PIDFILE" ]; then
    kill "$(cat "$PIDFILE")" 2>/dev/null && echo "Beendet."
    rm -f "$PIDFILE"
  else
    echo "Läuft nicht."
  fi
}

case "${1:---check}" in
  --status) status ;;
  --watch)  watch ;;
  --stop)   stop ;;
  --check|"")
            connect || { echo "Stick nicht erreichbar unter $TV." >&2; exit 1; }
            if healthy; then echo "Alles in Ordnung."
            else repair && echo "Repariert." || { echo "Reparatur fehlgeschlagen." >&2; exit 1; }
            fi ;;
  *)        echo "Unbekannte Option: $1" >&2; exit 1 ;;
esac