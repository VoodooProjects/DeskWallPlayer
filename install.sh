#!/bin/bash
# Build and install the player, then install its optional schedule manager.
set -euo pipefail

# Resolve paths relative to this script so it can be run from any directory.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_SCRIPT="$SCRIPT_DIR/build-deskwallplay.sh"
SCHEDULE_SCRIPT="$SCRIPT_DIR/deskwallplay-schedule"

# Check both inputs before building or changing anything under /usr/local/bin.
for file in "$BUILD_SCRIPT" "$SCHEDULE_SCRIPT"; do
    if [ ! -f "$file" ] || [ ! -r "$file" ]; then
        printf 'Required file is missing or unreadable: %s\n' "$file" >&2
        exit 1
    fi
done

# The build script checks the toolchain before creating its temporary source,
# asks before opening Apple's installer, and installs the compiled player.
bash "$BUILD_SCRIPT"

# Only install the scheduler if the player build and installation succeeded.
# This copies the command; it does not enable or change a LaunchAgent.
sudo install -m 755 "$SCHEDULE_SCRIPT" /usr/local/bin/deskwallplay-schedule
printf 'Installed schedule manager: /usr/local/bin/deskwallplay-schedule\n'
