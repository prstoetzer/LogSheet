#!/bin/bash
# Opens LogSheet with the sample log, logs contacts from the keyboard as a person would, and checks the saved file.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "${GITHUB_ACTIONS:-}" != "true" ]]; then
    echo "This replaces the log in Application Support, so it runs only on GitHub's machines." >&2
    exit 1
fi

LOG="$HOME/Library/Application Support/LogSheet/Log.json"
mkdir -p "$(dirname "$LOG")"
cp .github/sample-log.json "$LOG"
open build/LogSheet.app
sleep 10

keys() { osascript -e "tell application \"System Events\" to keystroke \"$1\""; sleep 0.5; }
press() { osascript -e "tell application \"System Events\" to key code $1"; sleep 1; }
TAB=48
RETURN=36

keys "k1abc"; press $TAB; keys "fn42"; press $RETURN
keys "w9xyz"; press $TAB; keys "en6"; press $RETURN  # Not a grid, so the cursor should stay on it.
keys "en61"; press $RETURN
keys "w1aw"; press $RETURN                           # And then be back in Call.

screencapture -x build/screenshot.png || true
if ! pgrep -x LogSheet > /dev/null; then
    echo "::error::LogSheet quit unexpectedly"
    cat ~/Library/Logs/DiagnosticReports/LogSheet* 2> /dev/null | head -150
    exit 1
fi

got="$(jq -c '.contacts[6:] | map([.call, .grid, .band, .mode, .sent, .stationCall])' "$LOG")"
want='[["K1ABC","FN42","2m","SSB","59","N0CALL"],["W9XYZ","EN61","2m","SSB","59","N0CALL"],["W1AW","","2m","SSB","59","N0CALL"]]'
if [[ "$got" != "$want" ]]; then
    echo "::error::The log has $got instead of $want"
    exit 1
fi
echo "Logged three contacts from the keyboard."
