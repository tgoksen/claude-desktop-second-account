#!/bin/bash
# Installs Claude 2.
#
# Everything it does:
#   1. Makes an UNMODIFIED APFS clone (cp -Rc) of /Applications/Claude.app at CLONE_APP,
#      or refreshes it when Claude's version changed (only while Claude 2 is closed).
#      The clone's Anthropic signature is verified; if it cannot be verified, install stops.
#   2. Builds the build/Claude 2.app launcher in this folder and copies it to ~/Applications.
# What it does NOT touch: /Applications/Claude.app, the original profile, the Keychain,
# ~/.claude, URL handlers or system settings. No root, no background service.
# It only ad hoc signs its own launcher (macOS 26 refuses unsigned script bundles).
#
# Safe to re-run. It only overwrites a launcher it installed itself.
# Usage: ./install.sh              (install)
#        ./install.sh --dry-run    (only show what it would do)
#        ./install.sh --build-only (only build inside build/, do not install)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/config.sh"

DRY_RUN=0; BUILD_ONLY=0
[ "${1:-}" = "--dry-run" ] && DRY_RUN=1
[ "${1:-}" = "--build-only" ] && BUILD_ONLY=1
case "${1:-}" in ""|--dry-run|--build-only) ;; *) echo "Unknown option: $1 (valid: --dry-run, --build-only)" >&2; exit 2 ;; esac

say()  { printf '%s\n' "$*"; }
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
run()  { if [ $DRY_RUN = 1 ]; then say "  [dry-run] $*"; else "$@"; fi; }

APP_NAME="$LAUNCHER_NAME.app"
BUILD_DIR="$HERE/build"
BUILD_APP="$BUILD_DIR/$APP_NAME"
DEST_APP="$INSTALL_DIR/$APP_NAME"

say "== Checks"
[ -x "$CLAUDE_APP/Contents/MacOS/Claude" ] || fail "$CLAUDE_APP not found. Install Claude Desktop first."
say "  Claude: $CLAUDE_APP ($(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$CLAUDE_APP/Contents/Info.plist"))"
/usr/bin/codesign --verify "$CLAUDE_APP" 2>/dev/null \
  && say "  Original signature: valid" \
  || fail "Could not verify the original Claude's signature. Not continuing."

[ "${PROFILE_DIR%/}" != "${DEFAULT_PROFILE_DIR%/}" ] || fail "PROFILE_DIR must not be the original profile."
[ "${CODE_CONFIG_DIR%/}" != "$HOME/.claude" ] || fail "CODE_CONFIG_DIR must not be ~/.claude (the original and the terminal use it)."

if [ -e "$DEST_APP" ]; then
  existing_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST_APP/Contents/Info.plist" 2>/dev/null || true)"
  [ "$existing_id" = "$LAUNCHER_BUNDLE_ID" ] \
    || fail "$DEST_APP already exists and does not belong to this project. Not overwritten."
  say "  Existing launcher belongs to this project; it will be updated."
fi

say "  Profile folder: $PROFILE_DIR $( [ -d "$PROFILE_DIR" ] && echo '(exists, kept)' || echo '(created on first launch)')"
say "  Code folder:    $CODE_CONFIG_DIR $( [ -d "$CODE_CONFIG_DIR" ] && echo '(exists, kept)' || echo '(created on first launch)')"


say "== Claude 2 copy: $CLONE_APP"
src_ver="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$CLAUDE_APP/Contents/Info.plist")"
clone_ver=none
[ -f "$CLONE_APP/Contents/Info.plist" ] && clone_ver="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$CLONE_APP/Contents/Info.plist")"
clone_running="$(/bin/ps -axww -o command= | /usr/bin/grep -F -- "$CLONE_APP/Contents/MacOS/Claude" | /usr/bin/grep -v grep || true)"
if [ -e "$CLONE_DIR" ] && [ ! -f "$CLONE_DIR/.claude-clone-marker" ]; then
  fail "$CLONE_DIR exists but does not belong to this project. Not touched."
fi
if [ $BUILD_ONLY = 1 ]; then
  say "  (--build-only: copy step skipped)"
elif [ "$clone_ver" = "$src_ver" ]; then
  say "  Copy is up to date (version $clone_ver)."
elif [ "$clone_ver" != none ] && [ "$(printf '%s\n%s\n' "$clone_ver" "$src_ver" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" = "$clone_ver" ]; then
  say "  WARNING: the copy ($clone_ver) is newer than the original ($src_ver). It may have updated itself."
  say "  Not downgraded. Update the original Claude first, then run ./install.sh again."
elif [ -n "$clone_running" ]; then
  say "  WARNING: the copy is outdated ($clone_ver -> $src_ver) but Claude 2 is running. Quit Claude 2 and run ./install.sh again."
else
  say "  Cloning ($clone_ver -> $src_ver)..."
  run mkdir -p "$CLONE_DIR"
  run rm -rf "$CLONE_APP.new"
  run /bin/cp -Rc "$CLAUDE_APP" "$CLONE_APP.new"
  if [ $DRY_RUN = 0 ]; then
    /usr/bin/codesign --verify --deep --strict "$CLONE_APP.new" \
      || { rm -rf "$CLONE_APP.new"; fail "Could not verify the copy's signature. Copy removed, install stopped."; }
    /usr/sbin/spctl -a "$CLONE_APP.new" 2>/dev/null \
      || { rm -rf "$CLONE_APP.new"; fail "Gatekeeper rejected the copy. Copy removed, install stopped."; }
    touch "$CLONE_DIR/.claude-clone-marker"
  fi
  run rm -rf "$CLONE_APP"
  run mv "$CLONE_APP.new" "$CLONE_APP"
  say "  Copy ready; Anthropic signature and Gatekeeper verified."
fi

say "== Building launcher: $BUILD_APP"
run rm -rf "$BUILD_DIR"
run mkdir -p "$BUILD_DIR"

if [ $DRY_RUN = 1 ]; then
  say "  [dry-run] osacompile builds an AppleScript launcher (runs Resources/launcher.sh)"
  say "  [dry-run] icon, bundle ID and LSUIElement are set; only the launcher is ad hoc signed"
else
  # 1) Launcher script with paths filled in
  tpl="$(cat "$HERE/src/launcher.sh")"
  tpl="${tpl//__CLONE_APP__/$CLONE_APP}"
  tpl="${tpl//__PROFILE_DIR__/$PROFILE_DIR}"
  tpl="${tpl//__CODE_CONFIG_DIR__/$CODE_CONFIG_DIR}"
  tpl="${tpl//__DEFAULT_PROFILE_DIR__/$DEFAULT_PROFILE_DIR}"
  printf '%s\n' "$tpl" > "$BUILD_DIR/launcher.sh"
  bash -n "$BUILD_DIR/launcher.sh"

  # 2) macOS 26 does not open script-based bundles (-10669), so the launcher is a
  #    small AppleScript app that runs the bundled launcher.sh.
  /usr/bin/osacompile -o "$BUILD_APP" "$HERE/src/launcher.applescript"
  install -m 755 "$BUILD_DIR/launcher.sh" "$BUILD_APP/Contents/Resources/launcher.sh"

  # 3) Icon: your local Claude icon + a "2" badge in the bottom-right (the original
  #    file is only read). If the badge cannot be drawn, a plain copy is used.
  ICON_TMP="$BUILD_DIR/icon"; mkdir -p "$ICON_TMP/c2.iconset"
  if /usr/bin/osascript -l JavaScript "$HERE/src/make-icon.js" \
       "$CLAUDE_APP/Contents/Resources/electron.icns" "$ICON_TMP/c2.png" >/dev/null 2>&1; then
    for s in 16 32 128 256 512; do
      /usr/bin/sips -z $s $s "$ICON_TMP/c2.png" --out "$ICON_TMP/c2.iconset/icon_${s}x${s}.png" >/dev/null
      d=$((s*2))
      /usr/bin/sips -z $d $d "$ICON_TMP/c2.png" --out "$ICON_TMP/c2.iconset/icon_${s}x${s}@2x.png" >/dev/null
    done
    /usr/bin/iconutil -c icns "$ICON_TMP/c2.iconset" -o "$BUILD_APP/Contents/Resources/applet.icns"
    say "  Icon: with \"2\" badge."
  else
    cp "$CLAUDE_APP/Contents/Resources/electron.icns" "$BUILD_APP/Contents/Resources/applet.icns"
    say "  Icon: badge could not be drawn; using the plain Claude icon."
  fi

  # 4) Name, bundle ID; keep the launcher itself out of the Dock while it runs.
  P="$BUILD_APP/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $LAUNCHER_BUNDLE_ID" "$P" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string $LAUNCHER_BUNDLE_ID" "$P"
  /usr/libexec/PlistBuddy -c "Set :CFBundleName $LAUNCHER_NAME" "$P"
  /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string $LAUNCHER_NAME" "$P" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :LSUIElement bool true" "$P" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Set :LSUIElement true" "$P"
  /usr/bin/plutil -lint "$P" >/dev/null

  # 5) These changes break osacompile's ad hoc signature, so ONLY the launcher is
  #    ad hoc re-signed. /Applications/Claude.app is never touched.
  /usr/bin/codesign --force --sign - "$BUILD_APP" 2>/dev/null
  /usr/bin/codesign --verify "$BUILD_APP"
  say "  Launcher built and (only itself) ad hoc signed."
fi

if [ $BUILD_ONLY = 1 ]; then say "Built (not installed): $BUILD_APP"; exit 0; fi

say "== Installing: $DEST_APP"
run mkdir -p "$INSTALL_DIR"
run rm -rf "$DEST_APP"
run /usr/bin/ditto "$BUILD_APP" "$DEST_APP"

say
say "Done. Open Claude 2 from Finder > Applications (in your home folder) > \"$LAUNCHER_NAME\", or with:"
say "  open \"$DEST_APP\""
say "First time? Sign Claude 2 in with ./sign-in-mode.command (see README)."
say "Status: ./status.sh"
