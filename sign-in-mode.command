#!/bin/bash
# Double-click to start Claude 2 sign-in mode. The window stays open until you read the result.
cd "$(dirname "$0")" || exit 1
./sign-in-mode.sh
echo
read -r -p "Press Enter to close..." _
