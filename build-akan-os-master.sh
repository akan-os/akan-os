cat << 'CHUNK1' > build-akan-os-master.sh
#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

# ==============================================================================
# Akan OS 1.0 Master Builder Script (Linux Mint 27 "Adrien" Native Edition)
# Base: Linux Mint 27 "Adrien" (Cinnamon Edition, X11)
# License: GNU GPL v3.0-or-later
# ==============================================================================

OS_NAME="Akan OS"
OS_ID="akan-os"
OS_VERSION="1.0"
ASSET_DIR="/usr/share/akan-os"
LOGO_PATH="${ASSET_DIR}/logo.png"

if [[ $EUID -ne 0 ]]; then
  echo "❌ Please run this script with sudo: sudo bash build-akan-os-master.sh"
  exit 1
fi

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || awk -F: '$3>=1000 && $1!="nobody"{print $1; exit}' /etc/passwd)}"
TARGET_HOME="$(getent passwd "${TARGET_USER}" | cut -d: -f6)"
TARGET_UID="$(id -u "${TARGET_USER}" 2>/dev/null || echo 1000)"

ORIG_UBUNTU_CODENAME=$(grep -oP '(?<=DISTRIB_CODENAME=).*' /etc/upstream-release/lsb-release 2>/dev/null | tr -d '"' || echo "resolute")
ORIG_MINT_CODENAME=$(grep -oP '(?<=CODENAME=).*' /etc/linuxmint/info 2>/dev/null | tr -d '"' || echo "adrien")

echo "🚀 Starting ${OS_NAME} ${OS_VERSION} build for user '${TARGET_USER}'..."
mkdir -p "${ASSET_DIR}" /usr/local/bin /usr/local/sbin /opt/akan-appsafety /opt/akan-safevault

if [[ ! -f "${LOGO_PATH}" ]]; then
  if [[ -f "/media/sf_AkanShare/logo.png" ]]; then
    cp -f "/media/sf_AkanShare/logo.png" "${LOGO_PATH}"
  else
    echo "⚠️  ${LOGO_PATH} not found! Generating fallback Akan OS emblem..."
    apt-get update -qq && apt-get install -y -qq ffmpeg
    ffmpeg -y -f lavfi -i "color=c=0x0078d4:s=256x256:d=1,format=rgba" -frames:v 1 "${LOGO_PATH}" -loglevel error
  fi
fi
chmod 644 "${LOGO_PATH}"

# ------------------------------------------------------------------------------
# 1. OS Identity & Self-Healing Update-Proofing Hooks
# ------------------------------------------------------------------------------
echo "📝 [1/14] Setting OS branding and APT/Kernel update-protection..."

cat << EOF > /usr/local/sbin/akan-os-rebrand
#!/usr/bin/env bash
set -euo pipefail
OS_NAME="${OS_NAME}"
OS_ID="${OS_ID}"
OS_VERSION="${OS_VERSION}"
ORIG_UBUNTU_CODENAME="${ORIG_UBUNTU_CODENAME}"
ORIG_MINT_CODENAME="${ORIG_MINT_CODENAME}"
EOF

cat << 'EOF' >> /usr/local/sbin/akan-os-rebrand
cat << INNER > /etc/os-release
PRETTY_NAME="${OS_NAME} ${OS_VERSION}"
NAME="${OS_NAME}"
VERSION_ID="${OS_VERSION}"
VERSION="${OS_VERSION}"
ID=linuxmint
ID_LIKE="ubuntu debian"
HOME_URL="https://akanos.local"
UBUNTU_CODENAME=${ORIG_UBUNTU_CODENAME}
INNER

cat << INNER > /etc/lsb-release
DISTRIB_ID=LinuxMint
DISTRIB_RELEASE="${OS_VERSION}"
DISTRIB_CODENAME="${ORIG_MINT_CODENAME}"
DISTRIB_DESCRIPTION="${OS_NAME} ${OS_VERSION}"
INNER

if [[ -f /etc/linuxmint/info ]]; then
  sed -i "s/^DESCRIPTION=.*/DESCRIPTION=\"${OS_NAME} ${OS_VERSION}\"/" /etc/linuxmint/info
  sed -i "s/^GRUB_TITLE=.*/GRUB_TITLE=\"${OS_NAME} ${OS_VERSION}\"/" /etc/linuxmint/info
fi

printf '%s %s \\n \\l\n' "${OS_NAME}" "${OS_VERSION}" > /etc/issue
echo "${OS_NAME} ${OS_VERSION}" > /etc/issue.net

glib-compile-schemas /usr/share/glib-2.0/schemas/ 2>/dev/null || true
dconf update 2>/dev/null || true

if [[ -f "/usr/share/plymouth/themes/${OS_ID}/${OS_ID}.plymouth" ]]; then
  update-alternatives --set default.plymouth "/usr/share/plymouth/themes/${OS_ID}/${OS_ID}.plymouth" 2>/dev/null || true
fi

if [[ -f /etc/firejail/firecfg.config ]]; then
  sed -i -E 's/^(wine|wineserver)$/#\1/' /etc/firejail/firecfg.config
  grep -qxF "kolourpaint" /etc/firejail/firecfg.config || echo "kolourpaint" >> /etc/firejail/firecfg.config
  grep -qxF "unfold" /etc/firejail/firecfg.config || echo "unfold" >> /etc/firejail/firecfg.config
fi
EOF
chmod 0755 /usr/local/sbin/akan-os-rebrand
/usr/local/sbin/akan-os-rebrand

cat << 'EOF' > /etc/apt/apt.conf.d/99-akan-os-branding
DPkg::Post-Invoke { "/usr/local/sbin/akan-os-rebrand || true"; };
EOF

mkdir -p /etc/kernel/postinst.d
cat << 'EOF' > /etc/kernel/postinst.d/zz-akan-os-boot
#!/usr/bin/env bash
/usr/local/sbin/akan-os-rebrand >/dev/null 2>&1 || true
if grep -q "^GRUB_DISTRIBUTOR=" /etc/default/grub; then
  sed -i 's/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR="Akan OS"/' /etc/default/grub
fi
EOF
chmod 0755 /etc/kernel/postinst.d/zz-akan-os-boot

# ------------------------------------------------------------------------------
# 2. Debloat Redundant Apps & Install Core Utilities + Open-Source OFL Fonts
# ------------------------------------------------------------------------------
echo "📦 [2/14] Debloating and installing core apps, OFL fonts & security tools..."
export DEBIAN_FRONTEND=noninteractive

apt-mark manual mint-meta-cinnamon mint-meta-core 2>/dev/null || true

dpkg-query -W -f='${Package}\n' 2>/dev/null | \
  grep -E '^(hexchat|hexchat-common|thunderbird|thunderbird-locale-.*|rhythmbox|rhythmbox-data|hypnotix|warpinator|thingy|drawing|pix|pix-data|sticky|bulky|mintwelcome|mintchat|mintbackup|gnome-clocks|clockenstein(-.*)?|celluloid|xepub|brltty|xbrlapi|onboard|onboard-common|orca|speech-dispatcher.*|transmission-gtk|transmission-common|libreoffice-.*|ttf-mscorefonts-installer|mint-meta-codecs|unrar|.*-dbg)$' | \
  xargs -r apt-get purge -y
apt-get autoremove -y

apt-get update && apt-get upgrade -y
apt-get install -y \
  git curl wget unzip ffmpeg fontconfig dconf-cli \
  gtk2-engines-murrine sassc \
  python3-gi python3-gi-cairo python3-cairo gir1.2-gtk-3.0 gir1.2-gtk-4.0 gir1.2-adw-1 python3-requests \
  xed xviewer xreader kolourpaint gimp vlc \
  gnome-calculator gnome-screenshot gnome-sound-recorder simplescreenrecorder \
  p7zip-full unrar-free zenity mat2 \
  timeshift deja-dup mintinstall flatpak \
  xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-xapp \
  plymouth plymouth-themes \
  ufw apparmor apparmor-utils fail2ban firejail gocryptfs e2fsprogs \
  fonts-inter fonts-jetbrains-mono fonts-liberation2 fonts-crosextra-carlito fonts-crosextra-caladea

apt-get install -y firejail-profiles 2>/dev/null || true
apt-get install -y bibata-cursor-theme 2>/dev/null || true
fc-cache -fv >/dev/null

cat << 'EOF' > /usr/share/applications/akan-update-manager.desktop
[Desktop Entry]
Name=Akan Update Manager
Comment=Check and install Akan OS system and app updates
Exec=mintupdate
Icon=system-software-update
Terminal=false
Type=Application
Categories=System;Settings;
EOF
CHUNK1

cat << 'CHUNK2' >> build-akan-os-master.sh
# ------------------------------------------------------------------------------
# 3. Install Win11 & Fluent GTK/Icon Themes + Desktop Icon Text Drop-Shadows
# ------------------------------------------------------------------------------
echo "🎨 [3/14] Installing Win11 & Fluent themes, icons, cursors & text shadows..."
TMP_THEME_DIR=$(mktemp -d)
cd "${TMP_THEME_DIR}"

GH_HOST="https://""github.com"

git clone --depth 1 "${GH_HOST}/yeyushengfan258/Win11-gtk-theme.git"
./Win11-gtk-theme/install.sh -d /usr/share/themes -t default -c light dark --tweaks round

git clone --depth 1 "${GH_HOST}/yeyushengfan258/Win11-icon-theme.git"
./Win11-icon-theme/install.sh -d /usr/share/icons -t default

git clone --depth 1 "${GH_HOST}/vinceliuice/Fluent-gtk-theme.git"
./Fluent-gtk-theme/install.sh -d /usr/share/themes -t default -c light dark --tweaks round

git clone --depth 1 "${GH_HOST}/vinceliuice/Fluent-icon-theme.git"
./Fluent-icon-theme/install.sh -d /usr/share/icons
[[ -d ./Fluent-icon-theme/cursors/dist ]] && cp -rf ./Fluent-icon-theme/cursors/dist /usr/share/icons/Fluent-cursors
[[ -d ./Fluent-icon-theme/cursors/dist-dark ]] && cp -rf ./Fluent-icon-theme/cursors/dist-dark /usr/share/icons/Fluent-dark-cursors

cd /
rm -rf "${TMP_THEME_DIR}"

SHADOW_CSS='
/* Akan OS: Crisp dark drop-shadow behind desktop icon text for all wallpapers */
.nemo-desktop.nemo-canvas-item,
.nemo-desktop .nemo-canvas-item,
NemoDesktopWindow .view,
.nemo-window .nemo-desktop.view {
    color: #ffffff;
    text-shadow: 0px 1px 2px rgba(0, 0, 0, 0.95), 0px 0px 4px rgba(0, 0, 0, 0.85), 1px 1px 1px rgba(0, 0, 0, 0.9);
}
'
for theme_css in /usr/share/themes/Win11*/gtk-3.0/gtk.css /usr/share/themes/Fluent*/gtk-3.0/gtk.css; do
  if [[ -f "$theme_css" ]] && ! grep -q "nemo-desktop" "$theme_css"; then
    printf "\n%s\n" "$SHADOW_CSS" >> "$theme_css"
  fi
done

mkdir -p /etc/skel/.config/gtk-3.0 "${TARGET_HOME}/.config/gtk-3.0"
printf "%s\n" "$SHADOW_CSS" > /etc/skel/.config/gtk-3.0/gtk.css
cp -f /etc/skel/.config/gtk-3.0/gtk.css "${TARGET_HOME}/.config/gtk-3.0/gtk.css"

# ------------------------------------------------------------------------------
# 4. Install Flatpak Apps (ONLYOFFICE, Shotcut, Flatseal) & Downloads-Only Rule
# ------------------------------------------------------------------------------
echo "📦 [4/14] Installing Flatpak apps & enforcing ~/Downloads-only isolation..."
FLATHUB_REPO="https://""flathub.org"
flatpak remote-add --if-not-exists flathub "${FLATHUB_REPO}/repo/flathub.flatpakrepo"
flatpak install -y --noninteractive flathub \
  org.onlyoffice.desktopeditors \
  org.shotcut.Shotcut \
  com.github.tchx84.Flatseal

flatpak override \
  --nofilesystem=host \
  --nofilesystem=home \
  --nofilesystem=xdg-desktop \
  --nofilesystem=xdg-documents \
  --nofilesystem=xdg-music \
  --nofilesystem=xdg-pictures \
  --nofilesystem=xdg-videos \
  --nofilesystem=xdg-public-share \
  --nofilesystem=xdg-templates \
  --filesystem=xdg-download

# ------------------------------------------------------------------------------
# 5. Safe Double-Click .exe/.msi Archive Inspector
# ------------------------------------------------------------------------------
echo "🛡️  [5/14] Configuring safe .exe/.msi archive inspector..."
cat << 'EOF' > /usr/local/bin/akan-exe-handler
#!/usr/bin/env bash
RAW_FILE="${1:-}"
[[ -z "$RAW_FILE" ]] && exit 1

FILE="$(python3 -c 'import urllib.parse, sys; p = urllib.parse.urlparse(sys.argv[1]); print(urllib.parse.unquote(p.path if p.scheme == "file" else sys.argv[1]))' "$RAW_FILE")"
[[ ! -f "$FILE" ]] && exit 1

ARCHIVE_BIN="$(command -v unfold || command -v file-roller || true)"
[[ -n "$ARCHIVE_BIN" ]] && exec "$ARCHIVE_BIN" "$FILE"
EOF
chmod +x /usr/local/bin/akan-exe-handler

cat << 'EOF' > /usr/share/applications/akan-exe-handler.desktop
[Desktop Entry]
Name=Windows Archive Inspector (Akan OS)
Comment=Inspect or extract Windows .exe and .msi files safely
Exec=/usr/local/bin/akan-exe-handler %f
Icon=application-x-archive
Terminal=false
Type=Application
MimeType=application/x-ms-dos-executable;application/x-msi;application/x-msdownload;
NoDisplay=true
EOF

update-desktop-database /usr/share/applications || true
mkdir -p /etc/skel/.config "${TARGET_HOME}/.config"
cat << 'EOF' > /etc/skel/.config/mimeapps.list
[Default Applications]
application/x-ms-dos-executable=akan-exe-handler.desktop
application/x-msi=akan-exe-handler.desktop
application/x-msdownload=akan-exe-handler.desktop
EOF
cp -f /etc/skel/.config/mimeapps.list "${TARGET_HOME}/.config/mimeapps.list"
chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/.config"

# ------------------------------------------------------------------------------
# 6. Install Akan AppSafety FireJail (17-App Profile & Helper)
# ------------------------------------------------------------------------------
echo "🔒 [6/14] Installing Akan AppSafety FireJail..."
if [[ -f /etc/firejail/firecfg.config ]]; then
  sed -i -E 's/^(wine|wineserver)$/#\1/' /etc/firejail/firecfg.config
  grep -qxF "kolourpaint" /etc/firejail/firecfg.config || echo "kolourpaint" >> /etc/firejail/firecfg.config
  grep -qxF "unfold" /etc/firejail/firecfg.config || echo "unfold" >> /etc/firejail/firecfg.config
fi

firecfg --clean >/dev/null 2>&1 || true
RECOMMENDED_SANDBOX_APPS=(
  firefox yt-dlp wget ftp telnet
  gimp xviewer kolourpaint
  vlc cvlc ffplay ffprobe ffmpegthumbnailer
  xreader xreader-previewer xreader-thumbnailer unfold
)
for app in "${RECOMMENDED_SANDBOX_APPS[@]}"; do
  if command -v "$app" >/dev/null 2>&1; then
    ln -sf /usr/bin/firejail "/usr/local/bin/${app}"
  fi
done

cat << 'EOF' > /usr/local/sbin/akan-appsafety-helper
#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-}"
APP_NAME="${2:-}"
FIREJAIL_BIN="/usr/bin/firejail"
LOCAL_BIN="/usr/local/bin"

validate_app() {
  if [[ ! "$APP_NAME" =~ ^[a-zA-Z0-9._-]+$ ]]; then
    echo "Invalid application name." >&2
    exit 1
  fi
  if [[ "$APP_NAME" == "wine" || "$APP_NAME" == "wineserver" || "$APP_NAME" == "xdg-open" || "$APP_NAME" == "yelp" ]]; then
    echo "Application is protected from modification." >&2
    exit 1
  fi
  if ! grep -qxF "$APP_NAME" /etc/firejail/firecfg.config 2>/dev/null; then
    echo "Application not in Firejail supported list." >&2
    exit 1
  fi
}

case "$ACTION" in
  enable)
    validate_app
    ln -sf "$FIREJAIL_BIN" "${LOCAL_BIN}/${APP_NAME}"
    ;;
  disable)
    validate_app
    [[ -L "${LOCAL_BIN}/${APP_NAME}" ]] && rm -f "${LOCAL_BIN}/${APP_NAME}"
    ;;
  enable-all)
    for app in firefox yt-dlp wget ftp telnet gimp xviewer kolourpaint vlc cvlc ffplay ffprobe ffmpegthumbnailer xreader xreader-previewer xreader-thumbnailer unfold; do
      command -v "$app" >/dev/null 2>&1 && ln -sf "$FIREJAIL_BIN" "${LOCAL_BIN}/${app}"
    done
    ;;
  disable-all)
    firecfg --clean
    ;;
  *)
    echo "Usage: $0 {enable|disable|enable-all|disable-all} [app_name]" >&2
    exit 1
    ;;
esac
EOF
chmod 0755 /usr/local/sbin/akan-appsafety-helper

mkdir -p /usr/share/polkit-1/actions
cat << 'EOF' > /usr/share/polkit-1/actions/org.akanos.appsafety.policy
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE policyconfig PUBLIC
 "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
 "http://freedesktop.org">
<policyconfig>
  <vendor>Akan OS</vendor>
  <vendor_url>https://akanos.local</vendor_url>
  <action id="org.akanos.appsafety.manage">
    <description>Manage Firejail application sandboxes</description>
    <message>Authentication is required to modify Akan AppSafety FireJail sandbox settings</message>
    <defaults>
      <allow_any>auth_admin</allow_any>
      <allow_inactive>auth_admin</allow_inactive>
      <allow_active>auth_admin_keep</allow_active>
    </defaults>
    <annotate key="org.freedesktop.policykit.exec.path">/usr/local/sbin/akan-appsafety-helper</annotate>
    <annotate key="org.freedesktop.policykit.exec.allow_gui">true</annotate>
  </action>
</policyconfig>
EOF
systemctl restart polkit 2>/dev/null || true
CHUNK2

cat << 'CHUNK3' >> build-akan-os-master.sh
cat << 'EOF' > /opt/akan-appsafety/appsafety.py
#!/usr/bin/env python3
import os
import re
import shutil
import subprocess
import threading
import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Gtk, Adw, GLib

FIRECFG_LIST = "/etc/firejail/firecfg.config"
LOCAL_BIN = "/usr/local/bin"
FIREJAIL_BIN = "/usr/bin/firejail"
HELPER_BIN = "/usr/local/sbin/akan-appsafety-helper"
SAFE_NAME_RE = re.compile(r"^[a-zA-Z0-9._-]+$")
EXCLUDED_APPS = {"wine", "wineserver", "xdg-open", "yelp"}

class AppSafetyWindow(Adw.ApplicationWindow):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.set_title("Akan AppSafety FireJail")
        self.set_default_size(680, 560)
        self.switches = dict()
        self.rows = list()
        self.filter_sandboxed_only = False

        main_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.set_content(main_box)

        header = Adw.HeaderBar()
        self.btn_all_on = Gtk.Button(label="Sandbox Recommended")
        self.btn_all_on.add_css_class("suggested-action")
        self.btn_all_on.connect("clicked", lambda _: self.bulk_toggle(True))

        self.btn_all_off = Gtk.Button(label="Disable All")
        self.btn_all_off.connect("clicked", lambda _: self.bulk_toggle(False))

        header.pack_start(self.btn_all_on)
        header.pack_end(self.btn_all_off)
        main_box.append(header)

        filter_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        filter_box.set_margin_start(16)
        filter_box.set_margin_end(16)
        filter_box.set_margin_top(6)

        self.search_entry = Gtk.SearchEntry()
        self.search_entry.set_placeholder_text("Search installed apps...")
        self.search_entry.set_hexpand(True)
        self.search_entry.connect("search-changed", lambda _: self.apply_filters())
        filter_box.append(self.search_entry)

        self.filter_btn = Gtk.ToggleButton(label="Sandboxed Only")
        self.filter_btn.connect("toggled", self.on_filter_toggled)
        filter_box.append(self.filter_btn)

        main_box.append(filter_box)

        self.status_label = Gtk.Label()
        self.status_label.add_css_class("dim-label")
        main_box.append(self.status_label)

        scrolled = Gtk.ScrolledWindow()
        scrolled.set_vexpand(True)
        main_box.append(scrolled)

        self.list_box = Gtk.ListBox()
        self.list_box.set_selection_mode(Gtk.SelectionMode.NONE)
        self.list_box.set_margin_start(16)
        self.list_box.set_margin_end(16)
        self.list_box.set_margin_bottom(16)
        self.list_box.add_css_class("boxed-list")
        scrolled.set_child(self.list_box)

        self.load_apps()
        self.update_summary_status()

    def get_supported_installed_apps(self):
        apps = list()
        if not os.path.exists(FIRECFG_LIST):
            return apps
        with open(FIRECFG_LIST, "r", encoding="utf-8") as f:
            for line in f:
                app = line.partition("#")[0].strip()
                if not app or app in EXCLUDED_APPS or not SAFE_NAME_RE.match(app):
                    continue
                if shutil.which(app, path="/usr/bin:/usr/games:/bin"):
                    apps.append(app)
        return sorted(set(apps))

    def is_sandboxed(self, app):
        link_path = os.path.join(LOCAL_BIN, app)
        try:
            return os.path.islink(link_path) and os.path.realpath(link_path) == FIREJAIL_BIN
        except OSError:
            return False

    def format_subtitle(self, app, active):
        if not active:
            return "Unconfined (running normally)"
        tag = "Dedicated profile" if os.path.exists(f"/etc/firejail/{app}.profile") else "Generic sandbox"
        return f"Protected in Firejail sandbox ({tag})"

    def update_summary_status(self, prefix=None):
        total = len(self.switches)
        active_count = sum(1 for app in self.switches if self.is_sandboxed(app))
        summary = f"{active_count} of {total} installed apps protected in Firejail"
        self.status_label.set_text(f"{prefix} — {summary}" if prefix else summary)

    def load_apps(self):
        for app in self.get_supported_installed_apps():
            row = Adw.ActionRow()
            row.set_title(app)
            active = self.is_sandboxed(app)
            row.set_subtitle(self.format_subtitle(app, active))

            sw = Gtk.Switch()
            sw.set_active(active)
            sw.set_state(active)
            sw.set_valign(Gtk.Align.CENTER)
            sw.connect("state-set", self.on_switch_toggled, app, row)

            row.add_suffix(sw)
            self.list_box.append(row)
            self.switches[app] = (sw, row)
            self.rows.append((app, app.lower(), row))

    def on_filter_toggled(self, btn):
        self.filter_sandboxed_only = btn.get_active()
        self.apply_filters()

    def apply_filters(self):
        query = self.search_entry.get_text().strip().lower()
        for app, name_lower, row in self.rows:
            matches_query = query in name_lower
            matches_sandbox = (not self.filter_sandboxed_only) or self.is_sandboxed(app)
            row.set_visible(matches_query and matches_sandbox)

    def set_controls_sensitive(self, sensitive):
        self.btn_all_on.set_sensitive(sensitive)
        self.btn_all_off.set_sensitive(sensitive)
        self.filter_btn.set_sensitive(sensitive)
        for sw, _ in self.switches.values():
            sw.set_sensitive(sensitive)

    def on_switch_toggled(self, switch, state, app, row):
        self.set_controls_sensitive(False)
        self.status_label.set_text(f"Updating sandbox for {app}...")
        threading.Thread(target=self._run_single_toggle, args=(switch, state, app, row), daemon=True).start()
        return True

    def _run_single_toggle(self, switch, state, app, row):
        action = "enable" if state else "disable"
        res = subprocess.run(["pkexec", HELPER_BIN, action, app], capture_output=True, text=True)
        GLib.idle_add(self._finish_single_toggle, switch, state, app, row, res.returncode == 0)

    def _finish_single_toggle(self, switch, state, app, row, success):
        if success:
            switch.set_state(state)
            row.set_subtitle(self.format_subtitle(app, state))
            label = "Enabled" if state else "Disabled"
            self.update_summary_status(f"{label} sandbox for {app}")
        else:
            switch.handler_block_by_func(self.on_switch_toggled)
            switch.set_active(not state)
            switch.handler_unblock_by_func(self.on_switch_toggled)
            self.update_summary_status(f"Action cancelled or failed for {app}")
        self.apply_filters()
        self.set_controls_sensitive(True)

    def bulk_toggle(self, enable):
        self.set_controls_sensitive(False)
        self.status_label.set_text("Updating all app sandboxes...")
        threading.Thread(target=self._run_bulk_toggle, args=(enable,), daemon=True).start()

    def _run_bulk_toggle(self, enable):
        action = "enable-all" if enable else "disable-all"
        res = subprocess.run(["pkexec", HELPER_BIN, action], capture_output=True, text=True)
        GLib.idle_add(self._finish_bulk_toggle, enable, res.returncode == 0)

    def _finish_bulk_toggle(self, enable, success):
        if success:
            for app, (sw, row) in self.switches.items():
                actual = self.is_sandboxed(app)
                sw.handler_block_by_func(self.on_switch_toggled)
                sw.set_active(actual)
                sw.set_state(actual)
                sw.handler_unblock_by_func(self.on_switch_toggled)
                row.set_subtitle(self.format_subtitle(app, actual))
            self.update_summary_status("Sandboxed recommended apps" if enable else "Disabled all sandboxes")
        else:
            self.update_summary_status("Bulk toggle cancelled or failed")
        self.apply_filters()
        self.set_controls_sensitive(True)

class AppSafetyApp(Adw.Application):
    def __init__(self):
        super().__init__(application_id="org.akanos.AppSafety")

    def do_activate(self):
        win = AppSafetyWindow(application=self)
        win.present()

if __name__ == "__main__":
    app = AppSafetyApp()
    app.run(None)
EOF
chmod +x /opt/akan-appsafety/appsafety.py

cat << 'EOF' > /usr/share/applications/akan-appsafety.desktop
[Desktop Entry]
Name=Akan AppSafety FireJail
Comment=Turn Firejail app sandboxing on or off for installed applications
Exec=/opt/akan-appsafety/appsafety.py
Icon=security-high
Terminal=false
Type=Application
Categories=System;Security;Settings;
EOF

# ------------------------------------------------------------------------------
# 7. Install Akan SafeVault (Encrypted & Immutable File Vault + Auto-Lock)
# ------------------------------------------------------------------------------
echo "🔐 [7/14] Installing Akan SafeVault..."

python3 - << 'PYEOF'
import cairo, math

w, h = 256, 256
surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
ctx = cairo.Context(surface)

def rounded_rect(x, y, rw, rh, r):
    ctx.new_sub_path()
    ctx.arc(x + rw - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + rw - r, y + rh - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + rh - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()

ctx.set_line_width(22)
ctx.set_line_cap(cairo.LINE_CAP_ROUND)
shackle_grad = cairo.LinearGradient(80, 28, 176, 118)
shackle_grad.add_color_stop_rgb(0.0, 0.72, 0.75, 0.79)
shackle_grad.add_color_stop_rgb(1.0, 0.48, 0.51, 0.56)
ctx.set_source(shackle_grad)

ctx.new_path()
ctx.move_to(84, 116)
ctx.line_to(84, 76)
ctx.arc(128, 76, 44, math.pi, 0)
ctx.line_to(172, 116)
ctx.stroke()

rounded_rect(48, 110, 160, 122, 24)
ctx.set_source_rgba(0.0, 0.0, 0.0, 0.18)
ctx.fill()

rounded_rect(48, 106, 160, 120, 24)
body_grad = cairo.LinearGradient(48, 106, 208, 226)
body_grad.add_color_stop_rgb(0.0, 0.56, 0.60, 0.65)
body_grad.add_color_stop_rgb(0.5, 0.44, 0.48, 0.53)
body_grad.add_color_stop_rgb(1.0, 0.33, 0.36, 0.41)
ctx.set_source(body_grad)
ctx.fill()

rounded_rect(49, 107, 158, 118, 23)
ctx.set_line_width(2)
ctx.set_source_rgba(1.0, 1.0, 1.0, 0.25)
ctx.stroke()

ctx.set_source_rgb(0.18, 0.20, 0.23)
ctx.arc(128, 154, 13, 0, 2 * math.pi)
ctx.fill()

rounded_rect(121, 158, 14, 28, 5)
ctx.fill()

surface.write_to_png("/usr/share/akan-os/safevault-icon.png")
PYEOF
chmod 644 /usr/share/akan-os/safevault-icon.png

cat << 'EOF' > /usr/local/sbin/akan-safevault-seal
#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-}"
TARGET_UID="${PKEXEC_UID:-}"
[[ -z "$TARGET_UID" ]] && exit 1

USER_HOME="$(getent passwd "$TARGET_UID" | cut -d: -f6)"
[[ -z "$USER_HOME" || ! -d "$USER_HOME" ]] && exit 1

VAULT_CIPHER="${USER_HOME}/.local/share/akan-safevault/cipher"
mkdir -p "$VAULT_CIPHER"

case "$ACTION" in
  lock)
    chmod -R a-w "$VAULT_CIPHER" 2>/dev/null || true
    chattr -R +i "$VAULT_CIPHER" 2>/dev/null || true
    ;;
  unlock)
    chattr -R -i "$VAULT_CIPHER" 2>/dev/null || true
    chown -R "${TARGET_UID}:${TARGET_UID}" "${USER_HOME}/.local/share/akan-safevault"
    chmod -R u+rwX "$VAULT_CIPHER" 2>/dev/null || true
    ;;
  *)
    echo "Usage: $0 {lock|unlock}" >&2
    exit 1
    ;;
esac
EOF
chmod 0755 /usr/local/sbin/akan-safevault-seal

mkdir -p /usr/share/polkit-1/actions
cat << 'EOF' > /usr/share/polkit-1/actions/org.akanos.safevault.policy
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE policyconfig PUBLIC
 "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
 "http://freedesktop.org">
<policyconfig>
  <vendor>Akan OS</vendor>
  <vendor_url>https://akanos.local</vendor_url>
  <action id="org.akanos.safevault.seal">
    <description>Seal or unseal Akan SafeVault immutable storage</description>
    <message>Manage Akan SafeVault immutable protection</message>
    <defaults>
      <allow_any>no</allow_any>
      <allow_inactive>no</allow_inactive>
      <allow_active>yes</allow_active>
    </defaults>
    <annotate key="org.freedesktop.policykit.exec.path">/usr/local/sbin/akan-safevault-seal</annotate>
  </action>
</policyconfig>
EOF
systemctl restart polkit 2>/dev/null || true
CHUNK3

cat << 'CHUNK4' >> build-akan-os-master.sh
cat << 'EOF' > /opt/akan-safevault/safevault.py
#!/usr/bin/env python3
import os
import shutil
import subprocess
from pathlib import Path
import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Gtk, Adw

VAULT_BASE = Path.home() / ".local" / "share" / "akan-safevault"
CIPHER_DIR = VAULT_BASE / "cipher"
MOUNT_DIR = Path.home() / "Akan SafeVault"
SEAL_HELPER = "/usr/local/sbin/akan-safevault-seal"
ICON_PATH = "/usr/share/akan-os/safevault-icon.png"

class SafeVaultWindow(Adw.ApplicationWindow):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.set_title("Akan SafeVault")
        self.set_default_size(760, 620)
        self.maximize()

        VAULT_BASE.mkdir(parents=True, exist_ok=True)
        CIPHER_DIR.mkdir(parents=True, exist_ok=True)
        MOUNT_DIR.mkdir(parents=True, exist_ok=True)

        main_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.set_content(main_box)

        header = Adw.HeaderBar()
        main_box.append(header)

        scrolled = Gtk.ScrolledWindow()
        scrolled.set_vexpand(True)
        main_box.append(scrolled)

        clamp = Adw.Clamp()
        clamp.set_maximum_size(560)
        scrolled.set_child(clamp)

        content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        content.set_valign(Gtk.Align.CENTER)
        content.set_margin_start(24)
        content.set_margin_end(24)
        content.set_margin_top(24)
        content.set_margin_bottom(24)
        clamp.set_child(content)

        if os.path.exists(ICON_PATH):
            lock_img = Gtk.Image.new_from_file(ICON_PATH)
        else:
            lock_img = Gtk.Image.new_from_icon_name("system-lock-screen")
        lock_img.set_pixel_size(96)
        lock_img.set_halign(Gtk.Align.CENTER)
        content.append(lock_img)

        self.title_label = Gtk.Label()
        self.title_label.add_css_class("title-1")
        self.title_label.set_wrap(True)
        self.title_label.set_justify(Gtk.Justification.CENTER)
        content.append(self.title_label)

        self.desc_label = Gtk.Label()
        self.desc_label.add_css_class("dim-label")
        self.desc_label.set_wrap(True)
        self.desc_label.set_justify(Gtk.Justification.CENTER)
        content.append(self.desc_label)

        self.pass_entry = Gtk.PasswordEntry()
        self.pass_entry.set_show_peek_icon(True)
        self.pass_entry.set_property("placeholder-text", "Enter Akan SafeVault Password...")
        content.append(self.pass_entry)

        self.confirm_entry = Gtk.PasswordEntry()
        self.confirm_entry.set_show_peek_icon(True)
        self.confirm_entry.set_property("placeholder-text", "Confirm New SafeVault Password...")
        content.append(self.confirm_entry)

        btn_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        btn_box.set_halign(Gtk.Align.CENTER)
        content.append(btn_box)

        self.btn_primary = Gtk.Button()
        self.btn_primary.add_css_class("suggested-action")
        self.btn_primary.add_css_class("pill")
        self.btn_primary.connect("clicked", self.on_primary_clicked)
        btn_box.append(self.btn_primary)

        self.btn_open_folder = Gtk.Button(label="Open Folder")
        self.btn_open_folder.add_css_class("pill")
        self.btn_open_folder.connect("clicked", lambda _: subprocess.Popen(["xdg-open", str(MOUNT_DIR)]))
        btn_box.append(self.btn_open_folder)

        self.feedback = Gtk.Label()
        self.feedback.set_wrap(True)
        self.feedback.set_justify(Gtk.Justification.CENTER)
        self.feedback.add_css_class("dim-label")
        content.append(self.feedback)

        self.refresh_ui()

    def is_initialized(self):
        return (CIPHER_DIR / "gocryptfs.conf").exists()

    def is_mounted(self):
        return subprocess.run(["mountpoint", "-q", str(MOUNT_DIR)]).returncode == 0

    def unmount_vault(self):
        unmount_bin = shutil.which("fusermount3") or shutil.which("fusermount")
        if unmount_bin:
            return subprocess.run([unmount_bin, "-u", str(MOUNT_DIR)], capture_output=True, text=True)
        return subprocess.run(["umount", str(MOUNT_DIR)], capture_output=True, text=True)

    def refresh_ui(self):
        self.pass_entry.set_text("")
        self.confirm_entry.set_text("")
        if not self.is_initialized():
            self.title_label.set_text("Create Your SafeVault")
            self.desc_label.set_text(
                "Set a dedicated vault password (separate from your login password).\n"
                "Warning: Lost passwords cannot be recovered."
            )
            self.pass_entry.set_visible(True)
            self.confirm_entry.set_visible(True)
            self.btn_primary.set_label("Create & Open Vault")
            self.btn_open_folder.set_visible(False)
        elif self.is_mounted():
            self.title_label.set_text("SafeVault is Unlocked")
            self.desc_label.set_text("Place important files inside ~/Akan SafeVault, then click Lock & Seal when done.")
            self.pass_entry.set_visible(False)
            self.confirm_entry.set_visible(False)
            self.btn_primary.set_label("Lock & Seal Vault")
            self.btn_open_folder.set_visible(True)
        else:
            self.title_label.set_text("SafeVault is Sealed & Locked")
            self.desc_label.set_text("Encrypted with AES-256 and protected against deletion.")
            self.pass_entry.set_visible(True)
            self.confirm_entry.set_visible(False)
            self.btn_primary.set_label("Unlock SafeVault")
            self.btn_open_folder.set_visible(False)

    def on_primary_clicked(self, _):
        if not self.is_initialized():
            pw1 = self.pass_entry.get_text()
            pw2 = self.confirm_entry.get_text()
            if len(pw1) < 6:
                self.feedback.set_text("Please use at least 6 characters for your vault password.")
                return
            if pw1 != pw2:
                self.feedback.set_text("Passwords do not match.")
                return
            subprocess.run(["pkexec", SEAL_HELPER, "unlock"], check=False)
            res = subprocess.run(
                ["gocryptfs", "-init", "-q", "-passfile", "/dev/stdin", str(CIPHER_DIR)],
                input=pw1, text=True, capture_output=True
            )
            if res.returncode != 0:
                self.feedback.set_text("Failed to initialize vault.")
                return
            self.mount_vault(pw1)
        elif self.is_mounted():
            umount_res = self.unmount_vault()
            if umount_res.returncode != 0 or self.is_mounted():
                self.feedback.set_text("Close all open files or folders inside ~/Akan SafeVault before locking.")
                return
            subprocess.run(["pkexec", SEAL_HELPER, "lock"], check=False)
            self.feedback.set_text("SafeVault locked and sealed.")
            self.refresh_ui()
        else:
            pw = self.pass_entry.get_text()
            if not pw:
                self.feedback.set_text("Enter your SafeVault password.")
                return
            self.mount_vault(pw)

    def mount_vault(self, password):
        subprocess.run(["pkexec", SEAL_HELPER, "unlock"], check=False)
        res = subprocess.run(
            ["gocryptfs", "-q", "-passfile", "/dev/stdin", str(CIPHER_DIR), str(MOUNT_DIR)],
            input=password, text=True, capture_output=True
        )
        if res.returncode == 0:
            self.feedback.set_text("Vault unlocked.")
            self.refresh_ui()
            subprocess.Popen(["xdg-open", str(MOUNT_DIR)])
        else:
            subprocess.run(["pkexec", SEAL_HELPER, "lock"], check=False)
            self.feedback.set_text("Incorrect SafeVault password.")

class SafeVaultApp(Adw.Application):
    def __init__(self):
        super().__init__(application_id="org.akanos.SafeVault")

    def do_activate(self):
        win = SafeVaultWindow(application=self)
        win.present()

if __name__ == "__main__":
    app = SafeVaultApp()
    app.run(None)
EOF
chmod +x /opt/akan-safevault/safevault.py

cat << 'EOF' > /usr/share/applications/akan-safevault.desktop
[Desktop Entry]
Name=Akan SafeVault
Comment=Password-protected encrypted vault for sensitive files
Exec=/opt/akan-safevault/safevault.py
Icon=/usr/share/akan-os/safevault-icon.png
Terminal=false
Type=Application
Categories=System;Security;Utility;
EOF

cat << 'EOF' > /usr/local/bin/akan-safevault-autolock
#!/usr/bin/env bash
set -euo pipefail

MOUNT_DIR="${HOME}/Akan SafeVault"
SEAL_HELPER="/usr/local/sbin/akan-safevault-seal"

lock_vault() {
  if mountpoint -q "$MOUNT_DIR" 2>/dev/null; then
    UNMOUNT_BIN="$(command -v fusermount3 || command -v fusermount || true)"
    if [[ -n "$UNMOUNT_BIN" ]]; then
      "$UNMOUNT_BIN" -u "$MOUNT_DIR" 2>/dev/null || "$UNMOUNT_BIN" -uz "$MOUNT_DIR" 2>/dev/null || true
    fi
  fi
  if ! mountpoint -q "$MOUNT_DIR" 2>/dev/null && [[ -d "${HOME}/.local/share/akan-safevault/cipher" ]]; then
    pkexec "$SEAL_HELPER" lock 2>/dev/null || true
  fi
}

if [[ "${1:-}" == "--lock-now" ]]; then
  lock_vault
  exit 0
fi

trap lock_vault EXIT INT TERM

dbus-monitor --session "type='signal',interface='org.cinnamon.ScreenSaver',member='ActiveChanged'" 2>/dev/null | \
while read -r line; do
  if [[ "$line" == *"boolean true"* ]]; then
    lock_vault
  fi
done
EOF
chmod +x /usr/local/bin/akan-safevault-autolock

mkdir -p /etc/systemd/user
cat << 'EOF' > /etc/systemd/user/akan-safevault-autolock.service
[Unit]
Description=Akan SafeVault Auto-Lock on Screen Lock & Logout
PartOf=graphical-session.target
After=graphical-session.target

[Service]
Type=simple
ExecStart=/usr/local/bin/akan-safevault-autolock
ExecStop=/usr/local/bin/akan-safevault-autolock --lock-now
Restart=on-failure
RestartSec=3

[Install]
WantedBy=graphical-session.target
EOF
systemctl --global enable akan-safevault-autolock.service || true

# ------------------------------------------------------------------------------
# 8. Wikimedia Commons Daily Spotlight Engine & Akan Personalization App
# ------------------------------------------------------------------------------
echo "🖼️  [8/14] Building Wikimedia Daily Spotlight & Akan Personalization App..."

cat << 'EOF' > /usr/local/bin/akan-bing-spotlight
#!/usr/bin/env python3
import os, requests, subprocess
from datetime import datetime, timezone
from pathlib import Path

os.environ.setdefault("DBUS_SESSION_BUS_ADDRESS", f"unix:path=/run/user/{os.getuid()}/bus")

SAVE_DIR = Path.home() / "Pictures" / "AkanSpotlight"
SAVE_DIR.mkdir(parents=True, exist_ok=True)
IMG_PATH = SAVE_DIR / "spotlight_today"

API_URL = "https://commons." + "wikimedia.org/w/api.php"
HEADERS = {"User-Agent": "AkanOS-Spotlight/1.0 (https://akanos.local)"}
today = datetime.now(timezone.utc).strftime("%Y-%m-%d")

try:
    r1 = requests.get(API_URL, params={
        "action": "query",
        "format": "json",
        "titles": f"Template:Potd/{today}",
        "prop": "images"
    }, headers=HEADERS, timeout=15)
    r1.raise_for_status()
    pages = r1.json()["query"]["pages"]
    images = next(iter(pages.values())).get("images", [])

    photo_titles = [
        img["title"] for img in images
        if img["title"].lower().endswith((".jpg", ".jpeg", ".png", ".webp"))
    ]
    if not photo_titles:
        raise ValueError("No raster photo found for today's POTD")

    r2 = requests.get(API_URL, params={
        "action": "query",
        "format": "json",
        "titles": photo_titles[0],
        "prop": "imageinfo",
        "iiprop": "url",
        "iiurlwidth": 2560
    }, headers=HEADERS, timeout=15)
    r2.raise_for_status()
    info = next(iter(r2.json()["query"]["pages"].values()))["imageinfo"][0]
    img_url = info.get("thumburl") or info["url"]

    img_resp = requests.get(img_url, headers=HEADERS, timeout=25)
    img_resp.raise_for_status()
    if not img_resp.headers.get("Content-Type", "").startswith("image/"):
        raise ValueError("Invalid image response")

    tmp_img = IMG_PATH.with_suffix(".tmp")
    with open(tmp_img, "wb") as f:
        f.write(img_resp.content)
    tmp_img.replace(IMG_PATH)

    uri = f"file://{IMG_PATH}"
    subprocess.run(["gsettings", "set", "org.cinnamon.desktop.background", "picture-uri", uri], check=False)
    subprocess.run(["gsettings", "set", "org.cinnamon.desktop.screensaver", "picture-uri", uri], check=False)
    print(f"Updated Wikimedia Daily Spotlight: {IMG_PATH}")
except Exception as e:
    print(f"Daily Spotlight skipped: {e}")
EOF
chmod +x /usr/local/bin/akan-bing-spotlight

mkdir -p /etc/systemd/user
cat << 'EOF' > /etc/systemd/user/akan-spotlight.service
[Unit]
Description=Update Akan OS Daily Spotlight Wallpaper
After=graphical-session.target network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/akan-bing-spotlight
EOF

cat << 'EOF' > /etc/systemd/user/akan-spotlight.timer
[Unit]
Description=Daily Spotlight Wallpaper Check

[Timer]
OnBootSec=45s
OnUnitActiveSec=6h
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl --global enable akan-spotlight.timer || true

cat << 'EOF' > /usr/local/bin/akan-personalization
#!/usr/bin/env python3
import os
import subprocess
import threading
import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Gtk, Adw, Gio, GLib

def resolve_name(candidates):
    for name in candidates:
        if os.path.exists(f"/usr/share/themes/{name}") or os.path.exists(f"/usr/share/icons/{name}"):
            return name
    return candidates[0]

WIN11_LIGHT_THEME = resolve_name(["Win11-Light", "Win11"])
WIN11_DARK_THEME = resolve_name(["Win11-Dark", "Win11-dark"])
FLUENT_LIGHT_THEME = resolve_name(["Fluent-Light", "Fluent"])
FLUENT_DARK_THEME = resolve_name(["Fluent-Dark", "Fluent-dark"])

WIN11_LIGHT_ICON = resolve_name(["Win11"])
WIN11_DARK_ICON = resolve_name(["Win11-Dark", "Win11-dark"])
FLUENT_LIGHT_ICON = resolve_name(["Fluent"])
FLUENT_DARK_ICON = resolve_name(["Fluent-dark", "Fluent-Dark"])

THEME_OPTIONS = [
    ("Akan Modern Light", WIN11_LIGHT_THEME, WIN11_LIGHT_ICON, "prefer-light"),
    ("Akan Modern Dark", WIN11_DARK_THEME, WIN11_DARK_ICON, "prefer-dark"),
    ("Fluent Light", FLUENT_LIGHT_THEME, FLUENT_LIGHT_ICON, "prefer-light"),
    ("Fluent Dark", FLUENT_DARK_THEME, FLUENT_DARK_ICON, "prefer-dark"),
]

ICON_OPTIONS = [
    ("Akan Modern Light Icons", WIN11_LIGHT_ICON),
    ("Akan Modern Dark Icons", WIN11_DARK_ICON),
    ("Fluent Light Icons", FLUENT_LIGHT_ICON),
    ("Fluent Dark Icons", FLUENT_DARK_ICON),
]

class PersonalizationWindow(Adw.ApplicationWindow):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.set_title("Akan OS Personalization")
        self.set_default_size(580, 560)
        self._updating_ui = False

        main_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.set_content(main_box)

        header = Adw.HeaderBar()
        main_box.append(header)

        scrolled = Gtk.ScrolledWindow()
        scrolled.set_vexpand(True)
        main_box.append(scrolled)

        page = Adw.PreferencesPage()
        scrolled.set_child(page)

        theme_group = Adw.PreferencesGroup(
            title="Appearance &amp; Theme",
            description="Choose between Akan Modern and Fluent Light/Dark styles"
        )
        page.add(theme_group)

        preset_row = Adw.ActionRow(
            title="Quick Style Presets",
            subtitle="Applies matching window theme, panel style, and icon pack"
        )
        preset_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        preset_box.set_valign(Gtk.Align.CENTER)

        row_modern = Gtk.Box(spacing=6)
        btn_m_l = Gtk.Button(label="☀️ Modern Light")
        btn_m_d = Gtk.Button(label="🌙 Modern Dark")
        btn_m_l.connect("clicked", lambda _: self.apply_preset(0))
        btn_m_d.connect("clicked", lambda _: self.apply_preset(1))
        row_modern.append(btn_m_l)
        row_modern.append(btn_m_d)

        row_fluent = Gtk.Box(spacing=6)
        btn_fl_l = Gtk.Button(label="☀️ Fluent Light")
        btn_fl_d = Gtk.Button(label="🌙 Fluent Dark")
        btn_fl_l.connect("clicked", lambda _: self.apply_preset(2))
        btn_fl_d.connect("clicked", lambda _: self.apply_preset(3))
        row_fluent.append(btn_fl_l)
        row_fluent.append(btn_fl_d)

        preset_box.append(row_modern)
        preset_box.append(row_fluent)
        preset_row.add_suffix(preset_box)
        theme_group.add(preset_row)

        self.theme_row = Adw.ComboRow(
            title="Window &amp; Desktop Theme",
            subtitle="Mix and match GTK &amp; Cinnamon panel themes"
        )
        self.theme_row.set_model(Gtk.StringList.new([t[0] for t in THEME_OPTIONS]))
        current_gtk = self.gget("org.cinnamon.desktop.interface", "gtk-theme")
        for idx, (_, t_name, _, _) in enumerate(THEME_OPTIONS):
            if current_gtk == t_name:
                self.theme_row.set_selected(idx)
                break
        self.theme_row.connect("notify::selected", self.on_theme_selected)
        theme_group.add(self.theme_row)

        self.icon_row = Adw.ComboRow(
            title="Icon Theme",
            subtitle="Choose Akan Modern or Fluent Light/Dark icons independently"
        )
        self.icon_row.set_model(Gtk.StringList.new([i[0] for i in ICON_OPTIONS]))
        current_icon = self.gget("org.cinnamon.desktop.interface", "icon-theme")
        for idx, (_, i_name) in enumerate(ICON_OPTIONS):
            if current_icon == i_name:
                self.icon_row.set_selected(idx)
                break
        self.icon_row.connect("notify::selected", self.on_icon_selected)
        theme_group.add(self.icon_row)

        self.available_cursors = [
            c for c in [
                "Bibata-Modern-Classic",
                "Bibata-Modern-Ice",
                "Win11-cursors",
                "Win11-dark-cursors",
                "Fluent-cursors",
                "Fluent-dark-cursors",
                "DMZ-White",
                "DMZ-Black",
            ]
            if os.path.exists(f"/usr/share/icons/{c}")
        ]

        if self.available_cursors:
            cursor_row = Adw.ComboRow(
                title="Mouse Pointer Style",
                subtitle="Select your desktop cursor theme"
            )
            cursor_row.set_model(Gtk.StringList.new(self.available_cursors))
            current_cursor = self.gget("org.cinnamon.desktop.interface", "cursor-theme")
            if current_cursor in self.available_cursors:
                cursor_row.set_selected(self.available_cursors.index(current_cursor))
            cursor_row.connect("notify::selected", self.on_cursor_selected)
            theme_group.add(cursor_row)

        wp_group = Adw.PreferencesGroup(
            title="Desktop &amp; Lock Screen Wallpaper",
            description="Changes automatically sync across both desktop and lock screen"
        )
        page.add(wp_group)

        custom_wp_row = Adw.ActionRow(
            title="Custom Wallpaper",
            subtitle="Choose a local PNG, JPG, or WebP image"
        )
        btn_pick = Gtk.Button(label="Browse...")
        btn_pick.set_valign(Gtk.Align.CENTER)
        btn_pick.connect("clicked", self.pick_wallpaper)
        custom_wp_row.add_suffix(btn_pick)
        wp_group.add(custom_wp_row)

        spot_now_row = Adw.ActionRow(
            title="Daily Spotlight",
            subtitle="Download and apply today's Wikimedia Commons wallpaper"
        )
        self.btn_spot = Gtk.Button(label="Apply Now")
        self.btn_spot.set_valign(Gtk.Align.CENTER)
        self.btn_spot.add_css_class("suggested-action")
        self.btn_spot.connect("clicked", self.apply_spotlight_now)
        spot_now_row.add_suffix(self.btn_spot)
        wp_group.add(spot_now_row)

        timer_enabled = subprocess.run(
            ["systemctl", "--user", "is-enabled", "akan-spotlight.timer"],
            capture_output=True, text=True
        ).stdout.strip() == "enabled"

        self.spotlight_switch_row = Adw.SwitchRow(
            title="Automatic Daily Spotlight Updates",
            subtitle="Periodically refresh desktop and lock screen wallpapers"
        )
        self.spotlight_switch_row.set_active(timer_enabled)
        self.spotlight_switch_row.connect("notify::active", self.toggle_spotlight_timer)
        wp_group.add(self.spotlight_switch_row)

        self.status_bar = Gtk.Label(label="Ready")
        self.status_bar.set_margin_top(6)
        self.status_bar.set_margin_bottom(12)
        self.status_bar.add_css_class("dim-label")
        main_box.append(self.status_bar)

    def gget(self, schema, key):
        res = subprocess.run(["gsettings", "get", schema, key], capture_output=True, text=True)
        return res.stdout.strip().strip("'")

    def gset(self, schema, key, val):
        subprocess.run(["gsettings", "set", schema, key, val], check=False)

    def apply_preset(self, idx):
        label, theme_name, icon_name, color_scheme = THEME_OPTIONS[idx]
        self._updating_ui = True
        self.theme_row.set_selected(idx)
        self.icon_row.set_selected(idx)
        self._updating_ui = False

        self.gset("org.cinnamon.desktop.interface", "gtk-theme", theme_name)
        self.gset("org.cinnamon.desktop.wm.preferences", "theme", theme_name)
        self.gset("org.cinnamon.theme", "name", theme_name)
        self.gset("org.cinnamon.desktop.interface", "icon-theme", icon_name)
        self.gset("org.gnome.desktop.interface", "color-scheme", color_scheme)
        self.status_bar.set_text(f"Applied {label} theme & icons.")

    def on_theme_selected(self, row, _):
        if self._updating_ui:
            return
        idx = row.get_selected()
        if 0 <= idx < len(THEME_OPTIONS):
            label, theme_name, _, color_scheme = THEME_OPTIONS[idx]
            self.gset("org.cinnamon.desktop.interface", "gtk-theme", theme_name)
            self.gset("org.cinnamon.desktop.wm.preferences", "theme", theme_name)
            self.gset("org.cinnamon.theme", "name", theme_name)
            self.gset("org.gnome.desktop.interface", "color-scheme", color_scheme)
            self.status_bar.set_text(f"Window theme changed to {label}.")

    def on_icon_selected(self, row, _):
        if self._updating_ui:
            return
        idx = row.get_selected()
        if 0 <= idx < len(ICON_OPTIONS):
            label, icon_name = ICON_OPTIONS[idx]
            self.gset("org.cinnamon.desktop.interface", "icon-theme", icon_name)
            self.status_bar.set_text(f"Icon theme changed to {label}.")

    def on_cursor_selected(self, row, _):
        idx = row.get_selected()
        if 0 <= idx < len(self.available_cursors):
            cursor = self.available_cursors[idx]
            self.gset("org.cinnamon.desktop.interface", "cursor-theme", cursor)
            self.status_bar.set_text(f"Pointer changed to {cursor}.")

    def pick_wallpaper(self, _):
        dialog = Gtk.FileDialog(title="Select Wallpaper")
        img_filter = Gtk.FileFilter()
        img_filter.set_name("Images (PNG, JPG, WebP)")
        img_filter.add_mime_type("image/*")
        filters = Gio.ListStore.new(Gtk.FileFilter)
        filters.append(img_filter)
        dialog.set_filters(filters)
        dialog.open(self, None, self.on_wallpaper_picked)

    def on_wallpaper_picked(self, dialog, result):
        try:
            gfile = dialog.open_finish(result)
            if gfile:
                uri = gfile.get_uri()
                self.spotlight_switch_row.set_active(False)
                self.gset("org.cinnamon.desktop.background", "picture-uri", uri)
                self.gset("org.cinnamon.desktop.screensaver", "picture-uri", uri)
                self.status_bar.set_text("Custom wallpaper applied (Spotlight paused).")
        except GLib.Error:
            pass

    def apply_spotlight_now(self, _):
        self.btn_spot.set_sensitive(False)
        self.status_bar.set_text("Fetching today's Daily Spotlight image...")

        def worker():
            subprocess.run(["/usr/local/bin/akan-bing-spotlight"], check=False)
            GLib.idle_add(self._on_spotlight_done)

        threading.Thread(target=worker, daemon=True).start()

    def _on_spotlight_done(self):
        self.btn_spot.set_sensitive(True)
        self.status_bar.set_text("Daily Spotlight wallpaper updated!")

    def toggle_spotlight_timer(self, row, _):
        action = "enable" if row.get_active() else "disable"
        subprocess.run(["systemctl", "--user", action, "--now", "akan-spotlight.timer"], check=False)
        self.status_bar.set_text(f"Daily Spotlight {action}d.")

class PersonalizationApp(Adw.Application):
    def __init__(self):
        super().__init__(application_id="org.akanos.Personalization")

    def do_activate(self):
        win = PersonalizationWindow(application=self)
        win.present()

if __name__ == "__main__":
    app = PersonalizationApp()
    app.run(None)
EOF
chmod +x /usr/local/bin/akan-personalization

cat << 'EOF' > /usr/share/applications/akan-personalization.desktop
[Desktop Entry]
Name=Personalization
Comment=Change Akan OS themes, mouse pointers, and Daily Spotlight wallpapers
Exec=/usr/local/bin/akan-personalization
Icon=preferences-desktop-theme
Terminal=false
Type=Application
Categories=Settings;DesktopSettings;
EOF
CHUNK4

cat << 'CHUNK5' >> build-akan-os-master.sh
# ------------------------------------------------------------------------------
# 9. Plymouth Boot Screen, Centered Login Screen & Bloom Wallpaper, GRUB
# ------------------------------------------------------------------------------
echo "🎬 [9/14] Configuring Plymouth boot splash, centered login screen & GRUB..."
PLYMOUTH_DIR="/usr/share/plymouth/themes/${OS_ID}"
mkdir -p "${PLYMOUTH_DIR}"

ffmpeg -y -i "${LOGO_PATH}" -vf "scale=180:180:force_original_aspect_ratio=decrease,format=rgba" "${PLYMOUTH_DIR}/logo.png" -loglevel error

python3 -c '
import cairo
w, h = 360, 60
surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
ctx = cairo.Context(surface)
ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
ctx.set_font_size(28)
ext = ctx.text_extents("Akan OS")
ctx.set_source_rgba(1, 1, 1, 1)
ctx.move_to((w - ext.width) / 2 - ext.x_bearing, (h - ext.height) / 2 - ext.y_bearing)
ctx.show_text("Akan OS")
surface.write_to_png("/usr/share/plymouth/themes/akan-os/title.png")
'

cat << EOF > "${PLYMOUTH_DIR}/${OS_ID}.plymouth"
[Plymouth Theme]
Name=${OS_NAME}
Description=${OS_NAME} Boot Splash
ModuleName=script

[script]
ImageDir=${PLYMOUTH_DIR}
ScriptFile=${PLYMOUTH_DIR}/${OS_ID}.script
EOF

cat << 'EOF' > "${PLYMOUTH_DIR}/${OS_ID}.script"
Window.SetBackgroundTopColor(0.06, 0.08, 0.11);
Window.SetBackgroundBottomColor(0.06, 0.08, 0.11);

logo.image = Image("logo.png");
logo.sprite = Sprite(logo.image);
logo.sprite.SetX(Window.GetWidth() / 2 - logo.image.GetWidth() / 2);
logo.sprite.SetY(Window.GetHeight() / 2 - logo.image.GetHeight() / 2 - 26);

title.image = Image("title.png");
title.sprite = Sprite(title.image);
title.sprite.SetX(Window.GetWidth() / 2 - title.image.GetWidth() / 2);
title.sprite.SetY(Window.GetHeight() / 2 + logo.image.GetHeight() / 2 + 12);
EOF

update-alternatives --install /usr/share/plymouth/themes/default.plymouth default.plymouth "${PLYMOUTH_DIR}/${OS_ID}.plymouth" 150
update-alternatives --set default.plymouth "${PLYMOUTH_DIR}/${OS_ID}.plymouth"
update-initramfs -u -k all

# Generate blue bloom wallpaper with centered Akan OS logo for login & default desktop
python3 - << 'PYEOF'
import cairo

w, h = 1920, 1080
surface = cairo.ImageSurface(cairo.FORMAT_RGB24, w, h)
ctx = cairo.Context(surface)

bg = cairo.LinearGradient(0, 0, w, h)
bg.add_color_stop_rgb(0.0, 0.04, 0.07, 0.14)
bg.add_color_stop_rgb(0.5, 0.06, 0.12, 0.24)
bg.add_color_stop_rgb(1.0, 0.03, 0.05, 0.10)
ctx.set_source(bg)
ctx.paint()

glow1 = cairo.RadialGradient(w * 0.62, h * 0.45, 40, w * 0.62, h * 0.45, 780)
glow1.add_color_stop_rgba(0.0, 0.00, 0.55, 0.95, 0.55)
glow1.add_color_stop_rgba(0.5, 0.00, 0.35, 0.80, 0.22)
glow1.add_color_stop_rgba(1.0, 0.00, 0.20, 0.60, 0.00)
ctx.set_source(glow1)
ctx.paint()

glow2 = cairo.RadialGradient(w * 0.30, h * 0.68, 30, w * 0.30, h * 0.68, 650)
glow2.add_color_stop_rgba(0.0, 0.12, 0.72, 0.98, 0.40)
glow2.add_color_stop_rgba(0.6, 0.05, 0.40, 0.75, 0.12)
glow2.add_color_stop_rgba(1.0, 0.02, 0.15, 0.40, 0.00)
ctx.set_source(glow2)
ctx.paint()

glow3 = cairo.RadialGradient(w * 0.48, h * 0.28, 20, w * 0.48, h * 0.28, 520)
glow3.add_color_stop_rgba(0.0, 0.32, 0.42, 0.92, 0.32)
glow3.add_color_stop_rgba(1.0, 0.10, 0.15, 0.45, 0.00)
ctx.set_source(glow3)
ctx.paint()

logo = cairo.ImageSurface.create_from_png("/usr/share/akan-os/logo.png")
target_size = 96.0
scale = target_size / max(logo.get_width(), logo.get_height())
lw = logo.get_width() * scale
lh = logo.get_height() * scale

ctx.save()
ctx.translate((w - lw) / 2.0, h * 0.14)
ctx.scale(scale, scale)
ctx.set_source_surface(logo, 0, 0)
ctx.paint()
ctx.restore()

ctx.select_font_face("Inter", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
ctx.set_font_size(26)
ext = ctx.text_extents("Akan OS")
ctx.set_source_rgba(1.0, 1.0, 1.0, 0.95)
ctx.move_to((w - ext.width) / 2.0 - ext.x_bearing, h * 0.14 + lh + 34)
ctx.show_text("Akan OS")

surface.write_to_png("/usr/share/akan-os/default-wallpaper.png")
PYEOF
chmod 644 /usr/share/akan-os/default-wallpaper.png

ACTIVE_LIGHT_THEME="Win11-Light"
[[ -d "/usr/share/themes/Win11" && ! -d "/usr/share/themes/Win11-Light" ]] && ACTIVE_LIGHT_THEME="Win11"

mkdir -p /etc/lightdm /etc/lightdm/lightdm.conf.d /usr/share/glib-2.0/schemas
cat << 'EOF' > /etc/lightdm/lightdm.conf.d/50-akan-session.conf
[Seat:*]
user-session=cinnamon
EOF

cat << EOF > /etc/lightdm/slick-greeter.conf
[Greeter]
logo=
other-monitors-logo=
background=/usr/share/akan-os/default-wallpaper.png
draw-user-backgrounds=false
content-align=center
show-hostname=false
theme-name=${ACTIVE_LIGHT_THEME}
icon-theme-name=Win11
EOF

cat << EOF > /usr/share/glib-2.0/schemas/zz-akan-greeter.gschema.override
[x.dm.slick-greeter]
logo=''
other-monitors-logo=''
background='/usr/share/akan-os/default-wallpaper.png'
draw-user-backgrounds=false
content-align='center'
show-hostname=false
theme-name='${ACTIVE_LIGHT_THEME}'
icon-theme-name='Win11'
cursor-theme-name='Bibata-Modern-Classic'
EOF
glib-compile-schemas /usr/share/glib-2.0/schemas/

if grep -q "^GRUB_DISTRIBUTOR=" /etc/default/grub; then
  sed -i "s/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR=\"${OS_NAME}\"/" /etc/default/grub
else
  echo "GRUB_DISTRIBUTOR=\"${OS_NAME}\"" >> /etc/default/grub
fi
grep -q "splash" /etc/default/grub || sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT="\([^"]*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 quiet splash"/' /etc/default/grub
update-grub

# ------------------------------------------------------------------------------
# 10. Strict Passwords, Firewall, Audited Polkit, Quad9 DNS & Tracker Blocklist
# ------------------------------------------------------------------------------
echo "🛡️  [10/14] Configuring security rules, Quad9 DNS & tracker blocklist..."
cat << 'EOF' > /etc/sudoers.d/99-akan-strict-password
Defaults timestamp_timeout=0
EOF
chmod 0440 /etc/sudoers.d/99-akan-strict-password
visudo -c

mkdir -p /etc/polkit-1/rules.d
cat << 'EOF' > /etc/polkit-1/rules.d/99-akan-always-ask-password.rules
polkit.addRule(function(action, subject) {
    if ((action.id == "org.freedesktop.Flatpak.appstream-update" ||
         action.id == "org.freedesktop.Flatpak.metadata-update") &&
        subject.active && subject.local) {
        return polkit.Result.YES;
    }

    if (action.id == "org.freedesktop.policykit.exec" ||
        action.id == "org.debian.apt.install-or-remove-packages" ||
        action.id == "org.debian.apt.upgrade-packages" ||
        action.id == "org.freedesktop.Flatpak.app-install" ||
        action.id == "org.freedesktop.Flatpak.app-uninstall") {
        if (subject.active && subject.local) {
            return polkit.Result.AUTH_ADMIN;
        }
    }

    return polkit.Result.NOT_HANDLED;
});
EOF
systemctl restart polkit 2>/dev/null || true

if ! ischroot 2>/dev/null; then
  ufw default deny incoming || true
  ufw default allow outgoing || true
  ufw --force enable || true
fi

mkdir -p /etc/fail2ban
cat << 'EOF' > /etc/fail2ban/jail.local
[DEFAULT]
backend = systemd
bantime = 1h
findtime = 10m
maxretry = 5
EOF

systemctl enable apparmor fail2ban || true
systemctl start apparmor fail2ban 2>/dev/null || true

mkdir -p /etc/timeshift
cat << 'EOF' > /etc/timeshift/timeshift.json
{
  "backup_device_uuid" : "",
  "parent_device_uuid" : "",
  "do_first_run" : "true",
  "btrfs_mode" : "false",
  "include_btrfs_home_for_backup" : "false",
  "include_btrfs_home_for_restore" : "false",
  "stop_cron_emails" : "true",
  "schedule_monthly" : "false",
  "schedule_weekly" : "true",
  "schedule_daily" : "false",
  "schedule_hourly" : "false",
  "schedule_boot" : "false",
  "count_monthly" : "2",
  "count_weekly" : "3",
  "count_daily" : "5",
  "count_hourly" : "6",
  "count_boot" : "5",
  "snapshot_size" : "0",
  "snapshot_count" : "0",
  "date_format" : "%Y-%m-%d %H:%M:%S",
  "exclude" : [],
  "exclude-apps" : []
}
EOF

# Firefox Enterprise Policies (Quad9 DoH, Strict Tracking Protection, HTTPS-Only)
mkdir -p /etc/firefox/policies /usr/lib/firefox/distribution
python3 - << 'PYEOF'
import json

policies = {
  "policies": {
    "DNSOverHTTPS": {
      "Enabled": True,
      "ProviderURL": "https://dns." + "quad9.net/dns-query",
      "Locked": False,
      "Fallback": True
    },
    "EnableTrackingProtection": {
      "Value": True,
      "Locked": False,
      "Cryptomining": True,
      "Fingerprinting": True,
      "EmailTracking": True
    },
    "HttpsOnlyMode": "enabled",
    "DisableTelemetry": True,
    "DisableFirefoxStudies": True,
    "DisablePocket": True
  }
}

for path in ["/etc/firefox/policies/policies.json", "/usr/lib/firefox/distribution/policies.json"]:
    with open(path, "w", encoding="utf-8") as f:
        json.dump(policies, f, indent=2)
PYEOF
chmod 644 /etc/firefox/policies/policies.json /usr/lib/firefox/distribution/policies.json

# System-Wide Malware & Tracker Blocklist Updater + Weekly Timer
cat << 'EOF' > /usr/local/sbin/akan-update-blocklist
#!/usr/bin/env bash
set -euo pipefail

HOSTS_FILE="/etc/hosts"
TMP_HOSTS="$(mktemp)"
GH_RAW="https://raw.""githubusercontent.com"
BLOCKLIST_URL="${GH_RAW}/StevenBlack/hosts/master/hosts"

sed '/# BEGIN AKAN OS TRACKER BLOCKLIST/,$d' "$HOSTS_FILE" > "$TMP_HOSTS"

if curl -fsSL --max-time 25 "$BLOCKLIST_URL" -o "${TMP_HOSTS}.dl"; then
  if grep -q '^0\.0\.0\.0 ' "${TMP_HOSTS}.dl"; then
    {
      echo ""
      echo "# BEGIN AKAN OS TRACKER BLOCKLIST"
      grep -E '^0\.0\.0\.0 ' "${TMP_HOSTS}.dl"
      echo "# END AKAN OS TRACKER BLOCKLIST"
    } >> "$TMP_HOSTS"
    mv -f "$TMP_HOSTS" "$HOSTS_FILE"
    chmod 644 "$HOSTS_FILE"
  fi
fi
rm -f "$TMP_HOSTS" "${TMP_HOSTS}.dl"
EOF
chmod 0755 /usr/local/sbin/akan-update-blocklist
/usr/local/sbin/akan-update-blocklist || true

cat << 'EOF' > /etc/systemd/system/akan-blocklist.service
[Unit]
Description=Update Akan OS Malware and Tracker Blocklist
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/akan-update-blocklist
EOF

cat << 'EOF' > /etc/systemd/system/akan-blocklist.timer
[Unit]
Description=Weekly Akan OS Malware and Tracker Blocklist Update

[Timer]
OnBootSec=5m
OnUnitActiveSec=7d
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable akan-blocklist.timer || true

# ------------------------------------------------------------------------------
# 11. Centered Taskbar (44px), Bibata Cursor, Fonts & Safe Script Defaults
# ------------------------------------------------------------------------------
echo "🖥️  [11/14] Configuring centered taskbar, fonts & desktop defaults..."
CURSOR_NAME="Win11-cursors"
for candidate in "Bibata-Modern-Classic" "Bibata-Modern-Ice" "Fluent-cursors"; do
  if [[ -d "/usr/share/icons/${candidate}" ]]; then
    CURSOR_NAME="${candidate}"
    break
  fi
done

UI_FONT="Inter"
fc-list | grep -qi "Inter" || UI_FONT="Ubuntu"

MONO_FONT="JetBrains Mono"
fc-list | grep -qi "JetBrains Mono" || MONO_FONT="Monospace"

TERM_DESKTOP="velocitty.desktop"
for t_cand in "velocitty.desktop" "org.x.velocitty.desktop" "gnome-terminal.desktop"; do
  if [[ -f "/usr/share/applications/${t_cand}" ]]; then
    TERM_DESKTOP="${t_cand}"
    break
  fi
done

mkdir -p /etc/dconf/profile /etc/dconf/db/local.d
cat << 'EOF' > /etc/dconf/profile/user
user-db:user
system-db:local
EOF

cat << EOF > /etc/dconf/db/local.d/01-akan-os
[org/cinnamon/desktop/interface]
gtk-theme='${ACTIVE_LIGHT_THEME}'
icon-theme='Win11'
cursor-theme='${CURSOR_NAME}'
font-name='${UI_FONT} 10'

[org/cinnamon/desktop/wm/preferences]
theme='${ACTIVE_LIGHT_THEME}'
titlebar-font='${UI_FONT} Semi-Bold 10'
action-double-click-titlebar='toggle-maximize'
button-layout=':minimize,maximize,close'

[org/nemo/desktop]
font='${UI_FONT} 10'
trash-icon-visible=true
computer-icon-visible=true
home-icon-visible=false
network-icon-visible=false
volumes-visible=false

[org/gnome/desktop/interface]
document-font-name='${UI_FONT} 10'
monospace-font-name='${MONO_FONT} 10'

[org/cinnamon/theme]
name='${ACTIVE_LIGHT_THEME}'

[org/cinnamon/muffin]
edge-tiling=true
tile-maximize=true
placement-mode='center'

[org/cinnamon/desktop/keybindings]
overlay-key='Super_L'

[org/cinnamon]
panels-enabled=['1:0:bottom']
panels-height=['1:44']
panel-zone-icon-sizes='[{"panelId": 1, "left": 0, "center": 28, "right": 20}]'
enabled-applets=['panel1:left:0:separator@cinnamon.org:0', 'panel1:center:0:menu@cinnamon.org:1', 'panel1:center:1:grouped-window-list@cinnamon.org:2', 'panel1:right:0:systray@cinnamon.org:3', 'panel1:right:1:xapp-status@cinnamon.org:4', 'panel1:right:2:notifications@cinnamon.org:5', 'panel1:right:3:printers@cinnamon.org:6', 'panel1:right:4:removable-drives@cinnamon.org:7', 'panel1:right:5:keyboard@cinnamon.org:8', 'panel1:right:6:network@cinnamon.org:9', 'panel1:right:7:sound@cinnamon.org:10', 'panel1:right:8:power@cinnamon.org:11', 'panel1:right:9:calendar@cinnamon.org:12', 'panel1:right:10:show-desktop@cinnamon.org:13']
favorite-apps=['mintinstall.desktop', 'akan-safevault.desktop', 'akan-appsafety.desktop', 'org.onlyoffice.desktopeditors.desktop', 'firefox.desktop', 'nemo.desktop', 'akan-personalization.desktop', '${TERM_DESKTOP}']
EOF

cat << 'EOF' > /etc/dconf/db/local.d/02-akan-wallpaper
[org/cinnamon/desktop/background]
picture-uri='file:///usr/share/akan-os/default-wallpaper.png'

[org/cinnamon/desktop/screensaver]
picture-uri='file:///usr/share/akan-os/default-wallpaper.png'
EOF

cat << 'EOF' > /etc/dconf/db/local.d/03-akan-safe-files
[org/nemo/preferences]
executable-text-activation='display'
EOF

dconf update
grep -q "^XCURSOR_THEME=" /etc/environment || echo "XCURSOR_THEME=${CURSOR_NAME}" >> /etc/environment

mkdir -p /etc/skel/.config/cinnamon/spices/menu@cinnamon.org "${TARGET_HOME}/.config/cinnamon/spices/menu@cinnamon.org"
cat << 'EOF' > /etc/skel/.config/cinnamon/spices/menu@cinnamon.org/1.json
{
    "menu-icon-custom": {
        "type": "switch",
        "value": true
    },
    "menu-icon": {
        "type": "iconfilechooser",
        "value": "/usr/share/akan-os/logo.png"
    },
    "menu-label": {
        "type": "entry",
        "value": ""
    }
}
EOF
cp -f /etc/skel/.config/cinnamon/spices/menu@cinnamon.org/1.json "${TARGET_HOME}/.config/cinnamon/spices/menu@cinnamon.org/1.json"

# ------------------------------------------------------------------------------
# 12. Pin Key App Shortcuts to Desktop (/etc/skel/Desktop & Target User)
# ------------------------------------------------------------------------------
echo "📌 [12/14] Pinning Desktop shortcuts & trust autostart..."
mkdir -p /etc/skel/Desktop "${TARGET_HOME}/Desktop"
rm -f /etc/skel/Desktop/*.desktop

PIN_APPS=(
  "/usr/share/applications/mintinstall.desktop"
  "/usr/share/applications/akan-safevault.desktop"
  "/usr/share/applications/akan-appsafety.desktop"
  "/usr/share/applications/akan-personalization.desktop"
  "/usr/share/applications/akan-update-manager.desktop"
  "/usr/share/applications/firefox.desktop"
  "/usr/share/applications/vlc.desktop"
  "/var/lib/flatpak/exports/share/applications/org.onlyoffice.desktopeditors.desktop"
  "/var/lib/flatpak/exports/share/applications/org.shotcut.Shotcut.desktop"
  "/var/lib/flatpak/exports/share/applications/com.github.tchx84.Flatseal.desktop"
)

for app_file in "${PIN_APPS[@]}"; do
  if [[ -f "${app_file}" ]]; then
    cp -f "${app_file}" /etc/skel/Desktop/
    cp -f "${app_file}" "${TARGET_HOME}/Desktop/"
    chmod 0755 "/etc/skel/Desktop/$(basename "${app_file}")" "${TARGET_HOME}/Desktop/$(basename "${app_file}")"
  fi
done

mkdir -p /etc/skel/.config/autostart "${TARGET_HOME}/.config/autostart"
cat << 'EOF' > /usr/local/bin/akan-trust-desktop
#!/usr/bin/env bash
sleep 2
for f in "$HOME/Desktop/"*.desktop; do
  if [[ -f "$f" ]]; then
    chmod 0755 "$f"
    gio set -t string "$f" metadata::trusted true 2>/dev/null || true
  fi
done
rm -f "$HOME/.config/autostart/akan-trust-desktop.desktop"
EOF
chmod +x /usr/local/bin/akan-trust-desktop

cat << 'EOF' > /etc/skel/.config/autostart/akan-trust-desktop.desktop
[Desktop Entry]
Type=Application
Name=Trust Akan Desktop Icons
Exec=/usr/local/bin/akan-trust-desktop
NoDisplay=true
EOF
cp -f /etc/skel/.config/autostart/akan-trust-desktop.desktop "${TARGET_HOME}/.config/autostart/"
chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/Desktop" "${TARGET_HOME}/.config"

# ------------------------------------------------------------------------------
# 13. License, README & Third-Party Notices (/usr/share/akan-os/)
# ------------------------------------------------------------------------------
echo "📄 [13/14] Installing GPLv3 License, README & Third-Party Notices..."
[[ -f /usr/share/common-licenses/GPL-3 ]] && cp -f /usr/share/common-licenses/GPL-3 "${ASSET_DIR}/LICENSE"
for doc in README.md THIRD-PARTY-NOTICES.md; do
  [[ -f "/media/sf_AkanShare/${doc}" ]] && cp -f "/media/sf_AkanShare/${doc}" "${ASSET_DIR}/${doc}"
done
chmod 644 "${ASSET_DIR}/"* 2>/dev/null || true

# ------------------------------------------------------------------------------
# 14. Custom Penguins' Eggs Vendor Theme & Calamares Installer Branding
# ------------------------------------------------------------------------------
echo "💿 [14/14] Configuring Penguins' Eggs vendor theme & Calamares branding..."
EGGS_THEME_DIR="/usr/lib/penguins-eggs/addons/${OS_ID}/theme"
CALAMARES_BRAND_DIR="${EGGS_THEME_DIR}/calamares/branding/${OS_ID}"
mkdir -p "${CALAMARES_BRAND_DIR}" "/etc/calamares/branding/${OS_ID}"

cp -f "${LOGO_PATH}" "${CALAMARES_BRAND_DIR}/logo.png"
cp -f "${LOGO_PATH}" "/etc/calamares/branding/${OS_ID}/logo.png"

cat << EOF > "${CALAMARES_BRAND_DIR}/branding.desc"
---
componentName: ${OS_ID}
welcomeStyleCalamares: true
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 800px,540px
windowPlacement: center

strings:
    productName:         ${OS_NAME}
    shortProductName:    ${OS_NAME}
    version:             ${OS_VERSION}
    shortVersion:        ${OS_VERSION}
    versionedName:       ${OS_NAME} ${OS_VERSION}
    shortVersionedName:  ${OS_NAME} ${OS_VERSION}
    bootloaderEntryName: ${OS_NAME}
    productUrl:          https://akanos.local
    supportUrl:          https://akanos.local

images:
    productLogo:         "logo.png"
    productIcon:         "logo.png"
    productWelcome:      "logo.png"

slideshow:               "show.qml"

style:
   sidebarBackground:    "#10141c"
   sidebarText:          "#ffffff"
   sidebarTextSelect:    "#0078d4"
EOF
cp -f "${CALAMARES_BRAND_DIR}/branding.desc" "/etc/calamares/branding/${OS_ID}/branding.desc"

cat << EOF > "${CALAMARES_BRAND_DIR}/show.qml"
import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation {
    id: presentation
    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#10141c"
            Text {
                anchors.centerIn: parent
                text: "Welcome to ${OS_NAME} ${OS_VERSION}"
                color: "#ffffff"
                font.pixelSize: 28
            }
        }
    }
}
EOF
cp -f "${CALAMARES_BRAND_DIR}/show.qml" "/etc/calamares/branding/${OS_ID}/show.qml"

apt-get autoremove -y
apt-get clean
rm -rf "${TARGET_HOME}/.cache/thumbnails/"*

cat << 'PART1' >> build-akan-os-master.sh

# ==============================================================================
# 15. Akan OS 1.0 Final Mint 27 Refinements, Akan Paint & ISO Size Optimization
# ==============================================================================
echo "🎨 [15/15] Installing Akan Paint, updating Firejail/MIME rules & reducing ISO size..."

apt-get purge -y kolourpaint vlc vlc-bin vlc-data vlc-plugin-* 2>/dev/null || true
apt-get install -y --no-install-recommends celluloid
apt-get autoremove --purge -y

for drop_app in kolourpaint vlc cvlc xviewer xreader xreader-previewer xreader-thumbnailer; do
  rm -f "/usr/local/bin/${drop_app}"
done
if [[ -f /etc/firejail/firecfg.config ]]; then
  sed -i -E '/^(kolourpaint|vlc|cvlc|xviewer|xreader.*)$/d' /etc/firejail/firecfg.config
fi
sed -i -E '/(kolourpaint|unfold)" \/etc\/firejail\/firecfg\.config/d' /usr/local/sbin/akan-os-rebrand
echo 'grep -qxF "unfold" /etc/firejail/firecfg.config || echo "unfold" >> /etc/firejail/firecfg.config' >> /usr/local/sbin/akan-os-rebrand
sed -i 's/for app in firefox yt-dlp wget ftp telnet gimp xviewer kolourpaint vlc cvlc ffplay ffprobe ffmpegthumbnailer xreader xreader-previewer xreader-thumbnailer unfold;/for app in firefox yt-dlp wget ftp telnet gimp ffplay ffprobe ffmpegthumbnailer unfold;/' /usr/local/sbin/akan-appsafety-helper
PART1

cat << 'PART2' >> build-akan-os-master.sh

cat << 'EOF' > /usr/local/bin/akan-bing-spotlight
#!/usr/bin/env python3
import os, requests, subprocess
from datetime import datetime, timezone
from pathlib import Path

os.environ.setdefault("DBUS_SESSION_BUS_ADDRESS", f"unix:path=/run/user/{os.getuid()}/bus")
SAVE_DIR = Path.home() / "Pictures" / "AkanSpotlight"
SAVE_DIR.mkdir(parents=True, exist_ok=True)
IMG_PATH = SAVE_DIR / "spotlight_today"
DEFAULT_URI = "file:///usr/share/akan-os/default-wallpaper.png"
API_URL = "https://commons." + "wikimedia.org/w/api.php"
HEADERS = {"User-Agent": "AkanOS-Spotlight/1.0 (https://akanos.local)"}
today = datetime.now(timezone.utc).strftime("%Y-%m-%d")

try:
    r1 = requests.get(API_URL, params={"action": "query", "format": "json", "titles": f"Template:Potd/{today}", "prop": "images"}, headers=HEADERS, timeout=15)
    r1.raise_for_status()
    pages = r1.json()["query"]["pages"]
    images = next(iter(pages.values())).get("images", [])
    photo_titles = [img["title"] for img in images if img["title"].lower().endswith((".jpg", ".jpeg", ".png", ".webp"))]
    if not photo_titles:
        raise ValueError("No raster photo found")
    r2 = requests.get(API_URL, params={"action": "query", "format": "json", "titles": photo_titles[0], "prop": "imageinfo", "iiprop": "url", "iiurlwidth": 2560}, headers=HEADERS, timeout=15)
    r2.raise_for_status()
    info = next(iter(r2.json()["query"]["pages"].values()))["imageinfo"][0]
    img_url = info.get("thumburl") or info["url"]
    img_resp = requests.get(img_url, headers=HEADERS, timeout=25)
    img_resp.raise_for_status()
    if not img_resp.headers.get("Content-Type", "").startswith("image/"):
        raise ValueError("Invalid image")
    tmp_img = IMG_PATH.with_suffix(".tmp")
    with open(tmp_img, "wb") as f:
        f.write(img_resp.content)
    tmp_img.replace(IMG_PATH)
    uri = f"file://{IMG_PATH}"
    subprocess.run(["gsettings", "set", "org.cinnamon.desktop.background", "picture-uri", uri], check=False)
    subprocess.run(["gsettings", "set", "org.cinnamon.desktop.screensaver", "picture-uri", uri], check=False)
except Exception:
    if not IMG_PATH.exists():
        subprocess.run(["gsettings", "set", "org.cinnamon.desktop.background", "picture-uri", DEFAULT_URI], check=False)
        subprocess.run(["gsettings", "set", "org.cinnamon.desktop.screensaver", "picture-uri", DEFAULT_URI], check=False)
EOF
chmod +x /usr/local/bin/akan-bing-spotlight
PART2
cat << 'PART3' >> build-akan-os-master.sh

mkdir -p /opt/akan-paint /usr/share/akan-os
python3 - << 'PYEOF'
import cairo, math
w, h = 256, 256
surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
ctx = cairo.Context(surf)
r = 52
ctx.new_sub_path()
ctx.arc(w - 16 - r, 16 + r, r, -math.pi / 2, 0)
ctx.arc(w - 16 - r, h - 16 - r, r, 0, math.pi / 2)
ctx.arc(16 + r, h - 16 - r, r, math.pi / 2, math.pi)
ctx.arc(16 + r, 16 + r, r, math.pi, 3 * math.pi / 2)
ctx.close_path()
bg = cairo.LinearGradient(16, 16, w - 16, h - 16)
bg.add_color_stop_rgb(0.0, 0.12, 0.48, 0.92)
bg.add_color_stop_rgb(1.0, 0.05, 0.25, 0.62)
ctx.set_source(bg); ctx.fill()
ctx.save(); ctx.translate(122, 134); ctx.rotate(-0.22); ctx.scale(1.05, 0.85)
ctx.arc(0, 0, 74, 0, 2 * math.pi); ctx.set_source_rgba(1.0, 1.0, 1.0, 0.96); ctx.fill()
ctx.set_operator(cairo.OPERATOR_CLEAR); ctx.arc(38, 22, 14, 0, 2 * math.pi); ctx.fill(); ctx.restore()
for dx, dy, rgb in [(84, 106, (0.95, 0.26, 0.28)), (116, 86, (1.00, 0.72, 0.12)), (152, 92, (0.18, 0.78, 0.44)), (80, 142, (0.58, 0.34, 0.92))]:
    ctx.set_source_rgb(*rgb); ctx.arc(dx, dy, 12, 0, 2 * math.pi); ctx.fill()
ctx.save(); ctx.translate(166, 118); ctx.rotate(0.72)
ctx.set_source_rgb(0.98, 0.56, 0.14); ctx.rectangle(-7, -78, 14, 76); ctx.fill()
ctx.set_source_rgb(0.82, 0.85, 0.90); ctx.rectangle(-8, -2, 16, 16); ctx.fill()
ctx.set_source_rgb(0.06, 0.82, 0.88); ctx.move_to(-8, 14); ctx.line_to(8, 14)
ctx.curve_to(10, 32, 3, 44, 0, 48); ctx.curve_to(-3, 44, -10, 32, -8, 14); ctx.close_path(); ctx.fill(); ctx.restore()
surf.write_to_png("/usr/share/akan-os/akan-paint-icon.png")
PYEOF
chmod 644 /usr/share/akan-os/akan-paint-icon.png
mat2 --inplace /usr/share/akan-os/akan-paint-icon.png 2>/dev/null || true
PART3
cat << 'PART4' >> build-akan-os-master.sh

cat << 'EOF' > /opt/akan-paint/akan_paint.py
#!/usr/bin/env python3
import math, os, random
from collections import deque
import cairo, gi
gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Gtk, Adw, Gdk, GdkPixbuf, Gio, GLib

PALETTE_COLORS = [
    "#000000", "#7f7f7f", "#880015", "#ed1c24", "#ff7f27", "#fff200", "#22b14c", "#00a2e8", "#3f48cc", "#a349a4",
    "#ffffff", "#c3c3c3", "#b97a57", "#ffaec9", "#ffc90e", "#efe4b0", "#b5e61d", "#99d9ea", "#7092be", "#c8bfe7",
]

def hex_to_rgba(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0, 1.0)

def rgba_to_gdk(rgba):
    c = Gdk.RGBA(); c.red, c.green, c.blue, c.alpha = rgba; return c

def gdk_to_rgba(c):
    return (c.red, c.green, c.blue, c.alpha)

def draw_poly(ctx, cx, cy, rx, ry, sides, start_angle=-math.pi / 2):
    for i in range(sides):
        ang = start_angle + i * (2 * math.pi / sides)
        px, py = cx + rx * math.cos(ang), cy + ry * math.sin(ang)
        ctx.move_to(px, py) if i == 0 else ctx.line_to(px, py)
    ctx.close_path()

def draw_star(ctx, cx, cy, rx, ry, points):
    for i in range(points * 2):
        ang = -math.pi / 2 + i * (math.pi / points)
        f = 1.0 if i % 2 == 0 else 0.44
        px, py = cx + rx * f * math.cos(ang), cy + ry * f * math.sin(ang)
        ctx.move_to(px, py) if i == 0 else ctx.line_to(px, py)
    ctx.close_path()

def make_vector_icon(kind, size=15):
    da = Gtk.DrawingArea(); da.set_content_width(size); da.set_content_height(size)
    def draw(_a, ctx, w, h):
        fg = _a.get_color(); ctx.set_source_rgba(fg.red, fg.green, fg.blue, fg.alpha)
        ctx.set_line_width(1.45); ctx.set_line_cap(cairo.LINE_CAP_ROUND); ctx.set_line_join(cairo.LINE_JOIN_ROUND)
        m = 2.0; cx, cy = w / 2.0, h / 2.0; rx, ry = (w - 2 * m) / 2.0, (h - 2 * m) / 2.0
        if kind == "select": ctx.set_dash([2.2, 1.8]); ctx.rectangle(m, m, w - 2 * m, h - 2 * m); ctx.stroke()
        elif kind == "pencil": ctx.move_to(m + 1, h - m - 1); ctx.line_to(m + 3.5, h - m - 1); ctx.line_to(w - m - 1, m + 3.5); ctx.line_to(w - m - 3.5, m + 1); ctx.line_to(m + 1, h - m - 3.5); ctx.close_path(); ctx.stroke()
        elif kind == "brush": ctx.move_to(w - m - 1, m + 1); ctx.line_to(w * 0.45, h * 0.55); ctx.stroke(); ctx.move_to(w * 0.45, h * 0.55); ctx.curve_to(w * 0.25, h * 0.55, m, h * 0.72, m, h - m); ctx.curve_to(w * 0.35, h - m, w * 0.52, h * 0.75, w * 0.45, h * 0.55); ctx.fill()
        elif kind == "fill": ctx.move_to(w * 0.48, m + 1); ctx.line_to(w - m - 2, h * 0.48); ctx.line_to(w * 0.52, h - m - 1); ctx.line_to(m + 2, h * 0.52); ctx.close_path(); ctx.stroke(); ctx.set_source_rgba(0.08, 0.55, 0.95, 0.95); ctx.arc(w - m - 1, h - m - 2, 2.0, 0, 2 * math.pi); ctx.fill()
        elif kind == "text": ctx.move_to(m + 1, m + 1.5); ctx.line_to(w - m - 1, m + 1.5); ctx.move_to(cx, m + 1.5); ctx.line_to(cx, h - m - 1); ctx.stroke()
        elif kind == "eraser": ctx.save(); ctx.translate(cx, cy); ctx.rotate(-0.65); ctx.rectangle(-5.5, -3.2, 11.0, 6.4); ctx.move_to(-1.0, -3.2); ctx.line_to(-1.0, 3.2); ctx.stroke(); ctx.restore()
        elif kind == "picker": ctx.move_to(m + 1, h - m - 1); ctx.line_to(w * 0.55, h * 0.45); ctx.stroke(); ctx.set_line_width(2.8); ctx.move_to(w * 0.58, h * 0.42); ctx.line_to(w - m - 1, m + 1); ctx.stroke()
        elif kind == "crop": ctx.move_to(m + 2, m); ctx.line_to(m + 2, h - m - 2); ctx.line_to(w - m, h - m - 2); ctx.move_to(m, m + 2); ctx.line_to(w - m - 2, m + 2); ctx.line_to(w - m - 2, h - m); ctx.stroke()
        elif kind == "resize": ctx.rectangle(m, m + 2.5, w - 2 * m - 2.5, h - 2 * m - 2.5); ctx.stroke(); ctx.move_to(w * 0.55, h * 0.45); ctx.line_to(w - m, m); ctx.stroke()
        elif kind == "line": ctx.move_to(m, h - m); ctx.line_to(w - m, m); ctx.stroke()
        elif kind == "curve": ctx.move_to(m, h - m); ctx.curve_to(m, m, w - m, h - m, w - m, m); ctx.stroke()
        elif kind == "ellipse": ctx.arc(cx, cy, rx, 0, 2 * math.pi); ctx.stroke()
        elif kind == "rect": ctx.rectangle(m, m + 1, w - 2 * m, h - 2 * m - 2); ctx.stroke()
        elif kind == "roundrect":
            x0, y0, rw, rh, rad = m, m + 1, w - 2 * m, h - 2 * m - 2, 2.8; ctx.new_sub_path()
            ctx.arc(x0 + rw - rad, y0 + rad, rad, -math.pi / 2, 0); ctx.arc(x0 + rw - rad, y0 + rh - rad, rad, 0, math.pi / 2)
            ctx.arc(x0 + rad, y0 + rh - rad, rad, math.pi / 2, math.pi); ctx.arc(x0 + rad, y0 + rad, rad, math.pi, 3 * math.pi / 2); ctx.close_path(); ctx.stroke()
        elif kind == "triangle": ctx.move_to(cx, m); ctx.line_to(w - m, h - m); ctx.line_to(m, h - m); ctx.close_path(); ctx.stroke()
        elif kind == "rtriangle": ctx.move_to(m, m); ctx.line_to(w - m, h - m); ctx.line_to(m, h - m); ctx.close_path(); ctx.stroke()
        elif kind == "diamond": draw_poly(ctx, cx, cy, rx, ry, 4); ctx.stroke()
        elif kind == "pentagon": draw_poly(ctx, cx, cy, rx, ry, 5); ctx.stroke()
        elif kind == "hexagon": draw_poly(ctx, cx, cy, rx, ry, 6); ctx.stroke()
        elif kind == "octagon": draw_poly(ctx, cx, cy, rx, ry, 8, math.pi / 8); ctx.stroke()
        elif kind == "star4": draw_star(ctx, cx, cy, rx, ry, 4); ctx.stroke()
        elif kind == "star5": draw_star(ctx, cx, cy, rx, ry, 5); ctx.stroke()
        elif kind == "star6": draw_star(ctx, cx, cy, rx, ry, 6); ctx.stroke()
        elif kind == "arrow_r": ctx.move_to(m, h * 0.36); ctx.line_to(w * 0.56, h * 0.36); ctx.line_to(w * 0.56, m + 1); ctx.line_to(w - m, cy); ctx.line_to(w * 0.56, h - m - 1); ctx.line_to(w * 0.56, h * 0.64); ctx.line_to(m, h * 0.64); ctx.close_path(); ctx.stroke()
        elif kind == "heart": ctx.move_to(cx, h - m); ctx.curve_to(m, h * 0.65, m, m + 1, w * 0.3, m + 1); ctx.curve_to(w * 0.44, m + 1, cx, h * 0.32, cx, h * 0.38); ctx.curve_to(cx, h * 0.32, w * 0.56, m + 1, w * 0.7, m + 1); ctx.curve_to(w - m, m + 1, w - m, h * 0.65, cx, h - m); ctx.close_path(); ctx.stroke()
    da.set_draw_func(draw); return da

class Layer:
    def __init__(self, name, width, height, fill_rgba=None):
        self.name = name; self.visible = True; self.opacity = 1.0
        self.surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, width, height)
        if fill_rgba is not None:
            ctx = cairo.Context(self.surface); ctx.set_source_rgba(*fill_rgba); ctx.paint()
    def clone(self):
        copy = Layer(self.name, self.surface.get_width(), self.surface.get_height())
        copy.visible = self.visible; copy.opacity = self.opacity
        ctx = cairo.Context(copy.surface); ctx.set_source_surface(self.surface, 0, 0); ctx.paint(); return copy
PART4
cat << 'PART5' >> build-akan-os-master.sh

class PaintCanvas(Gtk.DrawingArea):
    def __init__(self, app_win):
        super().__init__()
        self.win = app_win; self.canvas_w = 1280; self.canvas_h = 720; self.zoom = 1.0
        self.layers = [Layer("Background", self.canvas_w, self.canvas_h, (1, 1, 1, 1))]
        self.active_layer_idx = 0; self.tool = "brush"; self.brush_type = "round"
        self.shape_type = "rect"; self.shape_fill_mode = "outline"; self.stroke_size = 5; self.fill_tolerance = 24
        self.color1 = (0.0, 0.0, 0.0, 1.0); self.color2 = (1.0, 1.0, 1.0, 1.0); self.active_button = 1
        self.undo_stack = []; self.redo_stack = []; self.dragging = False
        self.start_pt = (0.0, 0.0); self.last_pt = (0.0, 0.0); self.curr_pt = (0.0, 0.0); self.selection_rect = None
        self.set_draw_func(self.on_draw); self.update_size_request()
        drag = Gtk.GestureDrag(); drag.set_button(0)
        drag.connect("drag-begin", self.on_drag_begin); drag.connect("drag-update", self.on_drag_update); drag.connect("drag-end", self.on_drag_end); self.add_controller(drag)
        click = Gtk.GestureClick(); click.set_button(0); click.connect("pressed", self.on_click_pressed); self.add_controller(click)
        motion = Gtk.EventControllerMotion(); motion.connect("motion", self.on_motion); self.add_controller(motion)

    @property
    def active_layer(self): return self.layers[self.active_layer_idx]
    def update_size_request(self): self.set_content_width(max(1, int(self.canvas_w * self.zoom))); self.set_content_height(max(1, int(self.canvas_h * self.zoom))); self.queue_draw()
    def push_undo(self):
        self.undo_stack.append((self.canvas_w, self.canvas_h, self.active_layer_idx, [l.clone() for l in self.layers]))
        if len(self.undo_stack) > 25: self.undo_stack.pop(0)
        self.redo_stack.clear()
    def undo(self):
        if not self.undo_stack: return
        self.redo_stack.append((self.canvas_w, self.canvas_h, self.active_layer_idx, [l.clone() for l in self.layers]))
        self.canvas_w, self.canvas_h, self.active_layer_idx, self.layers = self.undo_stack.pop(); self.selection_rect = None; self.update_size_request(); self.win.refresh_layers_ui()
    def redo(self):
        if not self.redo_stack: return
        self.undo_stack.append((self.canvas_w, self.canvas_h, self.active_layer_idx, [l.clone() for l in self.layers]))
        self.canvas_w, self.canvas_h, self.active_layer_idx, self.layers = self.redo_stack.pop(); self.selection_rect = None; self.update_size_request(); self.win.refresh_layers_ui()
    def to_canvas_coords(self, x, y): return (x / self.zoom, y / self.zoom)
    def get_draw_color(self, button): return self.color2 if button == 3 else self.color1
    def on_motion(self, _c, x, y): cx, cy = self.to_canvas_coords(x, y); self.win.update_status(f"{int(cx)}, {int(cy)} px  |  {self.canvas_w} × {self.canvas_h} px  |  {int(self.zoom * 100)}%")

    def on_click_pressed(self, gesture, _n, x, y):
        btn = gesture.get_current_button(); cx, cy = self.to_canvas_coords(x, y); ix, iy = int(cx), int(cy)
        if not (0 <= ix < self.canvas_w and 0 <= iy < self.canvas_h): return
        if self.tool == "picker":
            comp = self.flatten_surface(); comp.flush(); data, stride = comp.get_data(), comp.get_stride(); off = iy * stride + ix * 4
            b, g, r, a = data[off], data[off + 1], data[off + 2], data[off + 3]
            if a > 0: r, g, b = min(255, int(round(r * 255.0 / a))), min(255, int(round(g * 255.0 / a))), min(255, int(round(b * 255.0 / a)))
            picked = (r / 255.0, g / 255.0, b / 255.0, (a / 255.0) if a else 1.0)
            if btn == 3: self.color2 = picked
            else: self.color1 = picked
            self.win.sync_color_buttons()
        elif self.tool == "fill": self.push_undo(); self.flood_fill(ix, iy, self.get_draw_color(btn)); self.queue_draw()
        elif self.tool == "text": self.win.prompt_text_insertion(cx, cy, self.get_draw_color(btn))

    def on_drag_begin(self, gesture, x, y):
        if self.tool in ("picker", "fill", "text"): return
        self.active_button = gesture.get_current_button(); self.dragging = True; self.start_pt = self.to_canvas_coords(x, y); self.last_pt = self.start_pt; self.curr_pt = self.start_pt
        if self.tool != "select": self.push_undo()
        if self.tool in ("pencil", "brush", "eraser"): self.draw_stroke_segment(self.active_layer.surface, self.last_pt, self.curr_pt); self.queue_draw()

    def on_drag_update(self, _g, ox, oy):
        if not self.dragging: return
        sx, sy = self.start_pt; self.curr_pt = (sx + ox / self.zoom, sy + oy / self.zoom)
        if self.tool in ("pencil", "brush", "eraser"): self.draw_stroke_segment(self.active_layer.surface, self.last_pt, self.curr_pt); self.last_pt = self.curr_pt
        elif self.tool == "select": self.selection_rect = (int(min(sx, self.curr_pt[0])), int(min(sy, self.curr_pt[1])), int(abs(self.curr_pt[0] - sx)), int(abs(self.curr_pt[1] - sy)))
        self.queue_draw()

    def on_drag_end(self, _g, ox, oy):
        if not self.dragging: return
        sx, sy = self.start_pt; self.curr_pt = (sx + ox / self.zoom, sy + oy / self.zoom)
        if self.tool == "shape": self.render_shape(cairo.Context(self.active_layer.surface), self.start_pt, self.curr_pt, self.active_button)
        self.dragging = False; self.queue_draw()

    def draw_stroke_segment(self, surface, p1, p2):
        ctx = cairo.Context(surface); x1, y1 = p1; x2, y2 = p2
        if self.tool == "eraser":
            ctx.set_operator(cairo.OPERATOR_CLEAR if self.active_layer_idx > 0 else cairo.OPERATOR_SOURCE); ctx.set_source_rgba(*self.color2)
            ctx.set_line_width(max(2, self.stroke_size * 1.6)); ctx.set_line_cap(cairo.LINE_CAP_ROUND); ctx.move_to(x1, y1); ctx.line_to(x2, y2); ctx.stroke(); return
        col = self.get_draw_color(self.active_button)
        if self.tool == "pencil":
            ctx.set_antialias(cairo.ANTIALIAS_NONE); ctx.set_source_rgba(*col); ctx.set_line_width(max(1, min(4, self.stroke_size))); ctx.set_line_cap(cairo.LINE_CAP_SQUARE); ctx.move_to(x1, y1); ctx.line_to(x2, y2); ctx.stroke(); return
        if self.brush_type == "round":
            ctx.set_source_rgba(*col); ctx.set_line_width(self.stroke_size); ctx.set_line_cap(cairo.LINE_CAP_ROUND); ctx.set_line_join(cairo.LINE_JOIN_ROUND); ctx.move_to(x1, y1); ctx.line_to(x2, y2); ctx.stroke()
        elif self.brush_type == "calligraphy":
            ctx.set_source_rgba(*col); w = max(2, self.stroke_size * 1.4); dx, dy = w * 0.45, -w * 0.45
            ctx.move_to(x1 - dx, y1 - dy); ctx.line_to(x1 + dx, y1 + dy); ctx.line_to(x2 + dx, y2 + dy); ctx.line_to(x2 - dx, y2 - dy); ctx.close_path(); ctx.fill()
        elif self.brush_type == "marker":
            r, g, b, _ = col; ctx.set_source_rgba(r, g, b, 0.35); ctx.set_line_width(self.stroke_size * 1.8); ctx.set_line_cap(cairo.LINE_CAP_BUTT); ctx.move_to(x1, y1); ctx.line_to(x2, y2); ctx.stroke()
        elif self.brush_type == "airbrush":
            ctx.set_source_rgba(*col); rad = max(4, self.stroke_size * 1.6)
            for _ in range(int(rad * 2.5)):
                ang = random.uniform(0, 2 * math.pi); dist = rad * math.sqrt(random.random()); ctx.rectangle(x2 + math.cos(ang) * dist, y2 + math.sin(ang) * dist, 1.2, 1.2)
            ctx.fill()

    def render_shape(self, ctx, p1, p2, button):
        x1, y1 = p1; x2, y2 = p2; rx, ry = min(x1, x2), min(y1, y2); rw, rh = abs(x2 - x1), abs(y2 - y1); cx, cy = rx + rw / 2.0, ry + rh / 2.0
        primary = self.get_draw_color(button); secondary = self.color1 if button == 3 else self.color2
        ctx.set_line_width(self.stroke_size); ctx.set_line_join(cairo.LINE_JOIN_ROUND); ctx.set_line_cap(cairo.LINE_CAP_ROUND)
        st = self.shape_type
        if st == "line": ctx.move_to(x1, y1); ctx.line_to(x2, y2); ctx.set_source_rgba(*primary); ctx.stroke(); return
        elif st == "curve": ctx.move_to(x1, y1); ctx.curve_to(x1, y2, x2, y1, x2, y2); ctx.set_source_rgba(*primary); ctx.stroke(); return
        elif st == "rect": ctx.rectangle(rx, ry, rw, rh)
        elif st == "roundrect":
            r = min(rw, rh) * 0.2
            if r > 0:
                ctx.new_sub_path(); ctx.arc(rx + rw - r, ry + r, r, -math.pi / 2, 0); ctx.arc(rx + rw - r, ry + rh - r, r, 0, math.pi / 2)
                ctx.arc(rx + r, ry + rh - r, r, math.pi / 2, math.pi); ctx.arc(rx + r, ry + r, r, math.pi, 3 * math.pi / 2); ctx.close_path()
        elif st == "ellipse" and rw > 0 and rh > 0: ctx.save(); ctx.translate(cx, cy); ctx.scale(rw / 2.0, rh / 2.0); ctx.arc(0, 0, 1.0, 0, 2 * math.pi); ctx.restore()
        elif st == "triangle": ctx.move_to(cx, ry); ctx.line_to(rx + rw, ry + rh); ctx.line_to(rx, ry + rh); ctx.close_path()
        elif st == "rtriangle": ctx.move_to(rx, ry); ctx.line_to(rx + rw, ry + rh); ctx.line_to(rx, ry + rh); ctx.close_path()
        elif st == "diamond": draw_poly(ctx, cx, cy, rw / 2.0, rh / 2.0, 4)
        elif st == "pentagon": draw_poly(ctx, cx, cy, rw / 2.0, rh / 2.0, 5)
        elif st == "hexagon": draw_poly(ctx, cx, cy, rw / 2.0, rh / 2.0, 6)
        elif st == "octagon": draw_poly(ctx, cx, cy, rw / 2.0, rh / 2.0, 8, math.pi / 8)
        elif st == "star4": draw_star(ctx, cx, cy, rw / 2.0, rh / 2.0, 4)
        elif st == "star5": draw_star(ctx, cx, cy, rw / 2.0, rh / 2.0, 5)
        elif st == "star6": draw_star(ctx, cx, cy, rw / 2.0, rh / 2.0, 6)
        elif st == "arrow_r": ctx.move_to(rx, ry + rh * 0.3); ctx.line_to(rx + rw * 0.6, ry + rh * 0.3); ctx.line_to(rx + rw * 0.6, ry); ctx.line_to(rx + rw, ry + rh * 0.5); ctx.line_to(rx + rw * 0.6, ry + rh); ctx.line_to(rx + rw * 0.6, ry + rh * 0.7); ctx.line_to(rx, ry + rh * 0.7); ctx.close_path()
        elif st == "heart": ctx.move_to(cx, ry + rh); ctx.curve_to(rx, ry + rh * 0.65, rx, ry + rh * 0.1, rx + rw * 0.3, ry + rh * 0.1); ctx.curve_to(rx + rw * 0.44, ry + rh * 0.1, cx, ry + rh * 0.32, cx, ry + rh * 0.38); ctx.curve_to(cx, ry + rh * 0.32, rx + rw * 0.56, ry + rh * 0.1, rx + rw * 0.7, ry + rh * 0.1); ctx.curve_to(rx + rw, ry + rh * 0.1, rx + rw, ry + rh * 0.65, cx, ry + rh); ctx.close_path()
        if self.shape_fill_mode in ("fill", "both"): ctx.set_source_rgba(*(primary if self.shape_fill_mode == "fill" else secondary)); ctx.fill_preserve()
        if self.shape_fill_mode in ("outline", "both"): ctx.set_source_rgba(*primary); ctx.stroke()
        else: ctx.new_path()
PART5
cat << 'PART6' >> build-akan-os-master.sh

    def flood_fill(self, sx, sy, fill_rgba):
        surf = self.active_layer.surface; surf.flush(); w, h, stride = surf.get_width(), surf.get_height(), surf.get_stride()
        buf = bytearray(surf.get_data()); off0 = sy * stride + sx * 4; tb, tg, tr, ta = buf[off0], buf[off0 + 1], buf[off0 + 2], buf[off0 + 3]
        fa = int(round(fill_rgba[3] * 255)); fr, fg, fb = int(round(fill_rgba[0] * fa)), int(round(fill_rgba[1] * fa)), int(round(fill_rgba[2] * fa))
        if (tr, tg, tb, ta) == (fr, fg, fb, fa): return
        tol = self.fill_tolerance; visited = bytearray(w * h); q = deque([(sx, sy)]); visited[sy * w + sx] = 1
        while q:
            x, y = q.popleft(); off = y * stride + x * 4; buf[off], buf[off + 1], buf[off + 2], buf[off + 3] = fb, fg, fr, fa
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    idx = ny * w + nx
                    if not visited[idx]:
                        noff = ny * stride + nx * 4
                        if abs(buf[noff] - tb) <= tol and abs(buf[noff + 1] - tg) <= tol and abs(buf[noff + 2] - tr) <= tol and abs(buf[noff + 3] - ta) <= tol:
                            visited[idx] = 1; q.append((nx, ny))
        ns = cairo.ImageSurface.create_for_data(buf, cairo.FORMAT_ARGB32, w, h, stride)
        c = cairo.Context(surf); c.set_operator(cairo.OPERATOR_SOURCE); c.set_source_surface(ns, 0, 0); c.paint(); surf.mark_dirty()

    def flatten_surface(self):
        out = cairo.ImageSurface(cairo.FORMAT_ARGB32, self.canvas_w, self.canvas_h); ctx = cairo.Context(out)
        for lyr in self.layers:
            if lyr.visible: ctx.set_source_surface(lyr.surface, 0, 0); ctx.paint_with_alpha(lyr.opacity)
        return out

    def on_draw(self, _a, ctx, _w, _h):
        ctx.scale(self.zoom, self.zoom); tile = 12
        for y in range(0, self.canvas_h, tile):
            for x in range(0, self.canvas_w, tile):
                ctx.set_source_rgb(0.94, 0.94, 0.94) if ((x // tile) + (y // tile)) % 2 == 0 else ctx.set_source_rgb(0.84, 0.84, 0.84)
                ctx.rectangle(x, y, min(tile, self.canvas_w - x), min(tile, self.canvas_h - y)); ctx.fill()
        for idx, lyr in enumerate(self.layers):
            if not lyr.visible: continue
            ctx.set_source_surface(lyr.surface, 0, 0); ctx.paint_with_alpha(lyr.opacity)
            if idx == self.active_layer_idx and self.dragging and self.tool == "shape": self.render_shape(ctx, self.start_pt, self.curr_pt, self.active_button)
        if self.selection_rect:
            rx, ry, rw, rh = self.selection_rect; ctx.save(); ctx.set_line_width(1.5 / self.zoom); ctx.set_dash([5.0 / self.zoom, 4.0 / self.zoom])
            ctx.set_source_rgb(0.0, 0.47, 0.83); ctx.rectangle(rx, ry, rw, rh); ctx.stroke(); ctx.restore()

    def crop_to_selection(self):
        if not self.selection_rect: return
        rx, ry, rw, rh = self.selection_rect; rx, ry = max(0, min(rx, self.canvas_w - 1)), max(0, min(ry, self.canvas_h - 1))
        rw, rh = max(1, min(rw, self.canvas_w - rx)), max(1, min(rh, self.canvas_h - ry)); self.push_undo()
        for lyr in self.layers:
            ns = cairo.ImageSurface(cairo.FORMAT_ARGB32, rw, rh); c = cairo.Context(ns); c.set_source_surface(lyr.surface, -rx, -ry); c.paint(); lyr.surface = ns
        self.canvas_w, self.canvas_h = rw, rh; self.selection_rect = None; self.update_size_request()

    def resize_canvas(self, new_w, new_h, scale_content=True):
        self.push_undo()
        for lyr in self.layers:
            ns = cairo.ImageSurface(cairo.FORMAT_ARGB32, new_w, new_h); c = cairo.Context(ns)
            if scale_content: c.scale(new_w / self.canvas_w, new_h / self.canvas_h)
            c.set_source_surface(lyr.surface, 0, 0); c.paint(); lyr.surface = ns
        self.canvas_w, self.canvas_h = new_w, new_h; self.selection_rect = None; self.update_size_request()

    def transform_canvas(self, mode):
        self.push_undo(); w, h = self.canvas_w, self.canvas_h; nw, nh = (h, w) if mode in ("rot90", "rot270") else (w, h)
        for lyr in self.layers:
            ns = cairo.ImageSurface(cairo.FORMAT_ARGB32, nw, nh); c = cairo.Context(ns)
            if mode == "rot90": c.translate(nw, 0); c.rotate(math.pi / 2)
            elif mode == "fliph": c.translate(nw, 0); c.scale(-1, 1)
            c.set_source_surface(lyr.surface, 0, 0); c.paint(); lyr.surface = ns
        self.canvas_w, self.canvas_h = nw, nh; self.selection_rect = None; self.update_size_request()

    def apply_filter(self, kind):
        self.push_undo(); surf = self.active_layer.surface; surf.flush(); w, h, stride = surf.get_width(), surf.get_height(), surf.get_stride(); buf = bytearray(surf.get_data())
        for y in range(h):
            row = y * stride
            for x in range(w):
                o = row + x * 4; b, g, r, a = buf[o], buf[o + 1], buf[o + 2], buf[o + 3]
                if kind == "grayscale": lum = int(0.299 * r + 0.587 * g + 0.114 * b); buf[o] = buf[o + 1] = buf[o + 2] = lum
                elif kind == "invert": buf[o], buf[o + 1], buf[o + 2] = max(0, a - b), max(0, a - g), max(0, a - r)
        ns = cairo.ImageSurface.create_for_data(buf, cairo.FORMAT_ARGB32, w, h, stride)
        c = cairo.Context(surf); c.set_operator(cairo.OPERATOR_SOURCE); c.set_source_surface(ns, 0, 0); c.paint(); surf.mark_dirty(); self.queue_draw()
PART6
cat << 'PART7A' >> build-akan-os-master.sh

class AkanPaintWindow(Adw.ApplicationWindow):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.set_title("Akan Paint")
        self.set_default_size(1160, 760)
        self.current_file = None

        css = Gtk.CssProvider()
        css.load_from_data(b".compact-btn { padding: 2px 5px; min-height: 24px; min-width: 24px; } .ribbon-lbl { font-size: 10px; opacity: 0.7; }")
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

        root_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.set_content(root_box)
        header = Adw.HeaderBar()
        root_box.append(header)

        file_box = Gtk.Box(spacing=3)
        for icon_n, tip, cb in [("document-new-symbolic", "New", self.on_new), ("document-open-symbolic", "Open", self.on_open), ("document-save-symbolic", "Save", self.on_save), ("document-save-as-symbolic", "Save As", self.on_save_as)]:
            b = Gtk.Button(icon_name=icon_n, tooltip_text=tip)
            b.connect("clicked", cb)
            file_box.append(b)
        header.pack_start(file_box)

        hist_box = Gtk.Box(spacing=3)
        b_u = Gtk.Button(icon_name="edit-undo-symbolic", tooltip_text="Undo")
        b_r = Gtk.Button(icon_name="edit-redo-symbolic", tooltip_text="Redo")
        b_u.connect("clicked", lambda _: self.canvas.undo())
        b_r.connect("clicked", lambda _: self.canvas.redo())
        hist_box.append(b_u)
        hist_box.append(b_r)
        header.pack_start(hist_box)

        self.layers_toggle = Gtk.ToggleButton(icon_name="view-list-symbolic", tooltip_text="Layers", active=True)
        self.layers_toggle.connect("toggled", self.on_toggle_layers)
        header.pack_end(self.layers_toggle)

        ribbon = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        ribbon.set_vexpand(False)
        ribbon.set_valign(Gtk.Align.START)
        ribbon.set_margin_start(8)
        ribbon.set_margin_end(8)
        ribbon.set_margin_top(4)
        ribbon.set_margin_bottom(4)
        root_box.append(ribbon)
PART7A
cat << 'PART7B' >> build-akan-os-master.sh

        img_grid = Gtk.Grid(row_spacing=2, column_spacing=2)
        for idx, (ik, tip, cb) in enumerate([("crop", "Crop", lambda _: self.canvas.crop_to_selection()), ("resize", "Resize", self.on_resize_dialog)]):
            b = Gtk.Button(child=make_vector_icon(ik), tooltip_text=tip)
            b.add_css_class("compact-btn")
            b.connect("clicked", cb)
            img_grid.attach(b, idx, 0, 1, 1)
        b_rot = Gtk.Button(icon_name="object-rotate-right-symbolic", tooltip_text="Rotate 90°")
        b_rot.add_css_class("compact-btn")
        b_rot.connect("clicked", lambda _: self.canvas.transform_canvas("rot90"))
        b_flp = Gtk.Button(icon_name="object-flip-horizontal-symbolic", tooltip_text="Flip H")
        b_flp.add_css_class("compact-btn")
        b_flp.connect("clicked", lambda _: self.canvas.transform_canvas("fliph"))
        img_grid.attach(b_rot, 0, 1, 1, 1)
        img_grid.attach(b_flp, 1, 1, 1, 1)
        ribbon.append(self.wrap_sec("Image", img_grid))
        ribbon.append(Gtk.Separator(orientation=Gtk.Orientation.VERTICAL))

        tools_grid = Gtk.Grid(row_spacing=2, column_spacing=2)
        self.tool_buttons = {}
        first_tb = None
        for idx, (tid, tip) in enumerate([("select", "Select"), ("pencil", "Pencil"), ("fill", "Fill"), ("text", "Text"), ("brush", "Brush"), ("eraser", "Eraser"), ("picker", "Picker")]):
            tb = Gtk.ToggleButton(child=make_vector_icon(tid), tooltip_text=tip)
            tb.add_css_class("compact-btn")
            first_tb = tb if first_tb is None else (tb.set_group(first_tb) or first_tb)
            if tid == "brush":
                tb.set_active(True)
            tb.connect("toggled", self.on_tool_toggled, tid)
            tools_grid.attach(tb, idx % 4, idx // 4, 1, 1)
            self.tool_buttons[tid] = tb
        ribbon.append(self.wrap_sec("Tools", tools_grid))
        ribbon.append(Gtk.Separator(orientation=Gtk.Orientation.VERTICAL))

        brush_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        brush_dd = Gtk.DropDown.new_from_strings(["Round", "Calligraphy", "Marker", "Airbrush"])
        brush_dd.connect("notify::selected", self.on_brush_changed)
        self.size_vals = [1, 3, 5, 8, 12, 18, 28, 44]
        size_dd = Gtk.DropDown.new_from_strings(["1 px", "3 px", "5 px", "8 px", "12 px", "18 px", "28 px", "44 px"])
        size_dd.set_selected(2)
        size_dd.connect("notify::selected", lambda d, _: setattr(self.canvas, "stroke_size", self.size_vals[d.get_selected()]))
        brush_box.append(brush_dd)
        brush_box.append(size_dd)
        ribbon.append(self.wrap_sec("Brushes", brush_box))
        ribbon.append(Gtk.Separator(orientation=Gtk.Orientation.VERTICAL))
PART7B
cat << 'PART7C' >> build-akan-os-master.sh

        shapes_wrap = Gtk.Box(spacing=4)
        shapes_grid = Gtk.Grid(row_spacing=2, column_spacing=2)
        for idx, (sid, tip) in enumerate([("line", "Line"), ("curve", "Curve"), ("ellipse", "Oval"), ("rect", "Rect"), ("roundrect", "RoundRect"), ("triangle", "Triangle"), ("rtriangle", "RightTri"), ("diamond", "Diamond"), ("pentagon", "Pentagon"), ("hexagon", "Hexagon"), ("octagon", "Octagon"), ("star4", "4-Star"), ("star5", "5-Star"), ("star6", "6-Star"), ("arrow_r", "Arrow"), ("heart", "Heart")]):
            sb = Gtk.Button(child=make_vector_icon(sid), tooltip_text=tip)
            sb.add_css_class("compact-btn")
            sb.connect("clicked", self.on_shape_clicked, sid)
            shapes_grid.attach(sb, idx % 8, idx // 8, 1, 1)
        shapes_wrap.append(shapes_grid)
        shape_opts = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        fill_dd = Gtk.DropDown.new_from_strings(["Outline", "Fill", "Both"])
        fill_dd.connect("notify::selected", lambda d, _: setattr(self.canvas, "shape_fill_mode", ["outline", "fill", "both"][d.get_selected()]))
        shape_opts.append(fill_dd)
        fx_row = Gtk.Box(spacing=2)
        b_g = Gtk.Button(label="B&W")
        b_g.add_css_class("compact-btn")
        b_g.connect("clicked", lambda _: self.canvas.apply_filter("grayscale"))
        b_i = Gtk.Button(label="Inv")
        b_i.add_css_class("compact-btn")
        b_i.connect("clicked", lambda _: self.canvas.apply_filter("invert"))
        fx_row.append(b_g)
        fx_row.append(b_i)
        shape_opts.append(fx_row)
        shapes_wrap.append(shape_opts)
        ribbon.append(self.wrap_sec("Shapes", shapes_wrap))
        ribbon.append(Gtk.Separator(orientation=Gtk.Orientation.VERTICAL))

        col_box = Gtk.Box(spacing=4)
        active_cols = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        self.c1_btn = Gtk.ColorDialogButton(dialog=Gtk.ColorDialog())
        self.c1_btn.connect("notify::rgba", lambda b, _: setattr(self.canvas, "color1", gdk_to_rgba(b.get_rgba())))
        self.c2_btn = Gtk.ColorDialogButton(dialog=Gtk.ColorDialog())
        self.c2_btn.connect("notify::rgba", lambda b, _: setattr(self.canvas, "color2", gdk_to_rgba(b.get_rgba())))
        active_cols.append(self.c1_btn)
        active_cols.append(self.c2_btn)
        col_box.append(active_cols)
        sw_grid = Gtk.Grid(row_spacing=2, column_spacing=2)
        sw_grid.set_valign(Gtk.Align.CENTER)
        for idx, hex_c in enumerate(PALETTE_COLORS):
            sw = Gtk.Button()
            sw.set_size_request(18, 18)
            p = Gtk.CssProvider()
            p.load_from_data(f"button {{ background: {hex_c}; min-width: 16px; min-height: 16px; padding: 0; border-radius: 4px; }}".encode())
            sw.get_style_context().add_provider(p, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
            sw.connect("clicked", self.on_swatch_clicked, hex_c)
            sw_grid.attach(sw, idx % 10, idx // 10, 1, 1)
        col_box.append(sw_grid)
        btn_custom = Gtk.Button(tooltip_text="Edit Colors (Custom RGB / Wheel)")
        btn_custom.set_size_request(28, 38)
        cp = Gtk.CssProvider()
        cp.load_from_data(b"button { background: conic-gradient(#ff3b30, #ffcc00, #34c759, #00c7be, #007aff, #af52de, #ff2d55, #ff3b30); border-radius: 6px; border: 1px solid rgba(0,0,0,0.25); }")
        btn_custom.get_style_context().add_provider(cp, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        btn_custom.connect("clicked", self.on_edit_custom_color)
        col_box.append(btn_custom)
        ribbon.append(self.wrap_sec("Colors", col_box))
PART7C
cat << 'PART7D' >> build-akan-os-master.sh

        root_box.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))
        work_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0)
        work_box.set_vexpand(True)
        work_box.set_hexpand(True)
        root_box.append(work_box)
        scrolled = Gtk.ScrolledWindow()
        scrolled.set_hexpand(True)
        scrolled.set_vexpand(True)
        work_box.append(scrolled)
        center_box = Gtk.Box()
        center_box.set_halign(Gtk.Align.CENTER)
        center_box.set_valign(Gtk.Align.CENTER)
        center_box.set_margin_start(16)
        center_box.set_margin_end(16)
        center_box.set_margin_top(16)
        center_box.set_margin_bottom(16)
        scrolled.set_child(center_box)
        self.canvas = PaintCanvas(self)
        center_box.append(self.canvas)
        self.sync_color_buttons()

        self.layers_sep = Gtk.Separator(orientation=Gtk.Orientation.VERTICAL)
        work_box.append(self.layers_sep)
        self.layers_sidebar = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.layers_sidebar.set_hexpand(False)
        self.layers_sidebar.set_size_request(210, -1)
        self.layers_sidebar.set_margin_start(6)
        self.layers_sidebar.set_margin_end(6)
        self.layers_sidebar.set_margin_top(6)
        self.layers_sidebar.set_margin_bottom(6)
        work_box.append(self.layers_sidebar)
        lyr_hdr = Gtk.Box(spacing=3)
        lbl_l = Gtk.Label(label="Layers", xalign=0)
        lbl_l.add_css_class("heading")
        lbl_l.set_hexpand(True)
        b_al = Gtk.Button(icon_name="list-add-symbolic")
        b_al.add_css_class("compact-btn")
        b_al.connect("clicked", self.on_add_layer)
        b_dl = Gtk.Button(icon_name="list-remove-symbolic")
        b_dl.add_css_class("compact-btn")
        b_dl.connect("clicked", self.on_del_layer)
        b_ml = Gtk.Button(label="Merge")
        b_ml.add_css_class("compact-btn")
        b_ml.connect("clicked", self.on_merge_layer)
        lyr_hdr.append(lbl_l)
        lyr_hdr.append(b_al)
        lyr_hdr.append(b_dl)
        lyr_hdr.append(b_ml)
        self.layers_sidebar.append(lyr_hdr)
        lyr_scroll = Gtk.ScrolledWindow()
        lyr_scroll.set_vexpand(True)
        lyr_scroll.set_hexpand(False)
        self.layers_sidebar.append(lyr_scroll)
        self.layers_list = Gtk.ListBox()
        self.layers_list.add_css_class("boxed-list")
        self.layers_list.connect("row-selected", self.on_layer_row_selected)
        lyr_scroll.set_child(self.layers_list)
        self.refresh_layers_ui()

        status_bar = Gtk.Box(spacing=8)
        status_bar.set_vexpand(False)
        status_bar.set_margin_start(10)
        status_bar.set_margin_end(10)
        status_bar.set_margin_top(2)
        status_bar.set_margin_bottom(2)
        root_box.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))
        root_box.append(status_bar)
        self.status_lbl = Gtk.Label(label="Ready  |  1280 × 720 px  |  100%", xalign=0)
        self.status_lbl.set_hexpand(True)
        self.status_lbl.add_css_class("dim-label")
        status_bar.append(self.status_lbl)
        for zlbl, zval in [("−", -0.25), ("100%", 0.0), ("+", 0.25)]:
            zb = Gtk.Button(label=zlbl)
            zb.add_css_class("compact-btn")
            zb.connect("clicked", self.on_zoom_btn, zval)
            status_bar.append(zb)
        kc = Gtk.EventControllerKey()
        kc.connect("key-pressed", self.on_key_pressed)
        self.add_controller(kc)
PART7D
cat << 'PART7E' >> build-akan-os-master.sh

    def wrap_sec(self, title, widget):
        vb = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        vb.set_vexpand(False)
        widget.set_vexpand(False)
        widget.set_valign(Gtk.Align.CENTER)
        vb.append(widget)
        lbl = Gtk.Label(label=title)
        lbl.add_css_class("ribbon-lbl")
        vb.append(lbl)
        return vb

    def on_toggle_layers(self, btn):
        vis = btn.get_active()
        self.layers_sep.set_visible(vis)
        self.layers_sidebar.set_visible(vis)

    def update_status(self, text):
        self.status_lbl.set_text(text)

    def sync_color_buttons(self):
        self.c1_btn.set_rgba(rgba_to_gdk(self.canvas.color1))
        self.c2_btn.set_rgba(rgba_to_gdk(self.canvas.color2))

    def on_swatch_clicked(self, _b, hex_c):
        self.canvas.color1 = hex_to_rgba(hex_c)
        self.sync_color_buttons()

    def on_edit_custom_color(self, _b):
        dlg = Gtk.ColorDialog(title="Edit Custom Color")
        dlg.choose_rgba(self, rgba_to_gdk(self.canvas.color1), None, self._on_custom_color_done)

    def _on_custom_color_done(self, dlg, res):
        try:
            rgba = dlg.choose_rgba_finish(res)
            if rgba:
                self.canvas.color1 = gdk_to_rgba(rgba)
                self.sync_color_buttons()
        except GLib.Error:
            pass

    def on_tool_toggled(self, btn, tid):
        if btn.get_active():
            self.canvas.tool = tid
            if tid != "select":
                self.canvas.selection_rect = None
                self.canvas.queue_draw()

    def on_brush_changed(self, dd, _):
        self.canvas.brush_type = ["round", "calligraphy", "marker", "airbrush"][dd.get_selected()]
        self.tool_buttons["brush"].set_active(True)

    def on_shape_clicked(self, _b, sid):
        for tb in self.tool_buttons.values():
            tb.set_active(False)
        self.canvas.tool = "shape"
        self.canvas.shape_type = sid

    def on_zoom_btn(self, _b, delta):
        self.canvas.zoom = 1.0 if delta == 0.0 else max(0.25, min(4.0, self.canvas.zoom + delta))
        self.canvas.update_size_request()
        self.update_status(f"{self.canvas.canvas_w} × {self.canvas.canvas_h} px  |  {int(self.canvas.zoom * 100)}%")

    def on_key_pressed(self, _c, kv, _kc, st):
        ctrl = bool(st & Gdk.ModifierType.CONTROL_MASK)
        if ctrl and kv == Gdk.KEY_z:
            self.canvas.undo()
            return True
        if ctrl and kv == Gdk.KEY_y:
            self.canvas.redo()
            return True
        if ctrl and kv == Gdk.KEY_s:
            self.on_save(None)
            return True
        return False

    def refresh_layers_ui(self):
        while row := self.layers_list.get_first_child():
            self.layers_list.remove(row)
        for idx in reversed(range(len(self.canvas.layers))):
            lyr = self.canvas.layers[idx]
            row = Gtk.ListBoxRow()
            row.layer_idx = idx
            hb = Gtk.Box(spacing=4)
            hb.set_margin_start(4)
            hb.set_margin_end(4)
            hb.set_margin_top(2)
            hb.set_margin_bottom(2)
            chk = Gtk.CheckButton(active=lyr.visible)
            chk.connect("toggled", self.on_layer_vis_toggled, idx)
            lbl = Gtk.Label(label=lyr.name, xalign=0)
            lbl.set_hexpand(True)
            hb.append(chk)
            hb.append(lbl)
            row.set_child(hb)
            self.layers_list.append(row)
            if idx == self.canvas.active_layer_idx:
                self.layers_list.select_row(row)

    def on_layer_row_selected(self, _lb, row):
        if row is not None:
            self.canvas.active_layer_idx = row.layer_idx

    def on_layer_vis_toggled(self, chk, idx):
        self.canvas.layers[idx].visible = chk.get_active()
        self.canvas.queue_draw()
PART7E
cat << 'PART7F' >> build-akan-os-master.sh

    def on_add_layer(self, _):
        self.canvas.push_undo()
        n = len(self.canvas.layers) + 1
        self.canvas.layers.append(Layer(f"Layer {n}", self.canvas.canvas_w, self.canvas.canvas_h))
        self.canvas.active_layer_idx = len(self.canvas.layers) - 1
        self.refresh_layers_ui()
        self.canvas.queue_draw()

    def on_del_layer(self, _):
        if len(self.canvas.layers) <= 1:
            return
        self.canvas.push_undo()
        self.canvas.layers.pop(self.canvas.active_layer_idx)
        self.canvas.active_layer_idx = max(0, self.canvas.active_layer_idx - 1)
        self.refresh_layers_ui()
        self.canvas.queue_draw()

    def on_merge_layer(self, _):
        idx = self.canvas.active_layer_idx
        if idx <= 0:
            return
        self.canvas.push_undo()
        top = self.canvas.layers.pop(idx)
        base = self.canvas.layers[idx - 1]
        if top.visible:
            c = cairo.Context(base.surface)
            c.set_source_surface(top.surface, 0, 0)
            c.paint_with_alpha(top.opacity)
        self.canvas.active_layer_idx = idx - 1
        self.refresh_layers_ui()
        self.canvas.queue_draw()

    def prompt_text_insertion(self, cx, cy, rgba):
        win = Gtk.Window(title="Insert Text", transient_for=self, modal=True, default_width=320)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        box.set_margin_start(14)
        box.set_margin_end(14)
        box.set_margin_top(14)
        box.set_margin_bottom(14)
        entry = Gtk.Entry(placeholder_text="Type text here...")
        box.append(entry)
        btns = Gtk.Box(spacing=6, halign=Gtk.Align.END)
        b_can = Gtk.Button(label="Cancel")
        b_ok = Gtk.Button(label="Insert")
        b_ok.add_css_class("suggested-action")
        btns.append(b_can)
        btns.append(b_ok)
        box.append(btns)
        win.set_child(box)
        def on_ins(_):
            txt = entry.get_text()
            if txt:
                self.canvas.push_undo()
                ctx = cairo.Context(self.canvas.active_layer.surface)
                ctx.select_font_face("Inter", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_NORMAL)
                ctx.set_font_size(max(14, self.canvas.stroke_size * 4))
                ctx.set_source_rgba(*rgba)
                ctx.move_to(cx, cy)
                ctx.show_text(txt)
                self.canvas.queue_draw()
            win.close()
        b_can.connect("clicked", lambda _: win.close())
        b_ok.connect("clicked", on_ins)
        entry.connect("activate", on_ins)
        win.present()

    def on_resize_dialog(self, _):
        win = Gtk.Window(title="Resize Canvas", transient_for=self, modal=True, default_width=280)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.set_margin_start(14)
        box.set_margin_end(14)
        box.set_margin_top(14)
        box.set_margin_bottom(14)
        w_e = Gtk.Entry(text=str(self.canvas.canvas_w))
        h_e = Gtk.Entry(text=str(self.canvas.canvas_h))
        chk = Gtk.CheckButton(label="Scale artwork", active=True)
        box.append(Gtk.Label(label="Width (px):", xalign=0))
        box.append(w_e)
        box.append(Gtk.Label(label="Height (px):", xalign=0))
        box.append(h_e)
        box.append(chk)
        btns = Gtk.Box(spacing=6, halign=Gtk.Align.END)
        b_can = Gtk.Button(label="Cancel")
        b_ok = Gtk.Button(label="Apply")
        b_ok.add_css_class("suggested-action")
        btns.append(b_can)
        btns.append(b_ok)
        box.append(btns)
        win.set_child(box)
        def on_app(_):
            try:
                self.canvas.resize_canvas(max(16, min(8192, int(w_e.get_text()))), max(16, min(8192, int(h_e.get_text()))), chk.get_active())
            except ValueError:
                pass
            win.close()
        b_can.connect("clicked", lambda _: win.close())
        b_ok.connect("clicked", on_app)
        win.present()
PART7F
cat << 'PART7G' >> build-akan-os-master.sh

    def on_new(self, _):
        self.canvas.push_undo()
        self.canvas.canvas_w, self.canvas.canvas_h = 1280, 720
        self.canvas.layers = [Layer("Background", 1280, 720, (1, 1, 1, 1))]
        self.canvas.active_layer_idx = 0
        self.current_file = None
        self.set_title("Akan Paint")
        self.refresh_layers_ui()
        self.canvas.update_size_request()

    def open_path(self, path):
        try:
            pb = GdkPixbuf.Pixbuf.new_from_file(path)
            w, h = pb.get_width(), pb.get_height()
            self.canvas.push_undo()
            self.canvas.canvas_w, self.canvas.canvas_h = w, h
            lyr = Layer(os.path.basename(path), w, h)
            ctx = cairo.Context(lyr.surface)
            Gdk.cairo_set_source_pixbuf(ctx, pb, 0, 0)
            ctx.paint()
            self.canvas.layers = [lyr]
            self.canvas.active_layer_idx = 0
            self.current_file = path
            self.set_title(f"{os.path.basename(path)} — Akan Paint")
            self.refresh_layers_ui()
            self.canvas.update_size_request()
        except Exception as e:
            self.update_status(f"Open failed: {e}")

    def on_open(self, _):
        fd = Gtk.FileDialog(title="Open Image")
        fd.open(self, None, self._on_open_done)

    def _on_open_done(self, fd, res):
        try:
            gf = fd.open_finish(res)
            if gf and gf.get_path():
                self.open_path(gf.get_path())
        except GLib.Error:
            pass

    def on_save(self, _):
        self.save_to_path(self.current_file) if self.current_file else self.on_save_as(None)

    def on_save_as(self, _):
        fd = Gtk.FileDialog(title="Save Image")
        fd.set_initial_name("untitled.png")
        fd.save(self, None, self._on_save_done)

    def _on_save_done(self, fd, res):
        try:
            gf = fd.save_finish(res)
            if gf and gf.get_path():
                self.save_to_path(gf.get_path())
        except GLib.Error:
            pass

    def save_to_path(self, path):
        flat = self.canvas.flatten_surface()
        ext = os.path.splitext(path)[1].lower()
        if ext in (".jpg", ".jpeg", ".bmp", ".webp"):
            pb = Gdk.pixbuf_get_from_surface(flat, 0, 0, self.canvas.canvas_w, self.canvas.canvas_h)
            pb.savev(path, "jpeg" if ext in (".jpg", ".jpeg") else ext.lstrip("."), [], [])
        else:
            if not ext:
                path += ".png"
            flat.write_to_png(path)
        self.current_file = path
        self.set_title(f"{os.path.basename(path)} — Akan Paint")
        self.update_status(f"Saved {path}")

class AkanPaintApp(Adw.Application):
    def __init__(self):
        super().__init__(application_id="org.akanos.Paint", flags=Gio.ApplicationFlags.HANDLES_OPEN)

    def do_activate(self):
        AkanPaintWindow(application=self).present()

    def do_open(self, files, _n, _h):
        win = AkanPaintWindow(application=self)
        win.present()
        if files and files[0].get_path():
            win.open_path(files[0].get_path())

if __name__ == "__main__":
    AkanPaintApp().run(None)
EOF
chmod +x /opt/akan-paint/akan_paint.py

cat << 'EOF' > /usr/share/applications/akan-paint.desktop
[Desktop Entry]
Name=Akan Paint
Comment=Create and edit images, layers, and illustrations
Exec=/opt/akan-paint/akan_paint.py %f
Icon=/usr/share/akan-os/akan-paint-icon.png
Terminal=false
Type=Application
Categories=Graphics;2DGraphics;RasterGraphics;GTK;
MimeType=image/png;image/jpeg;image/bmp;image/webp;
EOF
update-desktop-database /usr/share/applications || true

rm -f /etc/skel/Desktop/vlc.desktop "${TARGET_HOME}/Desktop/vlc.desktop"
cp -f /usr/share/applications/akan-paint.desktop /etc/skel/Desktop/
cp -f /usr/share/applications/akan-paint.desktop "${TARGET_HOME}/Desktop/"
chmod 0755 /etc/skel/Desktop/akan-paint.desktop "${TARGET_HOME}/Desktop/akan-paint.desktop"
chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/Desktop"

mkdir -p /etc/xdg
cat << 'EOF' > /etc/skel/.config/mimeapps.list
[Default Applications]
text/plain=org.x.editor.desktop
text/markdown=org.x.editor.desktop
application/pdf=xreader.desktop
video/mp4=celluloid.desktop
video/x-matroska=celluloid.desktop
video/webm=celluloid.desktop
audio/mpeg=celluloid.desktop
audio/ogg=celluloid.desktop
audio/flac=celluloid.desktop
application/x-ms-dos-executable=akan-exe-handler.desktop
application/x-msi=akan-exe-handler.desktop
application/x-msdownload=akan-exe-handler.desktop
EOF
cp -f /etc/skel/.config/mimeapps.list /etc/xdg/mimeapps.list
cp -f /etc/skel/.config/mimeapps.list "${TARGET_HOME}/.config/mimeapps.list"
chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/.config"

cat << 'EOF' > /etc/dpkg/dpkg.cfg.d/01_nodoc
path-exclude=/usr/share/doc/*
path-include=/usr/share/doc/*/copyright
path-exclude=/usr/share/man/*
path-exclude=/usr/share/groff/*
path-exclude=/usr/share/info/*
EOF

apt-get autoremove --purge -y
apt-get clean
flatpak uninstall --unused -y 2>/dev/null || true
journalctl --vacuum-size=1M 2>/dev/null || true
rm -rf /tmp/* /var/tmp/* "${TARGET_HOME}/.cache/thumbnails/"*
PART7G

cat << 'PART8A' >> build-akan-os-master.sh

# ==============================================================================
# 16. Startup Chime, Calamares Default, Open Codecs, 5-Icon Desktop & Scrub
# ==============================================================================
echo "🔔 [16/16] Configuring startup chime, Calamares, codecs & final layout..."

export DEBIAN_FRONTEND=noninteractive
apt-get purge -y ubiquity ubiquity-frontend-gtk ubiquity-casper ubiquity-ubuntu-artwork oem-config* 2>/dev/null || true
apt-get install -y --no-install-recommends \
  calamares p7zip-full cabextract unshield libmspack0t64 libavcodec-extra \
  gstreamer1.0-libav gstreamer1.0-plugins-base gstreamer1.0-plugins-good \
  gstreamer1.0-plugins-bad gstreamer1.0-plugins-ugly gstreamer1.0-pulseaudio linux-image-generic

apt-mark manual \
  mint-meta-core mint-meta-cinnamon calamares celluloid xreader xviewer xed \
  timeshift deja-dup flatpak firejail gocryptfs p7zip-full cabextract unshield \
  ffmpeg libavcodec-extra gstreamer1.0-libav gstreamer1.0-plugins-bad gstreamer1.0-plugins-ugly

[[ -f /etc/calamares/settings.conf ]] && sed -i 's/^branding:.*/branding: akan-os/' /etc/calamares/settings.conf

CHIME_SRC=$(find /media/sf_AkanShare "${TARGET_HOME}/Desktop" -maxdepth 1 -type f \( -iname "startup*.mp3" -o -iname "startup*.wav" -o -iname "startup*.ogg" -o -iname "chime*.*" \) | head -n 1)
if [[ -n "$CHIME_SRC" ]]; then
  ffmpeg -y -i "$CHIME_SRC" -vn -c:a libvorbis -q:a 5 /usr/share/akan-os/startup-chime.ogg -loglevel error
  chmod 644 /usr/share/akan-os/startup-chime.ogg
fi

cat << 'EOF' > /usr/local/bin/akan-startup-chime
#!/usr/bin/env bash
SOUND="/usr/share/akan-os/startup-chime.ogg"
[[ ! -f "$SOUND" ]] && exit 0
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
sleep 1.5
if command -v pw-play >/dev/null 2>&1 && pw-play "$SOUND" 2>/dev/null; then
  exit 0
elif command -v paplay >/dev/null 2>&1 && paplay "$SOUND" 2>/dev/null; then
  exit 0
elif command -v ffplay >/dev/null 2>&1; then
  exec ffplay -nodisp -autoexit -loglevel quiet "$SOUND"
fi
EOF
chmod 0755 /usr/local/bin/akan-startup-chime

cat << 'EOF' > /etc/xdg/autostart/akan-startup-chime.desktop
[Desktop Entry]
Type=Application
Name=Akan OS Startup Chime
Comment=Play Akan OS desktop startup sound
Exec=/usr/local/bin/akan-startup-chime
OnlyShowIn=X-Cinnamon;
NoDisplay=true
EOF
chmod 644 /etc/xdg/autostart/akan-startup-chime.desktop

cat << 'EOF' > /etc/dconf/db/local.d/04-akan-sound
[org/cinnamon/sounds]
login-enabled=false
EOF
dconf update
PART8A
cat << 'PART8B' >> build-akan-os-master.sh

rm -f /etc/skel/Desktop/*.desktop "${TARGET_HOME}/Desktop/"*.desktop
TIMESHIFT_DESK=$(find /usr/share/applications -maxdepth 1 -iname "*timeshift*.desktop" | head -n 1)
FINAL_PIN_APPS=(
  "/var/lib/flatpak/exports/share/applications/org.onlyoffice.desktopeditors.desktop"
  "/usr/share/applications/akan-update-manager.desktop"
  "/usr/share/applications/akan-appsafety.desktop"
  "/usr/share/applications/akan-personalization.desktop"
  "${TIMESHIFT_DESK}"
)
for app_file in "${FINAL_PIN_APPS[@]}"; do
  if [[ -n "${app_file}" && -f "${app_file}" ]]; then
    cp -f "${app_file}" /etc/skel/Desktop/
    cp -f "${app_file}" "${TARGET_HOME}/Desktop/"
    chmod 0755 "/etc/skel/Desktop/$(basename "${app_file}")" "${TARGET_HOME}/Desktop/$(basename "${app_file}")"
  fi
done
chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/Desktop"

flatpak config --set languages "en" 2>/dev/null || true
flatpak uninstall --unused -y 2>/dev/null || true
find /usr/share/icons -maxdepth 1 -type d \( -name "Mint-X*" -o -name "Mint-Y-*" \) -exec rm -rf {} +
find /usr/share/themes -maxdepth 1 -type d \( -name "Mint-X*" -o -name "Mint-Y-*" \) -exec rm -rf {} +
rm -rf /usr/share/doc/* /usr/share/man/* /usr/share/info/* /usr/share/help/*
rm -rf /var/cache/fwupd/* /var/cache/swcatalog/* /var/lib/apt/lists/*
apt-get autoremove --purge -y && apt-get clean

if command -v eggs >/dev/null 2>&1; then
  eggs config -set user=live -set password=live -set compression=xz -set level=9 -set installer=calamares -set anonymous=true
fi

truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id && ln -sf /etc/machine-id /var/lib/dbus/machine-id
rm -rf /etc/NetworkManager/system-connections/* /var/lib/NetworkManager/* /var/lib/dhcp/*
rm -rf /var/lib/bluetooth/* /var/cache/cups/* /var/spool/cups/* /var/lib/geoclue/* /etc/ssh/ssh_host_*
echo "akan-os" > /etc/hostname
sed -i 's/127\.0\.1\.1.*/127.0.1.1\takan-os/' /etc/hosts
journalctl --vacuum-time=1s 2>/dev/null || true
find /var/log -type f -exec truncate -s 0 {} +
rm -rf /var/log/*.gz /var/log/*.[0-9] /var/log/installer/* /var/crash/* /tmp/* /var/tmp/*

echo ""
echo "✅ ===================================================================="
echo "🎉 ${OS_NAME} ${OS_VERSION} Clean Master Build Complete!"
echo "====================================================================="
PART8B

chmod +x build-akan-os-master.sh
bash -n build-akan-os-master.sh && echo "✅ build-akan-os-master.sh passed syntax check!"
