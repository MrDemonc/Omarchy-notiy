# 🔔 Omarchy Notify (Quickshell Plugin)

**Omarchy Notify** is a native, modern notification system and notification center for **Omarchy** (Hyprland + Quickshell). It features fluid top-screen **droplet popup animations**, customizable **sound chime alerts**, dedicated **"✕" close buttons**, click-to-open application integration, and a **status bar widget** with unread count badges and persistent notification history.

---

## ✨ Key Features

### 💧 1. Fluid "Droplet" Entrance Animation
- **Top-screen descent**: Toasts emerge from the top center of the screen.
- **Organic droplet physics**:
  - **Gravity acceleration**: Natural downward fall with teardrop vertical stretching (`scaleY: 1.22`, `scaleX: 0.88`).
  - **Impact squash**: Gentle horizontal expansion upon landing (`scaleY: 0.90`, `scaleX: 1.10`).
  - **Geometric splash ripple**: An expanding accent border ripple at the impact point.
  - **Elastic rebound & settling**: Smooth damping settling cleanly into place.
- **Evaporation dismissal**: Notifications evaporate smoothly upward when dismissed or expired.
- **Full canvas**: Zero clipping across Wayland surfaces and layers.

### ✕ 2. Dedicated "✕" Close Button
- Every toast card includes an accessible, square **"✕"** button on the top right.
- Visual hover feedback with accent/urgent borders.
- Closes the notification immediately without triggering application actions or focus swaps.

### 📋 3. One-Click Copy Message to Clipboard
- Each notification card in the Notification Center panel features a dedicated, square copy button (**`󰆏`**).
- Copies the notification message directly to your system clipboard (`wl-copy`) without activating the app.
- Provides immediate visual feedback: the icon smoothly morphs into a checkmark (**`󰄬`**) upon copying.

### 🔊 4. Notification Sound Alerts (Audio Chime)
- Plays a chime on incoming notifications.
- **Integrated Toggle**: Easily enable or mute notification sounds directly from the Notification Center header (` Sound` / ` Muted`).
- **Smart Silence**: Respects **Do Not Disturb (DND)** mode automatically.
- Fallback support for `pw-play` (PipeWire) and `mpv`.

### 🚀 4. Click-to-Open Application Integration
- Click any notification card body to:
  1. Trigger the sender's default Freedesktop action.
  2. Execute custom commands passed via `--exec`.
  3. Focus the running application's window in Hyprland (`omarchy-hyprland-focus-app`).
  4. If not currently open, automatically launch the app via `gtk-launch`.

### 🔔 5. Status Bar Widget (Omarchy Bar / "Waybar")
- **Dynamic Glyphs**:
  - `󰂚`: Idle / Ready.
  - `󰂞`: Active notifications (highlighted with accent color).
  - `󰂛`: Do Not Disturb active (Silenced).
- **Badge Counter**: Crisp square badge displaying unread notification counts (e.g., `3` or `99+`).
- **Interactive Bar Actions**:
  - **Left-Click**: Toggle the Notification Center panel.
  - **Middle-Click**: Instant toggle for **Do Not Disturb** (DND).
  - **Tooltip**: Displays current status and pending notification count.

### 📋 6. Notification Center Panel & History
- Dropdown panel anchoring to the bar widget with keyboard navigation.
- **Persistent History**: Saves past notifications in `~/.local/state/omarchy/notifications/history/`.
- **Individual Card Removal**: Each history card has its own **"✕"** button.
- **Clear All (`󰎟 Clear`)**: Clear all active and historical notifications in one click.
- **Sound & DND Toggles**: Quick controls right in the header bar.
- **Omarchy Geometric Design**: Clean straight corners (`radius: 0`), native color tokens (`Color.qml`), and crisp typography.
- **Accessibility**: Dismiss immediately with <kbd>Esc</kbd> or by clicking anywhere outside.

---

## 🚀 Installation

Run the automated installation script from the project folder:

```bash
cd ~/Documents/Proyects/omarchy-notiy
./install.sh
```

The script will:
1. Validate the plugin manifest and structure.
2. Install files and sound assets to `~/.config/omarchy/plugins/omarchy-notify/`.
3. Refresh the shell plugin registry and enable `omarchy-notify`.
4. Gracefully restart the Omarchy shell and trigger a test notification.

---

## 🗑️ Uninstallation

To uninstall and restore Omarchy's default notification daemon:

```bash
cd ~/Documents/Proyects/omarchy-notiy
./uninstall.sh
```

---

## 🧪 Testing Notifications

Send test notifications from your terminal:

```bash
# Standard notification with drop animation and chime sound
omarchy notification send --app-name "Telegram" "Carlos Santana" "Hey! The meeting files are ready."

# Notification with custom icon glyph
omarchy notification send --app-name "Spotify" -g "󰝚" "Now Playing" "Daft Punk — Instant Crush"

# Test via standard notify-send
notify-send "System Update" "All packages are up to date."
```

---

## ⚙️ IPC Commands

You can control Omarchy Notify via IPC from the command line:

```bash
# Toggle Do Not Disturb (DND)
omarchy shell omarchy-notify toggleDnd

# Toggle notification sound alerts
omarchy shell omarchy-notify toggleSound

# Query sound status ("enabled" / "disabled")
omarchy shell omarchy-notify isSoundEnabled

# Clear all notifications
omarchy shell omarchy-notify clearAll

# Get total notification count
omarchy shell omarchy-notify count
```

---

## 📄 License

MIT License. Designed and crafted for the Omarchy desktop ecosystem.
