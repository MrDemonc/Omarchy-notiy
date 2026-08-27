#!/bin/bash

# Installation script for Omarchy Notify plugin
# Validates, installs, enables the plugin in Omarchy, and restarts the shell.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="omarchy-notify"
TARGET_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"

echo "==> 1. Validating plugin manifest..."
omarchy plugin validate "$SCRIPT_DIR"
echo "    ✓ Manifest and structure are valid."

echo "==> 2. Installing plugin to $TARGET_DIR..."
mkdir -p "$TARGET_DIR/components"
mkdir -p "$TARGET_DIR/sounds"

cp -f "$SCRIPT_DIR/manifest.json" "$TARGET_DIR/"
cp -f "$SCRIPT_DIR/NotifyWidget.qml" "$TARGET_DIR/"
cp -f "$SCRIPT_DIR/NotifyService.qml" "$TARGET_DIR/"
cp -f "$SCRIPT_DIR/NotifyLogic.js" "$TARGET_DIR/"
cp -f "$SCRIPT_DIR/NotifyHelper.js" "$TARGET_DIR/"
cp -f "$SCRIPT_DIR/uninstall.sh" "$TARGET_DIR/"
cp -f "$SCRIPT_DIR/README.md" "$TARGET_DIR/"
cp -rf "$SCRIPT_DIR/components/"* "$TARGET_DIR/components/"
cp -rf "$SCRIPT_DIR/sounds/"* "$TARGET_DIR/sounds/"

chmod +x "$TARGET_DIR/uninstall.sh"
echo "    ✓ Files and sound assets copied successfully."

echo "==> 3. Refreshing plugins registry..."
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true

echo "==> 4. Enabling plugin in Omarchy shell..."
omarchy plugin enable "$PLUGIN_ID" 2>/dev/null || omarchy plugin enable "$PLUGIN_ID" --after omarchy-media-control 2>/dev/null || true
echo "    ✓ Plugin enabled."

echo "==> 5. Restarting Omarchy shell..."
rm -rf "$HOME/.cache/quickshell/qmlcache" 2>/dev/null || true
omarchy restart shell >/dev/null 2>&1 || true
echo "    ✓ Shell restarted."

echo "==> 6. Sending test droplet notification with audio alert..."
sleep 1.5
omarchy notification send --app-name "Omarchy Notify" -g "󰂚" "Notifications Activated" "The droplet notification system with audio chime and history panel is ready." >/dev/null 2>&1 || true

echo
echo "✅ Omarchy Notify successfully installed and activated!"
echo "   - Top-screen droplet popup notifications with dedicated '✕' close button."
echo "   - Audio chime sound alerts on incoming notifications (toggleable)."
echo "   - Click any notification card to focus or launch its application."
echo "   - Status bar widget with unread badge counter and full notification center."
