#!/bin/bash
# Installe l'agent launchd qui appelle wifi42_tick.sh chaque minute.
# usage : ./install.sh            installe (ou reinstalle)
#         ./install.sh --remove   desinstalle
DIR="$(cd "$(dirname "$0")" && pwd)"
LABEL="com.wifi42.tick"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

launchctl unload "$PLIST" 2>/dev/null
if [ "$1" = "--remove" ]; then
	rm -f "$PLIST"; echo "Agent supprime. Le journal $DIR/wifi42.log est conserve."; exit 0
fi
chmod +x "$DIR"/wifi42_*.sh
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>$DIR/wifi42_tick.sh</string>
	</array>
	<key>StartInterval</key>
	<integer>60</integer>
	<key>RunAtLoad</key>
	<true/>
</dict>
</plist>
PL
launchctl load "$PLIST" && echo "Agent installe : $PLIST"
cat <<TXT

Alias conseilles (a ajouter dans ~/.zshrc) :
  alias wifi42="$DIR/wifi42_report.sh"
  alias wifi42watch="$DIR/wifi42_watch.sh --live"
  alias wifi42demo="$DIR/wifi42_watch.sh --demo"
TXT
