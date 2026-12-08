#!/bin/bash
# Claude 2 launcher.
# Opens the UNMODIFIED copy of Claude (CLONE_APP) with a separate data folder and a
# separate Claude Code folder. Never touches the original /Applications/Claude.app.
# If Claude 2 is already running, no new instance is opened; the running one is brought forward.
#
# install.sh fills in the values below.
set -u

CLONE_APP="__CLONE_APP__"
PROFILE_DIR="__PROFILE_DIR__"
CODE_CONFIG_DIR="__CODE_CONFIG_DIR__"
DEFAULT_PROFILE_DIR="__DEFAULT_PROFILE_DIR__"

alert() {
  /usr/bin/osascript -e "display alert \"Claude 2\" message \"$1\" as critical" >/dev/null 2>&1
}

if [ ! -x "$CLONE_APP/Contents/MacOS/Claude" ]; then
  alert "The Claude 2 copy was not found. Run ./install.sh in the project folder."
  exit 1
fi

# Safety: Claude 2 must never use the original profile.
if [ "${PROFILE_DIR%/}" = "${DEFAULT_PROFILE_DIR%/}" ]; then
  alert "Configuration error: Claude 2 points at the original profile. Not opened."
  exit 1
fi

# If Claude 2 is already running, do NOT open another one. In testing, Claude did not stop
# a second process on the same profile; two processes on one data folder can corrupt it.
# Look for a main Claude process carrying this profile's flag, whichever bundle it runs from.
running_pid="$(/bin/ps -axww -o pid=,command= | /usr/bin/awk -v flag="--user-data-dir=$PROFILE_DIR" '
  { pid=$1; sub(/^ *[0-9]+ /, "")
    if (index($0, "/Contents/MacOS/Claude ") == 0) next
    if (index($0, "--type=") > 0) next
    if (index($0 " ", " " flag " ") > 0) { print pid; exit } }')"
if [ -n "$running_pid" ]; then
  # Bring it forward by process ID (NSRunningApplication). Needs no permission prompt.
  /usr/bin/osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSRunningApplication.runningApplicationWithProcessIdentifier($running_pid).activateWithOptions(3)" >/dev/null 2>&1 || true
  exit 0
fi

/bin/mkdir -p "$PROFILE_DIR" "$CODE_CONFIG_DIR"
/bin/chmod 700 "$PROFILE_DIR" "$CODE_CONFIG_DIR" 2>/dev/null

exec /usr/bin/open -n -a "$CLONE_APP" \
  --env "CLAUDE_CONFIG_DIR=$CODE_CONFIG_DIR" \
  --args "--user-data-dir=$PROFILE_DIR"
