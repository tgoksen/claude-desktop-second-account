# Claude 2 settings. install.sh, status.sh, sign-in-mode.sh and uninstall.sh read this file.
# If you change it, run ./install.sh again.

# The real, official Claude Desktop. Never modified.
CLAUDE_APP="/Applications/Claude.app"

# Launcher name and install location (no admin rights needed).
LAUNCHER_NAME="Claude 2"
INSTALL_DIR="$HOME/Applications"

# Claude 2's separate data folder (cookies, session, cache, Cowork VM).
PROFILE_DIR="$HOME/Library/Application Support/Claude-2"

# Separate Claude Code folder for Claude 2's Code tab.
# The original Claude and the terminal keep using ~/.claude.
CODE_CONFIG_DIR="$HOME/.claude-2"

# The original Claude's default data folder. Used only for comparison and protection.
DEFAULT_PROFILE_DIR="$HOME/Library/Application Support/Claude"

# Bundle ID that identifies the launcher (uninstall only removes an app with this ID).
LAUNCHER_BUNDLE_ID="local.claude-clone.claude2-launcher"

# The UNMODIFIED APFS clone (cp -Rc) that Claude 2 runs from. Its signature is Anthropic's.
# Because it lives at a different path, macOS treats the two apps separately.
CLONE_DIR="$HOME/Library/Application Support/Claude-2-App"
CLONE_APP="$CLONE_DIR/Claude.app"
