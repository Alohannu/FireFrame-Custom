# Änderungen gegenüber dem Original

Dieses Repository ist eine angepasste Fassung von
[dyascj/FireFrame](https://github.com/dyascj/FireFrame) (MIT-Lizenz,
Copyright © 2026 CJ Dyas). Der ursprüngliche Copyright-Hinweis in `LICENSE`
bleibt unverändert bestehen.

## Was hier anders ist

### Bluetooth-Kachel im Dock

Der Dock kann einen Eintrag enthalten, der keine App ist, sondern Fire OS'
Bluetooth-Geräteliste öffnet (`Settings → Remotes and Bluetooth`).

- Eintrag heißt `@bluetooth` — kein Paketname, sondern ein Marker
- eigenes Logo `app/assets/logos/bluetooth_logo.png` (erzeugt, nicht von Amazon)
- öffnet `com.amazon.tv.settings.v2/.tv.controllers_bluetooth_devices.ControllersAndBluetoothActivity`
- fällt auf `Settings.ACTION_BLUETOOTH_SETTINGS` zurück, falls Fire OS die Activity umbenennt

Der Marker wird in `DEFAULT_DOCK`, `dockApps()`, `inDock()` und `LOGOS` behandelt.
Gespeicherte Docks mit Apps funktionieren unverändert.

### Dock passt sich der Kachelzahl an und ist zentriert

Die Glasleiste war fest 1720 px breit. Jetzt richtet sie sich nach der Zahl der
Kacheln (`fitDockGlass`) und sitzt über `Gravity.CENTER_HORIZONTAL` mittig.
Bei einem kurzen Dock bleibt so kein leerer Bereich rechts.

### Dock transparenter

Zwei Werte, in `HomeScreen.java` leicht auffindbar:

- `GlassView(ctx, 46, 0x1A000000)` — Tönung, vorher `0x2E` (18 % → 10 %)
- `FROST_ALPHA = 190` — Deckkraft des unscharfen Hintergrunds, vorher voll deckend (255)

Die Undurchsichtigkeit kam überwiegend vom unscharfen Bild, nicht von der Tönung.

### Fokus-Markierung mit gleichmäßigem Rand

Die Markierung war der Hintergrund der Kachel und füllte sie komplett. Sie ist
jetzt ein eigenes View und hält 10 px Abstand zu allen Kanten.

Dabei war ein Detail wichtig: Ein gezeichnetes `GradientDrawable` muss bei jedem
Frame der Einblendung neu gezeichnet werden. Ohne
`addUpdateListener(a -> glow.invalidate())` blitzt die Markierung kurz auf und
verschwindet.

### Schriftart: Lato statt Inter

`Inter-Medium` / `Inter-SemiBold` wurden durch `Lato-Medium` / `Lato-SemiBold`
ersetzt, für Uhrzeit, App-Namen, Menüs und Überschriften. Lato steht unter der
SIL Open Font License (`app/assets/fonts/Lato-LICENSE.txt`).

Die Schriftgrößen blieben unverändert: Lato ist bei gleicher Größe etwa 97 % so
breit wie Inter, der Unterschied wäre nicht sichtbar gewesen.

### Bilder-Knopf entfernt

Der Knopf oben rechts zum Wechseln des Hintergrunds ist weg; übrig sind
App-Übersicht und Einstellungen. Ein eigenes Hintergrundbild lässt sich
weiterhin über `fireframe.sh wallpaper` setzen.

## Nicht geändert

- Debloat-Liste, `fireframe.sh`, Startlogik, Autoupdater
- Die Amazon-Pakete in `debloat.txt` bleiben unverändert

## Hinweise zu Fire OS

- Fire OS gibt die Einstellungs-Bildschirme nicht an Apps heraus
  (`uiautomator`: „null root node"). Ein Klick auf einzelne Zeilen darin ist aus
  einer App nicht möglich.
- Apps dürfen keine Tastendrücke an andere Apps senden: `INJECT_EVENTS` ist eine
  Amazon-Signatur-Permission. Nur die ADB-Shell kann das.
- Der Accessibility-Dienst kann nach Updates oder langem Standby aus der Bindung
  fallen. Danach überlagert FireFrame den Startbildschirm nicht mehr. Ein
  Neustart des Geräts behebt es.
## Zusätzliche Skripte

### `fireframe-waechter.sh` — hält den Homescreen am Leben

Fire OS schaltet FireFrames Accessibility-Dienst im laufenden Betrieb ab: Die
Einstellung `enabled_accessibility_services` verschwindet, nicht nur die
Bindung. Danach überlagert FireFrame Amazons Startbildschirm nicht mehr.

Der Wächter prüft regelmäßig, ob der Dienst eingetragen **und gebunden** ist,
und trägt ihn sonst wieder ein.

**Nur im Heimnetz aktiv.** Ist der Stick nicht erreichbar, pausiert er und
schreibt nichts ins Log — statt jede Runde einen Fehler zu protokollieren. Ein
kurzer Ping bricht die Runde sofort ab, damit unterwegs keine Zeit mit
Verbindungsversuchen verloren geht. Kommt der Stick zurück, läuft er von selbst
weiter. Der WLAN-Name wird bewusst nicht geprüft: macOS gibt ihn ohne
Ortungsdienste-Freigabe nicht heraus.

```sh
./fireframe-waechter.sh --status   # Zustand anzeigen
./fireframe-waechter.sh --check    # einmal prüfen und reparieren
./fireframe-waechter.sh --watch    # alle 120s prüfen, im Vordergrund
./fireframe-waechter.sh --stop     # beenden
FIREFRAME_IP=192.168.1.50 ./fireframe-waechter.sh --check   # andere IP
```

Der Stick kann sich **nicht** selbst reparieren: `android.permission.REBOOT`
und `WRITE_SECURE_SETTINGS` sind Amazon-Signatur-Permissions. Amazons Launcher
lässt sich ebenfalls nicht ersetzen — `pm disable-user` verweigert mit
"protected package", und sein HOME-Filter hat Priorität 950.

Für den Dauerbetrieb unter macOS als LaunchAgent (`~/Library/LaunchAgents/`).
Das Skript muss dabei außerhalb von `~/Documents` liegen, sonst blockiert
macOS' Datenschutz den Start mit `Operation not permitted` (Exit-Code 126).

### `bluetooth-geraete.sh` — direkt zu "Andere Bluetooth-Geräte"

Öffnet die Bluetooth-Seite und setzt den Cursor auf "Andere Bluetooth-Geräte".

```sh
./bluetooth-geraete.sh              # Standard-IP
./bluetooth-geraete.sh 192.168.1.50 # andere IP
```
