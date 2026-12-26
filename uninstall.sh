#!/usr/bin/env bash
set -euo pipefail

BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
PERKEY_DIR="$HOME/.local/share/msi-perkeyrgb"
AUTOSTART_FILE="$HOME/.config/autostart/msi-rgb-autostart.desktop"
CONFIG_FILE="$HOME/.config/msi-rgb-gui.json"

echo "==> Removing user files..."
rm -f "$BIN_DIR/msi-rgb-gui" "$BIN_DIR/msi-perkeyrgb" "$APP_DIR/msi-rgb-gui.desktop" "$AUTOSTART_FILE" "$CONFIG_FILE"
rm -rf "$PERKEY_DIR"
command -v update-desktop-database >/dev/null && update-desktop-database "$APP_DIR" 2>/dev/null || true

echo "==> Removing system rules and systemd service (requires sudo)..."
if [[ -f /etc/systemd/system/touchpad-ptp-guard.service ]]; then
    sudo systemctl disable --now touchpad-ptp-guard.service 2>/dev/null || true
    sudo rm -f /etc/systemd/system/touchpad-ptp-guard.service /usr/local/bin/msi-touchpad-ptp-guard
    sudo systemctl daemon-reload
fi

if [[ -f /etc/systemd/system/touchpad-resume.service ]]; then
    sudo systemctl disable touchpad-resume.service 2>/dev/null || true
    sudo rm -f /etc/systemd/system/touchpad-resume.service
    sudo systemctl daemon-reload
fi

if [[ -f /etc/udev/hwdb.d/99-msi-gs66.hwdb ]]; then
    sudo rm -f /etc/udev/hwdb.d/99-msi-gs66.hwdb
    sudo systemd-hwdb update
    sudo udevadm trigger --subsystem-match=input
fi

if [[ -f /etc/udev/rules.d/70-msi-touchpad-pm.rules ]]; then
    sudo rm -f /etc/udev/rules.d/70-msi-touchpad-pm.rules
    sudo udevadm control --reload-rules
fi

if [[ -f /etc/udev/rules.d/70-msi-rgb.rules ]]; then
    sudo rm -f /etc/udev/rules.d/70-msi-rgb.rules
    sudo udevadm control --reload-rules
    sudo udevadm trigger --subsystem-match=hidraw
fi

echo "Uninstalled cleanly."
