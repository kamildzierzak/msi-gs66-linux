#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
PERKEY_DIR="$HOME/.local/share/msi-perkeyrgb"
PERKEY_REPO="https://github.com/Askannz/msi-perkeyrgb.git"
PERKEY_COMMIT="e185a29e864bdda952b336940b047b5f97419d46"

DO_RGB=false
DO_FN=false
DO_RESUME=false

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Install MSI GS66 Stealth Linux fixes and/or the GTK4 RGB Keyboard GUI.
With no options, installs everything (--all).

Options:
  --all           Install all components (default)
  --rgb           Install msi-perkeyrgb + GTK4 GUI + SteelSeries udev rule
  --fn-touchpad   Install Fn+F3 touchpad toggle hwdb fix
  --resume-fix    Install post-resume I2C-HID touchpad reset service
  -h, --help      Show this help message
EOF
}

if [[ $# -eq 0 ]]; then
    DO_RGB=true
    DO_FN=true
    DO_RESUME=true
else
    for arg in "$@"; do
        case "$arg" in
            --all)
                DO_RGB=true
                DO_FN=true
                DO_RESUME=true
                ;;
            --rgb)
                DO_RGB=true
                ;;
            --fn-touchpad)
                DO_FN=true
                ;;
            --resume-fix)
                DO_RESUME=true
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                echo "Unknown option: $arg" >&2
                usage >&2
                exit 1
                ;;
        esac
    done
fi

install_rgb() {
    echo "==> Installing SteelSeries RGB CLI (msi-perkeyrgb) + GTK4 GUI..."

    if ! ldconfig -p 2>/dev/null | grep -q "libhidapi-hidraw\.so"; then
        echo "WARNING: libhidapi-hidraw was not found." >&2
        echo "Install it first:" >&2
        echo "  Fedora:        sudo dnf install hidapi" >&2
        echo "  Ubuntu/Debian: sudo apt install libhidapi-hidraw0" >&2
        echo "  Arch:          sudo pacman -S hidapi" >&2
    fi

    mkdir -p "$BIN_DIR" "$APP_DIR"

    if [[ ! -d "$PERKEY_DIR" ]]; then
        mkdir -p "$PERKEY_DIR"
        git -C "$PERKEY_DIR" init -q
        git -C "$PERKEY_DIR" remote add origin "$PERKEY_REPO"
        git -C "$PERKEY_DIR" fetch --depth 1 origin "$PERKEY_COMMIT"
        git -C "$PERKEY_DIR" checkout -q FETCH_HEAD
    else
        echo "    $PERKEY_DIR already exists, skipping clone."
    fi

    cat > "$BIN_DIR/msi-perkeyrgb" <<EOF
#!/usr/bin/env bash
export PYTHONPATH="$PERKEY_DIR\${PYTHONPATH:+:\$PYTHONPATH}"
exec python3 -m msi_perkeyrgb.main "\$@"
EOF
    chmod +x "$BIN_DIR/msi-perkeyrgb"

    install -m 755 "$REPO_DIR/rgb-gui/msi-rgb-gui" "$BIN_DIR/msi-rgb-gui"
    sed "s|@BIN_DIR@|$BIN_DIR|g" "$REPO_DIR/rgb-gui/msi-rgb-gui.desktop" > "$APP_DIR/msi-rgb-gui.desktop"
    command -v update-desktop-database >/dev/null && update-desktop-database "$APP_DIR" 2>/dev/null || true

    echo "==> Installing udev rule (/etc/udev/rules.d/70-msi-rgb.rules)..."
    sudo install -m 644 "$REPO_DIR/udev/70-msi-rgb.rules" /etc/udev/rules.d/70-msi-rgb.rules
    sudo udevadm control --reload-rules
    sudo udevadm trigger --subsystem-match=hidraw
}

install_fn_touchpad() {
    echo "==> Installing Fn+F3 touchpad toggle hwdb fix (/etc/udev/hwdb.d/99-msi-gs66.hwdb)..."
    sudo install -m 644 "$REPO_DIR/udev/99-msi-gs66.hwdb" /etc/udev/hwdb.d/99-msi-gs66.hwdb
    sudo systemd-hwdb update
    sudo udevadm trigger --subsystem-match=input
}

install_resume_fix() {
    echo "==> Installing touchpad PTP guard, Runtime PM udev rule, and post-resume reset service..."
    sudo install -m 644 "$REPO_DIR/udev/70-msi-touchpad-pm.rules" /etc/udev/rules.d/70-msi-touchpad-pm.rules
    sudo install -m 755 "$REPO_DIR/systemd/msi-touchpad-ptp-guard" /usr/local/bin/msi-touchpad-ptp-guard
    sudo install -m 644 "$REPO_DIR/systemd/touchpad-ptp-guard.service" /etc/systemd/system/touchpad-ptp-guard.service
    sudo install -m 644 "$REPO_DIR/systemd/touchpad-resume.service" /etc/systemd/system/touchpad-resume.service
    sudo udevadm control --reload-rules
    sudo udevadm trigger --action=change --subsystem-match=pci --attr-match=vendor=0x8086 --attr-match=device=0x06ea
    sudo udevadm trigger --action=change --subsystem-match=platform --attr-match=driver=i2c_designware
    sudo udevadm trigger --action=change --subsystem-match=i2c --sysname-match="i2c-CUST0001:00"
    sudo systemctl daemon-reload
    sudo systemctl enable --now touchpad-ptp-guard.service
    sudo systemctl enable touchpad-resume.service
}

$DO_RGB && install_rgb
$DO_FN && install_fn_touchpad
$DO_RESUME && install_resume_fix

echo ""
echo "Done!"
$DO_RGB && echo "  - Launch 'MSI RGB Keyboard' from your app menu or run: $BIN_DIR/msi-rgb-gui"
$DO_FN && echo "  - Press Fn+F3 to toggle the touchpad natively."
$DO_RESUME && echo "  - Touchpad will now automatically reset after suspend/resume."
