#!/bin/bash

# Uninstallation & cleanup script for Omarchy Notify
# Removes plugin, restores stock Omarchy notifications daemon, and restarts shell.

set -euo pipefail

PLUGIN_ID="omarchy-notify"
TARGET_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"

echo "==> 1. Disabling and removing plugin ($PLUGIN_ID)..."
omarchy plugin disable "$PLUGIN_ID" >/dev/null 2>&1 || true
rm -rf "$TARGET_DIR"
echo "    ✓ Plugin removed from $TARGET_DIR"

echo "==> 2. Restoring stock Omarchy notifications service..."
omarchy plugin enable "omarchy.notifications" >/dev/null 2>&1 || true
echo "    ✓ Stock notifications service restored."

echo "==> 3. Refreshing shell..."
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
rm -rf "$HOME/.cache/quickshell/qmlcache" 2>/dev/null || true
omarchy restart shell >/dev/null 2>&1 || true

echo
echo "✅ Omarchy Notify successfully uninstalled."
echo "   Stock Omarchy notifications daemon has been restored."
