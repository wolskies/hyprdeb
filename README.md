# HyprDeb

Debian port of [Omarchy](https://github.com/basecamp/omarchy) (DHH's Arch Linux Hyprland configuration). Patches Omarchy's install scripts for Debian Sid compatibility.

## What It Does

1. Converts Debian 13 (Trixie) to Sid
2. Installs 166+ packages via apt
3. Builds makedeb packages from Omarchy's PKGBUILDs
4. Applies 20 patches to Omarchy scripts for Debian compatibility
5. Executes Omarchy's installation process
6. Configures Hyprland + SDDM with Breeze theme on Wayland

## Installation

### Prerequisites

Install Debian via netinstall ISO (graphical or text):
- [Debian 13 (Trixie) netinstall](https://www.debian.org/releases/trixie/amd64/)
- **Do not set root password** (enables sudo for user automatically)
- Configure disks as needed (tested: ext4, single partition)
- Software selection: **deselect all except "standard system utilities"**
- Reboot into installed system

### Install Command

```bash
wget -O- https://gitlab.wolskinet.com/hyprdeb/hyprdeb-install/-/raw/main/boot.sh | bash
```

Installation takes 10-45 minutes depending on hardware. Log: `/var/log/hyprdeb-install.log`

### Branch Selection

```bash
HYPRDEB_REF="dev" wget -O- https://gitlab.wolskinet.com/hyprdeb/hyprdeb-install/-/raw/main/boot.sh | bash
```

### Post-Install

```bash
sudo reboot
```

Login via SDDM (no autologin), select "Hyprland (uwsm-managed)" session.

## Architecture

HyprDeb clones Omarchy, applies patches, then executes Omarchy's `install.sh`. Patches are stored in `install/prepare/patches/` and applied by `patch-omarchy.sh` before Omarchy runs.

Package installations from source (Walker, Aether, etc.) mimic Omarchy's PKGBUILDs from [omacom-io/omarchy-pkgs](https://github.com/omacom-io/omarchy-pkgs/tree/master/pkgbuilds) as closely as possible, adapting for Debian's multiarch library paths and package management.

### Patch Categories

#### Policy Deviations (Intentional)

Changes made for security or compatibility with Debian philosophy:

| Patch | Target | Reason |
|-------|--------|--------|
| `sddm.sh.patch` | `install/login/sddm.sh` | Disable SDDM autologin for security, configure debian-breeze theme, set graphical.target as default (Arch's `archinstall` sets this automatically when selecting desktop profile; Debian minimal installs don't) |
| `increase-lockout-limit.sh.patch` | `install/config/increase-lockout-limit.sh` | Skip PAM faillock configuration on Debian. Omarchy increases account lockout to 10 attempts (user convenience). On Debian: pam_faillock not enabled by default, uses `/etc/pam.d/common-auth` not `/etc/pam.d/system-auth`, HyprDeb already disables autologin (more secure), sudo attempts already increased to 10 via `increase-sudo-tries.sh` |
| `limine-snapper.sh.patch` | `install/login/limine-snapper.sh` | Skip Limine bootloader (use GRUB) and Snapper (no btrfs) |
| `plymouth.sh.patch` | `install/login/plymouth.sh` | Skip Plymouth boot splash (not critical) |

#### System Compatibility (Required)

Patches required for Debian/Arch differences:

| Patch | Target | Issue | Solution |
|-------|--------|-------|----------|
| `uwsm-env.patch` | `config/uwsm/env` | Debian uses dash as `/bin/sh`, Arch uses bash. uwsm env-preloader fails on bash-isms (`source`, `[[`, `eval`) | Replace `source` with `.`, disable mise activation |
| `pacman.sh.patch` | `install/preflight/pacman.sh` | Arch uses pacman, Debian uses apt | Convert Trixie to Sid, configure apt |
| `packaging-all.sh.patch` | `install/packaging/all.sh` | Base package installation differs | Redirect to HyprDeb's `packages/base.sh` |
| `post-install-pacman.sh.patch` | `install/post-install/pacman.sh` | Pacman not available | Skip pacman configuration |
| `guard.sh.patch` | `install/preflight/guard.sh` | Checks `/etc/arch-release` | Check `/etc/debian_version` instead |
| `nvidia.sh.patch` | `install/config/hardware/nvidia.sh` | Package names differ, Vulkan support required | `nvidia-open-dkms` → `nvidia-open-kernel-dkms`, adds `nvidia-vulkan-icd` (critical for GPU acceleration in Ghostty/Walker/Aether) |
| `intel.sh.patch` | `install/config/hardware/intel.sh` | Package names differ | `intel-media-driver` → `intel-media-va-driver` |
| `polkit-autostart.patch` | `default/hypr/autostart.conf` | Debian packages mate-polkit | `polkit-gnome` → `mate-polkit` |
| `polkit-migration.patch` | `migrations/1752104271.sh` | Debian packages mate-polkit | `polkit-gnome` → `mate-polkit` |
| `set-wireless-regdom.sh.patch` | `install/config/hardware/set-wireless-regdom.sh` | Config path differs | `/etc/conf.d/wireless-regdom` → `/etc/default/crda` |
| `walker-elephant.sh.patch` | `install/config/walker-elephant.sh` | Pacman hooks not available | Convert to APT `DPkg::Post-Invoke` hooks |
| `presentation.sh.patch` | `install/helpers/presentation.sh` | Package manager differs | Install gum via apt |
| `first-run-mode.sh.patch` | `install/preflight/first-run-mode.sh` | Binary path differs | `/bin/rm` → `/usr/bin/rm` |
| `disable-mkinitcpio.sh.patch` | `install/preflight/disable-mkinitcpio.sh` | initramfs generator differs | Skip mkinitcpio, use update-initramfs |
| `docker.sh.patch` | `install/config/docker.sh` | DNS resolver differs | Omarchy uses systemd-resolved on 172.17.0.1; Debian uses traditional `/etc/resolv.conf`. Remove "dns" from daemon.json to let Docker auto-detect nameservers. systemd-resolved not installed by default on Debian 12+ ([release notes](https://www.debian.org/releases/bookworm/amd64/release-notes/ch-information.en.html#systemd-resolved)) |
| `network.sh.patch` | `install/config/hardware/network.sh` | User permissions for network management | Add user to `netdev` group to allow impala TUI and iwd access via D-Bus |
| `errors.sh.patch` | `install/helpers/errors.sh` | Error reporting | Point to HyprDeb GitLab issues |

### Package Differences

- **No pinta**: Not available in Debian. Install via Flatpak or use alternatives (GIMP, Krita).
- **No wiremix**: [Intent to Package filed](https://www.mail-archive.com/debian-devel@lists.debian.org/msg387756.html) but not yet in Debian repos. HyprDeb builds from [source](https://github.com/tsowell/wiremix) using Rust toolchain.
- **Docker split**: `docker.io` + `docker-cli` on Debian vs single `docker` package on Arch.
- **Polkit**: `mate-polkit` on Debian vs `polkit-gnome` on Arch.

## Paths

| Variable | Path |
|----------|------|
| `HYPRDEB_PATH` | `$HOME/.local/share/hyprdeb` |
| `OMARCHY_PATH` | `$HOME/.local/share/omarchy` |
| `HYPRDEB_INSTALL_LOG_FILE` | `/var/log/hyprdeb-install.log` |

## Development

```bash
git clone git@gitlab.wolskinet.com:hyprdeb/hyprdeb-install.git
cd hyprdeb-install
./boot.sh
```

Or run install directly after boot.sh has cloned repos:
```bash
source ~/.local/share/hyprdeb/install.sh
```

### Collecting Test Logs

```bash
./collect-logs.sh
```

Copies `/var/log/hyprdeb-install.log` to `test-logs/` with timestamp. On dev machines with git credentials: commits and pushes. On test machines: uploads to dpaste.com or ix.io.

## Notes

- **Why no root password?** Minimal Debian doesn't include sudo. Skipping root password during install automatically configures sudo.
- **Why Sid?** Hyprland only available in Debian unstable.
- **Revert to stable?** Not supported. Requires fresh install.
- **⚠️ Do not run `omarchy-update-perform`**: Omarchy's updater will overwrite HyprDeb patches and break your system. Update strategy tracked in [#6](https://gitlab.wolskinet.com/hyprdeb/hyprdeb-install/-/issues/6).
- **Systemd graphical.target difference**: On Arch Linux, `archinstall` automatically runs `systemctl set-default graphical.target` when the user selects a desktop profile during installation. This creates `/etc/systemd/system/default.target` → `graphical.target`, which tells systemd to boot into graphical mode and start display managers. On Debian minimal installs, this is never set, so HyprDeb's `sddm.sh.patch` includes this command to ensure SDDM starts on boot. Without it, the system boots to multi-user.target (text mode) and SDDM never launches.
- **HiDPI displays**: SDDM 0.21+ has HiDPI enabled by default. For additional HiDPI scaling on high-resolution displays, edit `/etc/sddm.conf.d/theme.conf` and add to the `GreeterEnvironment` line: `QT_SCREEN_SCALE_FACTORS=2,QT_FONT_DPI=192` (adjust scale factor as needed for your display).

## License

MIT License - See [LICENSE](LICENSE) file

## Attribution

HyprDeb orchestrates [Omarchy](https://github.com/basecamp/omarchy) for Debian. Installer structure inspired by Omarchy's boot process; all installer code is original. Omarchy is cloned and executed during installation under its MIT License.

## Credits

- [Omarchy](https://github.com/basecamp/omarchy) - DHH & Basecamp (MIT License)
- [Hyprland](https://hyprland.org/) - vaxerski
