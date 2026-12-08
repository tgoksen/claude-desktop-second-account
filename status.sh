#!/bin/bash
# Claude 2 status and diagnostics. Read-only; changes nothing.
# Never reads tokens, cookies, passwords or conversation content. Shows only names,
# sizes, process information and the CLAUDE_CONFIG_DIR value.
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/config.sh"
DEST_APP="$INSTALL_DIR/$LAUNCHER_NAME.app"

h() { printf '\n== %s\n' "$*"; }

h "Original Claude"
ver="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$CLAUDE_APP/Contents/Info.plist" 2>/dev/null || echo '?')"
echo "  Version: $ver"
/usr/bin/codesign --verify "$CLAUDE_APP" 2>/dev/null && echo "  Signature: valid" || echo "  Signature: COULD NOT VERIFY"
/usr/sbin/spctl -a "$CLAUDE_APP" 2>/dev/null && echo "  Gatekeeper: accepted" || echo "  Gatekeeper: REJECTED"

h "Launcher"
if [ -d "$DEST_APP" ]; then
  id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST_APP/Contents/Info.plist" 2>/dev/null)"
  echo "  $DEST_APP (bundle ID: $id)"
else
  echo "  Not installed ($DEST_APP)"
fi

h "Running Claude instances"
found=0
while read -r pid; do
  [ -z "$pid" ] && continue
  found=1
  args="$(ps -ww -o command= -p "$pid")"
  case "$args" in
    *--user-data-dir=*) prof="${args#*--user-data-dir=}"; prof="${prof%% --*}" ;;
    *) prof="$DEFAULT_PROFILE_DIR" ;;
  esac
  started="$(ps -o lstart= -p "$pid")"
  case "$args" in "$CLONE_APP/"*) src="copy" ;; *) src="original app" ;; esac
  if [ "${prof%/}" = "${DEFAULT_PROFILE_DIR%/}" ]; then label="ORIGINAL"
  elif [ "${prof%/}" = "${PROFILE_DIR%/}" ]; then label="CLAUDE 2"
  else label="OTHER PROFILE"; fi
  echo "  [$label] pid $pid, started: $started"
  echo "      running from: $src"
  if [ "$src" = "copy" ] && [ "$label" != "CLAUDE 2" ]; then
    echo "      !!! WARNING: the copy was opened without the Claude 2 profile. Quit this window."
  fi
  echo "      profile: $prof"
  mcfg="$(ps -ww -E -o command= -p "$pid" 2>/dev/null | tr ' ' '\n' | grep -m1 '^CLAUDE_CONFIG_DIR=' | cut -d= -f2-)"
  echo "      main process CLAUDE_CONFIG_DIR=${mcfg:-<unset -> ~/.claude>}"
  # CLAUDE_CONFIG_DIR of the Claude Code processes this instance started (only this variable).
  for cpid in $(ps -axww -o pid=,command= | awk '/claude-code[^ ]*\/MacOS\/claude( |$)/ {print $1}'); do
    anc="$cpid"; hit=0
    for _ in 1 2 3 4 5 6; do
      anc="$(ps -o ppid= -p "$anc" 2>/dev/null | tr -d ' ')"
      [ -z "$anc" ] || [ "$anc" = 1 ] && break
      [ "$anc" = "$pid" ] && { hit=1; break; }
    done
    if [ $hit = 1 ]; then
      cfg="$(ps -ww -E -o command= -p "$cpid" 2>/dev/null | tr ' ' '\n' | grep -m1 '^CLAUDE_CONFIG_DIR=' | cut -d= -f2-)"
      echo "      Code process $cpid: CLAUDE_CONFIG_DIR=${cfg:-<unset -> ~/.claude>}"
    fi
  done
done <<EOF
$(ps -axww -o pid=,command= | awk -v e1="$CLAUDE_APP/Contents/MacOS/Claude" -v e2="$CLONE_APP/Contents/MacOS/Claude" '{pid=$1; sub(/^ *[0-9]+ /,""); if ($0==e1 || index($0, e1" ")==1 || $0==e2 || index($0, e2" ")==1) print pid}')
EOF
[ $found = 0 ] && echo "  No Claude running."

h "Claude 2 copy"
if [ -d "$CLONE_APP" ]; then
  cv="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$CLONE_APP/Contents/Info.plist" 2>/dev/null)"
  echo "  $CLONE_APP (version $cv)"
  [ "$cv" = "$ver" ] && echo "  Same version as the original" || echo "  !!! Version differs: quit Claude 2 and run ./install.sh"
  /usr/bin/codesign --verify "$CLONE_APP" 2>/dev/null && echo "  Signature: valid (Anthropic)" || echo "  Signature: COULD NOT VERIFY"
else
  echo "  Missing ($CLONE_APP)"
fi

h "App that opens claude:// links"
handler="$(/usr/bin/osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("claude://x")).path.js' 2>/dev/null)"
echo "  ${handler:-?}"
[ "$handler" = "$CLAUDE_APP" ] || echo "  !!! Expected: $CLAUDE_APP"

h "Data folders (size only)"
for d in "$DEFAULT_PROFILE_DIR" "$PROFILE_DIR" "$HOME/.claude" "$CODE_CONFIG_DIR"; do
  if [ -d "$d" ]; then
    printf '  %-8s %s\n' "$(du -sh "$d" 2>/dev/null | cut -f1)" "$d"
  else
    printf '  %-8s %s\n' "-" "$d (missing)"
  fi
done

h "Keychain (existence only; no values are read)"
for s in "Claude Safe Storage" "Claude Code-credentials"; do
  if /usr/bin/security find-generic-password -s "$s" >/dev/null 2>&1; then
    echo "  present: $s"
  else
    echo "  absent:  $s"
  fi
done

h "Disk"
df -h "$HOME" | tail -1 | awk '{print "  Free space: "$4}'
