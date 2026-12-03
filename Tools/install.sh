#!/bin/bash
# Builds AMS Launch Mate from nothing and puts it in ~/Applications, then starts it.
set -e
cd "$(dirname "$0")/.."
xcodegen generate >/dev/null
rm -rf build
xcodebuild -scheme "AMS Launch Mate" -configuration Release -derivedDataPath build build 2>&1 | grep -E "error:|BUILD"
# One place for the version (project.yml MARKETING_VERSION); stop if the built app or What's new disagrees.
WANT=$(grep -m1 'MARKETING_VERSION: "' project.yml | sed 's/.*"\(.*\)".*/\1/')
GOT=$(plutil -extract CFBundleShortVersionString raw "build/Build/Products/Release/AMS Launch Mate.app/Contents/Info.plist")
NEWS=$(grep -m1 'Release(version:' App/Sources/Guide.swift | sed 's/.*version: "\([^"]*\)".*/\1/')
if [ "$WANT" != "$GOT" ] || [ "$WANT" != "$NEWS" ]; then echo "STOP: version mismatch — project.yml $WANT, built app $GOT, What's new $NEWS"; exit 1; fi
osascript -e 'tell application id "com.schabbauer.AMSLaunchMate" to quit' 2>/dev/null || true
sleep 1
# A polite stop for what is left: the app ends cleanly, so the keeper does not reopen it.
pkill -TERM -x "AMS Launch Mate" 2>/dev/null && sleep 1 || true
mkdir -p "$HOME/Applications"
ditto "build/Build/Products/Release/AMS Launch Mate.app" "$HOME/Applications/AMS Launch Mate.app"
open "$HOME/Applications/AMS Launch Mate.app"

SERVICE="gui/$(id -u)/com.schabbauer.AMSLaunchMate.keeper"
for _ in $(seq 1 30); do
    launchctl print "$SERVICE" 2>/dev/null | grep -q "state = running" && break
    sleep 0.2
done
if launchctl print "$SERVICE" 2>/dev/null | grep -q "state = running"; then echo "Running under the keeper"; else echo "warning: NOT running under the keeper"; fi
