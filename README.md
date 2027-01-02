# Akan OS 1.0

**Akan OS 1.0** is a clean, lightweight, privacy-hardened desktop Linux distribution built on **Linux Mint 27 "Adrien" (Cinnamon Edition, X11, Ubuntu 26.04 LTS base, Linux Kernel 7.0)**.

Designed for speed, visual clarity, and strong default security, Akan OS combines a modern centered-taskbar layout with custom GTK 4 / Libadwaita utilities, strict application sandboxing, encrypted immutable file storage, and zero proprietary fonts or telemetry.

---
## Official Website & Download

* **Official Website:** https://akan-os.pages.dev
* **Direct ISO Download (Internet Archive — 3.95 GB / 3.68 GiB):** https://archive.org/download/akan-os-1.0-amd64/akan-os-1.0-amd64.iso
* **Internet Archive Page & Torrent:** https://archive.org/details/akan-os-1.0-amd64
* **SHA-256 Checksum:** `5c04c12139b1799c4e418f6212f48de05edceee13106bd9280747006d5d794b1`

## Key Features

### 1. Modern Centered Desktop & Personalization
* **Centered Taskbar Layout:** 44px bottom panel with centered app launcher, custom Akan OS Start button, and crisp drop-shadows behind desktop icon labels for readability over any wallpaper.
* **Akan OS Personalization (`akan-personalization`):** Custom GTK 4 / Libadwaita app to switch between **Akan Modern Light/Dark** and **Fluent Light/Dark** themes, icon packs, mouse pointers, custom wallpapers (synced across desktop and lock screen), and **Daily Spotlight** wallpapers from Wikimedia Commons Picture of the Day (with automatic offline fallback to the default blue bloom wallpaper).
* **Akan Paint (`akan-paint`):** Lightweight, native GTK 4 / Libadwaita raster and multi-layer graphics editor featuring a compact icon ribbon, 16 vector shapes, custom brushes, flood fill, custom color wheel, and zero KDE/Qt bloat.

### 2. Multi-Layered Privacy & Security
* **Akan AppSafety FireJail (`akan-appsafety`):** GTK 4 / Libadwaita GUI to toggle Firejail sandboxing per native application, protecting high-risk network, media, and archive tools (`firefox`, `gimp`, `unfold`, `yt-dlp`, `wget`, `ftp`, `telnet`, `ffplay`, `ffprobe`, `ffmpegthumbnailer`) out of the box while preserving native Glycin/`bwrap` isolation for `xviewer` and `xreader`.
* **Akan SafeVault (`akan-safevault`):** Encrypted per-file AES-256 vault powered by `gocryptfs` with a dedicated vault password independent of `sudo`, kernel-level immutable sealing (`chattr -R +i`) when locked, and automatic lock/seal on screen lock or logout.
* **Safe `.exe` / `.msi` & Script Handling:** Double-clicking Windows `.exe` or `.msi` files opens them safely inside **Unfold** (Archive Manager) for inspection rather than executing them; executable text files prompt before running.
* **Strict Flatpak Isolation:** Pre-installed Flatpak apps (**ONLYOFFICE Desktop Editors**, **Shotcut**, **Flatseal**) are restricted to `~/Downloads` only by default (`xdg-desktop-portal` file picker grants single-file access safely).
* **Network & Browser Hardening:** Active UFW firewall, AppArmor, Fail2ban, weekly StevenBlack `/etc/hosts` malware/tracker blocklist updates, and Firefox Enterprise Policies enforcing **Quad9 DNS-over-HTTPS**, **Strict Tracking Protection**, and **HTTPS-Only Mode**.

### 3. Clean, Bloat-Free Pre-Installed Software
* **Productivity & Media:** ONLYOFFICE Desktop Editors, Shotcut, GIMP, Akan Paint, Celluloid, Xreader (PDF/Document Viewer), Xviewer, Xed, SimpleScreenRecorder, GNOME Sound Recorder.
* **System & Utilities:** Velocitty (Terminal), Superlight (System Monitor), Unfold (Archive Manager), Timeshift (System Snapshots), Déjà Dup (File Backups), `mat2` (Right-Click Metadata Cleaner), Flatseal, Akan AppStore (Software Manager), Akan Update Manager.
* **Open-Source Fonts Only:** Ships exclusively with SIL Open Font License (OFL) typefaces (`Inter`, `JetBrains Mono`, `Liberation 2`, `Carlito`, `Caladea`).

---

## Live Session & Installation
* **Live Session Credentials:** Username `live` / Password `live`
* **System Requirements:** 64-bit x86_64 processor, 4 GB RAM minimum (8 GB recommended), 25 GB storage.

---

## License & Legal Notices
* Custom Akan OS scripts, GTK 4 / Libadwaita applications, and configurations are licensed under the **GNU General Public License v3.0 or later (`GPL-3.0-or-later`)**. See `/usr/share/akan-os/LICENSE` for the full license text.
* Third-party software, themes, icons, and font attributions are listed in `/usr/share/akan-os/THIRD-PARTY-NOTICES.md`.
* **Disclaimer:** Akan OS is an independent community distribution built on Linux Mint and Ubuntu. It is not affiliated with, endorsed by, or sponsored by Microsoft Corporation, the Linux Mint project, or Canonical Ltd.
