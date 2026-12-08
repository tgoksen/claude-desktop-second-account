#!/bin/bash
# Claude 2 SIGN-IN MODE: sign Claude 2 in to its account for the first time (or again).
#
# Why this exists: on macOS, sign-in links (claude://, email magic links, SSO callbacks)
# always open /Applications/Claude.app, never the copy (tested). So while you sign in,
# the Claude 2 profile is TEMPORARILY opened from /Applications/Claude.app and no other
# Claude may be running. That way the link can only reach Claude 2.
#
# After signing in, quit that window (Cmd+Q) and open Claude 2 as usual from
# ~/Applications/Claude 2.app. The account stays in the profile folder.
#
# For testing: SIGN_IN_MODE_DRYRUN=1 skips the "no Claude running" check (only to exercise the STOP path).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/config.sh"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

[ "${PROFILE_DIR%/}" != "${DEFAULT_PROFILE_DIR%/}" ] || { echo "ERROR: profile is the same as the original."; exit 1; }

main_procs() { /bin/ps -axww -o pid=,command= | /usr/bin/awk '/\/Contents\/MacOS\/Claude( |$)/ && !/--type=/'; }
list_procs() {
  /usr/bin/awk '{ pid=$1; i=index($0, "--user-data-dir=")
    if (i) print "  pid " pid ": profile " substr($0, i+16); else print "  pid " pid ": ORIGINAL profile" }'
}
alert() { /usr/bin/osascript -e "display alert \"Claude 2 sign-in mode\" message \"$1\" as critical giving up after 60" >/dev/null 2>&1 || true; }

running="$(main_procs)"
if [ -n "$running" ] && [ "${SIGN_IN_MODE_DRYRUN:-0}" != 1 ]; then
  echo "Claude windows are still open:"
  printf '%s\n' "$running" | list_procs
  echo
  echo "What to do: right-click every Claude icon in the Dock and choose Quit (or Cmd+Q)."
  echo "Then double-click sign-in-mode.command again."
  exit 1
fi

# The copy and the original must be the same version. Otherwise the newer version opens
# the profile first and the older copy opens it afterwards.
src_ver="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$CLAUDE_APP/Contents/Info.plist")"
clone_ver=none
[ -f "$CLONE_APP/Contents/Info.plist" ] && clone_ver="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$CLONE_APP/Contents/Info.plist")"
if [ "$src_ver" != "$clone_ver" ]; then
  echo "STOP: the Claude 2 copy ($clone_ver) is not the same version as the original ($src_ver)."
  echo "Quit Claude 2 and run ./install.sh first."
  exit 1
fi

# During sign-in, keep only /Applications/Claude.app as a candidate for links.
# The launcher re-registers the copy the next time it opens it.
[ -d "$CLONE_APP" ] && "$LSREGISTER" -u "$CLONE_APP" 2>/dev/null || true

want="$CLAUDE_APP/Contents/MacOS/Claude --user-data-dir=$PROFILE_DIR"

mkdir -p "$PROFILE_DIR" "$CODE_CONFIG_DIR"
echo "Opening Claude 2 in sign-in mode."
echo ">>> WAIT: do not touch the Claude window yet. The result appears here in about 20 seconds. <<<"
/usr/bin/open -n -a "$CLAUDE_APP" --env "CLAUDE_CONFIG_DIR=$CODE_CONFIG_DIR" --args "--user-data-dir=$PROFILE_DIR"

# Wait for it to start.
started_pid=""
for _ in $(seq 1 30); do
  started_pid="$(main_procs | /usr/bin/awk -v w="$want" '{ pid=$1; sub(/^ *[0-9]+ /,""); if ($0==w || index($0, w" ")==1) { print pid; exit } }')"
  [ -n "$started_pid" ] && break
  sleep 1
done
sleep 8

# Safety test: send a claude:// link that does nothing. If it opens another Claude
# (for example the original profile), signing in is not safe.
/usr/bin/open "claude://hotkey" || true
sleep 5

procs="$(main_procs)"
count="$(printf '%s\n' "$procs" | /usr/bin/grep -c . || true)"

# Bring Terminal forward so the result is visible.
/usr/bin/open -a Terminal 2>/dev/null || true

if [ -n "$started_pid" ] && [ "$count" = 1 ]; then
  cat <<MSG

==================== SAFE: YOU CAN SIGN IN ====================
The only Claude running is Claude 2 (sign-in mode).
1. Switch to the Claude window and sign in with your SECOND account.
   If offered, prefer typing the code from the email.
2. When done, quit that Claude window with Cmd+Q.
3. Open Claude 2 as usual from ~/Applications/Claude 2.app.
Do not open any other Claude until sign-in is finished.
===============================================================
MSG
else
  echo
  echo "==================== STOP: DO NOT SIGN IN ===================="
  echo "Unexpected state. Running Claude processes:"
  printf '%s\n' "$procs" | list_procs
  if [ -n "$started_pid" ]; then
    kill -TERM "$started_pid" 2>/dev/null && echo "Closed the Claude 2 window this script opened (pid $started_pid)."
  else
    echo "The Claude 2 sign-in window could not be opened."
  fi
  echo "No other windows were touched."
  echo "=============================================================="
  alert "STOP: do not sign in. Read the explanation in the Terminal window."
  exit 1
fi
