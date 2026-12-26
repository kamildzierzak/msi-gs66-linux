# MSI GS66 Stealth — Linux Fixes & GTK4 RGB Keyboard GUI

Practical Linux fixes and a lightweight native **GTK4 / Libadwaita** GUI for controlling the **SteelSeries per-key RGB keyboard (`1038:1122`)** on MSI laptops.

Tested on **MSI GS66 Stealth 10SF (`MS-16V1`)** running **Fedora 45 Workstation (GNOME / Wayland)**, and designed to work on other Fedora/Ubuntu/Arch setups as well.

---

## What's Included

### 1. Native GTK4 / Libadwaita RGB Keyboard GUI (`rgb-gui/`)
Since SteelSeries GG isn't available on Linux and OpenRGB does not currently support the laptop `1038:1122` (`SteelSeries KLC`) controller, this repo provides a clean desktop app built on top of [`Askannz/msi-perkeyrgb`](https://github.com/Askannz/msi-perkeyrgb):

- Native GNOME color picker + 10 quick color swatches
- Built-in SteelSeries animated presets (`Rainbow Split`, `Aqua`, `Chakra`, `Disco`, `Drain`, `Freeway`, `Roulette`, `Default`)
- Keymap profile selector (`GS65` for GS66 Stealth, plus `GE63`, `GE73`, `GE75`, `GS63`, `GS73`, `GS75`, `GL63`, `GT63`, `GX63`)
- Optional **Restore on Login** autostart entry (`~/.config/autostart/`)
- Zero external Python dependencies (uses standard library + system `GTK4`/`Libadwaita` + `libhidapi-hidraw`)
- Rootless access via a narrow `uaccess` udev rule (`udev/70-msi-rgb.rules`) — uses priority `70` (before `73-seat-late.rules`) so only the active local user gets ACL access to `1038:1122`

### 2. `Fn + F3` Touchpad Toggle Fix (`udev/99-msi-gs66.hwdb`)
**Root cause:** Upstream systemd's `60-keyboard.hwdb` contains:
```ini
evdev:atkbd:dmi:bvn*:bvr*:bd*:svnMICRO-STAR*:pn*Stealth GS66*:*
 KEYBOARD_KEY_76=touchpad_toggle
```
However, 10th-gen GS66 Stealth models report their DMI modalias as:
```text
svnMicro-StarInternationalCo.,Ltd.:pnGS66Stealth10SF
```
Because `hwdb` matching is case-sensitive (`Micro-Star` vs `MICRO-STAR`) and word order differs (`GS66Stealth` vs `Stealth GS66`), `KEYBOARD_KEY_76=touchpad_toggle` never matches and `Fn + F3` sends `Ctrl+Super+F24` instead of `Ctrl+Super+XF86TouchpadToggle`.

`udev/99-msi-gs66.hwdb` fixes the DMI match so GNOME handles `Fn + F3` natively with OSD feedback.

### 3. Touchpad Fallback to Legacy Mouse Mode (`systemd/touchpad-ptp-guard.service`, `systemd/touchpad-resume.service` & `udev/70-msi-touchpad-pm.rules`)
**Root cause:** The Synaptics I2C-HID touchpad (`CUST0001:00 06CB:CDAD`) exposes two kernel input devices (`Touchpad` and `Mouse`). After suspend/resume — and even during normal uptime — the Synaptics firmware can silently reset its internal HID Input Mode register (Report ID `0x04`) from Precision Touchpad (`0x03`) back to legacy Mouse emulation (`0x00`), breaking two-finger scrolling and causing the cursor to keep moving even when disabled in GNOME (`send-events='disabled'`).

- `udev/70-msi-touchpad-pm.rules` disables I2C runtime autosuspend (`power/control = on`) and marks the legacy `CUST0001:00 06CB:CDAD Mouse` node with `LIBINPUT_IGNORE_DEVICE=1` so GNOME/libinput never moves the pointer from it while disabled.
- `systemd/touchpad-ptp-guard.service` (`/usr/local/bin/msi-touchpad-ptp-guard`) sleeps at 0% CPU watching the legacy `Mouse` evdev node; the instant the firmware drops out of PTP mode, it sends HID `SET_FEATURE [0x04, 0x03]` + `[0x06, 0x03]` to `/dev/hidraw*` and restores Precision Touchpad mode in under 1 ms.
- `systemd/touchpad-resume.service` reloads `i2c_hid_acpi` after suspend/hibernate as an additional safety net.

---

## Requirements

- **RGB CLI & GUI:**
  - Python 3 + `git`
  - `hidapi` (`libhidapi-hidraw`)
  - GTK4 + Libadwaita Python bindings (`python3-gobject`, `gtk4`, `libadwaita` — preinstalled on Fedora Workstation / GNOME)

On Fedora:
```bash
sudo dnf install hidapi python3-gobject gtk4 libadwaita git
```
On Ubuntu / Debian:
```bash
sudo apt install libhidapi-hidraw0 python3-gi gir1.2-gtk-4.0 gir1.2-adw-1 git
```
On Arch Linux:
```bash
sudo pacman -S hidapi python-gobject gtk4 libadwaita git
```

---

## Installation

```bash
git clone https://github.com/kamildzierzak/msi-gs66-linux.git
cd msi-gs66-linux
./install.sh
```

Or install only specific components:
```bash
./install.sh --rgb          # RGB CLI + GTK4 GUI + udev rule only (works on other MSI 1038:1122 laptops)
./install.sh --fn-touchpad  # Fn+F3 hwdb fix only
./install.sh --resume-fix   # Post-resume i2c_hid_acpi reset service only
```

After installation:
- Open **MSI RGB Keyboard** from your application menu (or run `~/.local/bin/msi-rgb-gui`).
- Or use the CLI directly:
  ```bash
  msi-perkeyrgb --model GS65 -s 00aaff
  msi-perkeyrgb --model GS65 -p rainbow-split
  msi-perkeyrgb --model GS65 -d
  ```

---

## Uninstall

```bash
./uninstall.sh
```

---

## Notes on Other GS66 `Fn` Keys

- **`Fn + F4` (Webcam):** Hardware-level USB disconnect/reconnect handled by the EC (great for privacy; no OS OSD).
- **`Fn + F8` (Cooler Boost):** Handled directly by the EC.
- **`Fn + F10` / `Fn + F11` (Keyboard Brightness):** Handled directly by the SteelSeries controller.
- **`Fn + Arrow Keys`:** Screen brightness (`↑`/`↓`) and volume (`←`/`→`).

---

## Credits

- RGB USB HID protocol & CLI backend: [`Askannz/msi-perkeyrgb`](https://github.com/Askannz/msi-perkeyrgb) (MIT License)

## License

[MIT](LICENSE)

---

*Unofficial community project — not affiliated with, sponsored by, or endorsed by MSI or SteelSeries.*
