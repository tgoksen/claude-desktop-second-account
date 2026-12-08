-- Claude 2 launcher: runs launcher.sh from inside this app bundle.
-- The real work is in src/launcher.sh (the open command that starts Claude with its own profile).
set launcherPath to POSIX path of (path to resource "launcher.sh")
do shell script quoted form of launcherPath
