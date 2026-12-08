#!/bin/bash
# Removes the Claude 2 launcher and the Claude 2 copy.
#
# Default: removes ~/Applications/Claude 2.app, the unmodified Claude copy and build/.
# Claude 2's data (profile and ~/.claude-2) is KEPT.
#
#   ./uninstall.sh              removes the launcher and copy, keeps data
#   ./uninstall.sh --purge-data also moves Claude 2's profile and ~/.claude-2
#                               to the Trash (asks for confirmation)
#
# Never touched: /Applications/Claude.app, the original profile, ~/.claude,
# the Keychain ("Claude Safe Storage" is also used by the original Claude).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/config.sh"
DEST_APP="$INSTALL_DIR/$LAUNCHER_NAME.app"
case "${1:-}" in ""|--purge-data) ;; *) echo "Unknown option: $1 (valid: --purge-data)" >&2; exit 2 ;; esac

if [ -d "$DEST_APP" ]; then
  id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST_APP/Contents/Info.plist" 2>/dev/null || true)"
  if [ "$id" = "$LAUNCHER_BUNDLE_ID" ]; then
    rm -rf "$DEST_APP"
    echo "Removed: $DEST_APP"
  else
    echo "Skipped: $DEST_APP does not belong to this project (bundle ID: ${id:-?})."
  fi
else
  echo "Launcher already absent: $DEST_APP"
fi
rm -rf "$HERE/build"

# Claude 2 copy (unmodified APFS clone). Only if this project's marker file is present.
if [ -d "$CLONE_DIR" ]; then
  if [ ! -f "$CLONE_DIR/.claude-clone-marker" ]; then
    echo "Skipped: $CLONE_DIR does not belong to this project."
  elif ps -axww -o command= | grep -F -- "$CLONE_APP/Contents/MacOS/Claude" | grep -v grep >/dev/null; then
    echo "Claude 2 is running; the copy was not removed. Quit Claude 2 and run ./uninstall.sh again."; exit 1
  else
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$CLONE_APP" 2>/dev/null || true
    rm -rf "$CLONE_DIR"
    echo "Removed: $CLONE_DIR"
  fi
fi

if [ "${1:-}" != "--purge-data" ]; then
  echo
  echo "Claude 2's data was kept:"
  echo "  $PROFILE_DIR"
  echo "  $CODE_CONFIG_DIR"
  echo "To remove it too: ./uninstall.sh --purge-data"
  exit 0
fi

# --- Data removal (separate confirmation) ---
for d in "$PROFILE_DIR" "$CODE_CONFIG_DIR"; do
  case "${d%/}" in
    "${DEFAULT_PROFILE_DIR%/}"|"$HOME/.claude"|"$HOME"|"") echo "Safety: $d will not be removed."; exit 1 ;;
  esac
done

if ps -axww -o command= | grep -F -- "--user-data-dir=$PROFILE_DIR" | grep -v grep >/dev/null; then
  echo "Claude 2 is still running. Quit Claude 2 first."; exit 1
fi

echo
echo "These will be moved to the Trash (recoverable until you empty the Trash):"
for d in "$PROFILE_DIR" "$CODE_CONFIG_DIR"; do
  [ -e "$d" ] && echo "  $(du -sh "$d" 2>/dev/null | cut -f1)  $d"
done
echo "Claude 2's sign-in on this Mac and its Code history will be gone. The account itself is not deleted."
printf 'Type DELETE to confirm: '
read -r answer
[ "$answer" = "DELETE" ] || { echo "Cancelled."; exit 0; }

for d in "$PROFILE_DIR" "$CODE_CONFIG_DIR"; do
  [ -e "$d" ] || continue
  /usr/bin/osascript -e "tell application \"Finder\" to delete (POSIX file \"$d\" as alias)" >/dev/null
  echo "Moved to Trash: $d"
done
